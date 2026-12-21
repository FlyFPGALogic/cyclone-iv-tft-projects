@echo off
cd /d "%~dp0"
"%windir%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /codepage:65001 /target:winexe /out:PhoneKeys.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll PhoneKeys.cs
if errorlevel 1 exit /b 1
"%windir%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /codepage:65001 /target:winexe /out:GameWatch.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll GameWatch.cs
