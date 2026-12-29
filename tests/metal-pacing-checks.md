# Ultimate SWS experimental checks

## Reproduce the checks

Run `make test-metal-pacing` for the portable policy and interval tests. Run `make test-metal-offscreen` for the Apple Silicon GPU test. The [checkout comparison](../scripts/check_shared_pacing.py) verifies the shared sources in local copies of the other ports. None of these needs game data.

The remaining checks require your own prepared data. Use a disposable profile with the 2026/27 package enabled. The [build instructions](../README.md) describe the application and data locations.

```sh
app=bin/SWOS.app/Contents/MacOS/SWOS
"$app" --custom-team-selftest --world=9697
"$app" --custom-team-selftest --world=2627 --mods=world2627
SWOS_TEAM_SHARD=1/8 /usr/bin/time -p "$app" --world=2627 --custom-team-selftest --mods=world2627
"$app" --netplay-selftest
```

A missing requested season must fail. To test that case, use a profile without the season installed. Check the totals for both databases in a full run before comparing timings. The optional 1/8 run selects one in every eight eligible records and includes setup and the team ID check.

## Results on Apple M1 Pro

| Check | Result |
| --- | --- |
| Common C policy | 1,024 queue choices and 1,100 percentile ranks passed, including median edge cases. |
| SWS timing | 724 display and sync pairs passed, along with forced modes, focus-gap resets and clock discontinuities. |
| Offscreen Metal | 256 layer configurations passed. GPU readback matched 524,288 pixels. |
| Custom teams | With both databases loaded, the old writer failed 129 round trips. Explicit variant fields reduced this to zero out of 4,171. The full run covered 2,540 entries for 2026/27 and 1,631 for 1996/97. |
| Kit variants | All 256 transitions between 16 variant values passed. Omitted fields still inherited the original values. |
| Inputs and replays | The input checks and 10 reference vectors passed. Two headless software replays reached 10,234 and 682 frames respectively. |
| Local network | Two simulated GGPO peers completed 600 frames with zero desynchronisations. Link and setup checks passed. |

The lookup test used two builds with the same kit fix and data. Each run covered the same 522 records. The order was reversed in the second pair. Both paths reported zero failures.

| Run order | Previous lookup | In-memory lookup |
| --- | ---: | ---: |
| Previous first | 53.96 s | 5.86 s |
| In-memory first | 54.15 s | 6.86 s |

The speedup applies to this database test. Game frame rate, physical scanout, controller latency and real internet play require separate measurements. The two headless replays used the SDL dummy video driver. See below for the separate windowed checks.

## Windowed replay on a 120 Hz display

The same 682-frame, 50 Hz recording also ran to completion in a window on the M1 Pro. Vertical sync was on, the queue held three drawables and SDL used dummy audio. The display rate is independent of the 20 ms game period. The remote launch context matters because macOS can defer short sleeps under load.

To compare both waits on a single build, use a local replay with the corresponding data installed. Repeat with `--renderer=sdl` to check the SDL Metal path.

```sh
for timer in sdl auto
do
  SDL_AUDIODRIVER=dummy SWOS_METAL_WAIT="$timer" SWOS_METAL_STATS=1 SWOS_PRESENT_STATS=1 \
    "$app" --view-replay="$REPLAY" --replay-window --world=2627 --scale=2 --vsync=on --renderer=accel
done
```

Each cell lists consecutive complete windows of 240 CPU submission intervals in milliseconds. One replay frame can produce multiple presentations. The final partial window is omitted.

| Run | P50 (ms) | P95 (ms) | P99 (ms) |
| --- | --- | --- | --- |
| Native before | 19.120 / 31.333 | 153.402 / 152.281 | 159.984 / 156.571 |
| Native after | 20.050 / 20.026 | 23.430 / 22.651 | 25.900 / 30.465 |
| SDL Metal before | 22.705 / 34.846 / 18.426 | 141.491 / 142.341 / 139.352 | 148.229 / 147.114 / 153.626 |
| SDL Metal after | 20.058 / 19.966 | 24.598 / 23.976 | 30.674 / 30.043 |
| Same binary, native with SDL wait | 19.990 / 21.270 | 145.142 / 152.151 | 154.050 / 155.058 |
| Same binary, native with macOS timer | 20.019 / 19.992 | 25.536 / 20.761 | 34.972 / 27.247 |

The last two runs changed only the wait setting. The separate 250-interval presentation log still showed large spikes during startup, including 725.58 ms in the first native run with the new timer. The focused windows above do not describe the entire launch. These tests measure CPU submission cadence. They do not measure display scanout or button-to-screen latency.

## Indexed frame and HUD uploads on Apple Silicon

The Metal presenter submits tightly packed R8 rows directly from the locked frame
and HUD, and still repacks sources with padding. Its scratch buffer now holds
one byte per pixel, down from four. Only a change to the final RGBA palette
triggers another palette upload. The first upload after initialization is mandatory.

Run from the repository root on a Mac with Metal. The test only uses synthetic
textures, with no window or game resources.

```sh
(
  set -eu
  tmp=$(mktemp -d)
  trap 'rm -f "$tmp/upload-test" && rmdir "$tmp"' EXIT
  clang -O2 -Wall -Wextra -Werror -fobjc-arc tests/metal_upload.m \
    -framework Foundation -framework QuartzCore -framework Metal -o "$tmp/upload-test"
  "$tmp/upload-test" --bench
)
```

On an Apple M1 Pro, 256 R8 and 256 palette readbacks matched byte for byte,
including odd widths, padding, a zero initial palette, alpha-only changes,
colour changes and reinitialization. The synthetic pattern required 66 palette
uploads in 256 frames.

The optional benchmark compares two packed R8 uploads per frame and a palette
that changes every 25 frames. Results are medians of seven alternating pairs
of 500 frames after one warm-up pair, in microseconds per frame.

| Frame size | Previous CPU upload path | Direct R8 + cached palette |
| --- | ---: | ---: |
| 480 × 272 | 35.551 | 28.986 |
| 672 × 272 | 51.044 | 41.431 |

These timings cover the upload calls and Sokol commits only. Measuring match
frame rate, display latency and real focus still requires a separate run.
