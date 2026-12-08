$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$build = Join-Path $root "build"
New-Item -ItemType Directory -Force -Path $build | Out-Null

nasm -f win64 -o (Join-Path $build "tbox.obj") (Join-Path $root "src/tbox.asm")
if ($LASTEXITCODE -ne 0) { throw "nasm failed" }

gcc -O2 -Wall -Wextra -I (Join-Path $root "include") `
    -o (Join-Path $build "test.exe") `
    (Join-Path $root "tests/test.c") `
    (Join-Path $build "tbox.obj")
if ($LASTEXITCODE -ne 0) { throw "gcc failed" }

& (Join-Path $build "test.exe")
exit $LASTEXITCODE
