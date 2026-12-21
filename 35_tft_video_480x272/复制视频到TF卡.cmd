@echo off
setlocal
set "runtime=%USERPROFILE%\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe"
if exist "%runtime%" (
    "%runtime%" "%~dp0tools\copy_tf.py"
) else (
    python "%~dp0tools\copy_tf.py"
)
pause
endlocal
