@echo off
setlocal
cd /d "%~dp0"
if errorlevel 1 goto fail
set "PATH=D:\quartus\quartus\bin64;%PATH%"
if not exist "keyboard\BirdKeys.exe" goto fail
quartus_pgm.exe -c "USB-Blaster [USB-1]" -m JTAG -o "p;quartus_prj/output_files/flying_bird.sof@1"
if errorlevel 1 goto fail
keyboard\BirdKeys.exe
if errorlevel 1 goto fail
exit /b 0
:fail
echo Close any other BirdKeys or Programmer session and check USB-Blaster power.
pause
exit /b 1
