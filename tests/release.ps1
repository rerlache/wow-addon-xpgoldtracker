$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$fixture = Join-Path ([System.IO.Path]::GetTempPath()) ('xgt-release-test-' + [guid]::NewGuid().ToString('N'))
$scripts = Join-Path $fixture 'scripts'
$notes = Join-Path $fixture 'notes.md'
New-Item -ItemType Directory -Path $scripts -Force | Out-Null
try {
    Copy-Item -LiteralPath (Join-Path $root 'scripts\PrepareRelease.ps1') -Destination $scripts
    $prepare = Join-Path $scripts 'PrepareRelease.ps1'
    $toc = Join-Path $fixture 'XPGoldTracker.toc'
    $changelog = Join-Path $fixture 'CHANGELOG.md'
    [System.IO.File]::WriteAllText($toc, "## Version: 2.2.0`n## X-Curse-Project-ID: 42`n")
    [System.IO.File]::WriteAllText($changelog, @"
# Changelog
## Unreleased
- Future changes.
## 2.2.0-beta.1
- Beta changes.
## 2.2.0
- Stable changes.
"@)
    & $prepare -Tag 'v2.2.0' -OutputPath $notes | Out-Null
    if ((Get-Content -LiteralPath $notes -Raw).Trim() -cne '- Stable changes.') { throw 'Incorrect stable notes.' }
    & $prepare -Tag 'v2.2.0-beta.1' -AllowPrerelease -OutputPath $notes | Out-Null
    if ((Get-Content -LiteralPath $notes -Raw).Trim() -cne '- Beta changes.') { throw 'Incorrect pre-release notes.' }

    foreach ($tag in @('v2.3.0', 'v02.2.0', 'v2.2.0-beta.1')) {
        $failed = $false
        try { & $prepare -Tag $tag -OutputPath $notes | Out-Null } catch { $failed = $true }
        if (-not $failed) { throw "Accepted invalid stable tag: $tag" }
    }
    foreach ($tag in @('v2.2.0-beta', 'v2.2.0-beta.01', 'v2.2.0-beta.2', 'v2.3.0-beta.1')) {
        $failed = $false
        try { & $prepare -Tag $tag -AllowPrerelease -OutputPath $notes | Out-Null } catch { $failed = $true }
        if (-not $failed) { throw "Accepted invalid pre-release: $tag" }
    }
    [System.IO.File]::WriteAllText($changelog, "## Unreleased`n- Future.`n## 2.2.0`n### Changed`n`n")
    $failed = $false
    try { & $prepare -Tag 'v2.2.0' -OutputPath $notes | Out-Null } catch { $failed = $true }
    if (-not $failed) { throw 'Accepted empty release notes.' }

    [System.IO.File]::WriteAllText($changelog, "## 2.2.0`n- One.`n## 2.2.0`n- Two.`n")
    $failed = $false
    try { & $prepare -Tag 'v2.2.0' -OutputPath $notes | Out-Null } catch { $failed = $true }
    if (-not $failed) { throw 'Accepted duplicate release sections.' }

    [System.IO.File]::WriteAllText($toc, "## Version: 2.2.0`n## X-Curse-Project-ID: 0`n")
    $failed = $false
    try { & $prepare -Tag 'v2.2.0' -OutputPath $notes | Out-Null } catch { $failed = $true }
    if (-not $failed) { throw 'Accepted an invalid CurseForge project ID.' }
    Write-Output 'Release metadata tests passed.'
} finally {
    if (Test-Path -LiteralPath $fixture) { Remove-Item -LiteralPath $fixture -Recurse -Force }
}
