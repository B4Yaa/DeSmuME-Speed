DeSmuME Speed v1.0 - Zen 4 Edition
==================================
Personal fork based on DeSmuME 0.9.14, upstream commit
b549f71b83287f265b6d74b9e77ef5d98a617190.
Original project: https://github.com/TASEmulators/desmume
Retains original copyright and licensing notices; see the full source archive.

INSTALLATION (one time only)
Extract the complete kit into DeSmuME-Speed-Phase1, including Final-Build-Assets.
Close all DeSmuME instances and run in PowerShell:
  powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Final.ps1
The build clones your existing Git repository locally into a separate work folder.
No network download is needed if the original checkout contains the base commit.
The original checkout, validated Phase3B binary, profile and saves are not modified.
If a build fails, keep the final-work-* folder and send Final-build.log or the error.
For a new attempt the script creates a fresh work folder; it refuses to overwrite a final installation or source archive.

DAILY USE
Open DeSmuME-Speed-v1.0-Zen4\DeSmuME-Speed.exe directly in Explorer.
No PowerShell launcher, environment variables, PGO, or AR diagnostic files needed.
The Windows title/About version includes Speed v1.0; internal upstream numeric version stays 91400.
The same ClangCL -O3 -march=znver4 -mtune=znver4 configuration and SSE2 source paths as Phase3B are used.
The AR coalescing and conservative cache coverage are active by default, with original safety guards intact.
No new emulation engine optimization is introduced; diagnostics file output is disabled.
Build tools are needed only to compile. On another compatible Windows PC the Microsoft VC++ x64 runtime may be required.
This binary targets Zen 4 (and CPUs supporting all its required instructions), not generic x64.

PROFILE AND SAVE SAFETY
By default, the script reads desmume.ini from build-Phase3B-Zen4 and copies recognized save, save-state and cheat files from its configured paths into independent local folders.
It rewrites standard PathSettings keys to local relative directories in the copied INI only.
It does not copy ROMs, BIOS files, firmware, Lua scripts, unrelated files or nested directories.
Migration.txt lists the number of files copied from each path. Check Battery and Cheats before launching a ROM.
If you use custom filenames, extra extensions, nested saves, ROM-directory saves or external BIOS/firmware, copy these manually and check the settings.
The copied INI may still refer to external optional files and recent ROM paths; use a copy of the ROM and backup of the save for the first test.
If you want a different existing profile, pass -ProfileFrom 'C:\path\to\emulator'.
For fresh settings instead, pass -NoProfile. Set JIT on, block size 12, advanced bus timing off, game hacks on, SoftRasterizer, scale 1, frame skip 0 and limit framerate off as desired.
Never run two emulators writing to the same save at once.

SOURCE AND REPRODUCTION
The source ZIP contains the exact patched Git tree and the generated Clang project, including speed-build/ with the complete build recipe.
It excludes your saves, ROMs, INI, executables and private build logs. The build log and matching PDB stay in the local final-work-* directory.
Build-info.txt records the base commit, tree and executable/archive hashes.
To recreate from upstream using the recipe in the source ZIP, extract it, enter speed-build, install VS2022 Build Tools with ClangCL, and run:
  powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Final.ps1 -UpstreamRepo https://github.com/TASEmulators/desmume.git -NoProfile
Or pass -UpstreamRepo 'C:\path\to\existing\desmume-source' to reuse a local clone.

FINAL ACCEPTANCE
Before replacing the tested Phase3B build: verify both Action Replay codes, collision restoration on L release, save/reload, and FPS at the same locations (reference: 340-365 FPS reported by user).
The new executable must be built and validated on Windows; it is not precompiled in this kit.
