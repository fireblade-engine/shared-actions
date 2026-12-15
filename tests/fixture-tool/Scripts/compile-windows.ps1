# Compiles the fixture tool (Swift) for Windows x86_64; swiftc sets up the linker and the DLL C runtime.
$ErrorActionPreference = 'Stop'
$out = 'build/ftool_Windows'; $triple = 'x86_64-unknown-windows-msvc'
New-Item -ItemType Directory -Force -Path "$out/$triple" | Out-Null
swiftc -O Sources/main.swift -o "$out/$triple/ftool.exe"
if ($LASTEXITCODE -ne 0) { throw 'swiftc failed' }
# swiftc leaves an import library and export file next to the executable; the bundle holds the executable only.
Remove-Item "$out/$triple/ftool.lib", "$out/$triple/ftool.exp" -ErrorAction SilentlyContinue
