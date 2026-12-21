@echo off
setlocal
cd /d "%~dp0quartus_prj"
if errorlevel 1 goto fail
set "PATH=D:\quartus\quartus\bin64;%PATH%"
quartus_sh --flow compile flying_bird
if errorlevel 1 goto fail
cd output_files
if errorlevel 1 goto fail
quartus_cpf -c -d EPCS16 -s EP4CE10 flying_bird.sof flying_bird_epcs16.jic
if errorlevel 1 goto fail
echo SOF and JIC generated. No hardware was programmed.
pause
exit /b 0
:fail
echo Build failed. Review Quartus messages before loading.
pause
exit /b 1
