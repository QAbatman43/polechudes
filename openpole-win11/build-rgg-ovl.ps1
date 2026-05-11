$ErrorActionPreference = "Stop"

$outputPath = Join-Path $PSScriptRoot "POLE.OVL"
$backupPath = Join-Path $PSScriptRoot "POLE.OVL.bak"
$sourcePath = Join-Path $PSScriptRoot "RGG-WORDS.txt"

$enc = [System.Text.Encoding]::GetEncoding(866)

$lines = Get-Content -LiteralPath $sourcePath -Encoding UTF8 |
    ForEach-Object { $_.Trim() } |
    Where-Object { $_ -ne "" }

if ($lines.Count -lt 2) {
    throw "RGG-WORDS.txt must contain a theme line and at least one word."
}

$themeLine = $lines[0]
$theme = if ($themeLine.Contains(":")) {
    $themeLine.Split(":", 2)[1].Trim()
} else {
    $themeLine
}

$words = @($lines | Select-Object -Skip 1)

function New-PascalRecord {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Text
    )

    $upper = $Text.ToUpperInvariant()
    $bytes = $enc.GetBytes($upper)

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

if ((Test-Path $outputPath) -and -not (Test-Path $backupPath)) {
    Copy-Item -LiteralPath $outputPath -Destination $backupPath
}

$records = New-Object System.Collections.Generic.List[byte]
foreach ($b in (New-CountRecord ([string]$words.Count))) {
    [void] $records.Add($b)
}

foreach ($word in $words) {
    foreach ($b in (New-PascalRecord $word)) {
        [void] $records.Add($b)
    }
    foreach ($b in (New-PascalRecord $theme)) {
        [void] $records.Add($b)
    }
}

[System.IO.File]::WriteAllBytes($outputPath, $records.ToArray())

Write-Host "Wrote $outputPath"
Write-Host "Theme: $theme"
Write-Host "Words: $($words.Count)"
