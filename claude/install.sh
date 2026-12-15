#!/usr/bin/env bash
# Link this folder's Claude Code instructions into ~/.claude (or $CLAUDE_CONFIG_DIR)
# and copy settings.json if none exists. Files that would be replaced are moved
# to a backup folder first; existing symlinks are simply replaced.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
target="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
backup="$target/ai-config-backup-$(date +%Y%m%d-%H%M%S)"

# link <path in this folder> [<path in target>, default: the same]
link() {
    local src="$repo/$1" rel="${2:-$1}"
    local dst="$target/$rel"
    if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
        return
    fi
    mkdir -p "$(dirname "$dst")"
    if [ -L "$dst" ]; then
        rm "$dst"
    elif [ -e "$dst" ]; then
        mkdir -p "$(dirname "$backup/$rel")"
        mv "$dst" "$backup/$rel"
        echo "backed up $dst to $backup/$rel"
    fi
    ln -s "$src" "$dst"
    echo "linked    $dst"
}

link global-CLAUDE.md CLAUDE.md
for f in "$repo"/rules/*.md; do link "rules/$(basename "$f")"; done
for d in "$repo"/skills/*/; do link "skills/$(basename "$d")"; done

# settings.json is copied, not linked: Claude Code edits it itself, and
# machine-specific settings belong only on that machine.
if [ ! -e "$target/settings.json" ]; then
    cp "$repo/settings.json" "$target/settings.json"
    echo "copied    $target/settings.json"
elif ! cmp -s "$repo/settings.json" "$target/settings.json"; then
    echo "settings.json differs from the repo's copy; merge by hand:"
    echo "  diff $target/settings.json $repo/settings.json"
fi
