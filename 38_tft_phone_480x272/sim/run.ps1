param([string[]]$Tests=@('tb_wall_clock','tb_game','tb_phone','tb_video','tb_compact'))
$ErrorActionPreference='Stop'
$env:Path="D:\quartus\questa_fse\win64;$env:Path"
$run=Join-Path $PSScriptRoot 'run'
New-Item -ItemType Directory -Path $run -Force | Out-Null
Push-Location $run
try {
    Copy-Item ../../quartus_prj/*.mem .
    if(!(Test-Path work)) {
        vlib work
        if($LASTEXITCODE){throw 'vlib failed'}
    }
    $files=Get-ChildItem ../../rtl/*.v,../../rtl/*.sv,../tb_*.sv | ForEach-Object FullName
    vlog -work work @files
    if($LASTEXITCODE){throw 'vlog failed'}
    foreach($test in $Tests){
        $top=$test
        $extra=@()
        if($test -eq 'tb_compact'){$top='tb_video'; $extra=@('+BYTE_MODE')}
        vsim -batch -t 1ps -l "$test.log" -L altera_mf_ver -L altera_ver -L cycloneive_ver "work.$top" @extra -do 'onerror {quit -code 1}; run -all; quit -f'
        if($LASTEXITCODE -or !(Select-String -Path "$test.log" -Pattern '^# PASS ') -or
           (Select-String -Path "$test.log" -Pattern 'Fatal:|^# FAIL|^# \*\* Error:')){throw "$test failed"}
    }
} finally { Pop-Location }

