# Native engine tests

Tests for the platform-neutral native code: the DJ mixing engine
(`DjMixerCore`), the tempo detector (`detectBpm`) and the synthesized
sound effects (`sfx::synthesizePad`). No Android, no audio device - they
call `render()` / `detectBpm()` / `synthesizePad()` and inspect the numbers.

Needs `g++` or `clang++` (Linux / macOS, or WSL on Windows). From this folder:

```sh
CPP=../android/app/src/main/cpp
CORE="$CPP/dj_mixer_core.cpp $CPP/bpm_detector.cpp $CPP/sfx_synth.cpp"

# mixing-engine unit tests (memory errors + undefined behavior detected)
g++ -std=c++17 -Wall -g -fsanitize=address,undefined -I$CPP \
    dj_mixer_core_tests.cpp $CORE -o core_tests && ./core_tests

# tempo-detector unit tests (generated drum tracks of known BPM)
g++ -std=c++17 -Wall -g -fsanitize=address,undefined -I$CPP \
    bpm_detector_tests.cpp $CPP/bpm_detector.cpp -o bpm_tests && ./bpm_tests

# sound-effect generator tests (checks each pad's sonic character)
g++ -std=c++17 -Wall -g -fsanitize=address,undefined -I$CPP \
    sfx_synth_tests.cpp $CPP/sfx_synth.cpp -o sfx_tests && ./sfx_tests

# threading stress test (data races detected)
g++ -std=c++17 -O1 -g -pthread -fsanitize=thread -I$CPP \
    dj_mixer_core_stress.cpp $CORE -o stress_tsan && ./stress_tsan
```

Exit code 0 = everything passed. Meant to move into CI on Day 14.

Note: the tempo tests prove the detector on SYNTHETIC drums. Real music can
behave differently - that is why the app shows a confidence marker.
