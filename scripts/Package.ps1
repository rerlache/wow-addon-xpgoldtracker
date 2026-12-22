<# Builds a clean XPGoldTracker/XPGoldTracker.toc archive, without developer files. #>
[CmdletBinding()]
param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot '../dist'),
    [string]$PrereleaseTag
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$toc = Join-Path $repo 'XPGoldTracker.toc'
$lines = Get-Content -LiteralPath $toc
$versionLines = @($lines | Where-Object { $_ -match '^## Version:' })
if ($versionLines.Count -ne 1 -or $versionLines[0] -notmatch '^## Version: ([0-9]+\.[0-9]+\.[0-9]+)$') {
    throw 'Missing or invalid release version.'
}
$version = $Matches[1]
if ($PSBoundParameters.ContainsKey('PrereleaseTag')) {
    if ($PrereleaseTag -cnotmatch '^v(?<base>(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*))-(alpha|beta|rc)\.(0|[1-9]\d*)$') {
        throw "Invalid pre-release tag '$PrereleaseTag'."
    }
    if ($Matches.base -cne $version) {
        throw "Pre-release tag '$PrereleaseTag' does not match TOC version '$version'."
    }
    $version = $PrereleaseTag.Substring(1)
}
$files = @('XPGoldTracker.toc', 'README.md', 'CHANGELOG.md', 'LICENSE')
$files += $lines | Where-Object { $_.Trim() -ne '' -and -not $_.TrimStart().StartsWith('#') } |
ForEach-Object { $_.Trim() -replace '\\', '/' }
$media = Join-Path $repo 'Media'
$files += Get-ChildItem -LiteralPath $media -File -Recurse |
ForEach-Object { 'Media/' + [System.IO.Path]::GetRelativePath($media, $_.FullName).Replace('\', '/') }
if (($files | Select-Object -Unique).Count -ne $files.Count) { throw 'Duplicate package entry.' }

$stage = Join-Path ([System.IO.Path]::GetTempPath()) ('xpgold-package-' + [guid]::NewGuid().ToString('N'))
$addon = Join-Path $stage 'XPGoldTracker'
try {
    foreach ($file in $files) {
        if ($file -notmatch '^([A-Za-z0-9_./-]+|LICENSE)$' -or $file.Contains('..')) {
            throw "Unsafe package entry: $file"
        }
        $source = Join-Path $repo $file
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing package file: $file" }
        $destination = Join-Path $addon $file
        New-Item -ItemType Directory -Force -Path (Split-Path $destination) | Out-Null
        Copy-Item -LiteralPath $source -Destination $destination
    }
    if ($PSBoundParameters.ContainsKey('PrereleaseTag')) {
        $stagedToc = Join-Path $addon 'XPGoldTracker.toc'
        $contents = [System.IO.File]::ReadAllText($stagedToc)
        $contents = [regex]::Replace($contents, '(?m)^## Version: [^\r\n]*', "## Version: $version")
        [System.IO.File]::WriteAllText($stagedToc, $contents, [System.Text.UTF8Encoding]::new($false))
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