param(
    [switch]$SkipTests
)

$ErrorActionPreference = "Stop"

$root = $PSScriptRoot
$fx = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319"
$csc = Join-Path $fx "csc.exe"
$distDir = Join-Path $root "dist"
$outExe = Join-Path $distDir "XWire.exe"
$setupExe = Join-Path $distDir "XWire-Setup.exe"
$portableZip = Join-Path $distDir "XWire-Windows-x64.zip"
$shaFile = Join-Path $distDir "SHA256SUMS.txt"
$logoPng = Join-Path $root "Assets\xwire-logo.png"
$icoPath = Join-Path $root "Assets\XWire.ico"
$manifestPath = Join-Path $root "Assets\app.manifest"
$issPath = Join-Path $root "installer\XWire.iss"

if (-not (Test-Path $distDir)) {
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null
}

function Unlock-Target([string]$targetPath) {
    $leafBase = [System.IO.Path]::GetFileNameWithoutExtension($targetPath)
    Get-ChildItem -Path $distDir -Filter "$leafBase.old*.exe" -ErrorAction SilentlyContinue | ForEach-Object {
        Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path $targetPath) {
        try {
            [System.IO.File]::Open($targetPath, 'Open', 'ReadWrite', 'None').Close()
        } catch {
            $oldPath = Join-Path $distDir ("$leafBase.old-" + (Get-Date -Format "HHmmss") + ".exe")
            Write-Output "Existing $(Split-Path -Leaf $targetPath) is running; moving to $(Split-Path -Leaf $oldPath)..."
            Move-Item -Path $targetPath -Destination $oldPath -Force
        }
    }
}

# 1. Build Windows-spec multi-resolution .ico (DIB + PNG) from Assets\xwire-logo.png
& (Join-Path $root "Assets\generate_icon.ps1") -LogoPng $logoPng -OutPath $icoPath

$refs = @(
    "$fx\System.dll",
    "$fx\System.Core.dll",
    "$fx\System.Drawing.dll",
    "$fx\System.Net.Http.dll",
    "$fx\System.IO.Compression.dll",
    "$fx\System.IO.Compression.FileSystem.dll",
    "$fx\System.ServiceProcess.dll",
    "$fx\System.Web.Extensions.dll",
    "$fx\System.Windows.Forms.dll",
    "$fx\System.Xaml.dll",
    "$fx\WPF\WindowsBase.dll",
    "$fx\WPF\PresentationCore.dll",
    "$fx\WPF\PresentationFramework.dll"
)

# 2. Compile XWire.exe with proper Win32 manifest & PE metadata
Unlock-Target $outExe
$sources = Get-ChildItem -Path (Join-Path $root "src") -Filter "*.cs" -Recurse | ForEach-Object { $_.FullName }

$argsList = New-Object System.Collections.Generic.List[string]
$argsList.Add("/nologo")
$argsList.Add("/codepage:65001")
$argsList.Add("/warn:4")
$argsList.Add("/warnaserror+")
$argsList.Add("/target:winexe")
$argsList.Add("/platform:x64")
$argsList.Add("/optimize+")
$argsList.Add("/out:$outExe")
$argsList.Add("/win32icon:$icoPath")
if (Test-Path $manifestPath) {
    $argsList.Add("/win32manifest:$manifestPath")
}
$argsList.Add("/resource:$logoPng,XWire.Logo.png")
foreach ($r in $refs) { $argsList.Add("/reference:$r") }
foreach ($s in $sources) { $argsList.Add($s) }

Write-Output "Compiling XWire.exe ($($sources.Count) source files, /warn:4 /warnaserror+)..."
& $csc @argsList
if ($LASTEXITCODE -ne 0) { throw "XWire.exe compilation failed with exit code $LASTEXITCODE" }
$info = Get-Item $outExe
Write-Output "Build succeeded: $($info.FullName) ($([Math]::Round($info.Length / 1KB, 1)) KB)"

