@echo off
setlocal
cd /d "%~dp0"
"%windir%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /codepage:65001 /target:exe /out:TankKeys.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll TankKeys.cs
if errorlevel 1 pause
