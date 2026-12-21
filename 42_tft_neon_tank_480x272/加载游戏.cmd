@echo off
setlocal
cd /d "%~dp0quartus_prj\output_files"
if errorlevel 1 goto fail
set "PGM=D:\quartus\quartus\bin64\quartus_pgm.exe"
if not exist "%PGM%" set "PGM=quartus_pgm.exe"
if not exist "neon_tank.sof" goto fail
"%PGM%" -c "USB-Blaster [USB-1]" -m JTAG -o "p;neon_tank.sof@1"
if errorlevel 1 goto fail
echo Neon Tank loaded into FPGA RAM. Flash and TF card unchanged.
exit /b 0
:fail
echo Check board power, USB-Blaster and Quartus. Load neon_tank.sof manually if needed.
pause
exit /b 1
