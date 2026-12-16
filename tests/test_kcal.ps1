$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$exe = Join-Path $root 'kcal.exe'

if (-not (Test-Path $exe)) {
    throw "Missing $exe. Run .\build.ps1 first."
}

$size = (Get-Item $exe).Length
Write-Host "Binary size: $size bytes"
if ($size -gt 2048) {
    throw "Expected kcal.exe <= 2048 bytes, got $size bytes"
}

# Verify PE imports via objdump
$objdumpOut = (& objdump -p $exe 2>&1) -join "`n"
if ($LASTEXITCODE -ne 0) {
    throw "objdump -p failed: $objdumpOut"
}
if ($objdumpOut -notmatch 'DLL Name:\s*kernel32\.dll') {
    throw "Expected kernel32.dll import in objdump output"
}
$dllMatches = @([regex]::Matches($objdumpOut, 'DLL Name:\s*(\S+)') | ForEach-Object { $_.Groups[1].Value.ToLowerInvariant() })
if ($dllMatches.Count -ne 1 -or $dllMatches[0] -ne 'kernel32.dll') {
    throw "Unexpected DLL imports: $($dllMatches -join ', ')"
}
foreach ($banned in @('HeapAlloc', 'VirtualAlloc', 'LocalAlloc', 'GlobalAlloc', 'malloc', 'calloc', 'realloc')) {
    if ($objdumpOut -match "\b$banned\b") {
        throw "Forbidden heap allocation import found: $banned"
    }
}
Write-Host "Import audit passed: only kernel32.dll, 0 heap allocators."

function Invoke-KcalCli {
    param(
        [string]$ArgString
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe
    $psi.Arguments = $ArgString
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $proc = [System.Diagnostics.Process]::Start($psi)
    $stdout = $proc.StandardOutput.ReadToEnd()
    $stderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    return [pscustomobject]@{
        ExitCode = $proc.ExitCode
        Stdout   = $stdout.Trim()
        Stderr   = $stderr.Trim()
    }
}

$cases = @(
    @{ Args = '2 + 2';           Expected = '4';          Code = 0 },
    @{ Args = '100 - 42';        Expected = '58';         Code = 0 },
    @{ Args = '6 * 7';           Expected = '42';         Code = 0 },
    @{ Args = '6*7';             Expected = '42';         Code = 0 },
    @{ Args = '"7 / 2"';         Expected = '3.5';        Code = 0 },
    @{ Args = '10 / 3';          Expected = '3.333333';   Code = 0 },
    @{ Args = '0.1 + 0.2';       Expected = '0.3';        Code = 0 },
    @{ Args = '-12.5 + 4.25';    Expected = '-8.25';      Code = 0 },
    @{ Args = '-5 * 0';          Expected = '0';          Code = 0 },
    @{ Args = '10 / -2';         Expected = '-5';         Code = 0 },
    @{ Args = '5--3';            Expected = '8';          Code = 0 },
    @{ Args = '.5 + .5';         Expected = '1';          Code = 0 },
    @{ Args = '1000000 * 1000';  Expected = '1000000000'; Code = 0 },
    @{ Args = '5 / 0';           Expected = 'ERR: div/0'; Code = 1 },
    @{ Args = 'abc';             Expected = 'ERR';        Code = 1 },
    @{ Args = '2 + 2 + 2';       Expected = 'ERR';        Code = 1 }
)

$failures = 0
foreach ($c in $cases) {
    $res = Invoke-KcalCli -ArgString $c.Args
    if ($res.Stdout -ne $c.Expected -or $res.ExitCode -ne $c.Code) {
        Write-Host ("FAIL [{0}]: got stdout='{1}' code={2}, expected stdout='{3}' code={4}" -f $c.Args, $res.Stdout, $res.ExitCode, $c.Expected, $c.Code) -ForegroundColor Red
        $failures++
    } else {
        Write-Host ("PASS [{0}] -> {1}" -f $c.Args, $res.Stdout) -ForegroundColor Green
    }
}

# Piped stdin / REPL test with early quit
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $exe
$psi.UseShellExecute = $false
$psi.RedirectStandardInput = $true
$psi.RedirectStandardOutput = $true
$psi.CreateNoWindow = $true
$proc = [System.Diagnostics.Process]::Start($psi)
$proc.StandardInput.Write("2 + 2`n10 * 5`n7 / 2`nq`n99 + 1`n")
$proc.StandardInput.Close()
$pipeOut = $proc.StandardOutput.ReadToEnd()
$proc.WaitForExit()

$lines = @($pipeOut -split "`r?`n" | Where-Object { $_ -ne '' })
$expectedLines = @('4', '50', '3.5')
if ($proc.ExitCode -ne 0 -or ($lines -join '|') -ne ($expectedLines -join '|')) {
    Write-Host ("FAIL [piped REPL]: got lines=[{0}] code={1}, expected=[{2}] code=0" -f ($lines -join ', '), $proc.ExitCode, ($expectedLines -join ', ')) -ForegroundColor Red
    $failures++
} else {
    Write-Host ("PASS [piped REPL] -> {0}" -f ($lines -join ', ')) -ForegroundColor Green
}

# Piped stdin without trailing newline
$psi2 = New-Object System.Diagnostics.ProcessStartInfo
$psi2.FileName = $exe
$psi2.UseShellExecute = $false
$psi2.RedirectStandardInput = $true
$psi2.RedirectStandardOutput = $true
$psi2.CreateNoWindow = $true
$proc2 = [System.Diagnostics.Process]::Start($psi2)
$proc2.StandardInput.Write("8 / 4")
$proc2.StandardInput.Close()
$pipeOut2 = $proc2.StandardOutput.ReadToEnd().Trim()
$proc2.WaitForExit()

if ($proc2.ExitCode -ne 0 -or $pipeOut2 -ne '2') {
    Write-Host ("FAIL [piped EOF no-newline]: got '{0}' code={1}, expected '2' code=0" -f $pipeOut2, $proc2.ExitCode) -ForegroundColor Red
    $failures++
} else {
    Write-Host "PASS [piped EOF no-newline] -> 2" -ForegroundColor Green
}

if ($failures -gt 0) {
    throw "$failures test(s) failed."
}

Write-Host "All tests passed!" -ForegroundColor Cyan
