# Rebuild the two runtime textures with PowerShell 7. Layout is in 800x600 map units.
# Paper and glyphs share a -10 degree baseline. No external fonts are required.
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$dest = Join-Path (Split-Path $PSScriptRoot) 'Textures'

function Write-Atlas($name, $pixels, $height) {
    $bytes = [byte[]]::new(18 + $pixels.Length)
    $bytes[2]=2
    $bytes[13]=2
    $bytes[15]=$height/256
    $bytes[16]=32
    $bytes[17]=8
    for ($i=0; $i -lt $height; $i++) {
        [Array]::Copy($pixels,2048*$i,$bytes,(18+2048*($height-1-$i)),2048)
    }
    [IO.File]::WriteAllBytes((Join-Path $dest "$name.tga"),$bytes)
}

# Procedural paper in local sheet coordinates, with a gum strip, creases,
# slightly uneven cut edges, and a shadow that widens toward the loose end.
if (-not ('WeekendPaper' -as [type])) {
Add-Type -TypeDefinition @"
using System;
public static class WeekendPaper {
    static double Hash(int x,int y) {
        uint h = unchecked((uint)(x*15485863 ^ y*32452843));
        h = unchecked((h ^ (h >> 15))*2246822519u);
        return ((h ^ (h >> 13)) & 65535)/65535.0 - .5;
    }
    static double Noise(double x,double y) {
        int a=(int)Math.Floor(x), b=(int)Math.Floor(y);
        x-=a; y-=b; x=x*x*(3-2*x); y=y*y*(3-2*y);
        return (1-y)*((1-x)*Hash(a,b)+x*Hash(a+1,b))
            +y*((1-x)*Hash(a,b+1)+x*Hash(a+1,b+1));
    }
    static byte Byte(double v) { return (byte)Math.Min(255,Math.Max(0,v)); }
    public static byte[] Make() {
        byte[] data=new byte[512*512*4];
        for(int j=0;j<512;j++) for(int i=0;i<512;i++) {
            int p=4*(j*512+i);
            double x=(i+.5-256)*480/512,y=(j+.5-256)*580/512;
            double u=.984808*x-.173648*y, v=.173648*x+.984808*y;
            double t=(v+244)/488;
            double curl=Math.Pow(Math.Max(0,t),7)*(1.5+3*Math.Sin(u/62));
            double edge=Math.Min(192-Math.Abs(u),Math.Min(v+244,244-v-curl))
                +.65*Noise(x/3,y/3)+.43*Hash(i,j);
            if(edge<0) {
                double d=Math.Max(Math.Abs(u-3)-192,Math.Abs(v-3-7*t*t)-244);
                data[p+3]=Byte(166*(.5-d/(6+12*t*t)));
                continue;
            }
            double n=17*Noise(u/78,v/94)+13*Noise(u/38,v/24)+8*Noise(u/13,v/11)
                +8*Noise(u/8,v/3)+12*Hash(i,j)+4*Noise(u/34,(v+.22*u)/3);
            double crease=v+.39*u-52+3*Math.Sin(u/72);
            n+=7*Math.Sin(crease/5)*Math.Exp(-Math.Abs(crease)/15);
            n+=Math.Min(1,Math.Max(0,(1.8-edge)))*(u>190?16:6);
            n+=curl*2.2+(v< -197?-4:0)-6*t;
            data[p]=Byte(139+n*1.12); data[p+1]=Byte(211+n);
            data[p+2]=Byte(214+n); data[p+3]=255;
        }
        return data;
    }
}
"@
}
Write-Atlas 'APWeekendPaper' ([WeekendPaper]::Make()) 512

