# Final build core. Run only inside the private work directory created by Build-Final.ps1.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$repo = Join-Path $root 'desmume-source'
$src = Join-Path $repo 'desmume\src'
$path = Join-Path $src 'cheatSystem.cpp'
$header = Join-Path $src 'speed_ar_coalesce.h'
$statePath = Join-Path $root 'phase2-applied.json'
$phase2 = Join-Path $root 'Build-Phase2.ps1'
$headerSource = Join-Path $root 'speed_ar_coalesce.h'
$utf8 = [System.Text.UTF8Encoding]::new($false, $true)
# Windows PowerShell 5.1 emits JSON arrays as a single pipeline object.
# Assign each decoded array before enumeration instead of wrapping its pipeline.
$edits = New-Object 'System.Collections.Generic.List[object]'
foreach ($editFile in @('phase2b-edits.json','final-edits.json')) {
    $decoded = Get-Content -Raw (Join-Path $root $editFile) | ConvertFrom-Json
    foreach ($edit in $decoded) {
        if ($edit.old -isnot [string] -or $edit.new -isnot [string] -or [string]::IsNullOrEmpty($edit.old)) {
            throw "Invalid individual source edit in $editFile"
        }
        $edits.Add($edit)
    }
}
if ($edits.Count -ne 13) { throw "Expected 13 individual source edits; got $($edits.Count)." }
Write-Host "Loaded $($edits.Count) individual source edits."
if (-not (Test-Path $phase2) -or -not (Test-Path $statePath)) { throw 'Phase2A must already be applied.' }
$state = Get-Content -Raw $statePath | ConvertFrom-Json
function Get-PatchedBytes([byte[]]$bytes) {
    $s = $utf8.GetString($bytes)
    $nl = if ($s.Contains("`r`n")) { "`r`n" } else { "`n" }
    $s = $s.Replace("`r`n", "`n")
    if ($s.Contains("`r")) { throw 'Unsupported line endings.' }
    foreach ($e in $edits) {
        $i = $s.IndexOf($e.old,[StringComparison]::Ordinal)
        if ($i -lt 0 -or $s.IndexOf($e.old,$i+$e.old.Length,[StringComparison]::Ordinal) -ge 0) { throw "Anchor mismatch: $($e.old)" }
        $s = $s.Substring(0,$i) + $e.new + $s.Substring($i+$e.old.Length)
    }
    return ,($utf8.GetBytes($s.Replace("`n",$nl)))
}
function Get-BytesHash([byte[]]$bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','') } finally { $sha.Dispose() }
}
& $phase2 -PrepareOnly
if (Test-Path $header) { throw 'Unexpected Phase2B header.' }
$original = [IO.File]::ReadAllBytes($path)
if ((Get-BytesHash $original) -ne $state.'cheatSystem.cpp') { throw 'Unexpected cheatSystem.cpp.' }
$patched = Get-PatchedBytes $original
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path $vswhere)) { throw 'Visual Studio Build Tools required.' }
$vs = & $vswhere -latest -products '*' -requires Microsoft.Component.MSBuild Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath | Select-Object -First 1
if (-not $vs) { throw 'Visual Studio C++ Build Tools not found.' }
$msbuild = Join-Path $vs 'MSBuild\Current\Bin\amd64\MSBuild.exe'
if (-not (Test-Path $msbuild)) { throw 'MSBuild x64 not found.' }
$toolset = Join-Path $vs 'MSBuild\Microsoft\VC\v170\Platforms\x64\PlatformToolsets\ClangCL\Toolset.props'
if (-not (Test-Path $toolset)) { throw 'Install MSBuild support for LLVM (clang-cl) toolset in Visual Studio Installer, Individual components.' }
$clang = @('VC\Tools\Llvm\x64\bin\clang-cl.exe','VC\Tools\Llvm\bin\clang-cl.exe') | ForEach-Object { Join-Path $vs $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $clang) { throw 'Install C++ Clang Compiler for Windows in Visual Studio Installer.' }
& $clang --version
if ($LASTEXITCODE -ne 0) { throw 'clang-cl version check failed.' }
$win = Join-Path $src 'frontend\windows'
$cpu = 'x86-64'
$tune = 'generic'
$dest = Join-Path $root 'bin'
$obj = Join-Path $root 'obj'
$log = Join-Path $root 'Final-build.log'
$target = 'DeSmuME-Speed'
$exe = Join-Path $dest "$target.exe"
if (Test-Path $exe) { throw "Build already exists: $exe. Preserve it or move its build directory aside before recompiling." }
New-Item -ItemType Directory -Force $dest,$obj | Out-Null
# Probe the actual compiler before touching the emulation source.
$probe = Join-Path $obj 'phase3b-probe.cpp'
$probeObj = Join-Path $obj 'phase3b-probe.obj'
[IO.File]::WriteAllText($probe, 'int phase3b_probe(int x) { return x * 3 + 1; }')
& $clang /nologo /c /clang:-O3 "/clang:-march=$cpu" "/clang:-mtune=$tune" /WX "/Fo$probeObj" $probe
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $probeObj)) { throw 'Clang target probe failed; no emulator source changed.' }
# Generate a separate project in the original directory so all relative paths work.
# The upstream project and property sheet are never overwritten.
$project = Join-Path $win 'DeSmuME-Speed-Final.vcxproj'
$sourceProject = Join-Path $win 'DeSmuME.vcxproj'
$projectText = [IO.File]::ReadAllText($sourceProject)
$anchor = '<Import Project="$(VCTargetsPath)\Microsoft.Cpp.targets" />'
if ($projectText.IndexOf($anchor) -lt 0 -or $projectText.IndexOf($anchor) -ne $projectText.LastIndexOf($anchor)) { throw 'Unexpected project structure.' }
# Disable MSVC-specific whole program optimization for the first Clang trial.
# Keep Release settings, JIT, and explicit SSE2 source paths identical to Phase2B.
$extra = @"
  <ItemDefinitionGroup>
    <ClCompile>
      <WholeProgramOptimization>false</WholeProgramOptimization>
      <AdditionalOptions>%(AdditionalOptions) /clang:-O3 /clang:-march=$cpu /clang:-mtune=$tune</AdditionalOptions>
    </ClCompile>
    <Link>
      <LinkTimeCodeGeneration>Default</LinkTimeCodeGeneration>
      <LinkIncremental>false</LinkIncremental>
      <ProgramDatabaseFile>`$(OutDir)`$(TargetName).pdb</ProgramDatabaseFile>
    </Link>
  </ItemDefinitionGroup>
  <!-- DeSmuME Speed v1.0 Universal x64 project -->
  $anchor
