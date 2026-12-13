Add-Type -AssemblyName System.Drawing

$resDir = Join-Path $PSScriptRoot '..\..\android\app\src\main\res'
$sizes = [ordered]@{
    'mdpi' = 48
    'hdpi' = 72
    'xhdpi' = 96
    'xxhdpi' = 144
    'xxxhdpi' = 192
}

foreach ($density in $sizes.Keys) {
    $size = $sizes[$density]
    $bitmap = [System.Drawing.Bitmap]::new($size, $size)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.Clear([System.Drawing.Color]::Transparent)

    $scale = $size / 108.0
    $background = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(38, 59, 71))
    $ring = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(244, 241, 236), [single](5 * $scale))
    $check = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(244, 241, 236), [single](6 * $scale))
    $check.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $check.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $check.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round

    $graphics.FillEllipse($background, [single](2 * $scale), [single](2 * $scale), [single](104 * $scale), [single](104 * $scale))
    $graphics.DrawEllipse($ring, [single](28 * $scale), [single](28 * $scale), [single](52 * $scale), [single](52 * $scale))
    $points = [System.Drawing.PointF[]]@(
        [System.Drawing.PointF]::new([single](40 * $scale), [single](54 * $scale)),
        [System.Drawing.PointF]::new([single](50 * $scale), [single](64 * $scale)),
        [System.Drawing.PointF]::new([single](69 * $scale), [single](44 * $scale))
    )
    $graphics.DrawLines($check, $points)

    $path = Join-Path $resDir "mipmap-$density\ic_launcher.png"
    $bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $check.Dispose()
    $ring.Dispose()
    $background.Dispose()
    $graphics.Dispose()
    $bitmap.Dispose()
}
