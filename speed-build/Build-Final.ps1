[CmdletBinding()]
param(
    [string]$UpstreamRepo,
    [string]$ProfileFrom,
    [switch]$NoProfile
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$revision = 'b549f71b83287f265b6d74b9e77ef5d98a617190'
$assets = Join-Path $root 'Final-Build-Assets'
if (-not (Test-Path -LiteralPath (Join-Path $assets 'Build-FinalCore.ps1'))) { throw 'Final-Build-Assets is missing. Extract the complete ZIP.' }
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'Git for Windows is required.' }
if (-not $UpstreamRepo) { $UpstreamRepo = Join-Path $root 'desmume-source' }
if (-not $ProfileFrom) { $ProfileFrom = Join-Path $root 'build-Phase3B-Zen4' }
if (-not $NoProfile -and -not (Test-Path -LiteralPath $ProfileFrom -PathType Container)) { throw 'Phase3B profile folder not found. Use -ProfileFrom with the correct folder, or -NoProfile for a fresh configuration.' }
if (-not $NoProfile) { $ProfileFrom = (Resolve-Path -LiteralPath $ProfileFrom).Path }
if (Get-Process -Name '*desmume*' -ErrorAction SilentlyContinue) { throw 'Close all DeSmuME windows before copying profiles or building.' }
$final = Join-Path $root 'DeSmuME-Speed-v1.0-x64'
$sourceZip = Join-Path $root 'DeSmuME-Speed-v1.0-x64-Source.zip'
if ((Test-Path -LiteralPath $final) -or (Test-Path -LiteralPath $sourceZip)) { throw 'Final folder or source ZIP already exists. Move it aside before rebuilding; nothing has been overwritten.' }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$work = Join-Path $root "final-work-$stamp"
New-Item -ItemType Directory -Path $work | Out-Null
$repo = Join-Path $work 'desmume-source'
function Git-Checked {
    & git @args
    if ($LASTEXITCODE -ne 0) { throw "Git failed ($LASTEXITCODE): $args" }
}
# Clone the existing upstream objects locally. No changes to the old checkout.
Write-Host "Private build workspace: $work" -ForegroundColor Cyan
Git-Checked -c core.longpaths=true -c core.autocrlf=false clone --no-hardlinks --no-checkout -- $UpstreamRepo $repo
Git-Checked -C $repo config core.autocrlf false
Git-Checked -C $repo config core.longpaths true
Git-Checked -C $repo switch -c b4yaa/speed-final $revision
Copy-Item -Path (Join-Path $assets '*') -Destination $work -Recurse
$patch = Join-Path $work 'speed.patch'
Git-Checked -C $repo apply --check --unidiff-zero $patch
Git-Checked -C $repo apply --unidiff-zero $patch
& (Join-Path $work 'Build-Phase2.ps1') -PrepareOnly
& (Join-Path $work 'Build-FinalCore.ps1')
$bin = Join-Path $work 'bin'
$exe = Join-Path $bin 'DeSmuME-Speed.exe'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Final executable missing.' }
# Archive the exact modified sources, with the complete clean-build recipe.
# Only named files are staged; generated binaries, ROMs and user data are excluded.
$recipe = Join-Path $repo 'speed-build'
New-Item -ItemType Directory -Path $recipe | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'Build-Final.ps1'),(Join-Path $root 'README-Final.txt') -Destination $recipe
Copy-Item -LiteralPath $assets -Destination $recipe -Recurse
$tracked = @('desmume/src/frontend/windows/throttle.cpp','desmume/src/frontend/windows/main.cpp','desmume/src/arm_jit.cpp','desmume/src/arm_jit.h','desmume/src/cheatSystem.cpp','desmume/src/speed_jit_coverage.h','desmume/src/speed_ar_coalesce.h','desmume/src/version.cpp','desmume/src/frontend/windows/DeSmuME-Speed-Final.vcxproj','speed-build')
Git-Checked -C $repo add -f -- @tracked
$tree = (& git -C $repo write-tree).Trim()
if ($LASTEXITCODE -ne 0 -or $tree -notmatch '^[0-9a-f]{40}$') { throw 'Cannot archive source tree.' }
$archiveTemp = Join-Path $work 'source.zip'
Git-Checked -C $repo archive --format=zip "--output=$archiveTemp" $tree
if (-not (Test-Path -LiteralPath $archiveTemp -PathType Leaf)) { throw 'Source archive missing.' }
# Validate the important members of the archive before publishing it.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($archiveTemp)
try {
    foreach ($entry in @($tracked | Where-Object { $_ -ne 'speed-build' }) + @('speed-build/Build-Final.ps1','speed-build/Final-Build-Assets/Build-FinalCore.ps1')) {
        if (-not $z.GetEntry($entry)) { throw "Missing source ZIP member: $entry" }
    }
} finally { $z.Dispose() }
# Stage the portable installation, then move it to the final name only when complete.
$portable = Join-Path $work 'portable'
New-Item -ItemType Directory -Path $portable | Out-Null
Copy-Item -LiteralPath $exe,(Join-Path $bin 'lua51.dll') -Destination $portable
Copy-Item -LiteralPath (Join-Path $root 'README-Final.txt') -Destination (Join-Path $portable 'README.txt')
# Keep matching symbols outside the everyday folder for future diagnosis.
$pdb = Join-Path $bin 'DeSmuME-Speed.pdb'
if (-not (Test-Path -LiteralPath $pdb)) { Write-Warning 'Matching PDB not found in output directory.' }
# Copy upstream notices to the portable folder (the full source ZIP also retains them).
foreach ($base in @($repo,(Join-Path $repo 'desmume'))) {
    Get-ChildItem -LiteralPath $base -File | Where-Object { $_.Name -match '^(COPYING|LICENSE|LICENCE|AUTHORS|NOTICE)(\.|$)' } | ForEach-Object {
        $name = $_.Name
        if (Test-Path -LiteralPath (Join-Path $portable $name)) { $name = 'upstream-' + $name }
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $portable $name)
    }
}
# Use Windows INI APIs to retain encoding and existing preferences, then redirect
# all standard path settings to the portable folder. Never edit the original INI.
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class SpeedFinalIni {
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    public static extern uint GetPrivateProfileString(string section, string key, string def, StringBuilder value, uint size, string file);
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    public static extern bool WritePrivateProfileString(string section, string key, string value, string file);
}
'@
$ini = Join-Path $portable 'desmume.ini'
$oldIni = Join-Path $ProfileFrom 'desmume.ini'
if (-not $NoProfile -and (Test-Path -LiteralPath $oldIni -PathType Leaf)) { Copy-Item -LiteralPath $oldIni -Destination $ini }
else { [IO.File]::WriteAllText($ini,'',[Text.Encoding]::Unicode) }
function Get-OldPath([string]$key) {
    $value = New-Object Text.StringBuilder 32768
    [void][SpeedFinalIni]::GetPrivateProfileString('PathSettings',$key,".\$key",$value,[uint32]$value.Capacity,$oldIni)
    $raw = $value.ToString()
    if ([string]::IsNullOrWhiteSpace($raw)) { $raw = ".\$key" }
    if ([IO.Path]::IsPathRooted($raw)) { return [IO.Path]::GetFullPath($raw) }
    return [IO.Path]::GetFullPath([IO.Path]::Combine($ProfileFrom,$raw))
}
function Set-Ini([string]$section,[string]$key,[string]$value) {
    if (-not [SpeedFinalIni]::WritePrivateProfileString($section,$key,$value,$ini)) { throw "INI write failed: $section/$key" }
}
$keys = @('Roms','Battery','SramImportExport','States','StateSlots','Screenshots','AviFiles','Cheats','SoundSamples','Firmware','Lua','Slot1D')
# Only copy actual save/cheat files from the configured paths, not ROMs or arbitrary files.
$patterns = @{
    Battery='(?i)\.(dsv|sav|srm)(\..*)?$'; SramImportExport='(?i)\.(dsv|sav|srm|duc|dss)(\..*)?$';
    States='(?i)\.(dst|ds[0-9]+|dss)(\..*)?$'; StateSlots='(?i)\.(dst|ds[0-9]+|dss)(\..*)?$';
    Cheats='(?i)\.(dct|cht|dat|xml|txt)$'
}
$migration = New-Object 'System.Collections.Generic.List[string]'
foreach ($key in $keys) {
    $to = Join-Path $portable $key
    New-Item -ItemType Directory -Path $to | Out-Null
    Set-Ini 'PathSettings' $key ".\$key"
    if ($NoProfile -or -not $patterns.ContainsKey($key)) { continue }
    $from = Get-OldPath $key
    if (-not (Test-Path -LiteralPath $from -PathType Container)) { $migration.Add("$key : no source directory ($from)"); continue }
    $count = 0
    Get-ChildItem -LiteralPath $from -File | Where-Object { $_.Name -match $patterns[$key] -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $to $_.Name)
        $count++
    }
    $migration.Add("$key : $count copied file(s) from $from")
}
# A missing or differently configured source save is not silently treated as a successful migration.
if ($NoProfile) { $migration.Add('Fresh profile; no user files migrated.') }
$migration | Set-Content -Encoding UTF8 (Join-Path $portable 'Migration.txt')
if (-not $NoProfile) { $migration | ForEach-Object { Write-Host $_ } }
$hash = (Get-FileHash -LiteralPath (Join-Path $portable 'DeSmuME-Speed.exe') -Algorithm SHA256).Hash
$archiveHash = (Get-FileHash -LiteralPath $archiveTemp -Algorithm SHA256).Hash
@("DeSmuME Speed v1.0 - Universal x64 Edition", "Upstream commit: $revision", "Source tree: $tree", "Compiler: ClangCL -O3 -march=x86-64 -mtune=generic; SSE2 paths; no PGO/LTCG", "EXE SHA256: $hash", "Source ZIP SHA256: $archiveHash") | Set-Content -Encoding UTF8 (Join-Path $portable 'Build-info.txt')
# Publish without overwriting existing files or moving the original profile.
Move-Item -LiteralPath $archiveTemp -Destination $sourceZip
Move-Item -LiteralPath $portable -Destination $final
Write-Host "`nFINAL READY: $final\DeSmuME-Speed.exe" -ForegroundColor Green
Write-Host "Source ZIP: $sourceZip"
Write-Host "Build log and symbols: $work"
Write-Host 'Check Migration.txt, open a COPY of the ROM/save, verify both cheats, save/reload and FPS before switching permanently.'
