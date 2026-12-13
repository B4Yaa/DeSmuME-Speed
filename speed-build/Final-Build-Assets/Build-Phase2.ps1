param([switch]$AVX2, [switch]$PrepareOnly)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$repo = Join-Path $root 'desmume-source'
$src = Join-Path $repo 'desmume\src'
$revision = 'b549f71b83287f265b6d74b9e77ef5d98a617190'
$statePath = Join-Path $root 'phase2-applied.json'
$edits = Get-Content -Raw (Join-Path $root 'edits.json') | ConvertFrom-Json
$files = @('arm_jit.cpp','arm_jit.h','cheatSystem.cpp')
$header = 'speed_jit_coverage.h'
$utf8 = [System.Text.UTF8Encoding]::new($false, $true)
if (-not (Test-Path $src)) { throw 'Extract the Phase2 ZIP into the existing DeSmuME-Speed-Phase1 directory.' }
$head = (& git -C $repo rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $head -ne $revision) { throw 'Unexpected source revision. No changes made.' }
$phase1 = Join-Path $root 'speed.patch'
if (-not (Test-Path $phase1)) { throw 'Phase1 speed.patch is missing.' }
function Test-Phase1 {
    $ErrorActionPreference = 'SilentlyContinue'
    & git -C $repo apply --reverse --check --unidiff-zero $phase1 2>$null | Out-Null
    return ($LASTEXITCODE -eq 0)
}
if (-not (Test-Phase1)) { throw 'Phase1 patch must already be applied. No changes made.' }
if (Test-Path $statePath) {
    $state = Get-Content -Raw $statePath | ConvertFrom-Json
    foreach ($f in @($files + $header)) {
        $path = Join-Path $src $f
        if (-not (Test-Path $path)) { throw "Phase2 source missing: $f" }
        if ((Get-FileHash $path -Algorithm SHA256).Hash -ne $state.$f) { throw "Phase2 source changed since application: $f. No changes made." }
    }
    Write-Host 'Phase2 patch already applied.'
} else {
    $relative = @($files | ForEach-Object { "desmume/src/$_" })
    & git -C $repo diff --quiet HEAD -- @relative
    if ($LASTEXITCODE -ne 0) { throw 'Unexpected changes in JIT/cheat files. No changes made.' }
    if (Test-Path (Join-Path $src $header)) { throw 'Phase2 header already exists without state. No changes made.' }
    $original = @{}; $updated = @{}; $newline = @{}
    foreach ($f in $files) {
        $original[$f] = [IO.File]::ReadAllBytes((Join-Path $src $f))
        $s = $utf8.GetString($original[$f])
        $newline[$f] = if ($s.Contains("`r`n")) { "`r`n" } else { "`n" }
        $updated[$f] = $s.Replace("`r`n", "`n")
        if ($updated[$f].Contains("`r")) { throw "Unsupported line endings: $f" }
    }
    # Verify all replacements are unique before writing anything.
    foreach ($e in $edits) {
        $s = $updated[$e.file]
        $i = $s.IndexOf($e.old, [StringComparison]::Ordinal)
        if ($i -lt 0 -or $s.IndexOf($e.old, $i + $e.old.Length, [StringComparison]::Ordinal) -ge 0) { throw "Source anchor mismatch: $($e.file) / $($e.old). No changes made." }
        $updated[$e.file] = $s.Substring(0,$i) + $e.new + $s.Substring($i + $e.old.Length)
    }
    try {
        foreach ($f in $files) {
            $s = $updated[$f].Replace("`n", $newline[$f])
            [IO.File]::WriteAllBytes((Join-Path $src $f), $utf8.GetBytes($s))
        }
        Copy-Item (Join-Path $root $header) (Join-Path $src $header)
        & git -C $repo -c core.whitespace=cr-at-eol diff --check
        if ($LASTEXITCODE -ne 0) { throw 'git diff --check failed.' }
        $state = [ordered]@{}
        foreach ($f in @($files + $header)) { $state[$f] = (Get-FileHash (Join-Path $src $f) -Algorithm SHA256).Hash }
        $state | ConvertTo-Json | Set-Content -Encoding UTF8 $statePath
    } catch {
        foreach ($f in $files) { [IO.File]::WriteAllBytes((Join-Path $src $f), $original[$f]) }
        Remove-Item (Join-Path $src $header),$statePath -ErrorAction SilentlyContinue
        throw
    }
    Write-Host 'Phase2 JIT/Action Replay patch applied.' -ForegroundColor Green
}
if ($PrepareOnly) { return }
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path $vswhere)) { throw 'Visual Studio Build Tools required.' }
$msbuild = & $vswhere -latest -products '*' -requires Microsoft.Component.MSBuild Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -find 'MSBuild\Current\Bin\amd64\MSBuild.exe' | Select-Object -First 1
if (-not $msbuild) { throw 'MSBuild x64 / C++ tools not found.' }
$win = Join-Path $src 'frontend\windows'
$variant = if ($AVX2) { 'AVX2' } else { 'SSE2' }
$dest = Join-Path $root "build-Phase2-$variant"
$obj = Join-Path $root "obj-Phase2-$variant"
New-Item -ItemType Directory -Force $dest,$obj | Out-Null
$opts = @('/m','/t:Build','/p:Configuration=Release','/p:Platform=x64',"/p:OutDir=$dest\", "/p:IntDir=$obj\", '/p:TargetName=DeSmuME-Speed-Phase2', '/p:LinkIncremental=false')
if ($AVX2) { $opts += '/p:AVX_Level=20','/p:SSE_Level=40' } else { $opts += '/p:AVX_Level=0','/p:SSE_Level=20' }
Push-Location $win
try {
    & $msbuild 'DeSmuME.sln' @opts
    if ($LASTEXITCODE -ne 0) { throw "MSBuild failed ($LASTEXITCODE). Send the error output." }
} finally { Pop-Location }
$exe = Join-Path $dest 'DeSmuME-Speed-Phase2.exe'
if (-not (Test-Path $exe)) { throw "Expected executable not found: $exe" }
$lua = Join-Path $win '.libs\x64\lua51.dll'
if (Test-Path $lua) { Copy-Item $lua $dest -Force }
Write-Host "Build ready: $exe" -ForegroundColor Green
Get-FileHash $exe -Algorithm SHA256
