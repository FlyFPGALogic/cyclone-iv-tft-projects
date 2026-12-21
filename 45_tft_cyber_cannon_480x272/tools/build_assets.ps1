$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $root 'quartus_prj'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

# 16-color Cyberpunk Palette (RGB888 hex)
$paletteHex = @(
    '040814', # 0: Deep Void / Transparent
    '091326', # 1: Cyber Deck Base
    '102442', # 2: Deck Grid / Panel
    '1a3d66', # 3: Tech Metal Bevel
    '2e6e9e', # 4: Steel Blue Midtone
    '7dc8e8', # 5: Ice Hologram Cyan
    'f0ffff', # 6: Plasma White
    '00f5e9', # 7: Neon Electric Cyan
    '0099aa', # 8: Deep Teal Cyber Trim
    '2bff88', # 9: Neon Emerald (Positive Gate / HP)
    'ff2e5b', # 10: Neon Crimson (Enemy / Danger)
    'ff8fa3', # 11: Hot Plasma Pink
    '8a1238', # 12: Dark Crimson Armor
    'ffd046', # 13: Cyber Gold (Boss / Hyper / Score)
    'ff6e27', # 14: Plasma Orange (Heavy / Explosion)
    '8a3ffc'  # 15: Cyber Violet (Boss Trim / Shield)
)

$paletteRgb = @()
$palette565 = New-Object System.Collections.Generic.List[string]
foreach ($hex in $paletteHex) {
    $r = [Convert]::ToInt32($hex.Substring(0,2), 16)
    $g = [Convert]::ToInt32($hex.Substring(2,2), 16)
    $b = [Convert]::ToInt32($hex.Substring(4,2), 16)
    $paletteRgb += [System.Drawing.Color]::FromArgb($r, $g, $b)
    $rgb565 = (($r -shr 3) -shl 11) -bor (($g -shr 2) -shl 5) -bor ($b -shr 3)
    $palette565.Add(('{0:x4}' -f $rgb565))
}
[System.IO.File]::WriteAllLines((Join-Path $outDir 'palette.mem'), $palette565)

function Parse-Tile {
    param([string[]]$rows)
    if ($rows.Count -ne 16) { throw "Tile must have 16 rows, got $($rows.Count)" }
    $arr = New-Object byte[] 256
    for ($y = 0; $y -lt 16; $y++) {
        $line = $rows[$y]
        if ($line.Length -ne 16) { throw "Row $y must be 16 chars, got $($line.Length) ($line)" }
        for ($x = 0; $x -lt 16; $x++) {
            $ch = $line[$x]
            if ($ch -eq '.' -or $ch -eq ' ') { $val = 0 }
            else { $val = [Convert]::ToInt32($ch.ToString(), 16) }
            $arr[$y * 16 + $x] = [byte]$val
        }
    }
    return ,$arr
}

function Add-Sprite32 {
    param([System.Collections.Generic.List[byte[]]]$list, [string[]]$rows32)
    if ($rows32.Count -ne 32) { throw "32x32 sprite must have 32 rows, got $($rows32.Count)" }
    $tl = @(); $tr = @(); $bl = @(); $br = @()
    for ($y = 0; $y -lt 16; $y++) {
        if ($rows32[$y].Length -ne 32) { throw "Row $y len $($rows32[$y].Length)" }
        if ($rows32[$y+16].Length -ne 32) { throw "Row $($y+16) len $($rows32[$y+16].Length)" }
        $tl += $rows32[$y].Substring(0, 16)
        $tr += $rows32[$y].Substring(16, 16)
        $bl += $rows32[$y+16].Substring(0, 16)
        $br += $rows32[$y+16].Substring(16, 16)
    }
    $list.Add((Parse-Tile $tl))
    $list.Add((Parse-Tile $tr))
    $list.Add((Parse-Tile $bl))
    $list.Add((Parse-Tile $br))
}

$tiles = New-Object System.Collections.Generic.List[byte[]]

