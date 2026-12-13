# Compiles the fixture for Windows x86_64 against the DLL C runtime Swift uses (/MD).
$ErrorActionPreference = 'Stop'
$out = 'build/CFixture_Windows'; $triple = 'x86_64-unknown-windows-msvc'
New-Item -ItemType Directory -Force -Path "$out/include", "$out/$triple" | Out-Null
Copy-Item csrc/include/* "$out/include/"
clang -O2 -target $triple -fms-runtime-lib=dll -Icsrc/include -c csrc/fixture.c -o "$out/$triple/fixture.o"
if ($LASTEXITCODE -ne 0) { throw 'clang failed' }
llvm-lib "/out:$out/$triple/CFixture.lib" "$out/$triple/fixture.o"
if ($LASTEXITCODE -ne 0) { throw 'llvm-lib failed' }
Remove-Item "$out/$triple/fixture.o"
