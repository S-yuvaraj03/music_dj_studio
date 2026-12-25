// Stress test: an "audio thread" calls render() nonstop while the main
// thread hammers every control method and reloads tracks. Meant to be
// built with -fsanitize=thread (data races) and again with
// -fsanitize=address,undefined (memory errors). Exit code 0 = clean.
#include "dj_mixer_core.h"

#include <atomic>
#include <cmath>
#include <cstdio>
#include <thread>
#include <vector>

int main() {
    constexpr int kSr = 48000;
    std::vector<float> src(static_cast<size_t>(kSr) * 2 * 2);  // 2 s stereo
    for (size_t i = 0; i < src.size() / 2; ++i) {
        const auto v = static_cast<float>(std::sin(2.0 * M_PI * 440.0 * i / kSr));
        src[2 * i] = v;
        src[2 * i + 1] = v;
    }

    DjMixerCore core;
    core.loadTrack(0, src.data(), src.size(), kSr, 2);
    core.loadTrack(1, src.data(), src.size(), kSr, 2);

    std::atomic<bool> stop{false};
    std::atomic<long> blocks{0};
    std::thread audio([&] {
        std::vector<float> out(512);
        while (!stop.load()) {
            core.render(out.data(), 256);
            blocks.fetch_add(1);
        }
    });

    std::thread prepper([&] { core.prepareSfxPads(); });  // races the main thread's own prepare below
    core.prepareSfxPads();
    for (int i = 0; i < 30000; ++i) {
        const int deck = i % 2;
        switch (i % 24) {
            case 0: core.play(deck); break;
            case 1: core.pause(deck); break;
            case 2: core.seek(deck, (i % 100) / 50.0); break;
            case 3: core.setRate(deck, 0.5f + (i % 100) / 100.0f); break;
            case 4: core.setGain(deck, (i % 10) / 10.0f); break;
            case 5: core.setCrossfader((i % 100) / 100.0f, i % 3); break;
            case 6: { double v[DjMixerCore::kDeckCount * DjMixerCore::kStateValuesPerDeck]; core.getDeckStates(v); break; }
            case 7: if (i % 1000 == 7) core.loadTrack(deck, src.data(), src.size(), kSr, 2); break;
            case 8: if (i % 6000 == 8) core.stopAll(); break;
            case 9: core.setEffect(deck, i % 3, 0.02f + static_cast<float>(i % 100) / 60.0f, static_cast<float>(i % 11) / 10.0f, (i / 7) % 3 != 0); break;
            case 10: core.setReverse(deck, (i / 13) % 2 == 0); break;
            case 11: core.brake(deck, 0.1f); break;
            case 12: core.backspin(deck, 0.2f); break;
            case 13: core.triggerSfxPad(i % 8); break;
            case 14: core.setSfxGain((i % 10) / 10.0f); break;
            case 15: if (i % 500 == 15) core.stopSfx(); break;
            case 16: core.setEqGain(deck, i % 3, static_cast<float>((i % 33) - 26)); break;
            case 17: core.setEqKill(deck, i % 3, (i / 3) % 2 == 0); break;
            case 18: core.setFilter(deck, static_cast<float>((i % 41) - 20) / 20.0f); break;
            case 19: core.setLoop(deck, (i % 90) / 50.0, 0.05 + (i % 40) / 40.0); break;
            case 20: core.clearLoop(deck); break;
            case 21: if (i % 200 == 21) core.setLoop(deck, 0.0, 0.3); break;
            case 23: if (i % 500 == 23) core.unloadTrack(deck); break;
            case 22: { double v[DjMixerCore::kLevelValueCount]; core.getLevels(v); break; }
            default: break;
        }
    }
    stop.store(true);
    audio.join();
    prepper.join();
    std::printf("stress: 30000 control calls against %ld rendered blocks - no crash\n", blocks.load());
    return 0;
}
