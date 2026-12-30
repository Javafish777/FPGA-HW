param([Parameter(Mandatory)] [string] $VivadoBin)

$ErrorActionPreference = 'Stop'
$VivadoBin = (Resolve-Path -LiteralPath $VivadoBin).Path
$workspace = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$simulation = Join-Path $workspace 'build/sim'
New-Item -ItemType Directory -Force -Path $simulation | Out-Null
Push-Location -LiteralPath $simulation
try {
    $sources = @('../../rtl/pong_pkg.sv')
    $sources += Get-ChildItem -LiteralPath '../../rtl' -Filter '*.sv' |
        Where-Object Name -ne 'pong_pkg.sv' |
        ForEach-Object { '../../rtl/' + $_.Name }
    & (Join-Path $VivadoBin 'xvlog.bat') -sv @sources '../../sim/tb_pong.sv'
    if ($LASTEXITCODE -ne 0) { throw 'xvlog failed' }
    & (Join-Path $VivadoBin 'xelab.bat') work.tb_pong -s pong_tb
    if ($LASTEXITCODE -ne 0) { throw 'xelab failed' }
    & (Join-Path $VivadoBin 'xsim.bat') pong_tb -runall
    if ($LASTEXITCODE -ne 0) { throw 'xsim failed' }
    if (-not (Select-String -LiteralPath 'xsim.log' -SimpleMatch 'PONG_TEST_PASS' -Quiet)) {
        throw 'Simulation ended without passing all checks'
    }
} finally {
    Pop-Location
}
