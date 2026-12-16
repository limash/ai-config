# ai-config

Claude Code configuration, installed into `~/.claude`. See `README.md` for the layout and install steps.

- Rules, skills and `claude/global-CLAUDE.md` are symlinked into `~/.claude`. An edit here changes
  every Claude session on the machine at once. A new rule or skill needs a rerun of the installer.
- `claude/settings.json` is only a template, copied once. Edits to it do not change the installed copy.
- `claude/install.sh` and `claude/install.ps1` do the same thing. Change both together.
- Test the installer in a scratch directory: `CLAUDE_CONFIG_DIR="$(mktemp -d)" claude/install.sh`
- `claude/global-CLAUDE.md` is also pasted into claude.ai. Keep files, tools and code out of it;
  those go in `claude/rules/coding.md`. Do not rename it to `CLAUDE.md`, or it loads as this
  repo's own instructions.
- Update the rules list in `README.md` when you add, remove or rescope a rule.
- Before you edit, read `claude/global-CLAUDE.md` (writing) and `claude/rules/coding.md` (privacy,
  code, git), unless they are already loaded. They apply to this repo too.
