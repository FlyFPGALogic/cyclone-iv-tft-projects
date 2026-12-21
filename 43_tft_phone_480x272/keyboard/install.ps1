$ErrorActionPreference='Stop'
$exe=Join-Path $PSScriptRoot 'GameWatch.exe'
if(!(Test-Path -LiteralPath $exe)){throw 'Missing GameWatch.exe'}
$link=Join-Path (Split-Path -Parent $PSScriptRoot) '启动触屏键盘助手.lnk'
$shell=New-Object -ComObject WScript.Shell
$shortcut=$shell.CreateShortcut($link)
if((Test-Path -LiteralPath $link) -and $shortcut.TargetPath -notin @($exe,(Join-Path $PSScriptRoot 'PhoneKeys.exe'))){throw 'Shortcut name is already used'}
$shortcut.TargetPath=$exe
$shortcut.WorkingDirectory=$PSScriptRoot
$shortcut.Description='Neon Phone USB-Blaster game controller'
$shortcut.Save()
if($shell.CreateShortcut($link).TargetPath -ne $exe){throw 'Shortcut verification failed'}
Write-Output $link


