@echo off
setlocal
cd /d "%~dp0"
if errorlevel 1 goto fail
set "PATH=D:\quartus\quartus\bin64;%PATH%"
if not exist "keyboard\TankKeys.exe" goto fail
quartus_pgm.exe -c "USB-Blaster [USB-1]" -m JTAG -o "p;quartus_prj/output_files/neon_tank.sof@1"
if errorlevel 1 goto fail
keyboard\TankKeys.exe
if errorlevel 1 goto fail
exit /b 0
:fail
echo Close any other TankKeys or Programmer session and check USB-Blaster power.
pause
exit /b 1
