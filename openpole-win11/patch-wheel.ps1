$ErrorActionPreference = 'Stop'

# OPENPOLE.EXE is a 16-bit DOS binary. These offsets are for the current build;
# verify every original instruction before patching either local game copy.
$patches = @(
    @{ Offset = 0x131BE; Before = [byte[]](0x08, 0x00); After = [byte[]](0x0C, 0x00) },
    @{ Offset = 0x2B88; Before = [byte[]](0x8B, 0x9F, 0x42, 0x20); After = [byte[]](0xE8, 0x26, 0x0E, 0x90) },
    @{ Offset = 0x39B1; Before = [byte[]](0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0); After = [byte[]](0x8B, 0x9F, 0x42, 0x20, 0x83, 0xF9, 0x08, 0x75, 0x03, 0xBB, 0x10, 0x00, 0xC3) },
    @{ Offset = 0x2DA6; Before = [byte[]](0x8B, 0x94, 0x2C, 0x20); After = [byte[]](0xE8, 0x38, 0xDE, 0x90) },
    @{ Offset = 0x0BE1; Before = [byte[]](0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0); After = [byte[]](0x8B, 0x94, 0x2C, 0x20, 0x83, 0x3E, 0x80, 0x24, 0x08, 0x75, 0x03, 0xBA, 0x32, 0x00, 0xC3) }
)

$paths = @(
    (Join-Path $PSScriptRoot 'OPENPOLE.EXE'),
    (Join-Path $PSScriptRoot '..\openpole-web\game\OPENPOLE.EXE')
)
$files = foreach ($path in $paths) {
    $bytes = [System.IO.File]::ReadAllBytes($path)
    if ($bytes.Length -notin @(80452, 80520)) { throw "Unexpected executable size: $path" }
    $state = @()
    foreach ($patch in $patches) {
        $actual = [byte[]]::new($patch.Before.Length)
        [Array]::Copy($bytes, $patch.Offset, $actual, 0, $actual.Length)
        $matchesBefore = [Convert]::ToHexString($actual) -eq [Convert]::ToHexString($patch.Before)
        $matchesAfter = [Convert]::ToHexString($actual) -eq [Convert]::ToHexString($patch.After)
        if (-not $matchesBefore -and -not $matchesAfter) {
            throw "Unexpected bytes in ${path} at offset 0x$($patch.Offset.ToString('X'))"
        }
        $state += $matchesAfter
    }
    if ($state.Contains($true) -and $state.Contains($false)) { throw "Partially patched executable: $path" }
    @{ Path = $path; Bytes = $bytes; Patched = $state[0] }
}

foreach ($file in $files) {
    if ($file.Patched) {
        Write-Host "Already patched: $($file.Path)"
        continue
    }
    foreach ($patch in $patches) {
        [Array]::Copy($patch.After, 0, $file.Bytes, $patch.Offset, $patch.After.Length)
    }
    [System.IO.File]::WriteAllBytes($file.Path, $file.Bytes)
    Write-Host "Patched: $($file.Path)"
}
