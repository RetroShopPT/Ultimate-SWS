# Ultimate SWS

An experimental Apple Silicon fork of [OpenSWOS](https://github.com/benbaker76/OpenSWOS).
This branch adds native ARM64 packaging, adaptive Metal buffering for ProMotion displays and optional frame timing. The game clock stays under the control of the simulation.

**Bring your own game data.** The game, personal saves and World team databases are separate. Downloads in the upstream guide below refer to OpenSWOS.

## Ultimate SWS Studio

[Studio 0.4](Studio/README.md) is a standalone launcher for the game already installed on your Mac. The pixel-art menu follows a pass, a shot and a diving goalkeeper from above.

**Metal** · **Pixel** · **Atual**

Press **Space** to pause the preview and **1**, **2** or **3** to compare profiles in the same scene. In [Sparkle-enabled Studio builds](StudioSparkle/README.md), press **⌘U** in Studio to check for launcher updates. The first such build needs a manual install. The game has its own update settings.

## Build on a Mac

Use the Xcode command line tools and the SDL2 framework. Place SDL2.framework in /Library/Frameworks or set `SDL2_MACOS_FW` to its parent directory. Use a path without spaces.

```sh
git clone --branch experimental/shared-metal-pacing https://github.com/RetroShopPT/Ultimate-SWS.git
cd Ultimate-SWS
git submodule update --init --recursive
make test-metal-pacing
make -j4 macos-arm64-app
```

The native app is built at `bin/SWOS.app` and displays **Ultimate SWS**. Use `make macos-app` for the upstream universal build target. Local builds require your own signing and distribution setup.

## Keep a copy of your saves

After saving your match, choose **Ultimate SWS → Back Up Saves**. Finder reveals the verified copy under `~/Library/Application Support/UltimateSWS/Backups`. Each copy gets a new name. The command copies the `save` folder only, skips no files silently and refuses symbolic links. It never replaces an older snapshot. **Show Saves in Finder** opens the active save folder.

To restore a game, quit Ultimate SWS and keep a copy of your current saves. Copy the desired files from a dated snapshot into the active save folder, then reopen the same season. These commands work in regular Mac builds as well as builds with Sparkle.

## Updates on Mac

In builds with Sparkle, open **Ultimate SWS → Check for Updates…** after saving your game. By default, checks are manual and only stable updates are offered. Turn on **Automatically Check for Updates** for periodic checks. **Include Beta Updates** adds previews to the next check. Turning it off keeps the installed version until a newer stable one is available.

If the menu is missing, your build uses manual installation. Keep your assets and profile outside the app before replacing it. This experimental branch includes the integration and tests. It does not publish a release or supply a signing identity.

### Build with Sparkle 2

With Sparkle 2.10.1 the default minimum is macOS 12. Ordinary builds keep macOS 11. Use the [Sparkle tools](https://sparkle-project.org/documentation/) for a dedicated Ultimate SWS feed and key pair. Keep the private key in your signing environment. Export the following variables before building.

| Variable | Required value |
| --- | --- |
| `SPARKLE_SDK` | Absolute directory containing Sparkle.xcframework and LICENSE, without spaces |
| `SWOS_FEED_URL` | HTTPS URL of the Ultimate SWS appcast |
| `SWOS_PUBLIC_KEY` | Base64 public EdDSA key for this app |
| `SWOS_BUILD` | Positive integer higher than the installed CFBundleVersion |

```sh
python3 -B tests/test_sparkle.py
bash tests/check_mac_updates.sh
make -j4 SWOS_SPARKLE=1 macos-arm64-app
python3 -B shared/sparkle/check_bundle.py bin/SWOS.app --bundle-id pt.retroshop.ultimatesws --feed-url "$SWOS_FEED_URL"
```

The build checks the bundle ID, feed, public key format, embedded framework and linkage. The menu test uses an isolated identity and no downloads. Before distribution, sign and notarize the app, sign both the archive and the final appcast with Sparkle, and test the upgrade from the prior build on an isolated Mac profile. Keep the stable channel untagged and use `beta` for preview builds.

### Verify a signed update locally

Use Sparkle 2.9 or later in the 2.x series. Builds require signed metadata and verify archives before extraction. Include `<sparkle:bundleIdentifier>pt.retroshop.ultimatesws</sparkle:bundleIdentifier>` in the appcast channel. The bundle binding is enforced when built with Sparkle 2.11 or newer. Keep a safe backup of the signing key. These builds disable the time-based fallback for failed feed signatures.

Run these checks from the checkout on a Mac with a local Sparkle SDK and an opt-in app build.

```sh
python3 -B tests/signed_upgrade.py bin/SWOS.app
out=$(mktemp -d)
clang -fobjc-arc -framework AppKit src/mac_profile.m tests/mac_profile.m -o "$out/check" && "$out/check"
```

The first test uses disposable app identities and an in-memory key. A temporary loopback server offers stable 101 and beta 102 to a copy numbered 100. The real Sparkle installer must reject a modified feed and archive, install 101, ignore 102 until opt-in, then install 102. The test verifies bundle contents, code signatures and an isolated profile marker. It exercises local delivery without publishing a release or launching the game. Production distribution still needs a dedicated identity, signed feed, hosting and a separate release test.

The second check uses synthetic saves to test independent snapshots, accented names, empty folders and links.

## Use your own data

Prepare your game data with the [setup guide](INSTALL.md). Set `SWOS_ASSETS` to your prepared assets folder or place that folder at `~/Library/Application Support/UltimateSWS/assets`. Launch from the Terminal with the following command after replacing the example path.

```sh
SWOS_ASSETS="/path/to/prepared/assets" bin/SWOS.app/Contents/MacOS/SWOS
```

The Mac profile lives in `~/Library/Application Support/UltimateSWS`. The app uses that profile for settings and saves. Existing OpenSWOS saves stay in their original location. Back up your profile before manually importing a save, and choose the matching season. See [World data](docs/WORLD_2026_27.md) for optional team packs.

## Check a custom team

New team files record cleared kit colours and shirt patterns explicitly. If a team made by an older build reverts to the original kit, set the desired kit again and save the team with this build. Existing files are left untouched until you save them. Missing fields in hand-written files still inherit the database values.

To test your installed databases without opening a window, run the first command for 1996/97. Run the second with the World 2026/27 package installed. Both exercise 256 kit transitions. The second reports separate totals for the two seasons and fails if the requested package is absent.

```sh
bin/SWOS.app/Contents/MacOS/SWOS --custom-team-selftest --world=9697
bin/SWOS.app/Contents/MacOS/SWOS --custom-team-selftest --world=2627 --mods=world2627
```

For parallel tests, set `SWOS_TEAM_SHARD=i/n` on each worker. Use identical input data and run every value of `i` from 1 through `n` (maximum 32). A single worker covers only its own share. Leave the variable unset for a complete run.

## Metal settings

| Setting | Effect |
| --- | --- |
| `SWOS_METAL_QUEUE=auto` | Default. Use three drawables with VSync at 90 Hz or above, two at other known rates or with VSync off. Keep the system depth if the rate is unknown. |
| `SWOS_METAL_QUEUE=system` | Keep Core Animation’s initial drawable count. |
| `SWOS_METAL_QUEUE=2` or `3` | Force a depth for an A/B comparison. |
| `SWOS_METAL_WAIT=auto` | Default. Use a macOS one-shot timer in a focused Metal window when software pacing is needed. The game clock and the chosen VSync mode stay the same. |
| `SWOS_METAL_WAIT=sdl` | Restore the previous SDL sleep for comparison. This works with either renderer. |
| `SWOS_METAL_STATS=1` | Report the median, P95, P99 and maximum over each group of 240 CPU submission intervals. The native Metal renderer also reports P99 time waiting for a drawable. |

The renderer checks the display every two seconds and on the next frame after a display, window or renderer change. Losing focus or minimising the window discards the partial sample window. Sampling restarts on return, so time spent away from the game does not inflate the next report. Both native and SDL Metal paths respect the selected VSync mode. The measurements include application scheduling and rendering time. They cannot establish controller-to-screen latency.

Run `make test-metal-pacing` without any game data to check queue decisions, forced modes, the unknown-rate fallback, sample resets and percentile boundaries. For a live comparison, repeat the same saved replay with `--view-replay=/path/to/file.SRP --replay-window` and switch between `--renderer=accel` and `--renderer=sdl`. Check the reported driver, refresh rate and replay frame count on each run.

The macOS timer runs only for the current frame. The SDL fallback takes over automatically on a timer error. For timings and the exact replay comparison, see [the Mac test notes](tests/metal-pacing-checks.md).

### Verify the shared policy

On an Apple Silicon Mac, run `make test-metal-offscreen` to check a real Metal layer and GPU texture readback without opening a window. This test cycles through 256 configurations and checks every pixel of each 64 × 32 render target. It does not measure scanout, ProMotion timing or input latency.

The [shared C header](shared/metal_pacing/ump.h), Swift module map and portable tests are copied into each experimental checkout. To catch missing or divergent files, run the following command from Ultimate SWS with the other checkouts next to it. This reads local files only.

```sh
python3 scripts/check_shared_pacing.py ../Lotus2Recomp ../DonPachi-Recomp ../offroad-recomp
```

| Checkout | Branch | Coverage |
| --- | --- | --- |
| [Lotus 2](https://github.com/RetroShopPT/Lotus2Recomp/tree/experimental/nc29-shared-metal) | `experimental/nc29-shared-metal` | Optional NC-29 display path and strict timer |
| [DonPachi](https://github.com/RetroShopPT/DonPachi-Recomp/tree/experimental/shared-metal-pacing) | `experimental/shared-metal-pacing` | macOS queue and optional focused wait |
| [Off Road](https://github.com/RetroShopPT/offroad-recomp/tree/experimental/shared-metal-pacing) | `experimental/shared-metal-pacing` | SDL3 wait adapter and ghost comparison |

Run `python3 scripts/monitor_ports.py` with GitHub CLI authenticated to check the four experimental branches remotely. Each check pins reads to a single commit per repository. It compares the shared policy and tests with reviewed Git blobs, plus the macOS timer and its test in DonPachi and Off Road. It also checks each standalone Studio tree against the reviewed ID for that game and verifies the common `StudioSparkle` tree and eight selected game updater files across the four ports. The JSON result reports `review` for differences or missing files and `incomplete` for failed reads. Both return a nonzero exit code. Review and test intentional changes before updating the expected IDs. This read-only check measures source integrity. Gameplay and latency require separate trials.

The shared policy controls presentation only. The simulation rate, input handling and game data stay with each port.

## Credits and licensing

Based on [OpenSWOS](https://github.com/benbaker76/OpenSWOS) by Ben Baker and contributors. The [GPL license](LICENSE) and original notices apply. World data retains its authors’ credits. This independent fork is maintained by [RetroShopPT](https://github.com/RetroShopPT).

---

## Upstream OpenSWOS documentation

<p align="center"><img src="docs/images/openswos-logo.png" alt="OpenSWOS" width="420"></p>

# OpenSWOS

***Sensible World of Soccer*, rebuilt in C from the original Amiga game.** Same game,
same feel, now on **Windows (10 or later), macOS, Linux, the Raspberry Pi**, the **Amiga 1200**,
**Android** and **iPhone/iPad**, with **online multiplayer**.

<p align="center"><b><a href="https://baker76.itch.io/openswos">Download OpenSWOS on itch.io</a></b></p>

## Getting started

**Official downloads: [baker76.itch.io/openswos](https://baker76.itch.io/openswos), linked
from [openswos.net](https://openswos.net).** Nowhere else is OpenSWOS's own.

1. **[Download it](https://baker76.itch.io/openswos)** for your computer.
2. **[Install it](INSTALL.md)**: a step-by-step guide with pictures.

OpenSWOS needs **your own copy of *Sensible World of Soccer 96/97*** (the PC version from
[GOG](https://www.gog.com/en/game/sensible_world_of_soccer_9697) is the easiest). The
game's graphics, music and teams aren't included: OpenSWOS Setup makes them from your
copy, once, and downloads nothing. [INSTALL.md](INSTALL.md) shows you how.

## Screenshots

| | |
|---|---|
| ![A goal from the stand camera](docs/images/screenshots/01_match_stand_goal.png) | ![Widescreen (16:9)](docs/images/screenshots/02_match_widescreen.png) |
| A match from the stand | Widescreen (16:9) |
| ![Match](docs/images/screenshots/03_match_stand.png) | ![Line-up](docs/images/screenshots/04_lineup.png) |
| In play | Team line-up |
| ![Team select](docs/images/screenshots/05_team_select.png) | ![Countries](docs/images/screenshots/06_countries.png) |
| Choosing teams | Picking a country |
| ![PC (DOS) graphics](docs/images/screenshots/07_dos_graphics.png) | ![Atari Jaguar sprites](docs/images/screenshots/08_jaguar_sprites.png) |
| PC (DOS) graphics | Atari Jaguar sprites |
| ![Credits](docs/images/screenshots/09_credits.png) | ![Amiga pitch](docs/images/screenshots/10_match_amiga_pitch.png) |
| The credits | The Amiga pitch |
| ![Amiga 1200 (AGA)](docs/images/screenshots/11_amiga_aga_match.png) | ![Amiga 1200 (AGA)](docs/images/screenshots/12_amiga_aga_corner.png) |
| The Amiga 1200 (AGA) build in FS-UAE | The Amiga 1200 (AGA) build in FS-UAE |

## What's in it

- **The whole game:** friendlies, leagues, cups, the career mode with transfers and
  management.
- **Online multiplayer:** play a friend over the internet (MULTIPLAYER on the main menu).
- **Widescreen** at any resolution, fullscreen, CRT effects, gamepads, two players on one
  computer.
- **The PC and Amiga versions' looks and sounds**, and optionally the Atari Jaguar's
  sprites and SWOS 2020's pitches.
- **A real Amiga version** for the A1200/A4000 (AGA), built from the same source code, and a
  16-colour one for Amigas without AGA (OCS/ECS) with a 68020 or better.
- **Android and iPhone/iPad**, with on-screen controls or a Bluetooth controller.
- **World 2026-27** (optional): today's clubs, players and competitions, from the
  [SWOS 96/97 Mod](https://github.com/aminta/swos-9697-mod) -- a download of its own, switched
  on in OPTIONS → WORLD ([INSTALL.md](INSTALL.md#4a-world-2026-27-optional)).
- An **arcade (coin-op) mode** for cabinets.

## Documentation

| | |
|---|---|
| [INSTALL.md](INSTALL.md) | Installing and setting up, step by step |
| [docs/PLAYING.md](docs/PLAYING.md) | Keys, gamepads, two players, arcade mode |
| [docs/SETTINGS.md](docs/SETTINGS.md) | `SWOS.ini`, the command line, display and CRT options, where saves go |
| [docs/BUILDING.md](docs/BUILDING.md) | Building from source, for every platform |
| [docs/DEVELOPERS.md](docs/DEVELOPERS.md) | How the code is laid out, and where it came from |
| [docs/INDEX.md](docs/INDEX.md) | Every other document (netplay, replays, formats, the Amiga, ...) |

## Found a bug?

**Please report it: [github.com/benbaker76/OpenSWOS/issues](https://github.com/benbaker76/OpenSWOS/issues).** Every report
helps, however small. Say which version you have (the bottom line of the main menu), what
you did and what happened, and attach your `SWOS.log` (where it is:
[INSTALL.md](INSTALL.md#if-something-goes-wrong)). A screenshot or your save helps too.

## Contributing

Pull requests are welcome -- small and focused, please, and a big change discussed in an issue
first. AI-assisted work too, if you understand and have tested every line. See
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

Copyright (C) 2025-2026 Ben Baker and the OpenSWOS contributors.

OpenSWOS's own source code is free software: you can redistribute it and/or modify it
under the terms of the **GNU General Public License, version 3 or (at your option) any
later version** (GPL-3.0-or-later). See [LICENSE](LICENSE). In short: anyone who
distributes a build of OpenSWOS, changed or not, must make its complete source code
available under the same license.

It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without
even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

The license does **not** cover:

- ***Sensible World of Soccer* itself.** The game and its graphics, sound, music, data
  files and code are © Sensible Software and their current rights holders, and nothing
  here grants any right to them. OpenSWOS is a fan project and is not affiliated with
  Sensible Software or its current rights holders.
- **Third-party code in `third_party/`**, which keeps its own license (see each folder):
  GGPO-X, ENet, miniz, SimpleMatchmaker, opl_models, qrcodegen, pl_mpeg and C4ppy77's pitch-weather (MIT), Opal (public domain),
  dr_mp3 (public domain or MIT-0), and Tile Map Editor's runtime.

## Support development

If you enjoy OpenSWOS and want to support its development:

- Patreon: <https://patreon.com/Baker76>
- Ko-fi: <https://ko-fi.com/benbaker76>
- Buy Me a Coffee: <https://buymeacoffee.com/benbaker76>
- GitHub Sponsors: <https://github.com/sponsors/benbaker76>
- PayPal: <https://paypal.me/benbaker1976>

## Credits

```
Sensible World of Soccer

Developer                      Sensible Software
Publisher                      Renegade
Producer                       Graeme Boxall
Programmer / Coder             Chris Chapman
Graphics                       Jon Hare, Stoo Cambridge
Music & Sound                  Alex Joseph, Graham King, Jason Page,
                               Jon Hare, Richard Joseph

OpenSWOS

Project Manager                benbaker76
Port to C                      benbaker76
Reverse Engineering            benbaker76 (Amiga) / zkz (DOS)
AGA                            benbaker76
SWOS 2026-27 Mod               Aminta
Multiplayer (GGPO-X)           thd79
Server Help                    Redhair
Test Lead                      Playaveli
Beta Testers                   Brummie, crom1, ElMichaJ, Elsheimy, EMPI,
                               gatifun, Mladen, Mózg, petarku, Predicador,
                               Rebel, Redhair, starwindz, thd79, umtytm,
                               Yashalkok
Donators                       benbaker76, Playaveli, starwindz, Petarku,
                               gatifun, burellapaolo, az0man0,
                               Cartoplotus68, JoSon, aliko

SWOS United

Project Manager                Playaveli
Engineering Lead               benbaker76
SWOS 2020 Lead Developer       starwindz
Multiplayer (GGPO-X)           thd79
Webmaster                      ElMichaJ
Manic SWOS Preacher            Redhair
```

- **Ben Baker** ([github.com/benbaker76](https://github.com/benbaker76)) —
  reverse-engineered the SWOS Amiga 68k assembly in
  **[SWOS-RE](https://github.com/benbaker76/SWOS-RE)**, which this C port grew
  out of, and author of the port (originally two trees, `SWOS_C` for Amiga and
  `SWOS_C_SDL` for SDL, merged here into one).
- **Zlatko Karakaš** ([github.com/zlatkok](https://github.com/zlatkok/)) —
  reverse-engineered the original DOS version.
- **Richard Joseph** — RJP1 audio engine.
- **gabomdq** & contributors — SDL_GameControllerDB.
