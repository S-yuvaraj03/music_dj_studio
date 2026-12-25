cmake_minimum_required(VERSION 3.22.1)
project("djaudioengine")

# Phase 10a: minimal engine producing a test tone, proving the
# NDK/CMake/Oboe build pipeline compiles and runs on-device at all.
# Phase 10b+ replaces the sine-wave callback with real decoded PCM
# playback, dual-deck mixing, and crossfading - none of that matters
# until this foundational build succeeds.
add_library(djaudioengine SHARED
    bpm_detector.cpp
    sfx_synth.cpp
    dj_filters.cpp
    dj_effects.cpp
    waveform.cpp
    mix_plan.cpp
    mix_renderer.cpp
    mix_job.cpp
    song_metrics.cpp
    wav_writer.cpp
    dj_mixer_core.cpp
    dj_audio_engine.cpp
    jni_bridge.cpp
)

find_package(oboe REQUIRED CONFIG)

target_link_libraries(djaudioengine
    oboe::oboe
    android
    log
)

target_compile_features(djaudioengine PRIVATE cxx_std_17)
