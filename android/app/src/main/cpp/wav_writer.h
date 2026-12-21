#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <string>

/// 16-bit PCM WAV output for exported mixes.
namespace wav {

/// The 44-byte header of a PCM WAV file holding [dataBytes] of audio.
std::array<uint8_t, 44> makeHeader(uint32_t dataBytes, uint32_t sampleRate,
                                   uint16_t channels, uint16_t bitsPerSample);

/// Converts float samples (-1..1) to 16-bit, with TPDF dither (so a quiet
/// fade does not turn into harsh rounding noise). Exact digital silence
/// stays exact: a sample of 0.0f is written as 0. Values beyond full scale
/// are clipped. Deterministic.
class Int16Converter {
public:
    void convert(const float *in, size_t sampleCount, int16_t *out);

private:
    uint32_t mState = 0x2545F491u;
    float nextUniform();  // 0..1
};

/// Writes a WAV file as audio arrives, then fixes up the header on close().
class FileWriter {
public:
    FileWriter() = default;
    ~FileWriter();
    FileWriter(const FileWriter &) = delete;
    FileWriter &operator=(const FileWriter &) = delete;

    bool open(const std::string &path, uint32_t sampleRate, uint16_t channels);

    /// [samples] interleaved float samples (frames * channels).
    bool writeSamples(const float *interleaved, size_t sampleCount);

    /// Finishes the file. False if anything went wrong, including audio that
    /// would not fit a WAV file (4 GB).
    bool close();

    uint64_t framesWritten() const { return mFrames; }

private:
    std::FILE *mFile = nullptr;
    uint32_t mSampleRate = 0;
    uint16_t mChannels = 0;
    uint64_t mFrames = 0;
    bool mFailed = false;
    Int16Converter mConverter;
};

}  // namespace wav
