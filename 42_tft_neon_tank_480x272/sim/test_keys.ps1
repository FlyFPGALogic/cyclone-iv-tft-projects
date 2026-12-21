$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
$type=[Reflection.Assembly]::LoadFile((Resolve-Path "$PSScriptRoot/../keyboard/TankKeys.exe").Path).GetType("TankKeys")
$held=$type.GetField('held',[Reflection.BindingFlags]'Static,NonPublic').GetValue($null)
$mask=$type.GetMethod('Mask',[Reflection.BindingFlags]'Static,NonPublic')
function Assert-KeyMask([int]$expected) {
    if($mask.Invoke($null,@()) -ne $expected) {throw "Wrong key mask for $held"}
}
foreach($key in @('W','Up','D','Right','S','Down','A','Left','Space','Enter','P','Escape')){
    $held.Clear()
    $held.Add([Windows.Forms.Keys]$key)
    Assert-KeyMask (@{W=8;Up=8;D=9;Right=9;S=10;Down=10;A=11;Left=11;Space=16;Enter=32;P=64;Escape=128}[$key])
}
$held.Clear()
$held.Add([Windows.Forms.Keys]::A)
$held.Add([Windows.Forms.Keys]::Space)
$held.Add([Windows.Forms.Keys]::Up)
Assert-KeyMask 24
$held.RemoveAt(2)
Assert-KeyMask 27
$held.Clear()
Assert-KeyMask 0
"PASS keyboard masks"
