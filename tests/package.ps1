param([string]$ArchivePath, [string]$ExpectedVersion)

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
        $mediaRoot = Join-Path $root 'Media'
        $media = @(Get-ChildItem -LiteralPath $mediaRoot -File -Recurse | ForEach-Object {
            'Media/' + [System.IO.Path]::GetRelativePath($mediaRoot, $_.FullName).Replace('\', '/')
        })
        $expected = $runtime + $media + @('XPGoldTracker.toc', 'README.md', 'CHANGELOG.md', 'LICENSE')
        foreach ($file in $expected) {
            if (@($entries | Where-Object { $_ -ceq "XPGoldTracker/$file" }).Count -ne 1) {
                throw "Archive missing or duplicating $file."
            }
        }
        foreach ($entry in $entries) {
            if (-not $entry.StartsWith('XPGoldTracker/') -or $entry -match '(^|/)\.{1,2}(/|$)') {
                throw "Archive contains an unsafe path: $entry"
            }
            if ($entry.EndsWith('/')) { continue }
            if ($expected -cnotcontains $entry.Substring('XPGoldTracker/'.Length)) {
                throw "Archive contains an unexpected file: $entry"
            }
        }
        foreach ($file in $media) {
            $entry = $zip.GetEntry("XPGoldTracker/$file")
            $stream = $entry.Open()
            try {
                $hash = [System.Security.Cryptography.SHA256]::Create()
                try { $actual = [Convert]::ToHexString($hash.ComputeHash($stream)) } finally { $hash.Dispose() }
            } finally { $stream.Dispose() }
            $source = (Get-FileHash -LiteralPath (Join-Path $root $file) -Algorithm SHA256).Hash
            if ($actual -cne $source) { throw "Archive asset differs from source: $file" }
        }
    } finally { $zip.Dispose() }
}

if ($ArchivePath) {
    Assert-ArchiveContents $ArchivePath
    $archiveToc = Read-ArchiveToc $ArchivePath
    if (-not $ExpectedVersion) { $ExpectedVersion = $base }
    $expectedToc = [regex]::Replace($text, '(?m)^## Version: [^\r\n]*', "## Version: $ExpectedVersion")
    if ($archiveToc.Replace("`r`n", "`n") -cne $expectedToc.Replace("`r`n", "`n")) {
        throw 'Archive TOC differs from the source manifest or expected version.'
    }
    Write-Output 'Packager archive validation passed.'
    return
}

try {
    $stable = & $packager -OutputDirectory $output
    if ((Read-ArchiveToc $stable) -cne $text) { throw 'Stable TOC differs from source.' }
    Assert-ArchiveContents $stable
    $broken = Join-Path $output 'broken.zip'
    Copy-Item -LiteralPath $stable -Destination $broken
    $zip = [System.IO.Compression.ZipFile]::Open($broken, [System.IO.Compression.ZipArchiveMode]::Update)
    try { $zip.GetEntry('XPGoldTracker/Media/XPGoldTracker.tga').Delete() } finally { $zip.Dispose() }
    $failed = $false
    try { Assert-ArchiveContents $broken } catch { $failed = $true }
    if (-not $failed) { throw 'Accepted an archive with a missing asset.' }
    foreach ($suffix in @('alpha.1', 'beta.0', 'rc.2')) {
        $tag = "v$base-$suffix"
        $archive = & $packager -OutputDirectory $output -PrereleaseTag $tag
        if ([System.IO.Path]::GetFileName($archive) -cne "XPGoldTracker-$base-$suffix.zip") {
            throw "Unexpected archive name for $tag."
        }
        $expected = [regex]::Replace($text, '(?m)^## Version: [^\r\n]*', "## Version: $base-$suffix")
        if ((Read-ArchiveToc $archive) -cne $expected) { throw "Unexpected archive TOC for $tag." }
        Assert-ArchiveContents $archive
    }
    foreach ($tag in @('', "v$base", "v$base-alpha", "v$base-alpha.01", "v$base-ALPHA.1", 'v999999.0.0-rc.1', "v$base-alpha.1-extra")) {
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