# ============================================================================
# Tiles 0..3: Player 32x32 Heavy Cyber Railgun Turret (Frame 0)
# Twin magnetic railguns, armored cockpit, glowing cyan plasma core, wing pods, ion jets
# ============================================================================
Add-Sprite32 $tiles @(
    '.........66..........66.........',
    '........7667........7667........',
    '........8778........8778........',
    '........4764........4674........',
    '........3873........3783........',
    '.......347643..77..346743.......',
    '.......348743.7667.347843.......',
    '.......345743476674347543.......',
    '......34548445777754484543......',
    '.....3454344556666554434543.....',
    '....345433457667766754334543....',
    '...34543345767766776754334543...',
    '..3474334457766666677544334743..',
    '..3764345447667777667445434673..',
    '.34874345447677ff77674454347843.',
    '.34454344345776ff67754344345443.',
    '.334543443345776677543344345433.',
    '.334543433344577775443334345433.',
    '..3454343344445555444433434543..',
    '..3484333445544444455443334843..',
    '...34433445775444457754433443...',
    '....333445477443344774544333....',
    '.....3344434433..3344344433.....',
    '......33333333....33333333......',
    '.......334433......334433.......',
    '........3883........3883........',
    '........7667........7667........',
    '........7667........7667........',
    '.........77..........77.........',
    '.........7............7.........',
    '................................',
    '................................'
)

# ============================================================================
# Tiles 4..7: Player 32x32 Heavy Cyber Railgun Turret (Frame 1 - Overcharge & Thruster Pulse)
# ============================================================================
Add-Sprite32 $tiles @(
    '........7667........7667........',
    '........6666........6666........',
    '........7667........7667........',
    '........4764........4674........',
    '........3763........3673........',
    '.......346643..66..346643.......',
    '.......347643.6776.346743.......',
    '.......345743476674347543.......',
    '......34548445766754484543......',
    '.....3454344556666554434543.....',
    '....345433457666666754334543....',
    '...34543345767766776754334543...',
    '..3474334457766666677544334743..',
    '..3764345447666666667445434673..',
    '.348743454476776677674454347843.',
    '.344543443457767767754344345443.',
    '.334543443345776677543344345433.',
    '.334543433344577775443334345433.',
    '..3454343344445555444433434543..',
    '..3484333445544444455443334843..',
    '...34433445775444457754433443...',
    '....333445477443344774544333....',
    '.....3344434433..3344344433.....',
    '......33333333....33333333......',
    '.......334433......334433.......',
    '........3773........3773........',
    '.......776677......776677.......',
    '........7667........7667........',
    '........8778........8778........',
    '.........77..........77.........',
    '.........6............6.........',
    '................................'
)

# ============================================================================
# Tiles 8..9: Upgraded Player Wingman Cyber Interceptor Drone (Frame 0 & 1)
# ============================================================================
$tiles.Add((Parse-Tile @(
    '......6..6......',
    '......7..7......',
    '.....47..74.....',
    '.....347743.....',
    '....34566543....',
    '...3457667543...',
    '..348577775843..',
    '..344576675443..',
    '.33444577544433.',
    '.33.34455443.33.',
    '....33444433....',
    '.....33..33.....',
    '......7..7......',
    '......6..6......',
    '................',
    '................'
)))
$tiles.Add((Parse-Tile @(
    '......6..6......',
    '......6..6......',
    '.....47..74.....',
    '.....346643.....',
    '....34566543....',
    '...3457667543...',
    '..348577775843..',
    '..344576675443..',
    '.33444577544433.',
    '.33.34455443.33.',
    '....33444433....',
    '.....33..33.....',
    '.....76..67.....',
    '......7..7......',
    '......6..6......',
    '................'
)))

# ============================================================================
# Tiles 10..11: Upgraded Enemy Cyber Swarm Drone (Crimson Armored Mech-Bug)
# ============================================================================
$tiles.Add((Parse-Tile @(
    '....ccc..ccc....',
    '...caffccffac...',
    '..caaaaaaaaaac..',
    '.caabbbccbbbaac.',
    '.caa6daccad6aac.',
    '.caad6acca6daac.',
    '..caaaaaaaaaac..',
    '..cccaaaaaaccc..',
    '.cc.ccaaaacc.cc.',
    'ca...caaaac...ac',
    'a....ccaacc....a',
    '.....ca..ac.....',
    '....ca....ac....',
    '....b......b....',
    '................',
    '................'
)))
$tiles.Add((Parse-Tile @(
    '....ccc..ccc....',
    '...caffccffac...',
    '..caaaaaaaaaac..',
    '.caabbbccbbbaac.',
    '.caa6daccad6aac.',
    '.caad6acca6daac.',
    '..caaaaaaaaaac..',
    '.ccc.aaaaaa.ccc.',
    'ca...caaaac...ac',
    'b....caaaac....b',
    '....cca..acc....',
    '....ca....ac....',
    '.....ca..ac.....',
    '......b..b......',
    '................',
    '................'
)))

