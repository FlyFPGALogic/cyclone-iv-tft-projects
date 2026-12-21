@echo off
setlocal
cd /d "%~dp0quartus_prj"
if errorlevel 1 goto fail
set "PATH=D:\quartus\quartus\bin64;%PATH%"
quartus_sh --flow compile phone
if errorlevel 1 goto fail
echo SOF generated. No hardware was programmed.
pause
exit /b 0
:fail
echo Build failed. Review Quartus messages before loading.
pause
exit /b 1

