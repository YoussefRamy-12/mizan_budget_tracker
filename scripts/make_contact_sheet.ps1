param(
    [string]$SnapshotDirectory = "docs/ui_snapshots/png",
    [string]$OutputDirectory = "docs/ui_snapshots/contact_sheets"
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

if (-not (Test-Path $SnapshotDirectory)) {
    throw "Snapshot directory not found: $SnapshotDirectory"
}
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null

$files = Get-ChildItem -Path $SnapshotDirectory -Filter "*.png" -File
if (-not $files) { throw "No PNG snapshots found in $SnapshotDirectory" }

# Theme is the final token in names such as dashboard_empty__phone_dark.png.
$groups = $files | Group-Object {
    if ($_.BaseName -match '_(dark|light)$') { $Matches[1] } else { "other" }
}

foreach ($group in $groups) {
    $images = @()
    try {
        foreach ($file in ($group.Group | Sort-Object Name)) {
            $image = [System.Drawing.Image]::FromFile($file.FullName)
            $images += [pscustomobject]@{ File = $file; Image = $image }
        }

        $targetWidth = 1600
        $columns = [Math]::Max(1, [Math]::Ceiling([Math]::Sqrt($images.Count)))
        $cellWidth = [Math]::Floor($targetWidth / $columns)
        $rowHeights = @()
        for ($row = 0; $row -lt [Math]::Ceiling($images.Count / $columns); $row++) {
            $rowItems = $images | Select-Object -Skip ($row * $columns) -First $columns
            $rowHeights += ($rowItems | ForEach-Object { [Math]::Round($_.Image.Height * $cellWidth / $_.Image.Width) } | Measure-Object -Maximum).Maximum
        }
        $rows = $rowHeights.Count
        $canvasHeight = [int](($rowHeights | Measure-Object -Sum).Sum)
        $canvas = New-Object System.Drawing.Bitmap($targetWidth, $canvasHeight)
        $graphics = [System.Drawing.Graphics]::FromImage($canvas)
        try {
            $graphics.Clear([System.Drawing.Color]::FromArgb(24, 24, 30))
            $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
            for ($i = 0; $i -lt $images.Count; $i++) {
                $x = ($i % $columns) * $cellWidth
                $row = [Math]::Floor($i / $columns)
                $y = 0
                for ($prior = 0; $prior -lt $row; $prior++) { $y += $rowHeights[$prior] }
                $height = [Math]::Round($images[$i].Image.Height * $cellWidth / $images[$i].Image.Width)
                $graphics.DrawImage($images[$i].Image, $x, $y, $cellWidth, $height)
            }

            $destination = Join-Path $OutputDirectory ("contact-sheet-{0}.jpg" -f $group.Name)
            $jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() |
                Where-Object { $_.MimeType -eq "image/jpeg" } |
                Select-Object -First 1
            $encoder = [System.Drawing.Imaging.Encoder]::Quality
            $parameters = New-Object System.Drawing.Imaging.EncoderParameters(1)
            $parameters.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter($encoder, [long]80)
            $canvas.Save($destination, $jpegCodec, $parameters)
            Write-Host "Created $destination"
        }
        finally {
            $graphics.Dispose()
            $canvas.Dispose()
        }
    }
    finally {
        foreach ($item in $images) { $item.Image.Dispose() }
    }
}
