@echo off
setlocal
cd /d "%~dp0"
"%windir%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /codepage:65001 /target:exe /out:BirdKeys.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll BirdKeys.cs
if errorlevel 1 pause
