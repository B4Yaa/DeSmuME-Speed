DeSmuME Speed v1.0 - Universal x64 Edition
=========================================
Unofficial fork of DeSmuME 0.9.14, upstream commit b549f71b83287f265b6d74b9e77ef5d98a617190.
Original project: https://github.com/TASEmulators/desmume
GPL v2 or later; original license and copyright notices retained in the source.
Modified 2026-12-13: extended speed targets, independent fast-forward/frame skip, JIT/Action Replay optimizations, portable build.
ClangCL -O3 -march=x86-64 -mtune=generic; SSE2 paths; no PGO or MSVC LTCG.
This build targets generic x64 Windows CPUs; actual compatibility and speed need testing.
To recreate from upstream, install Git for Windows and VS2022 Build Tools with ClangCL, MSBuild LLVM support, C++ tools and Windows SDK. Extract the source archive, enter speed-build and run:
  powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Final.ps1 -UpstreamRepo https://github.com/TASEmulators/desmume.git -NoProfile
Or reuse a local clone by supplying its path to -UpstreamRepo.
Open DeSmuME-Speed.exe directly. Keep matching source and binary archives together when distributing.
Use copies of saves for initial testing; verify both cheats, save/reload and FPS. No game ROM is included.