# ============================================================================
# Tiles 12..13: Upgraded Enemy Heavy Siege Juggernaut (Orange/Crimson Armored Titan)
# ============================================================================
$tiles.Add((Parse-Tile @(
    '.cccc......cccc.',
    'ceeeec....ceeeec',
    'cedeecccccceddec',
    'ceeeeaaaaaaeeeec',
    'ceeeabbbbbbaeeec',
    '.ceead6666daeec.',
    '.ceea6dddd6aeec.',
    '.ceead6666daeec.',
    '.ccceaaaaaaeccc.',
    'ceec.caaaac.ceec',
    'ceec.caaaac.ceec',
    'c.cc..caac..cc.c',
    '......c..c......',
    '.....ee..ee.....',
    '.....cc..cc.....',
    '................'
)))
$tiles.Add((Parse-Tile @(
    '.cccc......cccc.',
    'ceeeec....ceeeec',
    'cedeecccccceddec',
    'ceeeeaaaaaaeeeec',
    'ceeeabbbbbbaeeec',
    '.ceead6666daeec.',
    '.ceea666666aeec.',
    '.ceead6666daeec.',
    '.ccceaaaaaaeccc.',
    'ceec.caaaac.ceec',
    'ceec.caaaac.ceec',
    'c.cc..caac..cc.c',
    '.....cc..cc.....',
    '....ee....ee....',
    '....cc....cc....',
    '................'
)))

# ============================================================================
# Tiles 14..15: Upgraded Enemy Cyber Wasp Interceptor (Violet/Crimson Swept-Wing)
# ============================================================================
$tiles.Add((Parse-Tile @(
    'f..............f',
    'ff............ff',
    '.ff..........ff.',
    '..fa..cccc..af..',
    '..ffacaaaacaaf..',
    '...ffabbbbaff...',
    '...ffc6aa6cff...',
    '....fcaaaacf....',
    '.....cbddbc.....',
    '.....caaaac.....',
    '......cbbc......',
    '......caac......',
    '.......66.......',
    '.......aa.......',
    '.......b........',
    '................'
)))
$tiles.Add((Parse-Tile @(
    '................',
    'ff............ff',
    '.fff........fff.',
    '..ffa.cccc.aff..',
    '..fffcaaaacfff..',
    '...ffabbbbaff...',
    '...ffc6aa6cff...',
    '....fcaaaacf....',
    '.....cbddbc.....',
    '.....caaaac.....',
    '......c66c......',
    '......cbbc......',
    '.......aa.......',
    '.......66.......',
    '.......b........',
    '................'
)))

# ============================================================================
# Tiles 16..19: Upgraded 32x32 Boss Dreadnought Titan (Frame 0)
# ============================================================================
Add-Sprite32 $tiles @(
    '.....cccccc..........cccccc.....',
    '...ccffffffcc......ccffffffcc...',
    '..cffffffffffccccccffffffffffc..',
    '.cffffccccfffaaaaaafffccccffffc.',
    '.cffccbbbbccaaaaaaaaaccbbbbccffc',
    'cffcbbbbbbbcaaaaaaaaacbbbbbbbcff',
    'cffcbbcccccaaaaaaaaaaacccccbbcff',
    'cffcccccccccaaaaaaaaacccccccccff',
    'ccffaaaaaaaaaddddddaaaaaaaaaaffc',
    '.ccffaaaaaadd666666ddaaaaaaffcc.',
    '.ccffaaaaad666dddd666daaaaaffcc.',
    'cfffcaaaad66ddffffdd66daaaacfffc',
    'cfffcaaaad66df6666fd66daaaacfffc',
    'cfffcaaaad66df6dd6fd66daaaacfffc',
    'cfffcaaaad66df6666fd66daaaacfffc',
    'cfffcaaaad66ddffffdd66daaaacfffc',
    '.ccffaaaaad666dddd666daaaaaffcc.',
    '.ccffaaaaaadd666666ddaaaaaaffcc.',
    '..cffaaaaaaaaaddddddaaaaaaaaaffc',
    '.cfffccaaaaaaaaaaaaaaaaaaaaccfff',
    'cfffffcc.ccaaaaaaaaaaaacc.ccffff',
    'cfffffc..ccaaaaaaaaaaaacc..cffff',
    'cfffac...cc.cceeaaeecc.cc...caff',
    'cffac....c..cce6666ecc..c....caf',
    'cfac.........ce6dd6ec.........ca',
    'caa..........cceeeecc..........a',
    '.aa...........cc..cc...........a',
    '.b6...........aa..aa...........6',
    '.66...........66..66...........6',
    '..a...........bb..bb...........a',
    '................................',
    '................................'
)

