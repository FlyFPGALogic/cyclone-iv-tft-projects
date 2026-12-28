param([string]$Questa = 'D:\quartus\questa_fse\win64')
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot\..\quartus_prj"
try {
    New-Item -ItemType Directory -Force ../.cache | Out-Null
    if (!(Test-Path work)) {
        & "$Questa\vlib.exe" work
        if ($LASTEXITCODE) { throw "vlib failed" }
    }
    & "$Questa\vlog.exe" ../rtl/tft_ctrl.v ../rtl/digit*.v ../rtl/ov5640/*.v ../sim/tb*.sv
    if ($LASTEXITCODE) { throw "vlog failed" }
    foreach ($test in 'tb_camera','tb_confidence','tb_cnn','tb_tft','tb_thin') {
        $log = "../.cache/$test.log"
        $top = $test
        $extra = @()
        if ($test -eq 'tb_thin') { $top = 'tb_tft'; $extra = @('+THIN') }
        & "$Questa\vsim.exe" -batch -l $log $top @extra -do 'onerror {quit -code 1}; run -all; quit -f'
        if ($LASTEXITCODE -or !(Select-String -Path $log -Pattern 'PASS ' -Quiet)) {
            throw "Failed $test"
        }
    }
} finally { Pop-Location }


