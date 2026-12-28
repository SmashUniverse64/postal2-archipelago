# Hand-lettered map texture. Ten 48x64 digit cells sit above a 512x192
# caption. DrawWeekLeft rotates neither tile, so bake in the paper angle.
Add-Type -AssemblyName System.Drawing
$bitmap = [Drawing.Bitmap]::new(512,256)
$g = [Drawing.Graphics]::FromImage($bitmap)
$g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
$pen = [Drawing.Pen]::new([Drawing.Color]::FromArgb(198,20,28),9)
$pen.StartCap = $pen.EndCap = [Drawing.Drawing2D.LineCap]::Round
$pen.LineJoin = [Drawing.Drawing2D.LineJoin]::Round

# Set the marker down firmly, then lift toward the end of each stroke.
function Draw-MarkerStroke([int[]]$coords, [float]$width=9, [float]$tension=0.4) {
    $points = for ($i=0; $i -lt $coords.Length; $i+=2) {
        [Drawing.PointF]::new($coords[$i],$coords[$i+1])
    }
    $path = [Drawing.Drawing2D.GraphicsPath]::new()
    $path.AddCurve([Drawing.PointF[]]$points,$tension)
    $path.Flatten($null,0.25)
    $stroke = $path.PathPoints
    for ($j=1; $j -lt $stroke.Length; $j++) {
        $t = ($j-0.5)/($stroke.Length-1)
        $pen.Width = $width * (0.94 + 0.12*[Math]::Sin(3.8*$t) - 0.14*$t*$t)
        $g.DrawLine($pen,$stroke[$j-1],$stroke[$j])
    }
    $path.Dispose()
}

# Digits lean back like the capitals. Keep the loops open at map scale.
foreach ($i in 0..9) {
    $g.TranslateTransform((24+48*$i),32)
    $g.RotateTransform(-18)
    switch ($i) {
        0 { Draw-MarkerStroke (-5,-18,-12,-11,-11,2,-4,15,6,18,12,10,11,-3,4,-15,-6,-18) 9 0.52 }
        1 { Draw-MarkerStroke (-13,-7,-4,-19,0,-4,6,17) 10 0.18 }
        2 { Draw-MarkerStroke (-12,-10,-7,-17,3,-18,9,-10,6,1,-5,17,3,16,13,13) 9 0.35 }
        3 { Draw-MarkerStroke (-12,-14,0,-18,7,-13,5,-6,-3,-1,7,0,13,8,9,16,-2,18,-9,14) 9 0.42 }
        4 {
            Draw-MarkerStroke (-6,-18,-13,6,1,3,13,0) 8 0.18
            Draw-MarkerStroke (0,-11,4,3,9,17) 9
        }
        5 {
            Draw-MarkerStroke (6,-19,-12,-16,-11,-1) 9 0.2
            Draw-MarkerStroke (-11,-1,1,-5,10,-1,12,9,5,17,-6,17) 9 0.55
        }
        6 { Draw-MarkerStroke (4,-19,-6,-14,-12,-1,-8,12,0,18,10,15,12,5,5,-3,-4,-2,-10,5) 9 0.5 }
        7 {
            Draw-MarkerStroke (-13,-13,10,-18,4,0,1,18) 9 0.15
            Draw-MarkerStroke (-5,2,11,-1) 7
        }
        8 { Draw-MarkerStroke (0,-1,-10,-7,-11,-14,-4,-19,5,-17,8,-10,2,-2,-8,8,-6,16,3,18,12,13,11,6,-1,-2) 8 0.53 }
        9 { Draw-MarkerStroke (8,-6,0,-17,-8,-18,-13,-10,-10,-2,-1,1,8,-5,9,5,3,18) 9 0.46 }
    }
    $g.ResetTransform()
}

$pen.Color = [Drawing.Color]::FromArgb(29,40,80)
$g.TranslateTransform(256,160)
$g.RotateTransform(-18)
$g.TranslateTransform(-256,-160)

# LEFT
Draw-MarkerStroke (115,137,119,155,123,177,131,175,137,174) 10 0.19
Draw-MarkerStroke (142,146,145,159,151,176,160,176,169,173) 9 0.25
Draw-MarkerStroke (142,146,151,143,159,142) 9
Draw-MarkerStroke (146,160,161,157) 8
Draw-MarkerStroke (180,175,175,158,172,143,181,141,188,142) 10 0.22
Draw-MarkerStroke (175,159,191,157) 8
Draw-MarkerStroke (200,144,213,142,225,139) 9
Draw-MarkerStroke (211,143,216,158,222,174) 10

# THIS
Draw-MarkerStroke (244,141,256,140,274,138) 9
Draw-MarkerStroke (259,140,262,156,269,178) 10
Draw-MarkerStroke (283,145,287,160,292,177) 9
Draw-MarkerStroke (305,142,308,155,316,174) 10
Draw-MarkerStroke (288,161,300,158,309,157) 8
Draw-MarkerStroke (323,144,327,158,333,173) 10
Draw-MarkerStroke (353,142,345,140,339,146,344,154,356,162,359,171,353,177,344,176) 9 0.57

# WEEK
Draw-MarkerStroke (377,144,384,161,390,174,394,152,408,172,409,156,407,139) 9 0.22
Draw-MarkerStroke (418,145,422,161,428,176,439,175,445,173) 9 0.26
Draw-MarkerStroke (418,145,428,143,434,141) 8
Draw-MarkerStroke (423,160,437,158) 8
Draw-MarkerStroke (446,145,451,158,457,174,467,173,474,170) 9 0.2
Draw-MarkerStroke (446,145,454,143,463,143) 9
Draw-MarkerStroke (452,159,465,156) 8
Draw-MarkerStroke (475,139,482,160,489,176) 10
Draw-MarkerStroke (498,144,484,159,495,166,508,173) 9 0.22

# One quick pass under the heading.
Draw-MarkerStroke (42,186,113,188,223,190,330,188,441,185,503,187) 5 0.45
$pen.Dispose()
$g.Dispose()

# Write a bottom-up, uncompressed BGRA TGA for UCC.
$bitmap.RotateFlip([Drawing.RotateFlipType]::RotateNoneFlipY)
$bits=$bitmap.LockBits([Drawing.Rectangle]::new(0,0,512,256),[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
$bytes=[byte[]]::new(18+512*256*4)
$bytes[2]=2
$bytes[13]=2
$bytes[15]=1
$bytes[16]=32
$bytes[17]=8
[Runtime.InteropServices.Marshal]::Copy($bits.Scan0,$bytes,18,$bytes.Length-18)
$bitmap.UnlockBits($bits)
$bitmap.Dispose()
[IO.File]::WriteAllBytes((Join-Path (Split-Path $PSScriptRoot) 'Textures/APMapInk.tga'),$bytes)