# ============================================================================
# Tiles 20..23: Upgraded 32x32 Boss Dreadnought Titan (Frame 1 - Core Overdrive)
# ============================================================================
Add-Sprite32 $tiles @(
    '.....cccccc..........cccccc.....',
    '...ccffffffcc......ccffffffcc...',
    '..cffffffffffccccccffffffffffc..',
    '.cffffccccfffaaaaaafffccccffffc.',
    '.cffccbbbbccaaaaaaaaaccbbbbccffc',
    'cffcbbbbbbbcaaaaaaaaacbbbbbbbcff',
    'cffcbbcccccaaaaaaaaaaacccccbbcff',
    'cffcccccccccaaaaaaaaacccccccccff',
    'ccffaaaaaaaaaddddddaaaaaaaaaaffc',
    '.ccffaaaaaadd666666ddaaaaaaffcc.',
    '.ccffaaaaad6666666666daaaaaffcc.',
    'cfffcaaaad66dd6666dd66daaaacfffc',
    'cfffcaaaad66d666666666daaaacfffc',
    'cfffcaaaad66d66dd66666daaaacfffc',
    'cfffcaaaad66d666666666daaaacfffc',
    'cfffcaaaad66dd6666dd66daaaacfffc',
    '.ccffaaaaad6666666666daaaaaffcc.',
    '.ccffaaaaaadd666666ddaaaaaaffcc.',
    '..cffaaaaaaaaaddddddaaaaaaaaaffc',
    '.cfffccaaaaaaaaaaaaaaaaaaaaccfff',
    'cfffffcc.ccaaaaaaaaaaaacc.ccffff',
    'cfffffc..ccaaaaaaaaaaaacc..cffff',
    'cfffac...cc.cceeaaeecc.cc...caff',
    'cffac....c..cce6666ecc..c....caf',
    'cfac.........ce6666ec.........ca',
    'caa..........cceeeecc..........a',
    '.aa...........cc..cc...........a',
    '.66...........66..66...........6',
    '.bb...........aa..aa...........b',
    '..a...........66..66...........a',
    '................................',
    '................................'
)

# ============================================================================
# Tiles 24..26: Plasma Explosion Sequence (3 frames)
# ============================================================================
$tiles.Add((Parse-Tile @(
    '.......6........',
    '......6d6.......',
    '..e...ddd...e...',
    '...ed.666.de....',
    '....d66666d.....',
    '...d6666666d....',
    '.6d666666666d6..',
    '6dd666666666dd6.',
    '.6d666666666d6..',
    '...d6666666d....',
    '....d66666d.....',
    '...ed.666.de....',
    '..e...ddd...e...',
    '......6d6.......',
    '.......6........',
    '................'
)))
$tiles.Add((Parse-Tile @(
    '.....ee..ee.....',
    '...eeeddddeee...',
    '..eedd6666ddee..',
    '.eed66....66dee.',
    '.ed6..7..7..6de.',
    'eed6.76..67.6dee',
    'ed6..6....6..6de',
    'ed6..........6de',
    'ed6..6....6..6de',
    'eed6.76..67.6dee',
    '.ed6..7..7..6de.',
    '.eed66....66dee.',
    '..eedd6666ddee..',
    '...eeeddddeee...',
    '.....ee..ee.....',
    '................'
)))
$tiles.Add((Parse-Tile @(
    '...a........a...',
    '.....e....e.....',
    '.a....d..d....a.',
    '..e..........e..',
    '....7......7....',
    '.e............e.',
    '..d..........d..',
    '................',
    '..d..........d..',
    '.e............e.',
    '....7......7....',
    '..e..........e..',
    '.a....d..d....a.',
    '.....e....e.....',
    '...a........a...',
    '................'
)))

