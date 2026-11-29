#pragma once

// Logging that works in the platform-neutral core: real logcat output on
// Android (same "DjAudioEngine" tag as always, so your logcat filter
// keeps working), nothing elsewhere (unit tests, iOS shell for now).
#ifdef __ANDROID__
#include <android/log.h>
#define DJ_LOGI(...) __android_log_print(ANDROID_LOG_INFO, "DjAudioEngine", __VA_ARGS__)
#define DJ_LOGE(...) __android_log_print(ANDROID_LOG_ERROR, "DjAudioEngine", __VA_ARGS__)
#else
#define DJ_LOGI(...) ((void)0)
#define DJ_LOGE(...) ((void)0)
#endif
