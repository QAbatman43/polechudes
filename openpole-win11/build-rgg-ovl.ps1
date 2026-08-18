$ErrorActionPreference = "Stop"

$outputPath = Join-Path $PSScriptRoot "POLE.OVL"
$backupPath = Join-Path $PSScriptRoot "POLE.OVL.bak"
$sourcePath = Join-Path $PSScriptRoot "RGG-WORDS.txt"
$themePrefix = "[THEME]"

$enc = [System.Text.Encoding]::GetEncoding(866)
$sourceLines = Get-Content -LiteralPath $sourcePath -Encoding UTF8

function Normalize-GameText {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Text
    )

    $normalized = $Text.Trim()
    $normalized = $normalized.Replace([string][char]0x0401, [string][char]0x0415)
    $normalized = $normalized.Replace([string][char]0x0451, [string][char]0x0435)
    $normalized = $normalized.Replace([string][char]0x2019, "")
    $normalized = $normalized.Replace("'", "")
    return $normalized
}

function Test-UpperRussianWord {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Text
    )

    foreach ($ch in $Text.ToCharArray()) {
        $code = [int][char]$ch
        $isRussianUpper = $code -ge 0x0410 -and $code -le 0x042F
        $isLatinUpper = $code -ge 0x41 -and $code -le 0x5A
        $isDigit = $code -ge 0x30 -and $code -le 0x39
        $isPunctuation = $code -eq 0x20 -or $code -eq 0x2C -or $code -eq 0x2D -or $code -eq 0x2E
        if (-not ($isRussianUpper -or $isLatinUpper -or $isDigit -or $isPunctuation)) {
            return $false
        }
    }

    return $true
}

function Test-UpperRussianTheme {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Text
    )

    foreach ($ch in $Text.ToCharArray()) {
        $code = [int][char]$ch
        $isRussianUpper = $code -ge 0x0410 -and $code -le 0x042F
        $isLatinUpper = $code -ge 0x41 -and $code -le 0x5A
        $isDigit = $code -ge 0x30 -and $code -le 0x39
        $isPunctuation = $code -eq 0x20 -or $code -eq 0x2C -or $code -eq 0x2D -or $code -eq 0x2E
        if (-not ($isRussianUpper -or $isLatinUpper -or $isDigit -or $isPunctuation)) {
            return $false
        }
    }

    return $true
}

function New-PascalRecord {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Text
    )

    $bytes = $enc.GetBytes($Text)

    if ($bytes.Length -gt 20) {
        throw "String is too long for POLE.OVL record: $Text"
    }

    $record = New-Object byte[] 21
    $record[0] = [byte]$bytes.Length
    for ($i = 0; $i -lt $bytes.Length; $i++) {
        $record[$i + 1] = [byte](($bytes[$i] + 0x20) -band 0xFF)
    }

    return $record
}

function New-CountRecord {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Text
    )

    $bytes = [System.Text.Encoding]::ASCII.GetBytes($Text)

    if ($bytes.Length -gt 20) {
        throw "Count record is too long: $Text"
    }

    $record = New-Object byte[] 21
    $record[0] = [byte]$bytes.Length
    [Array]::Copy($bytes, 0, $record, 1, $bytes.Length)
    return $record
}

$entries = New-Object System.Collections.Generic.List[object]
$normalizedChanges = New-Object System.Collections.Generic.List[string]
$currentTheme = $null

foreach ($rawLine in $sourceLines) {
    $line = $rawLine.Trim()
    if ($line -eq "") {
        continue
    }

    if ($line.StartsWith($themePrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        $themeRaw = $line.Substring($themePrefix.Length).Trim()
        $themeNormalized = Normalize-GameText $themeRaw
        $themeUpper = $themeNormalized.ToUpperInvariant()

        if ($themeUpper.Length -gt 20) {
            throw "Theme is too long for POLE.OVL: $themeRaw"
        }

        if (-not (Test-UpperRussianTheme $themeUpper)) {
            throw "Theme contains unsupported characters: $themeRaw"
        }

        if ($themeRaw -ne $themeNormalized) {
            $normalizedChanges.Add("Theme: $themeRaw -> $themeNormalized") | Out-Null
        }

        $currentTheme = $themeUpper
        continue
    }

    if ($null -eq $currentTheme) {
        throw "Each word block must start with [THEME] ..."
    }

    $wordNormalized = Normalize-GameText $line
    $wordUpper = $wordNormalized.ToUpperInvariant()

    if ($wordUpper.Length -gt 20) {
        throw "Word is too long for POLE.OVL: $line"
    }

    if (-not (Test-UpperRussianWord $wordUpper)) {
        throw "Word contains unsupported characters: $line"
    }

    if ($line -ne $wordNormalized) {
        $normalizedChanges.Add("Word: $line -> $wordNormalized") | Out-Null
    }

    $entries.Add([pscustomobject]@{
        Theme = $currentTheme
        Word  = $wordUpper
    }) | Out-Null
}

if ($entries.Count -eq 0) {
    throw "RGG-WORDS.txt does not contain any entries."
}

if ((Test-Path $outputPath) -and -not (Test-Path $backupPath)) {
    Copy-Item -LiteralPath $outputPath -Destination $backupPath
}

$records = New-Object System.Collections.Generic.List[byte]
foreach ($b in (New-CountRecord ([string]$entries.Count))) {
    [void] $records.Add($b)
}

foreach ($entry in $entries) {
    foreach ($b in (New-PascalRecord $entry.Word)) {
        [void] $records.Add($b)
    }
    foreach ($b in (New-PascalRecord $entry.Theme)) {
        [void] $records.Add($b)
    }
}

[System.IO.File]::WriteAllBytes($outputPath, $records.ToArray())

Write-Host "Wrote $outputPath"
Write-Host "Themes: $((($entries | Select-Object -ExpandProperty Theme) | Sort-Object -Unique).Count)"
Write-Host "Words: $($entries.Count)"

if ($normalizedChanges.Count -gt 0) {
    Write-Host "Normalized entries:"
    $normalizedChanges | Sort-Object -Unique | ForEach-Object { Write-Host " - $_" }
}
