# Converts assets\cover.png into the texture the game can load (WoW does not read PNG addon files here).
# Output: uncompressed 32-bit TGA (keeps transparency) with power-of-two sides.
# Run again only when the picture changes.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path $PSScriptRoot -Parent
$size = 512
$source = [System.Drawing.Image]::FromFile((Join-Path $root 'assets\cover.png'))
$bitmap = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$graphics.DrawImage($source, 0, 0, $size, $size)

$data = $bitmap.LockBits((New-Object System.Drawing.Rectangle 0, 0, $size, $size),
    [System.Drawing.Imaging.ImageLockMode]::ReadOnly, $bitmap.PixelFormat)
$pixels = New-Object byte[] ($data.Stride * $size)
[System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)

$header = New-Object byte[] 18
$header[2] = 2
$header[12] = $size -band 0xFF
$header[13] = $size -shr 8
$header[14] = $size -band 0xFF
$header[15] = $size -shr 8
$header[16] = 32
$header[17] = 8 # alpha bits

$target = Join-Path $root 'Joby\Art\Cover.tga'
New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
$stream = [System.IO.File]::Create($target)
$stream.Write($header, 0, $header.Length)
# TGA rows go from bottom to top.
for ($row = $size - 1; $row -ge 0; $row--) {
    $stream.Write($pixels, $row * $data.Stride, $size * 4)
}
$stream.Dispose()
$graphics.Dispose()
$bitmap.Dispose()
$source.Dispose()
Write-Output "Created $target"
