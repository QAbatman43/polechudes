$ErrorActionPreference = 'Stop'

# OPENPOLE.EXE is a 16-bit DOS binary. Validate known bytes before changing
# either copy; the 50-point sector requires both a sprite and score override.
$initialPatches = @(
    @{ Offset = 0x131BE; Before = [byte[]](0x08, 0x00); After = [byte[]](0x0C, 0x00) },
    @{ Offset = 0x2B88; Before = [byte[]](0x8B, 0x9F, 0x42, 0x20); After = [byte[]](0xE8, 0x26, 0x0E, 0x90) },
    @{ Offset = 0x39B1; Before = [byte[]](0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0); After = [byte[]](0x8B, 0x9F, 0x42, 0x20, 0x83, 0xF9, 0x08, 0x75, 0x03, 0xBB, 0x10, 0x00, 0xC3) },
    @{ Offset = 0x2DA6; Before = [byte[]](0x8B, 0x94, 0x2C, 0x20); After = [byte[]](0xE8, 0x38, 0xDE, 0x90) },
    @{ Offset = 0x0BE1; Before = [byte[]](0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0); After = [byte[]](0x8B, 0x94, 0x2C, 0x20, 0x83, 0x3E, 0x80, 0x24, 0x08, 0x75, 0x03, 0xBA, 0x32, 0x00, 0xC3) }
)
$swapPatches = @(
    @{ Offset = 0x131BC; Before = [byte[]](0x0C, 0x00); After = [byte[]](0x0B, 0x00) },
    @{ Offset = 0x131C0; Before = [byte[]](0x0B, 0x00); After = [byte[]](0x0C, 0x00) },
    @{ Offset = 0x39B7; Before = [byte[]](0x08); After = [byte[]](0x0A) },
    @{ Offset = 0x0BE9; Before = [byte[]](0x08); After = [byte[]](0x0A) }
)

function Test-Patches($bytes, $patches, $side) {
    foreach ($patch in $patches) {
        $expected = $patch[$side]
        $actual = [byte[]]::new($expected.Length)
        [Array]::Copy($bytes, $patch.Offset, $actual, 0, $actual.Length)
        if ([Convert]::ToHexString($actual) -ne [Convert]::ToHexString($expected)) {
            return $false
        }
    }
    return $true
}

function Set-Patches($bytes, $patches) {
    foreach ($patch in $patches) {
        [Array]::Copy($patch.After, 0, $bytes, $patch.Offset, $patch.After.Length)
    }
}

$paths = @(
    (Join-Path $PSScriptRoot 'OPENPOLE.EXE'),
    (Join-Path $PSScriptRoot '..\openpole-web\game\OPENPOLE.EXE')
)
$files = foreach ($path in $paths) {
    $bytes = [System.IO.File]::ReadAllBytes($path)
    if ($bytes.Length -notin @(80452, 80520)) { throw "Unexpected executable size: $path" }
    $stable = $initialPatches | Where-Object { $_.Offset -in @(0x131BE, 0x2B88, 0x2DA6) }
    if ((Test-Patches $bytes $stable 'After') -and (Test-Patches $bytes $swapPatches 'After')) {
        $state = 'final'
    } elseif ((Test-Patches $bytes $initialPatches 'After') -and (Test-Patches $bytes $swapPatches 'Before')) {
        $state = 'intermediate'
    } elseif (Test-Patches $bytes $initialPatches 'Before') {
        $state = 'original'
    } else {
        throw "Unexpected wheel data in $path"
    }
    @{ Path = $path; Bytes = $bytes; State = $state }
}

foreach ($file in $files) {
    if ($file.State -eq 'final') {
        Write-Host "Already patched: $($file.Path)"
        continue
    }
    if ($file.State -eq 'original') {
        Set-Patches $file.Bytes $initialPatches
    }
    Set-Patches $file.Bytes $swapPatches
    [System.IO.File]::WriteAllBytes($file.Path, $file.Bytes)
    Write-Host "Patched: $($file.Path)"
}
