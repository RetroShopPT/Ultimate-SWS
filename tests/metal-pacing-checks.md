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

The speedup applies to this database test. Game frame rate, physical scanout, controller latency and real internet play require separate measurements. The two replays used the SDL dummy video driver. Metal was tested separately without a window.
