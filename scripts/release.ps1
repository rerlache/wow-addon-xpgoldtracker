param([string]$Version)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
function Git([string[]]$Arguments) { $result = & git -C $root @Arguments; if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') failed" }; return $result }
try {
    if (-not $Version) { $Version = (Read-Host 'Version tag').Trim() }
    if ($Version -cnotmatch '^v[0-9]+\.[0-9]+\.[0-9]+(?:-(?:alpha|beta|rc)\.(?:0|[1-9][0-9]*))?$') { throw 'Invalid version tag.' }
    if ((Git @('branch','--show-current')).Trim() -cne 'main') { throw 'Checkout main first.' }
    if (@(& git -C $root status --porcelain).Count -gt 0) { throw 'Uncommitted, staged or untracked changes detected. Aborting before tag creation/push.' }
    Git @('fetch','origin','main','--tags') | Out-Null
    $remote = (Git @('rev-parse','refs/remotes/origin/main')).Trim()
    $head = (Git @('rev-parse','HEAD')).Trim()
    $baseCommit = (Git @('merge-base','HEAD','refs/remotes/origin/main')).Trim()
    if ($baseCommit -cne $remote) { throw 'Local main is behind or diverged from origin/main.' }
    $localTag = & git -C $root tag --list $Version
    if ($localTag) { throw "Tag $Version already exists locally." }
    $remoteTag = & git -C $root ls-remote --tags origin "refs/tags/$Version"
    if ($LASTEXITCODE -ne 0 -or $remoteTag) { throw "Remote tag lookup failed or $Version already exists." }
    $base = ($Version.Substring(1) -split '-')[0]
    $toc = @(Get-ChildItem -LiteralPath $root -Filter '*.toc' -File)
    if ($toc.Count -ne 1) { throw 'Expected exactly one root TOC.' }
    $tocText = [IO.File]::ReadAllText($toc[0].FullName)
    if ($tocText -notmatch '(?m)^##[ \t]*Version[ \t]*:[ \t]*([^\s]+)' -or $Matches[1] -cne $base) { throw 'TOC version mismatch.' }
    $log = [IO.File]::ReadAllText((Join-Path $root 'CHANGELOG.md'))
    $expected = if ((Split-Path $root -Leaf) -eq 'wow-addon-reallyhooked') { $base } else { $Version.Substring(1) }
    if ($log -notmatch ('(?m)^##[ \t]+\[?' + [regex]::Escape($expected) + '\]?(?:[ \t]|$)')) { throw 'CHANGELOG heading missing.' }
    Write-Host "Ready to push main and annotated tag $Version to origin."
    if ((Read-Host 'Continue? [J/N]') -notmatch '^[JjYy]$') { return }
    if ($head -cne $remote) { Git @('push','origin','main') | Out-Null }
    Git @('tag','-a',$Version,'-m',"Release $Version") | Out-Null
    Git @('push','origin',"refs/tags/$Version") | Out-Null
    Write-Host "Pushed $Version. GitHub Actions handles validation and release."
} catch { Write-Error $_; exit 1 }
