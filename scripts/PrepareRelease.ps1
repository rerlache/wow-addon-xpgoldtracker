[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Tag,
    [string]$OutputPath,
    [switch]$AllowPrerelease
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $OutputPath = Join-Path $repositoryRoot '.release-notes.md'
}

$tagPattern = '^v(?<version>(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*))'
$tagPattern += if ($AllowPrerelease) { '-(alpha|beta|rc)(\.(0|[1-9]\d*))?$' } else { '$' }
if ($Tag -notmatch $tagPattern) {
    if ($AllowPrerelease) {
        throw "Pre-release tag '$Tag' must use vMAJOR.MINOR.PATCH-alpha|beta|rc[.N] format."
    }
    throw "Release tag '$Tag' must use stable vMAJOR.MINOR.PATCH format."
}
$version = $Matches.version

$tocPath = Join-Path $repositoryRoot 'XPGoldTracker.toc'
$tocContents = Get-Content -LiteralPath $tocPath -Raw
$versionMatches = [regex]::Matches($tocContents, '(?m)^## Version: (\d+\.\d+\.\d+)\s*$')
if ($versionMatches.Count -ne 1) {
    throw 'The TOC must contain exactly one valid ## Version directive.'
}
if ($versionMatches[0].Groups[1].Value -ne $version) {
    throw "Tag '$Tag' does not match TOC version '$($versionMatches[0].Groups[1].Value)'."
}
$projectMatches = [regex]::Matches($tocContents, '(?m)^## X-Curse-Project-ID: (\d+)\s*$')
if ($projectMatches.Count -ne 1) {
    throw 'The TOC must contain exactly one numeric X-Curse-Project-ID directive.'
}

$changelogPath = Join-Path $repositoryRoot 'CHANGELOG.md'
$changelogLines = @(Get-Content -LiteralPath $changelogPath)
$releaseHeading = '^##\s+' + [regex]::Escape($version) + '(?:\s|$)'
$headingIndex = -1
for ($index = 0; $index -lt $changelogLines.Count; $index++) {
    if ($changelogLines[$index] -match '^##\s+') {
        if ($changelogLines[$index] -notmatch $releaseHeading) {
            throw "The latest CHANGELOG.md section must be for version '$version'."
        }
        $headingIndex = $index
        break
    }
}
if ($headingIndex -lt 0) {
    throw "CHANGELOG.md has no release section for version '$version'."
}

$endIndex = $changelogLines.Count
for ($index = $headingIndex + 1; $index -lt $changelogLines.Count; $index++) {
    if ($changelogLines[$index] -match '^##\s+') {
        $endIndex = $index
        break
    }
}
if ($endIndex -le ($headingIndex + 1)) {
    throw "CHANGELOG.md release section '$version' is empty."
}

$releaseNotes = ($changelogLines[($headingIndex + 1)..($endIndex - 1)] -join "`n").Trim()
if ([string]::IsNullOrWhiteSpace($releaseNotes)) {
    throw "CHANGELOG.md release section '$version' is empty."
}

$outputDirectory = Split-Path -Parent $OutputPath
if (-not [string]::IsNullOrWhiteSpace($outputDirectory)) {
    New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
}
[System.IO.File]::WriteAllText($OutputPath, $releaseNotes + "`n", [System.Text.UTF8Encoding]::new($false))
Write-Output "Validated $Tag against TOC and CHANGELOG; wrote release notes to $OutputPath."
