# Genera solo las miniaturas que se usan antes de publicar el atlas.
Add-Type -AssemblyName System.Drawing
$root = (Resolve-Path "$PSScriptRoot/..").Path
$lines = [Collections.Generic.List[string]]::new()
$lines.Add('-- Generado por tools/hud3.ps1. RGBA 40x40 para EditableImage.')
$lines.Add('return {')
foreach ($key in 'menu','speed','luck','noticeBag','noticeGift','noticeBell','noticeWarning') {
    $folder = if ($key -like 'notice*') { 'notices' } else { 'hud3' }
    $source = [Drawing.Bitmap]::new("$root/assets/icons/$folder/$key.png")
    $small = [Drawing.Bitmap]::new(40,40)
    $g = [Drawing.Graphics]::FromImage($small)
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.PixelOffsetMode = 'HighQuality'
    $g.DrawImage($source,0,0,40,40)
    $g.Dispose()
    $source.Dispose()
    $lines.Add("    $key = table.concat({")
    for ($y=0; $y -lt 40; $y++) {
        $row = ''
        for ($x=0; $x -lt 40; $x++) {
            $p = $small.GetPixel($x,$y)
            $row += '\x{0:X2}\x{1:X2}\x{2:X2}\x{3:X2}' -f $p.R,$p.G,$p.B,$p.A
        }
        $lines.Add('        "' + $row + '",')
    }
    $small.Dispose()
    $lines.Add('    }),')
}
$lines.Add('}')
[IO.File]::WriteAllLines("$root/studio/src/shared/HudPixels.lua",$lines)
