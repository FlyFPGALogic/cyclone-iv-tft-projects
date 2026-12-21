param([string[]]$Tests=@('tb_game','tb_screen','tb_top'))
$ErrorActionPreference='Stop'
$env:Path="D:\quartus\questa_fse\win64;$env:Path"
$run=Join-Path $PSScriptRoot 'results'
New-Item -ItemType Directory -Path $run -Force | Out-Null
Push-Location $run
try {
    Copy-Item ../../quartus_prj/*.mem .
    if(!(Test-Path work)) {
        vlib work
        if($LASTEXITCODE){throw 'vlib failed'}
    }
    $files=Get-ChildItem ../../rtl/*.v,../../rtl/*.sv,../tb_*.sv | ForEach-Object FullName
    vlog +incdir+../../rtl -work work ../../quartus_prj/ip_core/clk_gen/clk_gen.v @files
    if($LASTEXITCODE){throw 'vlog failed'}
    foreach($test in $Tests){
        vsim -batch -t 1ps -l "$test.log" -L altera_mf_ver -L altera_ver -L cycloneive_ver "work.$test" -do 'onerror {quit -code 1}; run -all; quit -f'
        if($LASTEXITCODE -or !(Select-String -Path "$test.log" -Pattern '^# PASS ') -or
           (Select-String -Path "$test.log" -Pattern 'Fatal:|^# FAIL|^# \*\* Error:')){throw "$test failed"}
    }
} finally { Pop-Location }
