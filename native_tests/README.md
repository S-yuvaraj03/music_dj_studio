# Native engine tests

Tests for the platform-neutral native code: the DJ mixing engine
(`DjMixerCore`), the tempo detector, the synthesized sound effects, the EQ /
filter building blocks, the waveform shape, and the offline mix pipeline
(planner, renderer, mix job, WAV writer, loudness and silence measurement). No Android, no audio device - they call
`render()` / `planMix()` / `detectBpm()` ... and inspect the numbers.

Needs `g++` or `clang++` (Linux / macOS, or WSL on Windows). From this folder:

```sh
CPP=../android/app/src/main/cpp
CORE="$CPP/dj_mixer_core.cpp $CPP/bpm_detector.cpp $CPP/sfx_synth.cpp $CPP/dj_filters.cpp $CPP/waveform.cpp $CPP/dj_effects.cpp"
MIX="$CPP/mix_plan.cpp $CPP/mix_renderer.cpp $CPP/wav_writer.cpp $CPP/mix_job.cpp $CPP/song_metrics.cpp"
T="g++ -std=c++17 -Wall -g -fsanitize=address,undefined -I$CPP"

$T dj_mixer_core_tests.cpp $CORE -o core_tests            && ./core_tests     # the mixing engine
$T mix_plan_tests.cpp $CPP/mix_plan.cpp -o plan_tests     && ./plan_tests     # mix planning decisions
$T mix_renderer_tests.cpp $MIX $CORE -o render_tests      && ./render_tests   # plan -> audio, beats lining up
$T mix_job_tests.cpp $MIX $CORE -o job_tests              && ./job_tests      # the whole job, driven like Kotlin does
$T wav_writer_tests.cpp $CPP/wav_writer.cpp -o wav_tests  && ./wav_tests      # WAV files
$T song_metrics_tests.cpp $CPP/song_metrics.cpp -o metrics_tests && ./metrics_tests # loudness (EBU R128) and silence detection
$T dj_filters_tests.cpp $CPP/dj_filters.cpp -o filter_tests && ./filter_tests # EQ / filter maths
$T dj_effects_tests.cpp $CPP/dj_effects.cpp -o effects_tests && ./effects_tests # echo, reverb, flanger
$T waveform_tests.cpp $CPP/waveform.cpp -o waveform_tests && ./waveform_tests # waveform shape
$T bpm_detector_tests.cpp $CPP/bpm_detector.cpp -o bpm_tests && ./bpm_tests   # tempo detector
$T sfx_synth_tests.cpp $CPP/sfx_synth.cpp -o sfx_tests    && ./sfx_tests      # sound effects

# threading stress test (data races detected)
g++ -std=c++17 -O1 -g -pthread -fsanitize=thread -I$CPP \
    dj_mixer_core_stress.cpp $CORE -o stress_tsan && ./stress_tsan
```

Exit code 0 = everything passed. Meant to move into CI on Day 14.

Note: the tempo tests prove the detector on SYNTHETIC drums. Real music can
behave differently - that is why the app shows a confidence marker.
