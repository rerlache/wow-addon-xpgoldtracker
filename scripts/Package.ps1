<# Builds a clean XPGoldTracker/XPGoldTracker.toc archive, without developer files. #>
[CmdletBinding()]
param([string]$OutputDirectory = (Join-Path $PSScriptRoot '../dist'))

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$toc = Join-Path $repo 'XPGoldTracker.toc'
$lines = Get-Content -LiteralPath $toc
$versionLine = $lines | Where-Object { $_ -match '^## Version: ([0-9]+\.[0-9]+\.[0-9]+)$' }
if (-not $versionLine -or $versionLine -notmatch '^## Version: ([0-9]+\.[0-9]+\.[0-9]+)$') {
    throw 'Missing or invalid release version.'
}
$version = $Matches[1]
$files = @('XPGoldTracker.toc', 'README.md', 'CHANGELOG.md', 'LICENSE')
$files += $lines | Where-Object { $_.Trim() -ne '' -and -not $_.TrimStart().StartsWith('#') } |
ForEach-Object { $_.Trim() -replace '\\', '/' }
$files += Get-ChildItem -LiteralPath (Join-Path $repo 'Media') -File |
Where-Object { $_.Extension -in '.tga', '.blp', '.ttf' } |
ForEach-Object { 'Media/' + $_.Name }
$files += Get-ChildItem -LiteralPath (Join-Path $repo 'Assets') -Filter '*.png' -File |
ForEach-Object { 'Assets/' + $_.Name }
if (($files | Select-Object -Unique).Count -ne $files.Count) { throw 'Duplicate package entry.' }

$stage = Join-Path ([System.IO.Path]::GetTempPath()) ('xpgold-package-' + [guid]::NewGuid().ToString('N'))
$addon = Join-Path $stage 'XPGoldTracker'
try {
    foreach ($file in $files) {
        if ($file -notmatch '^([A-Za-z0-9_/-]+\.(lua|toc|md|png|tga|blp|ttf)|LICENSE)$' -or $file.Contains('..')) {
            throw "Unsafe package entry: $file"
        }
        $source = Join-Path $repo $file
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing package file: $file" }
        $destination = Join-Path $addon $file
        New-Item -ItemType Directory -Force -Path (Split-Path $destination) | Out-Null
        Copy-Item -LiteralPath $source -Destination $destination
    }
    New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
    $archive = Join-Path $OutputDirectory "XPGoldTracker-$version.zip"
    Compress-Archive -LiteralPath $addon -DestinationPath $archive -Force
    Write-Output ([System.IO.Path]::GetFullPath($archive))
}
finally {
    # This uniquely named temporary directory is the only directory ever removed.
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}