# ============================================================================
# Tiles 27..30: HUD Icons (Arc, Shield, Boss Skull, Power Core)
# ============================================================================
$tiles.Add((Parse-Tile @(
    '........777.....',
    '.......7667.....',
    '......7667......',
    '.....7667.......',
    '....7667........',
    '...766777777....',
    '...766666667....',
    '....7777667.....',
    '.......7667.....',
    '......7667......',
    '.....7667.......',
    '....7667........',
    '...7667.........',
    '...777..........',
    '................',
    '................'
)))
$tiles.Add((Parse-Tile @(
    '................',
    '.....777777.....',
    '...7766666677...',
    '..766777777667..',
    '..767887788767..',
    '..767876678767..',
    '..767876678767..',
    '..767887788767..',
    '...7678888767...',
    '...7677887767...',
    '....76777767....',
    '.....767767.....',
    '......7667......',
    '.......77.......',
    '................',
    '................'
)))
$tiles.Add((Parse-Tile @(
    '................',
    '....aaaaaaaa....',
    '..aabbbbbbbbaa..',
    '.aab66666666baa.',
    '.ab6666666666ba.',
    '.ab66cc66cc66ba.',
    '.ab66dc66cd66ba.',
    '.ab6666666666ba.',
    '..ab666cc666ba..',
    '..aab666666baa..',
    '...ab6c6c6cba...',
    '...aab6c6cbaa...',
    '....aaaaaaaa....',
    '................',
    '................',
    '................'
)))
$tiles.Add((Parse-Tile @(
    '................',
    '.......99.......',
    '......9669......',
    '.....969969.....',
    '....96966969....',
    '...9696666969...',
    '..969666666969..',
    '..969666666969..',
    '...9696666969...',
    '....96966969....',
    '.....969969.....',
    '......9669......',
    '.......99.......',
    '................',
    '................',
    '................'
)))

# Tile 31: Twin Railgun Muzzle Flash Flare (16x16 centered)
$tiles.Add((Parse-Tile @(
    '................',
    '.......7........',
    '......767.......',
    '.....76667......',
    '....7666667.....',
    '...766666667....',
    '....7666667.....',
    '.....76667......',
    '......767.......',
    '.......7........',
    '................',
    '................',
    '................',
    '................',
    '................',
    '................'
)))

if ($tiles.Count -ne 32) { throw "Expected 32 tiles, got $($tiles.Count)" }

$spriteLines = New-Object System.Collections.Generic.List[string]
foreach ($t in $tiles) {
    foreach ($b in $t) {
        $spriteLines.Add(('{0:x}' -f $b))
    }
}
[System.IO.File]::WriteAllLines((Join-Path $outDir 'sprites.mem'), $spriteLines)

# ============================================================================
# 2. Bold Crisp 8x8 Sci-Fi Font ROM (64 chars x 8 rows x 8 cols = 4096 bits)
# ============================================================================
$glyphs = @{
    0  = @('00','00','00','00','00','00','00','00') # Space
    1  = @('3C','66','6E','76','66','66','3C','00') # 0
    2  = @('18','38','18','18','18','18','7E','00') # 1
    3  = @('3C','66','06','1C','30','60','7E','00') # 2
    4  = @('3C','66','06','1C','06','66','3C','00') # 3
    5  = @('0C','1C','3C','6C','7E','0C','0C','00') # 4
    6  = @('7E','60','7C','06','06','66','3C','00') # 5
    7  = @('3C','60','7C','66','66','66','3C','00') # 6
    8  = @('7E','66','0C','18','18','18','18','00') # 7
    9  = @('3C','66','66','3C','66','66','3C','00') # 8
    10 = @('3C','66','66','3E','06','0C','38','00') # 9
    11 = @('18','3C','66','66','7E','66','66','00') # A
    12 = @('7C','66','66','7C','66','66','7C','00') # B
    13 = @('3C','66','60','60','60','66','3C','00') # C
    14 = @('78','6C','66','66','66','6C','78','00') # D
    15 = @('7E','60','60','78','60','60','7E','00') # E
    16 = @('7E','60','60','78','60','60','60','00') # F
    17 = @('3C','66','60','6E','66','66','3E','00') # G
    18 = @('66','66','66','7E','66','66','66','00') # H
    19 = @('3C','18','18','18','18','18','3C','00') # I
    20 = @('1E','0C','0C','0C','6C','6C','38','00') # J
    21 = @('66','6C','78','70','78','6C','66','00') # K
    22 = @('60','60','60','60','60','60','7E','00') # L
    23 = @('63','77','7F','6B','63','63','63','00') # M
    24 = @('66','76','7E','7E','6E','66','66','00') # N
    25 = @('3C','66','66','66','66','66','3C','00') # O
    26 = @('7C','66','66','7C','60','60','60','00') # P
    27 = @('3C','66','66','66','6A','6C','36','00') # Q
    28 = @('7C','66','66','7C','6C','66','66','00') # R
    29 = @('3C','66','60','3C','06','66','3C','00') # S
    30 = @('7E','18','18','18','18','18','18','00') # T
    31 = @('66','66','66','66','66','66','3C','00') # U
    32 = @('66','66','66','66','66','3C','18','00') # V
    33 = @('63','63','63','6B','7F','77','63','00') # W
    34 = @('66','66','3C','18','3C','66','66','00') # X
    35 = @('66','66','66','3C','18','18','18','00') # Y
    36 = @('7E','06','0C','18','30','60','7E','00') # Z
    37 = @('00','18','18','7E','18','18','00','00') # +
    38 = @('00','00','00','7E','00','00','00','00') # -
    39 = @('00','66','3C','18','3C','66','00','00') # x
    40 = @('06','0C','18','30','60','C0','00','00') # /
    41 = @('00','18','18','00','18','18','00','00') # :
    42 = @('0C','18','30','60','30','18','0C','00') # <
    43 = @('30','18','0C','06','0C','18','30','00') # >
    44 = @('18','18','18','18','18','00','18','00') # !
    45 = @('62','64','08','10','26','46','00','00') # %
    46 = @('3C','30','30','30','30','30','3C','00') # [
    47 = @('3C','0C','0C','0C','0C','0C','3C','00') # ]
}

