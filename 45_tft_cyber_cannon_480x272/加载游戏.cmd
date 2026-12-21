@echo off
setlocal
cd /d "%~dp0quartus_prj\output_files"
if errorlevel 1 goto fail
set "PGM=D:\quartus\quartus\bin64\quartus_pgm.exe"
if not exist "%PGM%" set "PGM=quartus_pgm.exe"
if not exist "cyber_cannon.sof" goto fail
"%PGM%" -c 1 -m JTAG -o "p;cyber_cannon.sof@1"
if errorlevel 1 goto fail
echo.
echo [OK] CYBER CANNON loaded into FPGA RAM. Flash unchanged.
pause
exit /b 0
:fail
echo.
echo [ERROR] Check board power, USB-Blaster connection, and cyber_cannon.sof.
"%PGM%" -l
pause
exit /b 1
