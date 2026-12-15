# Windows version of install.sh.
# Link this folder's Claude Code instructions into ~/.claude (or $env:CLAUDE_CONFIG_DIR)
# and copy settings.json if none exists. Files that would be replaced are moved
# to a backup folder first; existing symlinks are simply replaced.
# Creating symlinks needs Developer Mode or an administrator shell.
$ErrorActionPreference = 'Stop'

$repo = $PSScriptRoot
$target = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$backup = Join-Path $target "ai-config-backup-$(Get-Date -Format yyyyMMdd-HHmmss)"

# Check before moving anything, so a failure doesn't leave files backed up but not linked.
$probe = Join-Path ([IO.Path]::GetTempPath()) "ai-config-probe-$PID"
try {
    New-Item -ItemType SymbolicLink -Path $probe -Target $PSCommandPath | Out-Null
    Remove-Item -LiteralPath $probe
} catch {
    Write-Host 'Cannot create symlinks. Turn on Developer Mode (Settings > System > For developers) or run as administrator.'
    exit 1
}

# Link <path in this folder> [<path in target>, default: the same]
function Link([string]$rel, [string]$dstRel = $rel) {
    $src = Join-Path $repo $rel
    $dst = Join-Path $target $dstRel
    $item = Get-Item -LiteralPath $dst -Force -ErrorAction SilentlyContinue
    $isLink = $item -and $item.LinkType -eq 'SymbolicLink'
    if ($isLink -and "$($item.Target)" -eq $src) {
        return
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
    if ($isLink) {
        # Delete() removes only the link; Remove-Item on a directory link can recurse into its target.
        $item.Delete()
    } elseif ($item) {
        $bak = Join-Path $backup $dstRel
        New-Item -ItemType Directory -Force -Path (Split-Path $bak) | Out-Null
        Move-Item -LiteralPath $dst -Destination $bak
        Write-Host "backed up $dst to $bak"
    }
    New-Item -ItemType SymbolicLink -Path $dst -Target $src | Out-Null
    Write-Host "linked    $dst"
}

Link global-CLAUDE.md CLAUDE.md
Get-ChildItem (Join-Path $repo rules) -Filter *.md | ForEach-Object { Link "rules\$($_.Name)" }
Get-ChildItem (Join-Path $repo skills) -Directory | ForEach-Object { Link "skills\$($_.Name)" }

# settings.json is copied, not linked: Claude Code edits it itself, and
# machine-specific settings belong only on that machine.
$settings = Join-Path $target settings.json
$repoSettings = Join-Path $repo settings.json
if (-not (Test-Path -LiteralPath $settings)) {
    Copy-Item -LiteralPath $repoSettings -Destination $settings
    Write-Host "copied    $settings"
} elseif ((Get-FileHash $settings).Hash -ne (Get-FileHash $repoSettings).Hash) {
    Write-Host "settings.json differs from the repo's copy; merge by hand:"
    Write-Host "  git diff --no-index $settings $repoSettings"
}
