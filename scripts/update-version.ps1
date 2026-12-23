$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
function Git([string[]]$Arguments) { $result = & git -C $root @Arguments; if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') failed" }; return $result }
try {
    if ((Git @('branch','--show-current')).Trim() -cne 'main') { throw 'Checkout main first.' }
    if (@(& git -C $root status --porcelain).Count -gt 0) { throw 'Working tree contains staged, unstaged or untracked files. Commit or stash them first.' }
    $version = (Read-Host 'Version (vX.Y.Z or vX.Y.Z-alpha/beta/rc.N)').Trim()
    if ($version -cnotmatch '^v[0-9]+\.[0-9]+\.[0-9]+(?:-(?:alpha|beta|rc)\.(?:0|[1-9][0-9]*))?$') { throw 'Invalid version.' }
    $base = ($version.Substring(1) -split '-')[0]
    $toc = @(Get-ChildItem -LiteralPath $root -Filter '*.toc' -File)
    if ($toc.Count -ne 1) { throw 'Expected exactly one root TOC file.' }
    $tocText = [IO.File]::ReadAllText($toc[0].FullName)
    if ($tocText -notmatch '(?m)^##[ \t]*Version[ \t]*:[ \t]*\S+') { throw 'TOC Version field missing.' }
    $changelog = Join-Path $root 'CHANGELOG.md'
    if (-not (Test-Path $changelog)) { throw 'CHANGELOG.md missing.' }
    $oldLog = [IO.File]::ReadAllText($changelog)
    $notes = @()
    Write-Host 'Enter release notes, one per line. Empty line finishes.'
    while ($true) { $line = Read-Host 'Note'; if ([string]::IsNullOrWhiteSpace($line)) { break }; $notes += '- ' + ($line -replace '^\s*[-*]\s*','') }
    if ($notes.Count -eq 0) { throw 'At least one release note is required.' }
    $heading = if ((Split-Path $root -Leaf) -eq 'wow-addon-reallyhooked') { "## $base" } else { "## $($version.Substring(1))" }
    $newLog = "$heading`n`n$($notes -join "`n")`n`n" + $oldLog.TrimStart([char[]]@("`r","`n"))
    $newToc = [regex]::Replace($tocText,'(?m)^(##[ \t]*Version[ \t]*:[ \t]*)\S+', { param($m) $m.Groups[1].Value + $base },1)
    Write-Host "Version: $version; TOC: $base; Changelog: $heading"
    if ((Read-Host 'Write and commit version files? [J/N]') -notmatch '^[JjYy]$') { return }
    $utf8 = [Text.UTF8Encoding]::new($false)
    [IO.File]::WriteAllText($toc[0].FullName,$newToc,$utf8)
    [IO.File]::WriteAllText($changelog,$newLog,$utf8)
    Git @('add','--',$toc[0].Name,'CHANGELOG.md') | Out-Null
    Git @('commit','-m',"chore: prepare $version") | Out-Null
    Write-Host "Prepared $version."
    if ($version -notmatch '-') {
        if ((Read-Host 'Run release.ps1 now? [J/N]') -match '^[JjYy]$') { & (Join-Path $PSScriptRoot 'release.ps1') -Version $version }
    } else { Write-Host 'Prerelease prepared but not tagged. Run scripts/release.ps1 -Version VERSION to publish it.' }
} catch { Write-Error $_; exit 1 }
