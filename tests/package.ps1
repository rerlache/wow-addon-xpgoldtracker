$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$packager = Join-Path $root 'scripts\Package.ps1'
$toc = Join-Path $root 'XPGoldTracker.toc'
$original = [System.IO.File]::ReadAllBytes($toc)
$text = [System.Text.Encoding]::UTF8.GetString($original)
$match = [regex]::Match($text, '(?m)^## Version: ([0-9]+\.[0-9]+\.[0-9]+)\r?$')
if (-not $match.Success) { throw 'No source TOC version.' }
$base = $match.Groups[1].Value
$output = Join-Path ([System.IO.Path]::GetTempPath()) ('xgt-package-test-' + [guid]::NewGuid().ToString('N'))

function Read-ArchiveToc($archive) {
    $zip = [System.IO.Compression.ZipFile]::OpenRead($archive)
    try {
        $entries = @($zip.Entries | Where-Object { $_.FullName -eq 'XPGoldTracker/XPGoldTracker.toc' })
        if ($entries.Count -ne 1) { throw 'Archive must contain exactly one top-level addon TOC.' }
        $reader = [System.IO.StreamReader]::new($entries[0].Open())
        try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
    } finally { $zip.Dispose() }
}

function Assert-ArchiveContents($archive) {
    $zip = [System.IO.Compression.ZipFile]::OpenRead($archive)
    try {
        $entries = @($zip.Entries | ForEach-Object { $_.FullName.Replace('\', '/') })
        $runtime = @($text -split "`r?`n" | Where-Object { $_ -match '^\s*[^#\s].*\.lua\s*$' } |
            ForEach-Object { $_.Trim().Replace('\', '/') })
        foreach ($file in $runtime + @('XPGoldTracker.toc', 'README.md', 'CHANGELOG.md', 'LICENSE', 'Media/XPGoldTracker.tga')) {
            if (@($entries | Where-Object { $_ -ceq "XPGoldTracker/$file" }).Count -ne 1) {
                throw "Archive missing or duplicating $file."
            }
        }
        if (@($entries | Where-Object { $_ -match '^XPGoldTracker/(tests|Assets|scripts)/' }).Count -ne 0) {
            throw 'Archive contains development-only files.'
        }
    } finally { $zip.Dispose() }
}

try {
    $stable = & $packager -OutputDirectory $output
    if ((Read-ArchiveToc $stable) -cne $text) { throw 'Stable TOC differs from source.' }
    Assert-ArchiveContents $stable
    foreach ($suffix in @('alpha', 'beta.0', 'rc.2')) {
        $tag = "v$base-$suffix"
        $archive = & $packager -OutputDirectory $output -PrereleaseTag $tag
        if ([System.IO.Path]::GetFileName($archive) -cne "XPGoldTracker-$base-$suffix.zip") {
            throw "Unexpected archive name for $tag."
        }
        $expected = [regex]::Replace($text, '(?m)^## Version: [^\r\n]*', "## Version: $base-$suffix")
        if ((Read-ArchiveToc $archive) -cne $expected) { throw "Unexpected archive TOC for $tag." }
        Assert-ArchiveContents $archive
    }
    foreach ($tag in @('', "v$base", "v$base-alpha.01", "v$base-ALPHA", 'v999999.0.0-rc.1', "v$base-alpha.1-extra")) {
        $failed = $false
        try { & $packager -OutputDirectory $output -PrereleaseTag $tag | Out-Null } catch { $failed = $true }
        if (-not $failed) { throw "Invalid pre-release tag was accepted: '$tag'." }
    }
    if ([Convert]::ToBase64String([System.IO.File]::ReadAllBytes($toc)) -cne [Convert]::ToBase64String($original)) {
        throw 'Packaging changed the source TOC.'
    }
    Write-Output 'Package tests passed.'
} finally {
    if (Test-Path -LiteralPath $output) { Remove-Item -LiteralPath $output -Recurse -Force }
}
