# Converts assets\cover.png and assets\tabard.png into textures the game can load (WoW does not read
# PNG addon files here): uncompressed 32-bit TGA (keeps transparency) with power-of-two sides.
# Run again only when a picture changes.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path $PSScriptRoot -Parent

function New-Canvas($size) {
    $bitmap = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    return $bitmap, $graphics
}

function Save-Tga($bitmap, $name) {
    $size = $bitmap.Width
    $data = $bitmap.LockBits((New-Object System.Drawing.Rectangle 0, 0, $size, $size),
        [System.Drawing.Imaging.ImageLockMode]::ReadOnly, $bitmap.PixelFormat)
    $pixels = New-Object byte[] ($data.Stride * $size)
    [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)
    $bitmap.UnlockBits($data)

    $header = New-Object byte[] 18
    $header[2] = 2
    $header[12] = $size -band 0xFF
    $header[13] = $size -shr 8
    $header[14] = $size -band 0xFF
    $header[15] = $size -shr 8
    $header[16] = 32
    $header[17] = 8 # alpha bits

    $target = Join-Path $root "Joby\Art\$name"
    New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
    $stream = [System.IO.File]::Create($target)
    $stream.Write($header, 0, $header.Length)
    # TGA rows go from bottom to top.
    for ($row = $size - 1; $row -ge 0; $row--) {
        $stream.Write($pixels, $row * $data.Stride, $size * 4)
    }
    $stream.Dispose()
    Write-Output "Created $target"
}

$source = [System.Drawing.Image]::FromFile((Join-Path $root 'assets\cover.png'))
$bitmap, $graphics = New-Canvas 512
$graphics.DrawImage($source, 0, 0, 512, 512)
Save-Tga $bitmap 'Cover.tga'
$graphics.Dispose()
$bitmap.Dispose()
$source.Dispose()

# The guild standard: the tabard picture cut as a banner hanging from a golden pole.
$source = [System.Drawing.Image]::FromFile((Join-Path $root 'assets\tabard.png'))
$bitmap, $graphics = New-Canvas 128
$cloth = [System.Drawing.Point[]]@(
    (New-Object System.Drawing.Point 20, 16), (New-Object System.Drawing.Point 108, 16),
    (New-Object System.Drawing.Point 108, 104), (New-Object System.Drawing.Point 64, 125),
    (New-Object System.Drawing.Point 20, 104))
$shape = New-Object System.Drawing.Drawing2D.GraphicsPath
$shape.AddPolygon($cloth)
$graphics.SetClip($shape)
$graphics.Clear([System.Drawing.Color]::FromArgb(255, 14, 30, 96))
$graphics.DrawImage($source, (New-Object System.Drawing.Rectangle 20, 16, 88, 98),
    (New-Object System.Drawing.Rectangle 8, 3, 94, 102), [System.Drawing.GraphicsUnit]::Pixel)
$graphics.ResetClip()

$gold = [System.Drawing.Color]::FromArgb(255, 232, 184, 62)
$shadow = [System.Drawing.Color]::FromArgb(255, 90, 60, 14)
$graphics.DrawPolygon((New-Object System.Drawing.Pen $shadow, 7), $cloth)
$graphics.DrawPolygon((New-Object System.Drawing.Pen $gold, 4), $cloth)
$graphics.FillRectangle((New-Object System.Drawing.SolidBrush $shadow), 10, 8, 108, 12)
$graphics.FillRectangle((New-Object System.Drawing.SolidBrush $gold), 10, 10, 108, 7)
foreach ($x in 3, 109) {
    $graphics.FillEllipse((New-Object System.Drawing.SolidBrush $shadow), $x, 6, 16, 16)
    $graphics.FillEllipse((New-Object System.Drawing.SolidBrush $gold), ($x + 2), 8, 12, 12)
}
Save-Tga $bitmap 'Standard.tga'
$graphics.Dispose()
$bitmap.Dispose()
$source.Dispose()
