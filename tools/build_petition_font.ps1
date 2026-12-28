# Rasterize Liberation Serif 2.1.5 as a fixed grid with proportional advances.
param([Parameter(Mandatory)][string]$FontFile)
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot
$fonts = [Drawing.Text.PrivateFontCollection]::new()
$fonts.AddFontFile((Resolve-Path $FontFile).Path)
$face = [Drawing.Font]::new($fonts.Families[0],48,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
$bitmap = [Drawing.Bitmap]::new(1024,512)
$canvas = [Drawing.Graphics]::FromImage($bitmap)
$canvas.TextRenderingHint = [Drawing.Text.TextRenderingHint]::AntiAlias
$format = [Drawing.StringFormat]::GenericTypographic
$format.FormatFlags = $format.FormatFlags -bor [Drawing.StringFormatFlags]::MeasureTrailingSpaces
$widths = foreach ($i in 0..94) {
    $text = [string][char](32+$i)
    $width = $canvas.MeasureString($text,$face,128,$format).Width
    $x = ($i%16)*64 + (64-$width)/2
    $y = [Math]::Floor($i/16)*64 + 5
    $canvas.TranslateTransform(($i%16)*64+32,[Math]::Floor($i/16)*64+32)
    $canvas.RotateTransform(-14)
    $canvas.DrawString($text,$face,[Drawing.Brushes]::Black,(-$width/2),-27,$format)
    $canvas.ResetTransform()
    [int][Math]::Round($width*10)
}
$canvas.Dispose()
$bitmap.RotateFlip([Drawing.RotateFlipType]::RotateNoneFlipY)
$bits=$bitmap.LockBits([Drawing.Rectangle]::new(0,0,1024,512),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
$bytes=[byte[]]::new(18+1024*512*4)
$bytes[2]=2
$bytes[13]=4
$bytes[15]=2
$bytes[16]=32
$bytes[17]=8
[Runtime.InteropServices.Marshal]::Copy($bits.Scan0,$bytes,18,$bytes.Length-18)
$bitmap.UnlockBits($bits)
$bitmap.Dispose()
$face.Dispose()
$fonts.Dispose()
[IO.File]::WriteAllBytes("$root\Textures\APPetitionInk.tga",$bytes)
# The second texture is a UV mask for the body of the stock clipboard.
$mask=[byte[]]::new(18+256*256*4)
[Array]::Copy($bytes,$mask,18)
$mask[13]=1
$mask[15]=1
foreach ($y in 67..100) {
    foreach ($x in 7..120) {
        $i = 18 + ((255-$y)*256+$x)*4
        $mask[$i]=158
        $mask[$i+1]=159
        $mask[$i+2]=140
        if ($x -ge 12 -and $x -le 115 -and $y -ge 71 -and $y -le 95) { $mask[$i+3]=255 }
    }
}
[IO.File]::WriteAllBytes("$root\Textures\APPetitionMask.tga",$mask)
foreach ($i in 0..94) { "    Advance($i)=$($widths[$i])" }


