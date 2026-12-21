@echo off
setlocal
cd /d "%~dp0quartus_prj"
if errorlevel 1 goto fail
set "PATH=D:\quartus\quartus\bin64;%PATH%"
quartus_sh --flow compile cyber_cannon
if errorlevel 1 goto fail
cd output_files
if errorlevel 1 goto fail
quartus_cpf -c -d EPCS16 -s EP4CE10 cyber_cannon.sof cyber_cannon_epcs16.jic
if errorlevel 1 goto fail
echo.
echo [OK] cyber_cannon.sof and cyber_cannon_epcs16.jic generated successfully!
pause
exit /b 0
:fail
echo.
echo [ERROR] Build failed. Check Quartus messages above.
pause
exit /b 1
