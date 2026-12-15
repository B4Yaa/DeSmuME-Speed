# DeSmuME Speed

An unofficial performance-focused fork of [DeSmuME](https://github.com/TASEmulators/desmume), with improved JIT and Action Replay performance, extended speed controls and optimized Windows x64 builds.

## Download

Get the latest portable builds from [GitHub Releases](https://github.com/B4Yaa/DeSmuME-Speed/releases).

| Edition | Recommended for |
| --- | --- |
| **Universal x64** | Most 64-bit Windows PCs (generic x86-64 / SSE2 baseline). |
| **Zen 4** | AMD Zen 4 CPUs, such as the Ryzen 5 7600X. Other CPUs may lack required instructions; choose x64 if uncertain. |

Extract the binary ZIP to its own directory, run `desmume.exe` and open your own Nintendo DS ROM. No installer or PowerShell launcher is needed. The Microsoft Visual C++ x64 Redistributable may be required.

The executable is named `desmume.exe` for Discord and Medal game detection; the application remains the unofficial DeSmuME Speed fork. Existing v1.0 users can close the emulator and rename `DeSmuME-Speed.exe` to `desmume.exe` in its own folder without recompiling. Do not overwrite another executable.

For existing games, back up your saves first. Copy a matching `.dsv` into `Battery`, or import a copy of your `.sav` through File > Import Backup Memory. Configure your controls as desired.

## Features

- Speed multiplier extended up to 16x (actual speed depends on hardware).
- Fast-forward independent of forced frame skipping.
- Conservative JIT cache coverage tracking to avoid unnecessary full resets on supported Action Replay writes.
- Coalescing of supported conditional Action Replay write patterns, including the tested Noclip code in Pokémon Boundless Black 2.
- Clang -O3 builds, with a dedicated Zen 4 target and a generic x64 edition.
- Portable configuration with optimized settings and normal-speed limiting enabled by default.

## Performance

Informal measurements on a Ryzen 5 7600X, using Pokémon Boundless Black 2 with JIT enabled and frame skip disabled:

| Emulator | Observed emulation FPS |
| --- | ---: |
| Original DeSmuME | ~280 |
| Original DeSmuME with the tested Noclip | ~30 |
| DeSmuME Speed x64 | ~320 |
| DeSmuME Speed Zen 4 | 340–386 |
| melonDS | 320–400 |

Two Action Replay codes were tested with the optimized JIT on the developer's Zen 4 system with no measurable FPS penalty. These figures are informal observations from different in-game scenes, not controlled cross-hardware averages. Results vary by game, scene, settings and CPU. The generic edition has been tested on the same Zen 4 PC; other CPU models and all cheat patterns have not been independently validated.

The FPS figures describe emulator throughput while uncapped, not the native game frame rate. Normal game speed is approximately 60 emulated frames per second.

## Default settings

| Setting | Default |
| --- | --- |
| Dynamic Recompiler | Enabled |
| JIT block size | 12 |
| Advanced Bus-Level Timing | Disabled |
| Game Hacks | Enabled |
| Renderer | SoftRasterizer |
| GPU scaling | 1x |
| Frame Skip | 0 |
| Limit Framerate | Enabled |
| Backup saves | Enabled |

Use the speed increase/decrease hotkeys while the frame limiter is enabled, or disable the limiter for uncapped speed. Fast-forward can also bypass the limit. If a game exhibits problems, try the interpreter and accurate timing options. Speed-focused defaults are not a guarantee of accuracy or compatibility across the DS library.

## Source and build instructions

The original DeSmuME Git history is retained. The base revision is [`b549f71b83287f265b6d74b9e77ef5d98a617190`](https://github.com/TASEmulators/desmume/commit/b549f71b83287f265b6d74b9e77ef5d98a617190).

- `main` contains the generic x64 implementation and project documentation.
- `v1.0-x64` and `v1.0-Zen4` identify the exact source trees archived for the corresponding executables.
- Matching source ZIPs and SHA256 checksums are provided alongside the binary releases.

Install Git for Windows and Visual Studio 2022 Build Tools with the C++ desktop workload, Windows SDK, ClangCL and MSBuild LLVM toolset support. Extract the matching source ZIP and open PowerShell in its `speed-build` directory. Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Final.ps1 -UpstreamRepo https://github.com/TASEmulators/desmume.git -NoProfile
```

The script reconstructs the edition from the pinned upstream revision and the included patch assets. It builds in a separate workspace. No PGO instrumentation is used. See `speed-build/README-Final.txt` for edition-specific notes.

## Credits and license

DeSmuME was created by its original authors and is maintained by the DeSmuME team. All upstream copyright notices and license terms are retained. DeSmuME Speed modifications are maintained by B4Yaa. The original project is available at [TASEmulators/desmume](https://github.com/TASEmulators/desmume).

This fork is distributed under the upstream GNU GPL terms; see [desmume/COPYING](desmume/COPYING) and the original source notices. Bundled third-party components retain their respective licenses.

This is not an official DeSmuME, Nintendo or Boundless Black 2 release. No game ROMs or personal saves are distributed.
