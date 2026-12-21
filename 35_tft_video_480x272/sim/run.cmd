@echo off
setlocal
cd /d "%~dp0"
if not exist work vlib work
vlog -sv +define+SIMULATION ..\rtl\sd_spi.sv ..\rtl\fat_video.sv ..\rtl\status_text.sv ..\rtl\display.sv ..\rtl\playback_monitor.sv ..\rtl\tft_video.sv ..\rtl\tft_ctrl.v tb_video.sv
if errorlevel 1 exit /b 1
vsim -batch -l batch.log -do "run -all; quit -f" work.tb_video
if errorlevel 1 exit /b 1
findstr /C:"PASS SPI" batch.log >nul || exit /b 1
vsim -batch -l byte_mode.log -do "run -all; quit -f" work.tb_video +BYTE_MODE
if errorlevel 1 exit /b 1
findstr /C:"PASS SPI" byte_mode.log >nul || exit /b 1
endlocal
