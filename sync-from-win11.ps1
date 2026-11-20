$ErrorActionPreference = "Stop"

$sourceDir = Join-Path $PSScriptRoot "..\openpole-win11"
$targetDir = Join-Path $PSScriptRoot "game"
$files = @(
    "OPENPOLE.EXE",
    "POLE.LIB",
    "POLE.FNT",
    "POLE.OVL",
    "RESTART.BAT"
)

New-Item -ItemType Directory -Force -Path $targetDir | Out-Null

foreach ($file in $files) {
    $source = Join-Path $sourceDir $file
    $target = Join-Path $targetDir $file

    if (-not (Test-Path $source)) {
        throw "Missing source file: $source"
    }

    Copy-Item -LiteralPath $source -Destination $target -Force
}

Write-Host "Synced game files into $targetDir"
