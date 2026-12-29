#!/usr/bin/env bash
# Install the shared instructions, rules and skills for the agents given as arguments.
# Files that would be replaced are moved to a backup folder first; existing symlinks
# are simply replaced.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
stamp="$(date +%Y%m%d-%H%M%S)"

usage() {
    echo "usage: $0 claude|codex|antigravity ..." >&2
    exit 1
}

# make_room <target folder> <path in it>: remove a symlink, or back up a file or folder
make_room() {
    local dst="$1/$2" backup="$1/ai-config-backup-$stamp/$2"
    mkdir -p "$(dirname "$dst")"
    if [ -L "$dst" ]; then
        rm "$dst"
    elif [ -e "$dst" ]; then
        mkdir -p "$(dirname "$backup")"
        mv "$dst" "$backup"
        echo "backed up $dst to $backup"
    fi
}

# link <path in this repo> <target folder> <path in it>
link() {
    local src="$repo/$1" dst="$2/$3"
    if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
        return
    fi
    make_room "$2" "$3"
    ln -s "$src" "$dst"
    echo "linked    $dst"
}

# link_rules <target folder>
link_rules() {
    local f
    for f in "$repo"/shared/rules/*.md; do
        link "shared/rules/$(basename "$f")" "$1" "rules/$(basename "$f")"
    done
}

# link_skills <target folder>
link_skills() {
    local d
    for d in "$repo"/shared/skills/*/; do
        link "shared/skills/$(basename "$d")" "$1" "skills/$(basename "$d")"
    done
}

# copy_once <path in this repo> <target folder>: copy a file, but never overwrite one
copy_once() {
    local src="$repo/$1" dst="$2/$(basename "$1")"
    if [ ! -e "$dst" ]; then
        mkdir -p "$2"
        cp "$src" "$dst"
        echo "copied    $dst"
    elif ! cmp -s "$src" "$dst"; then
        echo "$(basename "$dst") differs from the repo's copy; merge by hand:"
        echo "  diff $dst $src"
    fi
}

install_claude() {
    local target="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
    link shared/global.md "$target" CLAUDE.md
    link_rules "$target"
    link_skills "$target"

    # settings.json is copied, not linked: Claude Code edits it itself, and
    # machine-specific settings belong only on that machine.
    copy_once claude/settings.json "$target"
}

# Codex reads one global file and can't import others, so the rules that must always
# apply are joined into it, without their YAML headers.
install_codex() {
    local target="${CODEX_HOME:-$HOME/.codex}"
    local dst="$target/AGENTS.md"
    local marker="<!-- Built by ai-config/install.sh. Edit the files in ai-config instead. -->"
    local content
    content="$(
        echo "$marker"
        cd "$repo"
        awk '
            FNR == 1 { print ""; header = 0 }
            FNR == 1 && /^---$/ { header = 1; next }
            header && /^---$/ { header = 0; next }
            !header
        ' shared/global.md shared/rules/coding.md codex/language-rules.md
    )"

    if [ -L "$dst" ] || [ ! -e "$dst" ] || [ "$(cat "$dst")" != "$content" ]; then
        if [ -L "$dst" ] || [ ! -e "$dst" ] || [ "$(head -n 1 "$dst")" != "$marker" ]; then
            make_room "$target" AGENTS.md
        fi
        printf '%s\n' "$content" > "$dst"
        echo "built     $dst"
    fi
    link_rules "$target"
    link_skills "$HOME/.agents"

    # Copied, not linked: other tools may add their own hooks to this file.
    copy_once codex/hooks.json "$target"
}

install_antigravity() {
    link shared/global.md "$HOME/.gemini" GEMINI.md
    link_rules "$HOME/.gemini/config"
    link_skills "$HOME/.agents"
}

[ $# -gt 0 ] || usage
for agent in "$@"; do
    case "$agent" in
        claude | codex | antigravity) ;;
        *) usage ;;
    esac
done
for agent in "$@"; do "install_$agent"; done
