# Builds and runs the C data structures on Windows with Visual Studio tools.
#   .\quickBuild.ps1            C test (test_ds.c) and the x64 assembly demo (demo_nasm.asm)
# The demo needs nasm.exe on your PATH. On Windows on ARM the x64 demo runs under emulation; the
# ARM64 demo (demo_gas.S) builds with MSYS2 CLANGARM64 and `make demo_gas` instead.
$template = if ($env:ASM_TEMPLATE_HOME) { $env:ASM_TEMPLATE_HOME } else { (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path }
$lib = Join-Path $template "64_Bit_Windows"
$findTools = Join-Path $PSScriptRoot "findTools.ps1"
if (-not (Test-Path $findTools)) { $findTools = Join-Path $template "bin\findTools.ps1" }
$tools = & $findTools
if (-not $tools) { exit 1 }

Remove-Item .\test_ds.exe, .\demo_nasm.exe, .\*.obj -ErrorAction SilentlyContinue
cmd.exe /c "`"$($tools.vcvars)`" >nul && cl.exe /nologo /W3 test_ds.c ds.c /Fe:test_ds.exe"
if ($LASTEXITCODE -ne 0) { Write-Host "Build failed: test_ds"; exit 1 }
Write-Host "=== test_ds"
.\test_ds.exe

if (-not (Get-Command nasm.exe -ErrorAction SilentlyContinue)) {
  Write-Host "nasm.exe not found on PATH: skipping demo_nasm. Install NASM from https://www.nasm.us/"
  exit 0
}
cmd.exe /c "`"$($tools.vcvars)`" >nul && nasm -f win64 `"$lib\io.asm`" -o io.obj && nasm -f win64 -I`"$lib\`" -I. demo_nasm.asm -o demo_nasm.obj && cl.exe /nologo `"$lib\driver.c`" demo_nasm.obj io.obj ds.c /Fe:demo_nasm.exe /link legacy_stdio_definitions.lib"
if ($LASTEXITCODE -ne 0) { Write-Host "Build failed: demo_nasm"; exit 1 }
Write-Host "=== demo_nasm"
.\demo_nasm.exe