# Uppercase felt-tip alphabet. Each slash lifts the pen. Glyphs are white
# so the game can use the same lettering for the current and finished rows.
$letters = @(
'4,37 11,2 16,1 30,36/8,24 24,22'
'5,36 4,3 18,1 26,6 22,15 6,18 22,17 29,24 25,33 7,36'
'28,5 18,1 7,7 5,23 12,34 26,33'
'5,35 4,2 19,3 28,15 26,28 16,35 6,36'
'26,1 5,3 6,36 28,34/6,19 22,17'
'6,37 5,3 27,1/6,19 23,17'
'27,6 18,1 6,7 5,24 13,35 27,32 27,19 18,20'
'4,2 5,36/27,1 28,35/5,20 26,17'
'15,2 17,36'
'23,1 24,24 20,34 10,35 4,29'
'5,2 6,36/27,1 7,20 29,36'
'6,1 7,36 27,34'
'1,36 3,2 16,25 28,1 32,35'
'5,36 4,2 28,35 27,1'
'16,2 6,6 4,20 9,33 20,36 29,25 27,9 17,2'
'5,36 4,3 19,1 28,8 25,17 7,21'
'16,2 6,6 4,20 9,33 20,36 29,25 27,9 17,2/19,25 31,37'
'5,36 4,3 19,1 27,8 24,16 8,20 29,36'
'26,4 16,1 7,6 8,14 24,22 26,31 17,36 5,33'
'2,3 29,1/15,3 17,36'
'4,2 5,25 11,35 24,33 28,19 27,1'
'2,2 16,36 29,1'
'0,2 7,35 16,13 26,35 33,1'
'3,2 28,36/27,2 4,36'
'2,1 16,19 29,1/16,19 17,36'
'4,3 27,1 5,36 30,34'
'17,1 14,10'
)
$bitmap=[Drawing.Bitmap]::new(512,256)
$g=[Drawing.Graphics]::FromImage($bitmap)
$g.SmoothingMode='AntiAlias'
$pen=[Drawing.Pen]::new([Drawing.Color]::White,8)
$pen.StartCap=$pen.EndCap='Round'
$pen.LineJoin='Round'
for ($i=0;$i -lt $letters.Count;$i++) {
    $g.TranslateTransform((64*($i%8)+32),(64*[Math]::Floor($i/8)+32))
    $g.RotateTransform(-10)
    foreach($line in $letters[$i].Split('/')) {
        $points=foreach($point in $line.Split(' ')) {
            $x,$y=$point.Split(',')
            [Drawing.PointF]::new(([int]$x-16+0.17*([int]$y-18)),([int]$y-18))
        }
        $path=[Drawing.Drawing2D.GraphicsPath]::new()
        $path.AddCurve([Drawing.PointF[]]$points,0.26)
        $path.Flatten($null,0.3)
        $pts=$path.PathPoints
        for($j=1;$j -lt $pts.Length;$j++) {
            $t=($j-0.5)/($pts.Length-1)
            $pen.Width=8.3+0.9*[Math]::Sin($t*4.4)-0.85*$t
            $g.DrawLine($pen,$pts[$j-1],$pts[$j])
        }
        $path.Dispose()
    }
    $g.ResetTransform()
}
# Long, slightly wobbly marker stroke for underlines and cross-outs.
$pen.Width=4
$g.DrawCurve($pen,[Drawing.PointF[]]@(
    [Drawing.PointF]::new(198,251),[Drawing.PointF]::new(286,237),
    [Drawing.PointF]::new(375,218),[Drawing.PointF]::new(451,207),
    [Drawing.PointF]::new(505,197)),0.45)
$g.Dispose()
$pen.Dispose()
$bits=$bitmap.LockBits([Drawing.Rectangle]::new(0,0,512,256),'ReadOnly','Format32bppArgb')
$pixels=[byte[]]::new(512*256*4)
[Runtime.InteropServices.Marshal]::Copy($bits.Scan0,$pixels,0,$pixels.Length)
$bitmap.UnlockBits($bits)
$bitmap.Dispose()
Write-Atlas 'APWeekendInk' $pixels 256
