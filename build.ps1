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
$logoPng = Join-Path $root "Assets\xwire-logo.png"
$icoPath = Join-Path $root "Assets\XWire.ico"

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

# 2. Compile XWire.exe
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
$argsList.Add("/resource:$logoPng,XWire.Logo.png")
foreach ($r in $refs) { $argsList.Add("/reference:$r") }
foreach ($s in $sources) { $argsList.Add($s) }

Write-Output "Compiling XWire.exe ($($sources.Count) source files, /warn:4 /warnaserror+)..."
& $csc @argsList
if ($LASTEXITCODE -ne 0) { throw "XWire.exe compilation failed with exit code $LASTEXITCODE" }
$info = Get-Item $outExe
Write-Output "Build succeeded: $($info.FullName) ($([Math]::Round($info.Length / 1KB, 1)) KB)"

# 3. Compile standalone single-file Windows Installer (XWire-Setup.exe)
Unlock-Target $setupExe
$setupSources = Get-ChildItem -Path (Join-Path $root "installer") -Filter "*.cs" -Recurse | ForEach-Object { $_.FullName }

$setupArgs = New-Object System.Collections.Generic.List[string]
$setupArgs.Add("/nologo")
$setupArgs.Add("/codepage:65001")
$setupArgs.Add("/warn:4")
$setupArgs.Add("/warnaserror+")
$setupArgs.Add("/target:winexe")
$setupArgs.Add("/platform:x64")
$setupArgs.Add("/optimize+")
$setupArgs.Add("/out:$setupExe")
$setupArgs.Add("/win32icon:$icoPath")
$setupArgs.Add("/resource:$outExe,XWire.Payload.exe")
$setupArgs.Add("/resource:$icoPath,XWire.Payload.ico")
$setupArgs.Add("/resource:$logoPng,XWire.Logo.png")
foreach ($r in $refs) { $setupArgs.Add("/reference:$r") }
foreach ($s in $setupSources) { $setupArgs.Add($s) }

Write-Output "Compiling XWire-Setup.exe (embedding XWire.exe + XWire.ico + logo)..."
& $csc @setupArgs
if ($LASTEXITCODE -ne 0) { throw "XWire-Setup.exe compilation failed with exit code $LASTEXITCODE" }
$sInfo = Get-Item $setupExe
Write-Output "Installer succeeded: $($sInfo.FullName) ($([Math]::Round($sInfo.Length / 1KB, 1)) KB)"

if (-not $SkipTests) {
    # 4. Compile & run deterministic unit tests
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

    # 5. Smoke-test both XWire.exe and XWire-Setup.exe
    Write-Output "Running XWire.exe WPF smoke test..."
    $p1 = Start-Process -FilePath $outExe -ArgumentList "--smoke-test" -Wait -PassThru
    if ($p1.ExitCode -ne 0) { throw "XWire.exe smoke test failed with exit code $($p1.ExitCode)" }
    Remove-Item (Join-Path $distDir "XWireData") -Recurse -Force -ErrorAction SilentlyContinue

    Write-Output "Running XWire-Setup.exe installer smoke test..."
    $p2 = Start-Process -FilePath $setupExe -ArgumentList "--smoke-test" -Wait -PassThru
    if ($p2.ExitCode -ne 0) { throw "XWire-Setup.exe smoke test failed with exit code $($p2.ExitCode)" }

    Write-Output "All verification gates passed."
}
