# Genera los íconos de la PWA (any + maskable), apple-touch, favicon, badge y
# capturas de marcador del manifest con la identidad "libreta de obra con sello":
# un sello de goma morado, girado como uno real, sobre cemento.
# Requiere Windows PowerShell 5.1 (System.Drawing).
#   powershell -ExecutionPolicy Bypass -File tool/generar_iconos.ps1
# Reemplaza las capturas por pantallas reales antes de publicar.
param([string]$Destino = (Join-Path $PSScriptRoot '..\web'))

Add-Type -AssemblyName System.Drawing
$cemento = [System.Drawing.Color]::FromArgb(255, 0xEE, 0xF0, 0xEB)
$sello   = [System.Drawing.Color]::FromArgb(255, 0x5B, 0x2B, 0x93)
$grafito = [System.Drawing.Color]::FromArgb(255, 0x1D, 0x22, 0x28)
$suave   = [System.Drawing.Color]::FromArgb(255, 0x56, 0x60, 0x6A)
$anil    = [System.Drawing.Color]::FromArgb(255, 0x21, 0x41, 0xB5)
$familia = 'Bahnschrift SemiBold Condensed'

function Nuevo([int]$w, [int]$h) {
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.InterpolationMode = 'HighQualityBicubic'
  return @($bmp, $g)
}

# Sello circular: doble aro, una "T" condensada al centro y desgaste de tinta.
function DibujarSello($g, [float]$cx, [float]$cy, [float]$r, [int]$semilla, $color) {
  $estado = $g.Save()
  $g.TranslateTransform($cx, $cy); $g.RotateTransform(-7)
  $g.DrawEllipse((New-Object System.Drawing.Pen $color, ($r * 0.13)), -$r * 0.88, -$r * 0.88, $r * 1.76, $r * 1.76)
  $g.DrawEllipse((New-Object System.Drawing.Pen $color, ($r * 0.045)), -$r * 0.62, -$r * 0.62, $r * 1.24, $r * 1.24)
  $fuente = New-Object System.Drawing.Font $familia, ([float]($r * 1.0)), ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
  $fmt = New-Object System.Drawing.StringFormat; $fmt.Alignment = 'Center'; $fmt.LineAlignment = 'Center'
  $g.DrawString('T', $fuente, (New-Object System.Drawing.SolidBrush $color), (New-Object System.Drawing.RectangleF (-$r), (-$r * 0.84), ($r * 2), ($r * 2)), $fmt)
  $g.Restore($estado)
}

function Desgastar($bmp, [float]$cx, [float]$cy, [float]$r, [int]$semilla, $fondo) {
  $azar = New-Object System.Random $semilla
  $g = [System.Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'
  $pincel = New-Object System.Drawing.SolidBrush $fondo
  for ($i = 0; $i -lt 55; $i++) {
    $a = $azar.NextDouble() * 2 * [Math]::PI; $d = [Math]::Sqrt($azar.NextDouble()) * $r
    $t = [float]($r * (0.012 + $azar.NextDouble() * 0.03))
    $g.FillEllipse($pincel, [float]($cx + [Math]::Cos($a) * $d - $t), [float]($cy + [Math]::Sin($a) * $d - $t), $t * 2, $t * 2)
  }
  $g.Dispose()
}

function Icono([int]$lado, [double]$zonaSegura, [string]$archivo) {
  $bmp, $g = Nuevo $lado $lado
  $g.Clear($cemento)
  $r = [float]($lado * $zonaSegura / 2)
  DibujarSello $g ($lado / 2) ($lado / 2) $r 7 $sello
  $g.Dispose()
  if ($lado -ge 96) { Desgastar $bmp ($lado / 2) ($lado / 2) $r 7 $cemento }
  $bmp.Save($archivo, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}

function Badge([int]$lado, [string]$archivo) {
  $bmp, $g = Nuevo $lado $lado
  $g.Clear([System.Drawing.Color]::Transparent)
  DibujarSello $g ($lado / 2) ($lado / 2) ($lado * 0.46) 3 ([System.Drawing.Color]::White)
  $bmp.Save($archivo, [System.Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $bmp.Dispose()
}

function Captura([int]$w, [int]$h, [string]$frase, [string]$texto, [string]$archivo) {
  $bmp, $g = Nuevo $w $h
  $g.Clear($cemento)
  $m = [float]([Math]::Min($w, $h))
  $titulo = New-Object System.Drawing.Font $familia, ([float]($m * 0.085)), ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
  $cuerpo = New-Object System.Drawing.Font 'Segoe UI', ([float]($m * 0.032)), ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawString('Talachas', (New-Object System.Drawing.Font $familia, ([float]($m * 0.05))), (New-Object System.Drawing.SolidBrush $grafito), [float]($w * 0.06), [float]($h * 0.05))
  $g.DrawString($frase, $titulo, (New-Object System.Drawing.SolidBrush $grafito), (New-Object System.Drawing.RectangleF ([float]($w * 0.06)), ([float]($h * 0.16)), ([float]($w * 0.6)), ([float]($h * 0.4))))
  $g.DrawString($texto, $cuerpo, (New-Object System.Drawing.SolidBrush $suave), (New-Object System.Drawing.RectangleF ([float]($w * 0.06)), ([float]($h * 0.55)), ([float]($w * 0.6)), ([float]($h * 0.3))))
  $r = [float]($m * 0.16)
  DibujarSello $g ([float]($w * 0.8)) ([float]($h * 0.3)) $r 11 $sello
  $g.Dispose()
  Desgastar $bmp ([float]($w * 0.8)) ([float]($h * 0.3)) $r 11 $cemento
  $bmp.Save($archivo, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}

$iconos = Join-Path $Destino 'icons'
New-Item -ItemType Directory -Force $iconos | Out-Null
Icono 192 0.86 (Join-Path $iconos 'Icon-192.png')
Icono 512 0.86 (Join-Path $iconos 'Icon-512.png')
Icono 192 0.66 (Join-Path $iconos 'Icon-maskable-192.png')   # dentro del círculo seguro del 80 %
Icono 512 0.66 (Join-Path $iconos 'Icon-maskable-512.png')
Icono 180 0.80 (Join-Path $iconos 'apple-touch-icon.png')
Icono 32  0.94 (Join-Path $Destino 'favicon.png')
Badge 72 (Join-Path $iconos 'badge-72.png')
Captura 540 1170 'Busco un plomero en mi colonia' 'Solo cuentan los trabajos que el cliente confirmó.' (Join-Path $iconos 'screenshot-narrow.png')
Captura 1280 720 'Busco un plomero en mi colonia' 'Solo cuentan los trabajos que el cliente confirmó. Escríbele al maestro sin crear cuenta.' (Join-Path $iconos 'screenshot-wide.png')
Write-Output "Íconos generados en $iconos"
