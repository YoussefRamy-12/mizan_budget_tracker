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
        $cellHeight = [Math]::Max(1, [Math]::Round($cellWidth * 812 / 375))
        $rows = [Math]::Ceiling($images.Count / $columns)
        $canvas = New-Object System.Drawing.Bitmap($targetWidth, ($rows * $cellHeight))
        $graphics = [System.Drawing.Graphics]::FromImage($canvas)
        try {
            $graphics.Clear([System.Drawing.Color]::FromArgb(24, 24, 30))
            $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
            for ($i = 0; $i -lt $images.Count; $i++) {
                $x = ($i % $columns) * $cellWidth
                $y = [Math]::Floor($i / $columns) * $cellHeight
                $graphics.DrawImage($images[$i].Image, $x, $y, $cellWidth, $cellHeight)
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
