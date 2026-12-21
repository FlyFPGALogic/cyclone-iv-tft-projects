$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$simDir = $PSScriptRoot
$resDir = Join-Path $simDir 'results'
$projDir = Split-Path -Parent $simDir

foreach ($name in @('title', 'play', 'boss', 'over')) {
    $hexPath = Join-Path $resDir "$name.hex"
    $lines = [System.IO.File]::ReadAllLines($hexPath) | Where-Object { $_.Trim().Length -gt 0 }
    if ($lines.Count -ne 480 * 272) {
        throw "$name.hex has $($lines.Count) pixels, expected $(480*272)"
    }
    # Create 272x480 portrait image directly (CCW 90 deg: u = pix_y, v = 479 - pix_x)
    $bmp = New-Object System.Drawing.Bitmap(272, 480, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $rect = [System.Drawing.Rectangle]::new(0, 0, 272, 480)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $stride = $data.Stride
    $buf = New-Object byte[] ($stride * 480)

    $idx = 0
    for ($py = 0; $py -lt 272; $py++) {
        $u = $py
        for ($px = 0; $px -lt 480; $px++) {
            $v = 479 - $px
            $val = [Convert]::ToInt32($lines[$idx].Trim(), 16)
            $idx++
            $r = [byte]([Math]::Floor((($val -shr 11) -band 0x1F) * 255 / 31))
            $g = [byte]([Math]::Floor((($val -shr 5)  -band 0x3F) * 255 / 63))
            $b = [byte]([Math]::Floor(($val -band 0x1F) * 255 / 31))
            $off = $v * $stride + $u * 3
            $buf[$off]     = $b
            $buf[$off + 1] = $g
            $buf[$off + 2] = $r
        }
    }
    [System.Runtime.InteropServices.Marshal]::Copy($buf, 0, $data.Scan0, $buf.Length)
    $bmp.UnlockBits($data)
    $outPath = Join-Path $projDir "$name.png"
    $bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "Saved $outPath (272x480)"
}