"@
$projectText = $projectText.Replace($anchor,$extra)
if (Test-Path $project) { throw "Generated project already exists (possibly interrupted build): $project. Inspect and remove only that generated project before retrying." }
$opts = @('/m','/t:Rebuild','/p:Configuration=Release','/p:Platform=x64','/p:PlatformToolset=ClangCL','/p:WholeProgramOptimization=false',"/p:SolutionDir=$win\", "/p:OutDir=$dest\", "/p:IntDir=$obj\", "/p:TargetName=$target", '/p:LinkIncremental=false', '/p:AVX_Level=0','/p:SSE_Level=20','/nr:false','/fl',"/flp:logfile=$log;verbosity=normal")
$envNames = @('CL','_CL_','LINK','_LINK_','MSBUILDDISABLENODEREUSE')
$oldEnv = @{}
foreach ($n in $envNames) { $oldEnv[$n] = [Environment]::GetEnvironmentVariable($n,'Process') }
# Branding: retain upstream numeric version for formats/compatibility.
$versionPath = Join-Path $src 'version.cpp'
$version = [IO.File]::ReadAllText($versionPath,$utf8)
$versionAnchor = '#define DESMUME_VERSION_STRING " " "0.9.14"'
if ($version.IndexOf($versionAnchor) -lt 0 -or $version.IndexOf($versionAnchor) -ne $version.LastIndexOf($versionAnchor)) { throw 'Unexpected version.cpp structure.' }
$version = $version.Replace($versionAnchor, '#define DESMUME_VERSION_STRING " Speed v1.0 - Universal x64 Edition (base 0.9.14)"')
# ClangCL defines _MSC_VER; report the actual compiler rather than MSVC.
$compilerAnchor = '#elif defined(_MSC_VER)'
if ($version.IndexOf($compilerAnchor) -lt 0 -or $version.IndexOf($compilerAnchor) -ne $version.LastIndexOf($compilerAnchor)) { throw 'Unexpected compiler label.' }
$version = $version.Replace($compilerAnchor, '#elif defined(_MSC_VER) && !defined(__clang__)')
[IO.File]::WriteAllText($versionPath,$version,$utf8)
try {
    [IO.File]::WriteAllBytes($path,$patched)
    Copy-Item $headerSource $header
    & git -C $repo -c core.whitespace=cr-at-eol diff --check
    if ($LASTEXITCODE -ne 0) { throw 'git diff --check failed.' }
    [IO.File]::WriteAllText($project,$projectText,$utf8)
    foreach ($n in $envNames) { [Environment]::SetEnvironmentVariable($n,$null,'Process') }
    $env:MSBUILDDISABLENODEREUSE = '1'
    Write-Host "Building DeSmuME Speed v1.0 with ClangCL / $cpu (no PGO, no MSVC LTCG)." -ForegroundColor Green
    Push-Location $win
    try {
        & $msbuild $project @opts
        if ($LASTEXITCODE -ne 0) { throw "Clang build failed ($LASTEXITCODE). Send $log." }
    } finally { Pop-Location }
    if (-not (Test-Path $exe)) { throw "Expected executable not found: $exe" }
    $lua = Join-Path $win '.libs\x64\lua51.dll'
    if (-not (Test-Path $lua)) { throw 'Required x64 Lua runtime was not found.' }
    Copy-Item $lua $dest -Force
    $logText = [IO.File]::ReadAllText($log)
    if ($logText -notmatch 'clang-cl(?:\.exe)?' -or $logText -notmatch [regex]::Escape("-march=$cpu")) {
        Write-Warning 'Build completed, but compiler invocation not confirmed by the text log. Send the log for verification.'
    }
    if ($logText -match '(?i)warning.*(?:unknown argument|argument unused|ignoring unknown).*(?:march|mtune|O3)') {
        Write-Warning 'Possible ignored CPU optimization flag. Send the build log.'
    }
} finally {
    foreach ($n in $envNames) { [Environment]::SetEnvironmentVariable($n,$oldEnv[$n],'Process') }
    # Leave the private patched source and generated project for archiving.
}
Write-Host "Build ready: $exe" -ForegroundColor Green
Write-Host "Build log: $log"
Get-FileHash $exe -Algorithm SHA256
