# ocr.ps1: reads the text in a screen rectangle (or an image file) with the Windows OCR
# and prints one line per text line: "x y w h<TAB>text", in screen pixels (file pixels for -File).
# With no OCR in this Windows, in any language, the exit code is 3.
# Used by botoes.ahk, whose UI text cannot be matched pixel by pixel (ClearType rendering
# changes with the sub-pixel position).
param(
    [int]$X, [int]$Y, [int]$Width, [int]$Height,
    [string]$File,
    [string]$Out,
    [string]$Language,
    [int]$Scale = 2
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing, System.Runtime.WindowsRuntime
$null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Foundation, ContentType = WindowsRuntime]

$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
function Await($op, [Type]$type) {
    $task = $asTask.MakeGenericMethod($type).Invoke($null, @($op))
    $task.Wait(-1) | Out-Null
    $task.Result
}

if ($File) {
    $src = [System.Drawing.Bitmap]::FromFile($File)
    $X = 0; $Y = 0
} else {
    $src = New-Object System.Drawing.Bitmap $Width, $Height
    $g = [System.Drawing.Graphics]::FromImage($src)
    $g.CopyFromScreen($X, $Y, 0, 0, $src.Size)
    $g.Dispose()
}
# Upscale: the OCR misses small UI text at 1x.
$big = New-Object System.Drawing.Bitmap ($src.Width * $Scale), ($src.Height * $Scale)
$g = [System.Drawing.Graphics]::FromImage($big)
$g.InterpolationMode = 'HighQualityBicubic'
$g.DrawImage($src, 0, 0, $big.Width, $big.Height)
$g.Dispose(); $src.Dispose()

$ms = New-Object System.IO.MemoryStream
$big.Save($ms, [System.Drawing.Imaging.ImageFormat]::Bmp)
$big.Dispose()
$stream = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
$writer = New-Object Windows.Storage.Streams.DataWriter $stream
$writer.WriteBytes($ms.ToArray())
$null = Await ($writer.StoreAsync()) ([UInt32])
$null = $stream.Seek(0)
$decoder = Await ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
$bitmap = Await ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])

# The language of the app first, then the ones of the profile, then any recognizer that is installed. None: exit code 3.
$readers = [Windows.Media.Ocr.OcrEngine]::AvailableRecognizerLanguages
$engine = $null
if ($Language) {
    foreach ($reader in $readers) {
        if (-not $engine -and $reader.LanguageTag -match "^$([regex]::Escape($Language))(-|$)") { $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($reader) }
    }
}
if (-not $engine) { $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages() }
foreach ($reader in $readers) {
    if (-not $engine) { $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($reader) }
}
if (-not $engine) { exit 3 }
$result = Await ($engine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])

# @() keeps an empty result an empty array (no text in the area is a normal answer, not an error).
$lines = @(foreach ($line in $result.Lines) {
    $r = $line.Words | ForEach-Object { $_.BoundingRect }
    $l = ($r | Measure-Object X -Minimum).Minimum
    $t = ($r | Measure-Object Y -Minimum).Minimum
    $rgt = ($r | ForEach-Object { $_.X + $_.Width } | Measure-Object -Maximum).Maximum
    $btm = ($r | ForEach-Object { $_.Y + $_.Height } | Measure-Object -Maximum).Maximum
    '{0} {1} {2} {3}{4}{5}' -f ([int]($X + $l / $Scale)), ([int]($Y + $t / $Scale)),
        ([int](($rgt - $l) / $Scale)), ([int](($btm - $t) / $Scale)), "`t", $line.Text
})
if ($Out) { [IO.File]::WriteAllLines($Out, [string[]]$lines, (New-Object Text.UTF8Encoding $false)) }
else { $lines }
