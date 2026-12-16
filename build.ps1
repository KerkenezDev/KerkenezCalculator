param(
    [switch]$Test
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$src = Join-Path $root 'src\kcal.asm'
$out = Join-Path $root 'kcal.exe'

Write-Host "Assembling $src -> $out ..."
& nasm -f bin $src -o $out
if ($LASTEXITCODE -ne 0) {
    throw "NASM failed with exit code $LASTEXITCODE"
}

$size = (Get-Item $out).Length
$kb = [math]::Round($size / 1024, 3)
Write-Host ("Built {0}: {1} bytes ({2} KB)" -f $out, $size, $kb)

if ($Test) {
    $testScript = Join-Path $root 'tests\test_kcal.ps1'
    & $testScript
    if ($LASTEXITCODE -ne 0) {
        throw "Tests failed with exit code $LASTEXITCODE"
    }
}
