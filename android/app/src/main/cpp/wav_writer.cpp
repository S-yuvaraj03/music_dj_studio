#include "wav_writer.h"

#include <algorithm>
#include <cmath>
#include <vector>

namespace wav {
namespace {

void put16(uint8_t *p, uint16_t v) {
    p[0] = static_cast<uint8_t>(v & 0xFF);
    p[1] = static_cast<uint8_t>(v >> 8);
}

void put32(uint8_t *p, uint32_t v) {
    p[0] = static_cast<uint8_t>(v & 0xFF);
    p[1] = static_cast<uint8_t>((v >> 8) & 0xFF);
    p[2] = static_cast<uint8_t>((v >> 16) & 0xFF);
    p[3] = static_cast<uint8_t>(v >> 24);
}

}  // namespace

std::array<uint8_t, 44> makeHeader(uint32_t dataBytes, uint32_t sampleRate,
                                   uint16_t channels, uint16_t bitsPerSample) {
    std::array<uint8_t, 44> h{};
    const uint16_t blockAlign = static_cast<uint16_t>(channels * bitsPerSample / 8);
    std::copy_n("RIFF", 4, h.begin());
    put32(&h[4], 36 + dataBytes);
    std::copy_n("WAVE", 4, h.begin() + 8);
    std::copy_n("fmt ", 4, h.begin() + 12);
    put32(&h[16], 16);   // size of the fmt chunk
    put16(&h[20], 1);    // PCM
    put16(&h[22], channels);
    put32(&h[24], sampleRate);
    put32(&h[28], sampleRate * blockAlign);  // bytes per second
    put16(&h[32], blockAlign);
    put16(&h[34], bitsPerSample);
    std::copy_n("data", 4, h.begin() + 36);
    put32(&h[40], dataBytes);
    return h;
}

float Int16Converter::nextUniform() {
    mState = mState * 1664525u + 1013904223u;
    return static_cast<float>((mState >> 8) & 0xFFFFFF) / 16777216.0f;
}

void Int16Converter::convert(const float *in, size_t sampleCount, int16_t *out) {
    for (size_t i = 0; i < sampleCount; ++i) {
        const float x = in[i];
        if (x == 0.0f) {  // digital silence stays digital silence
            out[i] = 0;
            continue;
        }
        // TPDF dither: two uniform noises add up to a triangle of +-1 LSB.
        const float dither = nextUniform() + nextUniform() - 1.0f;
        float v = x * 32767.0f + dither;
        v = std::clamp(v, -32768.0f, 32767.0f);
        out[i] = static_cast<int16_t>(std::lrintf(v));
    }
}

FileWriter::~FileWriter() {
    if (mFile != nullptr) {
        std::fclose(mFile);
        mFile = nullptr;
    }
}

bool FileWriter::open(const std::string &path, uint32_t sampleRate, uint16_t channels) {
    if (mFile != nullptr || sampleRate == 0 || channels == 0) return false;
    mFile = std::fopen(path.c_str(), "wb");
    if (mFile == nullptr) return false;
    mSampleRate = sampleRate;
    mChannels = channels;
    mFrames = 0;
    mFailed = false;
    const auto header = makeHeader(0, sampleRate, channels, 16);  // fixed up in close()
    if (std::fwrite(header.data(), 1, header.size(), mFile) != header.size()) {
        std::fclose(mFile);
        mFile = nullptr;
        return false;
    }
    return true;
}

bool FileWriter::writeSamples(const float *interleaved, size_t sampleCount) {
    if (mFile == nullptr || mFailed) return false;
    if (sampleCount % mChannels != 0) {
        mFailed = true;
        return false;
    }
    std::vector<int16_t> pcm(sampleCount);
    mConverter.convert(interleaved, sampleCount, pcm.data());
    if (std::fwrite(pcm.data(), sizeof(int16_t), sampleCount, mFile) != sampleCount) {
        mFailed = true;
        return false;
    }
    mFrames += sampleCount / mChannels;
    return true;
}

bool FileWriter::close() {
    if (mFile == nullptr) return false;
    bool ok = !mFailed;
    const uint64_t dataBytes = mFrames * mChannels * 2;
    if (dataBytes > 0xFFFFFFFFull - 36) ok = false;  // does not fit a WAV file
    if (ok) {
        const auto header = makeHeader(static_cast<uint32_t>(dataBytes), mSampleRate, mChannels, 16);
        ok = std::fseek(mFile, 0, SEEK_SET) == 0 &&
             std::fwrite(header.data(), 1, header.size(), mFile) == header.size();
    }
    ok = (std::fclose(mFile) == 0) && ok;
    mFile = nullptr;
    return ok;
}

}  // namespace wav
