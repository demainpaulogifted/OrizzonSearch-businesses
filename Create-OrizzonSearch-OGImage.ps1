# ============================================================
# Create-OrizzonSearch-OGImage.ps1  (v2 – tries real logo)
# ============================================================

$ErrorActionPreference = "Stop"

$publicDir = Join-Path $PSScriptRoot "public"
if (-not (Test-Path $publicDir)) { New-Item -ItemType Directory -Path $publicDir | Out-Null }
$outputPath = Join-Path $publicDir "og-image.png"

$width  = 1200
$height = 630

Add-Type -AssemblyName System.Drawing

$bmp = New-Object System.Drawing.Bitmap $width, $height
$g   = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode     = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic

# Colors
$bgColor   = [System.Drawing.Color]::FromArgb(11, 31, 58)
$purple    = [System.Drawing.Color]::FromArgb(124, 58, 237)
$yellow    = [System.Drawing.Color]::FromArgb(250, 204, 21)
$white     = [System.Drawing.Color]::White
$lightGray = [System.Drawing.Color]::FromArgb(226, 232, 240)

# Background
$bgBrush = New-Object System.Drawing.SolidBrush $bgColor
$g.FillRectangle($bgBrush, 0, 0, $width, $height)

# Right-side purple gradient
$gradRect = New-Object System.Drawing.Rectangle ($width-480), 0, 480, $height
$gradBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    $gradRect,
    [System.Drawing.Color]::FromArgb(50, 124, 58, 237),
    [System.Drawing.Color]::FromArgb(0, 124, 58, 237),
    0.0
)
$g.FillRectangle($gradBrush, $gradRect)

# ---------- Try to download real logo ----------
$logoDrawn = $false
$logoUrls = @(
    "https://orizzonsearch.com/icon.png",
    "https://orizzonsearch.com/apple-icon.png",
    "https://orizzonsearch.com/favicon.ico"
)

foreach ($url in $logoUrls) {
    try {
        $tempLogo = Join-Path $env:TEMP "orizzon-logo.tmp"
        Invoke-WebRequest -Uri $url -OutFile $tempLogo -UseBasicParsing -TimeoutSec 8
        $logoImg = [System.Drawing.Image]::FromFile($tempLogo)

        $logoSize = 96
        $logoX = 80
        $logoY = 90
        $g.DrawImage($logoImg, $logoX, $logoY, $logoSize, $logoSize)

        $logoImg.Dispose()
        Remove-Item $tempLogo -Force -ErrorAction SilentlyContinue
        $logoDrawn = $true
        Write-Host "✓ Used real logo from $url" -ForegroundColor Green
        break
    } catch {
        # continue to next URL
    }
}

# Fallback drawn logo if download failed
if (-not $logoDrawn) {
    Write-Host "⚠ Could not download logo – using drawn version" -ForegroundColor Yellow
    $logoSize = 90
    $logoX = 80
    $logoY = 90
    $logoBrush = New-Object System.Drawing.SolidBrush $purple
    $g.FillEllipse($logoBrush, $logoX, $logoY, $logoSize, $logoSize)
    $barBrush = New-Object System.Drawing.SolidBrush $white
    $g.FillRectangle($barBrush, $logoX+22, $logoY+28, 12, 38)
    $g.FillRectangle($barBrush, $logoX+40, $logoY+18, 12, 48)
    $g.FillRectangle($barBrush, $logoX+58, $logoY+35, 12, 31)
    $logoBrush.Dispose()
    $barBrush.Dispose()
}

# Brand text
$fontBrand = New-Object System.Drawing.Font("Segoe UI", 42, [System.Drawing.FontStyle]::Bold)
$brushWhite = New-Object System.Drawing.SolidBrush $white
$g.DrawString("OrizzonSearch", $fontBrand, $brushWhite, 200, 95)

$fontSub = New-Object System.Drawing.Font("Segoe UI", 22)
$brushLight = New-Object System.Drawing.SolidBrush $lightGray
$g.DrawString("Business", $fontSub, $brushLight, 200, 155)

# Headline
$fontHeadline = New-Object System.Drawing.Font("Segoe UI", 48, [System.Drawing.FontStyle]::Bold)
$g.DrawString("Find the best", $fontHeadline, $brushWhite, 80, 280)

$brushYellow = New-Object System.Drawing.SolidBrush $yellow
$g.DrawString("businesses near you", $fontHeadline, $brushYellow, 80, 350)

# Tagline
$fontTag = New-Object System.Drawing.Font("Segoe UI", 20)
$g.DrawString("Online business directory  ·  Reviews  ·  Hours  ·  Directions", $fontTag, $brushLight, 80, 450)

# Bottom accent bar
$barBrush2 = New-Object System.Drawing.SolidBrush $purple
$g.FillRectangle($barBrush2, 0, $height-12, $width, 12)

# Domain
$fontDomain = New-Object System.Drawing.Font("Segoe UI", 16)
$g.DrawString("orizzonsearch.com", $fontDomain, $brushLight, 80, 540)

# Save
$bmp.Save($outputPath, [System.Drawing.Imaging.ImageFormat]::Png)

# Cleanup
$g.Dispose(); $bmp.Dispose()
$bgBrush.Dispose(); $gradBrush.Dispose()
$brushWhite.Dispose(); $brushLight.Dispose(); $brushYellow.Dispose(); $barBrush2.Dispose()
$fontBrand.Dispose(); $fontSub.Dispose(); $fontHeadline.Dispose(); $fontTag.Dispose(); $fontDomain.Dispose()

Write-Host ""
Write-Host "✓ Created: $outputPath" -ForegroundColor Green
Write-Host "  Size   : 1200 × 630 px" -ForegroundColor Cyan
