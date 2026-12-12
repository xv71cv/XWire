param(
    [string]$LogoPng = "$PSScriptRoot\xwire-logo.png",
    [string]$OutPath = "$PSScriptRoot\XWire.ico"
)

Add-Type -AssemblyName System.Drawing

if (-not (Test-Path $LogoPng)) {
    throw "Logo PNG not found: $LogoPng"
}

$srcImg = [System.Drawing.Image]::FromFile($LogoPng)

function New-RoundedIconBitmap([int]$size) {
    $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)

    $radius = [int][Math]::Max(2, [int]($size * 0.18))
    $d = $radius * 2
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddArc(0, 0, $d, $d, 180, 90)
    $path.AddArc($size - $d, 0, $d, $d, 270, 90)
    $path.AddArc($size - $d, $size - $d, $d, $d, 0, 90)
    $path.AddArc(0, $size - $d, $d, $d, 90, 90)
    $path.CloseFigure()

    $g.SetClip($path)
    $g.DrawImage($srcImg, 0, 0, $size, $size)
    $g.ResetClip()

    $path.Dispose()
    $g.Dispose()
    return $bmp
}

function ConvertTo-IcoDib([System.Drawing.Bitmap]$bmp) {
    $w = $bmp.Width
    $h = $bmp.Height
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)

    # BITMAPINFOHEADER (40 bytes) — height is 2*h for XOR + AND masks
    $bw.Write([uint32]40)
    $bw.Write([int32]$w)
    $bw.Write([int32]($h * 2))
    $bw.Write([uint16]1)
    $bw.Write([uint16]32)
    $bw.Write([uint32]0)
    $bw.Write([uint32]($w * $h * 4))
    $bw.Write([int32]0)
    $bw.Write([int32]0)
    $bw.Write([uint32]0)
    $bw.Write([uint32]0)

    # Bottom-up BGRA pixels
    for ($y = $h - 1; $y -ge 0; $y--) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $bmp.GetPixel($x, $y)
            $bw.Write([byte]$c.B)
            $bw.Write([byte]$c.G)
            $bw.Write([byte]$c.R)
            $bw.Write([byte]$c.A)
        }
    }

    # AND mask (1bpp, row padded to 4 bytes)
    $andStride = [int](([Math]::Floor(($w + 31) / 32)) * 4)
    $andMask = New-Object byte[] ($andStride * $h)
    $bw.Write($andMask)
    $bw.Flush()
    $bytes = $ms.ToArray()
    $bw.Close()
    $ms.Dispose()
    return $bytes
}

# Standard Windows ICO spec: 16/24/32/48/64 as 32-bit DIB BMP + 256 as PNG
$sizes = @(16, 24, 32, 48, 64, 256)
$entries = New-Object System.Collections.Generic.List[byte[]]

foreach ($s in $sizes) {
    $b = New-RoundedIconBitmap $s
    if ($s -ge 256) {
        $ms = New-Object System.IO.MemoryStream
        $b.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $entries.Add($ms.ToArray())
        $ms.Dispose()
    } else {
        $entries.Add((ConvertTo-IcoDib $b))
    }
    $b.Dispose()
}

$srcImg.Dispose()

$outDir = Split-Path -Parent $OutPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }

$fs = [System.IO.File]::Open($OutPath, [System.IO.FileMode]::Create)
$bw = New-Object System.IO.BinaryWriter($fs)

$bw.Write([uint16]0)
$bw.Write([uint16]1)
$bw.Write([uint16]$sizes.Count)

$offset = 6 + (16 * $sizes.Count)
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $sz = $sizes[$i]
    $data = $entries[$i]
    $dimByte = if ($sz -ge 256) { [byte]0 } else { [byte]$sz }
    $bw.Write($dimByte)
    $bw.Write($dimByte)
    $bw.Write([byte]0)
    $bw.Write([byte]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]32)
    $bw.Write([uint32]$data.Length)
    $bw.Write([uint32]$offset)
    $offset += $data.Length
}

foreach ($data in $entries) {
    $bw.Write($data)
}

$bw.Close()
$fs.Close()
Write-Output "Generated Windows-spec multi-res ICO (DIB + PNG): $OutPath"
