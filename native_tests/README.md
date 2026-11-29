# Native engine tests

Tests for `DjMixerCore` (the platform-neutral DJ mixing engine). No Android,
no audio device - they call `render()` and inspect samples.

Needs `g++` or `clang++` (Linux / macOS, or WSL on Windows):

```sh
CPP=../android/app/src/main/cpp

# unit tests (memory errors + undefined behavior detected)
g++ -std=c++17 -Wall -g -fsanitize=address,undefined -I$CPP \
    dj_mixer_core_tests.cpp $CPP/dj_mixer_core.cpp -o core_tests && ./core_tests

# threading stress test (data races detected) - build twice
g++ -std=c++17 -O1 -g -pthread -fsanitize=thread -I$CPP \
    dj_mixer_core_stress.cpp $CPP/dj_mixer_core.cpp -o stress_tsan && ./stress_tsan
g++ -std=c++17 -O1 -g -pthread -fsanitize=address,undefined -I$CPP \
    dj_mixer_core_stress.cpp $CPP/dj_mixer_core.cpp -o stress_asan && ./stress_asan
```

Exit code 0 = everything passed. These are meant to move into CI on Day 14.
