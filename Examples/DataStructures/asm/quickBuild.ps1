# Builds and runs the pure-assembly list and hash map on Windows x64 (NASM + Visual Studio tools).
#   .\quickBuild.ps1
# Needs nasm.exe on your PATH. On Windows on ARM this builds an x64 program that runs under
# emulation; for native ARM64 use MSYS2 CLANGARM64 and `make demo_arm64`.
if (-not (Get-Command nasm.exe -ErrorAction SilentlyContinue)) {
  Write-Host "nasm.exe not found on PATH. Install NASM from https://www.nasm.us/ and reopen the console."
  exit 1
}
$template = if ($env:ASM_TEMPLATE_HOME) { $env:ASM_TEMPLATE_HOME } else { (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path }
$lib = Join-Path $template "64_Bit_Windows"
$findTools = Join-Path $PSScriptRoot "findTools.ps1"
if (-not (Test-Path $findTools)) { $findTools = Join-Path $template "bin\findTools.ps1" }
$tools = & $findTools
if (-not $tools) { exit 1 }

Remove-Item .\demo_x64.exe, .\*.obj -ErrorAction SilentlyContinue
cmd.exe /c "`"$($tools.vcvars)`" >nul && nasm -f win64 `"$lib\io.asm`" -o io.obj && nasm -f win64 ds_x64.asm -o ds_x64.obj && nasm -f win64 -I`"$lib\`" -I. demo_x64.asm -o demo_x64.obj && cl.exe /nologo `"$lib\driver.c`" demo_x64.obj ds_x64.obj io.obj /Fe:demo_x64.exe /link legacy_stdio_definitions.lib"
if ($LASTEXITCODE -ne 0) { Write-Host "Build failed"; exit 1 }
.\demo_x64.exe
