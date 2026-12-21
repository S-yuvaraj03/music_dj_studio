#include "wav_writer.h"

#include <cmath>
#include <cstdio>
#include <cstring>
#include <vector>

static int g_failures = 0;
#define CHECK(cond, msg)                                       \
    do {                                                       \
        if (cond) { std::printf("ok:   %s\n", msg); }          \
        else { std::printf("FAIL: %s\n", msg); ++g_failures; } \
    } while (0)

namespace {
uint32_t rd32(const uint8_t *p) { return p[0] | (p[1] << 8) | (p[2] << 16) | (static_cast<uint32_t>(p[3]) << 24); }
uint16_t rd16(const uint8_t *p) { return static_cast<uint16_t>(p[0] | (p[1] << 8)); }
std::vector<uint8_t> readFile(const char *path) {
    std::vector<uint8_t> bytes;
    if (FILE *f = std::fopen(path, "rb")) {
        uint8_t buf[4096]; size_t n;
        while ((n = std::fread(buf, 1, sizeof buf, f)) > 0) bytes.insert(bytes.end(), buf, buf + n);
        std::fclose(f);
    }
    return bytes;
}
}  // namespace

int main() {
    std::printf("=== header ===\n");
    {
        const auto h = wav::makeHeader(1000, 48000, 2, 16);
        CHECK(std::memcmp(&h[0], "RIFF", 4) == 0 && std::memcmp(&h[8], "WAVE", 4) == 0 && std::memcmp(&h[12], "fmt ", 4) == 0 && std::memcmp(&h[36], "data", 4) == 0, "the four chunk tags are in place");
        CHECK(rd32(&h[4]) == 1036 && rd32(&h[16]) == 16 && rd16(&h[20]) == 1 && rd16(&h[22]) == 2 && rd32(&h[24]) == 48000, "RIFF size 36+data, fmt chunk 16 bytes, PCM, 2 channels, 48000 Hz");
        CHECK(rd32(&h[28]) == 192000 && rd16(&h[32]) == 4 && rd16(&h[34]) == 16 && rd32(&h[40]) == 1000, "bytes per second 192000, block align 4, 16 bits, data size 1000");
    }

    std::printf("\n=== sample conversion ===\n");
    {
        wav::Int16Converter c;
        const float in[] = {0.0f, 1.5f, -1.5f, 1.0f, -1.0f};
        int16_t out[5];
        c.convert(in, 5, out);
        CHECK(out[0] == 0 && out[1] == 32767 && out[2] == -32768 && out[3] >= 32765 && out[4] <= -32765, "silence stays exactly 0; over-range values are clipped to full scale");
        std::vector<float> sine(48000);
        for (size_t i = 0; i < sine.size(); ++i) sine[i] = 0.5f * static_cast<float>(std::sin(2.0 * M_PI * 440.0 * i / 48000.0));
        std::vector<int16_t> pcm(sine.size());
        c.convert(sine.data(), sine.size(), pcm.data());
        double worst = 0, meanErr = 0;
        for (size_t i = 0; i < sine.size(); ++i) { const double e = pcm[i] - sine[i] * 32767.0; worst = std::fmax(worst, std::fabs(e)); meanErr += e; }
        meanErr /= sine.size();
        CHECK(worst <= 2.0 && std::fabs(meanErr) < 0.05, "a 0.5 sine converts to within 2 LSB (the dither), with no average offset");
        std::vector<float> zeros(1000, 0.0f);
        std::vector<int16_t> z(1000, 7);
        c.convert(zeros.data(), zeros.size(), z.data());
        bool allZero = true;
        for (int16_t v : z) if (v != 0) allZero = false;
        CHECK(allZero, "a stretch of digital silence comes out as exact zeros (the dither is not added to nothing)");
        wav::Int16Converter a, b;
        std::vector<int16_t> p1(sine.size()), p2(sine.size());
        a.convert(sine.data(), sine.size(), p1.data());
        b.convert(sine.data(), sine.size(), p2.data());
        CHECK(p1 == p2, "deterministic: two converters give identical output");
    }

    std::printf("\n=== writing files ===\n");
    {
        const char *path = "/tmp/wav_test_a.wav";
        wav::FileWriter w;
        CHECK(w.open(path, 48000, 2), "a file opens for writing");
        std::vector<float> chunk(2 * 4800);
        for (size_t i = 0; i < 4800; ++i) { chunk[2 * i] = 0.25f; chunk[2 * i + 1] = -0.25f; }
        bool wrote = true;
        for (int i = 0; i < 10; ++i) wrote = wrote && w.writeSamples(chunk.data(), chunk.size());
        CHECK(wrote && w.framesWritten() == 48000 && w.close(), "10 chunks of 0.1 s are written and the file closes cleanly");
        const auto bytes = readFile(path);
        CHECK(bytes.size() == 44 + 48000 * 4 && rd32(&bytes[40]) == 48000 * 4 && rd32(&bytes[4]) == 36 + 48000 * 4, "the file is 44 + 4 bytes per frame long, and the header holds the real sizes");
        const int16_t left = static_cast<int16_t>(rd16(&bytes[44])), right = static_cast<int16_t>(rd16(&bytes[46]));
        CHECK(std::abs(left - 8192) <= 2 && std::abs(right + 8192) <= 2, "the first frame reads back as 0.25 left, -0.25 right");
    }
    {
        wav::FileWriter w;
        CHECK(w.open("/tmp/wav_test_empty.wav", 48000, 2) && w.close(), "a file with no audio is still a valid file");
        CHECK(readFile("/tmp/wav_test_empty.wav").size() == 44 && rd32(&readFile("/tmp/wav_test_empty.wav")[40]) == 0, "...just the header, with data size 0");
        wav::FileWriter bad;
        CHECK(!bad.open("/nonexistent_dir_xyz/file.wav", 48000, 2), "an unwritable path is reported, not ignored");
        wav::FileWriter twice;
        twice.open("/tmp/wav_test_b.wav", 48000, 2);
        CHECK(!twice.open("/tmp/wav_test_c.wav", 48000, 2), "opening a writer twice is refused");
        const float odd[3] = {0.1f, 0.1f, 0.1f};
        CHECK(!twice.writeSamples(odd, 3) && !twice.close(), "a write that is not whole frames fails the file (and close() says so)");
        wav::FileWriter zeroRate;
        CHECK(!zeroRate.open("/tmp/wav_test_d.wav", 0, 2) && !zeroRate.close(), "a zero sample rate is refused");
    }

    std::printf("\n%s (%d failure%s)\n", g_failures == 0 ? "ALL CHECKS PASSED" : "SOME CHECKS FAILED", g_failures, g_failures == 1 ? "" : "s");
    return g_failures == 0 ? 0 : 1;
}
