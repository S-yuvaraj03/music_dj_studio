#include <jni.h>
#include "dj_audio_engine.h"

namespace {
DjAudioEngine *engine = nullptr;

DjAudioEngine *ensureEngine() {
    if (engine == nullptr) {
        engine = new DjAudioEngine();
    }
    return engine;
}
}

extern "C" JNIEXPORT jboolean JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeLoadTrack(
        JNIEnv *env, jobject thiz,
        jint deckIndex, jfloatArray pcmData, jint sampleRate, jint channelCount) {
    jsize length = env->GetArrayLength(pcmData);
    jfloat *elements = env->GetFloatArrayElements(pcmData, nullptr);

    bool success = ensureEngine()->loadTrack(
            deckIndex, elements, static_cast<size_t>(length), sampleRate, channelCount);

    env->ReleaseFloatArrayElements(pcmData, elements, JNI_ABORT);
    return success ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativePlayDeck(
        JNIEnv *env, jobject thiz, jint deckIndex) {
    if (engine != nullptr) engine->play(deckIndex);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativePauseDeck(
        JNIEnv *env, jobject thiz, jint deckIndex) {
    if (engine != nullptr) engine->pause(deckIndex);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetDeckGain(
        JNIEnv *env, jobject thiz, jint deckIndex, jfloat gain) {
    if (engine != nullptr) engine->setGain(deckIndex, gain);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeStop(
        JNIEnv *env, jobject thiz) {
    if (engine != nullptr) engine->stopAll();
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_music_1dj_1studio_DjNativeEngine_nativeSetCrossfader(
        JNIEnv *env, jobject thiz, jfloat position, jint curve) {
    // ensureEngine(), not a null check: the crossfader is on screen
    // before any track has loaded, and that first call must not be lost.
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
