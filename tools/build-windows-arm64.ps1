# PakonX for Windows on ARM (Snapdragon / ARM64 laptops), built on this
# x64 PC. One-time setup:
#   - Visual Studio Installer > Modify > Individual components:
#     "MSVC v14x - VS 20xx C++ ARM64/ARM64EC build tools (Latest)",
#     "C++ Clang Compiler for Windows" (the ring crate builds its ARM64
#     code with clang), "C++ CMake tools for Windows" and a Windows 11 SDK
#     (check they are all still there after any Visual Studio change)
#   - rustup target add aarch64-pc-windows-msvc
# Then, from the repository root:
#   powershell -ExecutionPolicy Bypass -File .\tools\build-windows-arm64.ps1
# For an updater-signed build, set TAURI_SIGNING_PRIVATE_KEY and
# TAURI_SIGNING_PRIVATE_KEY_PASSWORD first (as scripts\release.ps1 does).
# The installer lands in apps\pakonx\src-tauri\target\aarch64-pc-windows-msvc\release\bundle\nsis.
# It bundles the same OEM look (oem_host.exe is 32-bit x86: Windows on
# ARM runs it emulated) and the driver package (PakonWinUSB.inf has an
# NTarm64 section; its catalog covers 10_X64 and 10_RS3_ARM64).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# Visual Studio's CMake and clang, and the C headers clang needs: outside a
# VS developer shell nothing puts them on PATH / INCLUDE.
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -property installationPath
$msvc = (Get-Content "$vs\VC\Auxiliary\Build\Microsoft.VCToolsVersion.default.txt").Trim()
$sdk = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Include" -Directory |
    Where-Object { Test-Path "$($_.FullName)\ucrt\assert.h" } | Sort-Object Name -Descending | Select-Object -First 1
if (-not $sdk) { throw "no Windows SDK with the C headers: install a Windows 11 SDK in Visual Studio Installer" }
$env:PATH = "$vs\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin;$vs\VC\Tools\Llvm\x64\bin;$env:PATH"
$env:INCLUDE = "$vs\VC\Tools\MSVC\$msvc\include;$($sdk.FullName)\ucrt;$($sdk.FullName)\um;$($sdk.FullName)\shared"

# $ErrorActionPreference does not stop on a native command's exit code.
cmake -S . -B build-arm64 -A ARM64 -DPAKON_BUILD_TESTS=OFF
if ($LASTEXITCODE) { throw "cmake configure failed" }
cmake --build build-arm64 --config Release --target pakon-cli
if ($LASTEXITCODE) { throw "pakon-cli ARM64 build failed" }
Set-Location apps\pakonx
npx tauri build --target aarch64-pc-windows-msvc --config src-tauri\tauri.windows-arm64.conf.json
if ($LASTEXITCODE) { throw "tauri build failed" }