# 3. Build clean portable ZIP package (no embedded executable resource)
Add-Type -AssemblyName System.IO.Compression.FileSystem
$stageDir = Join-Path $distDir "_portable_stage"
if (Test-Path $stageDir) { Remove-Item $stageDir -Recurse -Force }
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null
Copy-Item $outExe $stageDir -Force
Copy-Item $icoPath $stageDir -Force
if (Test-Path (Join-Path $root "README.md")) {
    Copy-Item (Join-Path $root "README.md") $stageDir -Force
}
if (Test-Path $portableZip) { Remove-Item $portableZip -Force }
[System.IO.Compression.ZipFile]::CreateFromDirectory($stageDir, $portableZip)
Remove-Item $stageDir -Recurse -Force
$zInfo = Get-Item $portableZip
Write-Output "Portable ZIP succeeded: $($zInfo.FullName) ($([Math]::Round($zInfo.Length / 1KB, 1)) KB)"

# 4. Build standard Inno Setup installer if ISCC.exe is installed (avoids custom .NET resource-extractor false positives)
$isccCandidates = @(
    "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
    "C:\Program Files\Inno Setup 6\ISCC.exe",
    (Join-Path $env:LOCALAPPDATA "Programs\Inno Setup 6\ISCC.exe")
)
$iscc = $isccCandidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

if ($iscc -and (Test-Path $issPath)) {
    Unlock-Target $setupExe
    Write-Output "Compiling standard Inno Setup installer ($iscc)..."
    & $iscc /Q $issPath
    if ($LASTEXITCODE -ne 0) { throw "Inno Setup compilation failed with exit code $LASTEXITCODE" }
    $sInfo = Get-Item $setupExe
    Write-Output "Inno Setup installer succeeded: $($sInfo.FullName) ($([Math]::Round($sInfo.Length / 1KB, 1)) KB)"
} else {
    if (Test-Path $setupExe) {
        Remove-Item $setupExe -Force -ErrorAction SilentlyContinue
    }
    Write-Output "Inno Setup 6 not found; skipped legacy custom C# Setup.exe (distribute XWire.exe or XWire-Windows-x64.zip, or install Inno Setup 6)."
}

# 5. Generate SHA256SUMS.txt for release transparency
$artifacts = @($outExe, $portableZip)
if (Test-Path $setupExe) { $artifacts += $setupExe }
$hashLines = foreach ($a in $artifacts) {
    if (Test-Path $a) {
        $h = (Get-FileHash -Path $a -Algorithm SHA256).Hash.ToLowerInvariant()
        "$h  $(Split-Path -Leaf $a)"
    }
}
[System.IO.File]::WriteAllLines($shaFile, $hashLines)
Write-Output "Checksums written: $shaFile"

if (-not $SkipTests) {
    # 6. Compile & run deterministic unit tests
    $testExe = Join-Path $root "tests\XWireTests.exe"
    $coreSources = Get-ChildItem -Path (Join-Path $root "src\Models"), (Join-Path $root "src\Services") -Filter "*.cs" -Recurse | ForEach-Object { $_.FullName }
    $testArgs = New-Object System.Collections.Generic.List[string]
    $testArgs.Add("/nologo")
    $testArgs.Add("/codepage:65001")
    $testArgs.Add("/warn:4")
    $testArgs.Add("/warnaserror+")
    $testArgs.Add("/target:exe")
    $testArgs.Add("/platform:x64")
    $testArgs.Add("/out:$testExe")
    foreach ($r in $refs) { $testArgs.Add("/reference:$r") }
    foreach ($s in $coreSources) { $testArgs.Add($s) }
    $testArgs.Add((Join-Path $root "tests\XWireTests.cs"))

    Write-Output "Compiling unit tests..."
    & $csc @testArgs
    if ($LASTEXITCODE -ne 0) { throw "Unit test compilation failed" }

    & $testExe
    if ($LASTEXITCODE -ne 0) { throw "Unit tests failed" }
    Remove-Item $testExe -Force -ErrorAction SilentlyContinue

    # 7. Smoke-test XWire.exe
    Write-Output "Running XWire.exe WPF smoke test..."
    $p1 = Start-Process -FilePath $outExe -ArgumentList "--smoke-test" -Wait -PassThru
    if ($p1.ExitCode -ne 0) { throw "XWire.exe smoke test failed with exit code $($p1.ExitCode)" }
    Remove-Item (Join-Path $distDir "XWireData") -Recurse -Force -ErrorAction SilentlyContinue

    Write-Output "All verification gates passed."
}
