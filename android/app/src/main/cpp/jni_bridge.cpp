#include <jni.h>

#include <atomic>
#include <mutex>
#include <string>
#include <vector>

#include "dj_audio_engine.h"
#include "mix_job.h"

namespace {

std::atomic<DjAudioEngine *> engine{nullptr};

/// The one engine instance, created on first use. Thread-safe: since
/// Phase 11a, loadTrack runs on a background thread while the UI thread
/// keeps sending control calls, so two threads can race to create it.
DjAudioEngine *ensureEngine() {
    DjAudioEngine *existing = engine.load(std::memory_order_acquire);
    if (existing != nullptr) return existing;
    static std::once_flag once;
    std::call_once(once, [] {
        engine.store(new DjAudioEngine(), std::memory_order_release);
    });
    return engine.load(std::memory_order_acquire);
}

/// The engine if something has created it yet, else nullptr.
DjAudioEngine *existingEngine() { return engine.load(std::memory_order_acquire); }

}  // namespace

extern "C" JNIEXPORT jboolean JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeLoadTrack(
        JNIEnv *env, jobject thiz,
        jint deckIndex, jfloatArray pcmData, jint sampleRate, jint channelCount) {
    jsize length = env->GetArrayLength(pcmData);
    jfloat *elements = env->GetFloatArrayElements(pcmData, nullptr);
    if (elements == nullptr) return JNI_FALSE;

    bool success = ensureEngine()->loadTrack(
            deckIndex, elements, static_cast<size_t>(length), sampleRate, channelCount);

    env->ReleaseFloatArrayElements(pcmData, elements, JNI_ABORT);
    return success ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativePlayDeck(
        JNIEnv *env, jobject thiz, jint deckIndex) {
    if (DjAudioEngine *e = existingEngine()) e->play(deckIndex);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativePauseDeck(
        JNIEnv *env, jobject thiz, jint deckIndex) {
    if (DjAudioEngine *e = existingEngine()) e->pause(deckIndex);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetDeckGain(
        JNIEnv *env, jobject thiz, jint deckIndex, jfloat gain) {
    if (DjAudioEngine *e = existingEngine()) e->setGain(deckIndex, gain);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetCrossfader(
        JNIEnv *env, jobject thiz, jfloat position, jint curve) {
    // ensureEngine(), not a null check: the crossfader is on screen before
    // any track has loaded, and that first call must not be lost.
    ensureEngine()->setCrossfader(position, curve);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetDeckRate(
        JNIEnv *env, jobject thiz, jint deckIndex, jfloat rate) {
    ensureEngine()->setRate(deckIndex, rate);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSeekDeck(
        JNIEnv *env, jobject thiz, jint deckIndex, jdouble seconds) {
    ensureEngine()->seek(deckIndex, seconds);
}

extern "C" JNIEXPORT jdoubleArray JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeGetDeckStates(
        JNIEnv *env, jobject thiz) {
    constexpr int kCount =
            DjAudioEngine::kDeckCount * DjAudioEngine::kStateValuesPerDeck;
    double values[kCount];
    ensureEngine()->getDeckStates(values);
    jdoubleArray result = env->NewDoubleArray(kCount);
    if (result != nullptr) {
        env->SetDoubleArrayRegion(result, 0, kCount, values);
    }
    return result;
}

extern "C" JNIEXPORT jdoubleArray JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeGetTrackAnalysis(
        JNIEnv *env, jobject thiz, jint deckIndex) {
    constexpr int kCount = DjMixerCore::kAnalysisValuesPerDeck;
    double values[kCount];
    ensureEngine()->getTrackAnalysis(deckIndex, values);
    jdoubleArray result = env->NewDoubleArray(kCount);
    if (result != nullptr) {
        env->SetDoubleArrayRegion(result, 0, kCount, values);
    }
    return result;
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeStop(
        JNIEnv *env, jobject thiz) {
    if (DjAudioEngine *e = existingEngine()) e->stopAll();
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetDeckReverse(
        JNIEnv *env, jobject thiz, jint deckIndex, jboolean reversed) {
    if (DjAudioEngine *e = existingEngine()) e->setReverse(deckIndex, reversed == JNI_TRUE);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeBrakeDeck(
        JNIEnv *env, jobject thiz, jint deckIndex, jfloat seconds) {
    if (DjAudioEngine *e = existingEngine()) e->brake(deckIndex, seconds);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeBackspinDeck(
        JNIEnv *env, jobject thiz, jint deckIndex, jfloat seconds) {
    if (DjAudioEngine *e = existingEngine()) e->backspin(deckIndex, seconds);
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativePrepareSfx(
        JNIEnv *env, jobject thiz) {
    return ensureEngine()->prepareSfx() ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeTriggerSfxPad(
        JNIEnv *env, jobject thiz, jint padIndex) {
    if (DjAudioEngine *e = existingEngine()) e->triggerSfxPad(padIndex);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeStopSfx(
        JNIEnv *env, jobject thiz) {
    if (DjAudioEngine *e = existingEngine()) e->stopSfx();
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetSfxGain(
        JNIEnv *env, jobject thiz, jfloat gain) {
    ensureEngine()->setSfxGain(gain);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetEqGain(
        JNIEnv *env, jobject thiz, jint deckIndex, jint band, jfloat gainDb) {
    if (DjAudioEngine *e = existingEngine()) e->setEqGain(deckIndex, band, gainDb);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetEqKill(
        JNIEnv *env, jobject thiz, jint deckIndex, jint band, jboolean kill) {
    if (DjAudioEngine *e = existingEngine()) e->setEqKill(deckIndex, band, kill == JNI_TRUE);
}

/// Eject: takes the song off the deck and frees its memory.
extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeUnloadTrack(
        JNIEnv *env, jobject thiz, jint deckIndex) {
    if (DjAudioEngine *e = existingEngine()) e->unloadTrack(deckIndex);
}

/// The deck's send effect: [type] 0 echo, 1 reverb, 2 flanger. [param] is the
/// echo time in seconds, the reverb room size 0..1, or the flanger's seconds
/// per sweep (see dj_effects.h).
extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetEffect(
        JNIEnv *env, jobject thiz, jint deckIndex, jint type, jfloat param, jfloat amount,
        jboolean enabled) {
    if (DjAudioEngine *e = existingEngine()) {
        e->setEffect(deckIndex, type, param, amount, enabled == JNI_TRUE);
    }
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetDeckFilter(
        JNIEnv *env, jobject thiz, jint deckIndex, jfloat value) {
    if (DjAudioEngine *e = existingEngine()) e->setFilter(deckIndex, value);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetDeckLoop(
        JNIEnv *env, jobject thiz, jint deckIndex, jdouble startSeconds, jdouble lengthSeconds) {
    if (DjAudioEngine *e = existingEngine()) e->setLoop(deckIndex, startSeconds, lengthSeconds);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeClearDeckLoop(
        JNIEnv *env, jobject thiz, jint deckIndex) {
    if (DjAudioEngine *e = existingEngine()) e->clearLoop(deckIndex);
}

extern "C" JNIEXPORT jfloatArray JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeGetWaveform(
        JNIEnv *env, jobject thiz, jint deckIndex) {
    const std::vector<float> waveform = ensureEngine()->getWaveform(deckIndex);
    const auto length = static_cast<jsize>(waveform.size());
    jfloatArray result = env->NewFloatArray(length);
    if (result != nullptr && length > 0) {
        env->SetFloatArrayRegion(result, 0, length, waveform.data());
    }
    return result;
}

extern "C" JNIEXPORT jdoubleArray JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeGetLevels(
        JNIEnv *env, jobject thiz) {
    constexpr int kCount = DjMixerCore::kLevelValueCount;
    double values[kCount];
    ensureEngine()->getLevels(values);
    jdoubleArray result = env->NewDoubleArray(kCount);
    if (result != nullptr) {
        env->SetDoubleArrayRegion(result, 0, kCount, values);
    }
    return result;
}


// ---------------------------------------------------------------------------
// Mix Creator. A MixJob is separate from the live DJ engine: it renders a mix
// into a WAV file on the calling thread, one second per nativeMixStep call.
// Status codes returned by nativeMixStep (must match MixNative.kt):
//   0 running, 1 needs a song (nativeMixInfo says which), 2 done, 3 failed.
// ---------------------------------------------------------------------------

namespace {
mix::MixJob *jobOf(jlong handle) { return reinterpret_cast<mix::MixJob *>(handle); }
}  // namespace

/// 8 numbers: [duration seconds, bpm (0 = unknown), confidence, first beat
/// seconds, loudness LUFS (NaN = silent), loudest sample, audible start,
/// audible end (end <= start = none found)]. All zero when the audio cannot
/// be used.
extern "C" JNIEXPORT jdoubleArray JNICALL
Java_com_example_music_1dj_1studio_MixNative_nativeAnalyzeSong(
        JNIEnv *env, jobject thiz, jfloatArray pcmData, jint sampleRate, jint channelCount) {
    jdouble values[8] = {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0};
    jfloat *elements = env->GetFloatArrayElements(pcmData, nullptr);
    if (elements != nullptr) {
        mix::SongAnalysis analysis;
        if (mix::analyzeSong(elements, static_cast<size_t>(env->GetArrayLength(pcmData)),
                             sampleRate, channelCount, analysis)) {
            values[0] = analysis.durationSeconds;
            values[1] = analysis.bpm;
            values[2] = analysis.confidence;
            values[3] = analysis.firstBeatSeconds;
            values[4] = analysis.loudnessLufs;
            values[5] = analysis.samplePeak;
            values[6] = analysis.hasAudibleRange ? analysis.audibleStartSeconds : 0.0;
            values[7] = analysis.hasAudibleRange ? analysis.audibleEndSeconds : 0.0;
        }
        env->ReleaseFloatArrayElements(pcmData, elements, JNI_ABORT);
    }
    jdoubleArray result = env->NewDoubleArray(8);
    if (result != nullptr) env->SetDoubleArrayRegion(result, 0, 8, values);
    return result;
}

/// [songs]: 10 numbers per song, in mix order - the 8 from nativeAnalyzeSong,
/// then the manual trim start and end in seconds (negative = none chosen).
/// Returns a handle (never 0 unless the arguments are unusable); a job that
/// could not start reports it through nativeMixStep / nativeMixError.
extern "C" JNIEXPORT jlong JNICALL
Java_com_example_music_1dj_1studio_MixNative_nativeMixBegin(
        JNIEnv *env, jobject thiz, jdoubleArray songs, jint style, jdouble transitionSeconds,
        jboolean beatMatch, jboolean normalize, jboolean autoTrim, jstring wavPath) {
    if (songs == nullptr || wavPath == nullptr) return 0;
    const jsize count = env->GetArrayLength(songs);
    if (count <= 0 || count % 10 != 0 || style < 0 || style > 2) return 0;
    jdouble *values = env->GetDoubleArrayElements(songs, nullptr);
    if (values == nullptr) return 0;
    std::vector<mix::TrackInfo> infos;
    for (jsize i = 0; i + 9 < count; i += 10) {
        mix::SongAnalysis analysis;
        analysis.durationSeconds = values[i];
        analysis.bpm = values[i + 1];
        analysis.confidence = values[i + 2];
        analysis.firstBeatSeconds = values[i + 3];
        analysis.loudnessLufs = values[i + 4];
        analysis.samplePeak = values[i + 5];
        analysis.hasAudibleRange = values[i + 7] > values[i + 6];
        analysis.audibleStartSeconds = values[i + 6];
        analysis.audibleEndSeconds = values[i + 7];
        infos.push_back(mix::makeTrackInfo(analysis, values[i + 8], values[i + 9],
                                           autoTrim == JNI_TRUE));
    }
    env->ReleaseDoubleArrayElements(songs, values, JNI_ABORT);

    const char *chars = env->GetStringUTFChars(wavPath, nullptr);
    if (chars == nullptr) return 0;
    const std::string path(chars);
    env->ReleaseStringUTFChars(wavPath, chars);

    mix::Settings settings;
    settings.style = static_cast<mix::TransitionStyle>(style);
    settings.transitionSeconds = transitionSeconds;
    settings.beatMatch = beatMatch == JNI_TRUE;
    settings.normalizeLoudness = normalize == JNI_TRUE;

    auto *job = new mix::MixJob();
    job->begin(infos, settings, path);
    return reinterpret_cast<jlong>(job);
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_example_music_1dj_1studio_MixNative_nativeMixProvideSong(
        JNIEnv *env, jobject thiz, jlong handle, jint index, jfloatArray pcmData,
        jint sampleRate, jint channelCount) {
    if (handle == 0 || pcmData == nullptr) return JNI_FALSE;
    jfloat *elements = env->GetFloatArrayElements(pcmData, nullptr);
    if (elements == nullptr) return JNI_FALSE;
    const bool accepted = jobOf(handle)->provideSong(
            index, elements, static_cast<size_t>(env->GetArrayLength(pcmData)), sampleRate,
            channelCount);
    env->ReleaseFloatArrayElements(pcmData, elements, JNI_ABORT);
    return accepted ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT jint JNICALL
Java_com_example_music_1dj_1studio_MixNative_nativeMixStep(
        JNIEnv *env, jobject thiz, jlong handle) {
    if (handle == 0) return 3;
    switch (jobOf(handle)->step()) {
        case mix::MixJob::Status::kRunning: return 0;
        case mix::MixJob::Status::kNeedSong: return 1;
        case mix::MixJob::Status::kDone: return 2;
        case mix::MixJob::Status::kFailed: return 3;
    }
    return 3;
}

/// [progress 0..1, song the job is waiting for (-1 = none), total seconds of the mix].
extern "C" JNIEXPORT jdoubleArray JNICALL
Java_com_example_music_1dj_1studio_MixNative_nativeMixInfo(
        JNIEnv *env, jobject thiz, jlong handle) {
    jdouble values[3] = {0.0, -1.0, 0.0};
    if (handle != 0) {
        const mix::MixJob *job = jobOf(handle);
        values[0] = job->progress();
        values[1] = static_cast<jdouble>(job->neededSong());
        values[2] = job->totalSeconds();
    }
    jdoubleArray result = env->NewDoubleArray(3);
    if (result != nullptr) env->SetDoubleArrayRegion(result, 0, 3, values);
    return result;
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_example_music_1dj_1studio_MixNative_nativeMixError(
        JNIEnv *env, jobject thiz, jlong handle) {
    return env->NewStringUTF(handle == 0 ? "The mix could not be started"
                                         : jobOf(handle)->error().c_str());
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_MixNative_nativeMixAbort(
        JNIEnv *env, jobject thiz, jlong handle) {
    if (handle != 0) jobOf(handle)->abort();
}

/// Frees the job (closing its file if it is still open). The handle is dead afterwards.
extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_MixNative_nativeMixEnd(
        JNIEnv *env, jobject thiz, jlong handle) {
    delete jobOf(handle);
}
