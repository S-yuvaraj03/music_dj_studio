#include <jni.h>

#include <atomic>
#include <mutex>

#include "dj_audio_engine.h"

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
