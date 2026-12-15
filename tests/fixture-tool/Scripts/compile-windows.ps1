# Compiles the fixture tool for Windows x86_64 against the DLL C runtime Swift uses (/MD).
$ErrorActionPreference = 'Stop'
$out = 'build/ftool_Windows'; $triple = 'x86_64-unknown-windows-msvc'
New-Item -ItemType Directory -Force -Path "$out/$triple" | Out-Null
clang -O2 -target $triple -fms-runtime-lib=dll csrc/ftool.c -o "$out/$triple/ftool.exe"
if ($LASTEXITCODE -ne 0) { throw 'clang failed' }