$fontLines = New-Object System.Collections.Generic.List[string]
for ($c = 0; $c -lt 64; $c++) {
    $rows = if ($glyphs.ContainsKey($c)) { $glyphs[$c] } else { @('00','00','00','00','00','00','00','00') }
    for ($r = 0; $r -lt 8; $r++) {
        $fontLines.Add($rows[$r].ToLower())
    }
}
[System.IO.File]::WriteAllLines((Join-Path $outDir 'font8.mem'), $fontLines)

# ============================================================================
# 3. 4 Modal Cyberpunk Banners (256x256, 2-bit binary per pixel)
# ============================================================================
$bannerBmp = New-Object System.Drawing.Bitmap(256, 256, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$g = [System.Drawing.Graphics]::FromImage($bannerBmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::SingleBitPerPixelGridFit

$col0 = [System.Drawing.Color]::FromArgb(0, 0, 0)
$col1 = [System.Drawing.Color]::FromArgb(0, 0, 255)
$col2 = [System.Drawing.Color]::FromArgb(0, 255, 0)
$col3 = [System.Drawing.Color]::FromArgb(255, 255, 255)

$b0 = New-Object System.Drawing.SolidBrush($col0)
$b1 = New-Object System.Drawing.SolidBrush($col1)
$b2 = New-Object System.Drawing.SolidBrush($col2)
$b3 = New-Object System.Drawing.SolidBrush($col3)
$p2 = New-Object System.Drawing.Pen($col2, 2)
$p2Thin = New-Object System.Drawing.Pen($col2, 1)

$g.FillRectangle($b0, 0, 0, 256, 256)

$titleFont = New-Object System.Drawing.Font('Impact', 22, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$subFont   = New-Object System.Drawing.Font('Consolas', 12, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$sf = New-Object System.Drawing.StringFormat
$sf.Alignment = [System.Drawing.StringAlignment]::Center
$sf.LineAlignment = [System.Drawing.StringAlignment]::Center

$specs = @(
    @('CYBER CANNON',  'TOUCH SCREEN OR L / R'),
    @('SYSTEM PAUSED', 'TAP SCREEN OR KEY3'),
    @('BASE BREACHED', 'TAP RESTART OR KEY3'),
    @('SECTOR CLEAR!', 'TAP RESTART OR KEY3')
)

for ($k = 0; $k -lt 4; $k++) {
    $y0 = $k * 64
    $pts = [System.Drawing.Point[]]@(
        [System.Drawing.Point]::new(10, $y0 + 2),
        [System.Drawing.Point]::new(253, $y0 + 2),
        [System.Drawing.Point]::new(253, $y0 + 52),
        [System.Drawing.Point]::new(244, $y0 + 61),
        [System.Drawing.Point]::new(2, $y0 + 61),
        [System.Drawing.Point]::new(2, $y0 + 10)
    )
    $g.FillPolygon($b1, $pts)
    $g.DrawPolygon($p2, $pts)

    for ($n = 0; $n -lt 4; $n++) {
        $xL = 10 + $n * 5
        $xR = 228 + $n * 5
        $g.DrawLine($p2Thin, $xL, $y0 + 28, $xL + 4, $y0 + 14)
        $g.DrawLine($p2Thin, $xR, $y0 + 28, $xR + 4, $y0 + 14)
    }

    $rectShadow = [System.Drawing.RectangleF]::new(0, $y0 + 8, 258, 28)
    $rectMain   = [System.Drawing.RectangleF]::new(0, $y0 + 6, 255, 28)
    $g.DrawString($specs[$k][0], $titleFont, $b2, $rectShadow, $sf)
    $g.DrawString($specs[$k][0], $titleFont, $b3, $rectMain, $sf)

    $g.FillRectangle($b2, 32, $y0 + 40, 192, 16)
    $rectSub = [System.Drawing.RectangleF]::new(32, $y0 + 40, 192, 16)
    $g.DrawString($specs[$k][1], $subFont, $b1, $rectSub, $sf)
}
$g.Dispose()

$bannerLines = New-Object System.Collections.Generic.List[string]
for ($y = 0; $y -lt 256; $y++) {
    for ($x = 0; $x -lt 256; $x++) {
        $px = $bannerBmp.GetPixel($x, $y)
        if ($px.R -gt 128) { $v = 3 }
        elseif ($px.G -gt 128) { $v = 2 }
        elseif ($px.B -gt 128) { $v = 1 }
        else { $v = 0 }
        $bannerLines.Add([Convert]::ToString($v, 2).PadLeft(2, '0'))
    }
}
[System.IO.File]::WriteAllLines((Join-Path $outDir 'banners.mem'), $bannerLines)

# Preview sheet showing the 32x32 Player Turret, 32x32 Boss, Wingman, Enemies & FX!
$prev = New-Object System.Drawing.Bitmap(320, 220)
$pg = [System.Drawing.Graphics]::FromImage($prev)
$pg.Clear($paletteRgb[1])

function Draw-Tile2x($idx, $ox, $oy) {
    $t = $tiles[$idx]
    for ($sy = 0; $sy -lt 16; $sy++) {
        for ($sx = 0; $sx -lt 16; $sx++) {
            $ci = $t[$sy * 16 + $sx]
            if ($ci -ne 0) {
                $br = New-Object System.Drawing.SolidBrush($paletteRgb[$ci])
                $pg.FillRectangle($br, $ox + $sx * 2, $oy + $sy * 2, 2, 2)
                $br.Dispose()
            }
        }
    }
}

# Player 32x32 Frame 0 & Frame 1 (scaled 2x -> 64x64 each!)
Draw-Tile2x 0 12 12; Draw-Tile2x 1 44 12; Draw-Tile2x 2 12 44; Draw-Tile2x 3 44 44
Draw-Tile2x 4 86 12; Draw-Tile2x 5 118 12; Draw-Tile2x 6 86 44; Draw-Tile2x 7 118 44
# Boss 32x32 Frame 0 & Frame 1
Draw-Tile2x 16 168 12; Draw-Tile2x 17 200 12; Draw-Tile2x 18 168 44; Draw-Tile2x 19 200 44
Draw-Tile2x 20 242 12; Draw-Tile2x 21 274 12; Draw-Tile2x 22 242 44; Draw-Tile2x 23 274 44
# Small sprites (Wingman, Swarm, Heavy, Wasp, Explosions, Icons)
$smalls = @(8,9,10,11,12,13,14,15, 24,25,26,27,28,29,30,31)
for ($i = 0; $i -lt $smalls.Count; $i++) {
    $gx = ($i % 8) * 38 + 10
    $gy = [Math]::Floor($i / 8) * 44 + 92
    Draw-Tile2x $smalls[$i] $gx $gy
}

$pg.Dispose()
$prev.Save((Join-Path $PSScriptRoot 'assets_preview.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$prev.Dispose()
$bannerBmp.Dispose()
Write-Host "Upgraded 32x32 turret & enemy assets built successfully!"
