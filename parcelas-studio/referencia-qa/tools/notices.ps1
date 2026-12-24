# Empaqueta los cuatro avisos y sus copias de bajo coste para equipos sin EditableImage.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = (Resolve-Path "$PSScriptRoot/..").Path
$dir = "$root/assets/icons/notices"
$atlas = [Drawing.Bitmap]::new("$dir/Notificaciones.png")
$names = 'noticeBag','noticeGift','noticeBell','noticeWarning'
$colors = '190c25','57092a','990623','ed001d','ff474e','ffad9c','fffdf4','ffef74','ffca00','ff8900','c14a06','802609','552208','075599','00d6ff','94ffff'
$palette = foreach ($hex in $colors) { [Drawing.ColorTranslator]::FromHtml("#$hex") }
$letters = 'abcdefghijklmnop'
$entries = [Collections.Generic.List[string]]::new()
for ($i=0; $i -lt 4; $i++) {
    $name = $names[$i]
    $cell = $atlas.Clone([Drawing.Rectangle]::new(627*($i%2),627*[math]::Floor($i/2),627,627),$atlas.PixelFormat)
    # Centros y lados con margen en el original de 1254 px
    $bounds = @(@(339,313,538),@(290,306,580),@(318,300,532),@(284,309,562))[$i]
    foreach ($n in 256,20) {
        $small = [Drawing.Bitmap]::new($n,$n)
        $g = [Drawing.Graphics]::FromImage($small)
        $g.InterpolationMode = 'HighQualityBicubic'
        $g.PixelOffsetMode = 'HighQuality'
        $side = $bounds[2]
        $g.DrawImage($cell,[Drawing.Rectangle]::new(0,0,$n,$n),($bounds[0]-$side/2),($bounds[1]-$side/2),$side,$side,[Drawing.GraphicsUnit]::Pixel)
        $g.Dispose()
        if ($n -eq 256) {
            $small.Save("$dir/$name.png",[Drawing.Imaging.ImageFormat]::Png)
            $small.Dispose()
            continue
        }
        $entries.Add("`t$name = {")
        $entries.Add("`t`tpalette = {")
        for ($k=0;$k -lt $palette.Count;$k++) {
            $c=$palette[$k]
            $entries.Add("`t`t`t$($letters[$k]) = Color3.fromRGB($($c.R), $($c.G), $($c.B)),")
        }
        $entries.Add("`t`t},")
        $entries.Add("`t`trows = {")
        for ($y=0;$y -lt $n;$y++) {
            $row = ''
            for ($x=0;$x -lt $n;$x++) {
                $p=$small.GetPixel($x,$y)
                if ($p.A -lt 110) { $row += '.'; continue }
                $best=1e6
                for ($k=0;$k -lt $palette.Count;$k++) {
                    $c=$palette[$k]
                    $r=$p.R-$c.R; $green=$p.G-$c.G; $b=$p.B-$c.B
                    $d=$r*$r+$green*$green+$b*$b
                    if ($d -lt $best) { $best=$d; $letter=$letters[$k] }
                }
                $row += $letter
            }
            $entries.Add("`t`t`t`"$row`",")
        }
        $entries.Add("`t`t},")
        $entries.Add("`t},")
        $small.Dispose()
    }
    $cell.Dispose()
}
$atlas.Dispose()
$file = "$root/studio/src/shared/IconSprites.lua"
$base = [IO.File]::ReadAllText($file) -replace '(?s)\s*-- tools/notices.ps1.*$', '' -replace '\s*}\s*$',''
[IO.File]::WriteAllText($file,$base+"`n`t-- tools/notices.ps1`n"+($entries -join "`n")+"`n}`n")
& "$PSScriptRoot/hud3.ps1"
