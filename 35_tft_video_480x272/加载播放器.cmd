@echo off
setlocal
cd /d "%~dp0"
set "PGM=D:\quartus\quartus\bin64\quartus_pgm.exe"
set "SOF=quartus_prj\output_files_v3\tft_video.sof"
if not exist "%PGM%" goto failed
if not exist "%SOF%" goto failed
"%PGM%" -c "USB-Blaster [USB-1]" -m JTAG -o "p;%SOF%@1"
if errorlevel 1 goto failed
echo Player loaded. Flash and TF card remain unchanged.
exit /b 0
:failed
echo Check power and USB-Blaster. You can also load the SOF with Quartus Programmer.
pause
exit /b 1
