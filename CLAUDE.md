# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Claude Code configuration (global instructions, rules, skills, settings) kept in git and installed into `~/.claude` by `claude/install.sh` (Linux, macOS) or `claude/install.ps1` (Windows). The two scripts do the same thing; change both together. `README.md` covers prerequisites, install and update.

There is no build or test suite. To check an installer without touching the real config, install into a scratch directory:

```sh
CLAUDE_CONFIG_DIR="$(mktemp -d)" claude/install.sh
```

## How the pieces connect

| Repo file | Installed as | How |
|---|---|---|
| `claude/global-CLAUDE.md` | `~/.claude/CLAUDE.md` | symlink |
| `claude/rules/<name>.md` | `~/.claude/rules/<name>.md` | symlink, one per file |
| `claude/skills/<name>/` | `~/.claude/skills/<name>/` | symlink, one per directory |
| `claude/settings.json` | `~/.claude/settings.json` | copied once, only if absent |

Consequences:

- Editing a file under `~/.claude` that is a symlink edits this repo, and vice versa. Changes to `global-CLAUDE.md`, rules and skills apply to every Claude session on the machine at once.
- `global-CLAUDE.md` must keep that name: a file named `CLAUDE.md` here would load as this repo's own instructions.
- `global-CLAUDE.md` is also pasted into claude.ai for general chats, so keep it free of anything about files, tools or code. That goes in `claude/rules/coding.md`.
- `settings.json` here is only a template. Claude Code rewrites the installed copy, so the two drift; changes to the repo copy reach a machine only by hand-merging.
- A new rule or skill is not active until the installer is rerun.

## Rules and skills

- A rule with a `paths:` frontmatter list of globs loads only when Claude works on matching files (`julia.md`, `python.md`). A rule without frontmatter loads in every session (`coding.md`, `context7.md`).
- A skill is a directory with `SKILL.md`, whose frontmatter has `name` and `description`. The description decides when Claude loads the skill, so it lists the tasks and keywords it should trigger on.
- `README.md` lists each rule and what it applies to; update it when adding, removing or rescoping one.
- Everything here is shared across machines and accounts and loaded into Claude's context, so it follows the paths-and-privacy rules in `claude/rules/coding.md` and the writing rules in `global-CLAUDE.md`.
