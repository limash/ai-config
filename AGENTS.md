# ai-config

Instructions, rules and skills shared by Claude Code, Codex and Antigravity. See `README.md` for the
layout, where each agent gets the files, and the install steps.

- Files in `shared/` are symlinked into the agents' global folders. An edit here changes every
  session on the machine at once. A new rule or skill needs a rerun of the installer.
- Codex gets a built copy of `shared/global.md`, `coding.md` and
  `codex/language-rules.md`. After you edit one of them, tell the user to run `./install.sh codex`.
- Each rule needs a YAML header for two agents: `paths` for Claude Code (left out if the rule always
  applies), and `trigger`, `globs` and `description` for Antigravity. Keep `paths` and `globs` equal.
- A new rule that always applies must also be added to the list of joined files in `install.sh`. A new
  rule for some file types must be added to `codex/language-rules.md`.
- Keep the text in `shared/` neutral: no paths, tools or commands that only one agent has, unless the
  text says what the others do.
- `claude/settings.json` and `codex/hooks.json` are only templates, copied once. Edits to them do not
  change the installed copies. Keep the reminder text in both the same, except for the file name.
- Windows has no installer; `README.md` lists which files to copy where. Keep that list in step
  with `install.sh`.
- Test the installer in a scratch home:
  `env -u CLAUDE_CONFIG_DIR -u CODEX_HOME HOME="$(mktemp -d)" ./install.sh claude codex antigravity`
- `shared/global.md` is also pasted into web chats (claude.ai, ChatGPT, Gemini). Keep files, tools
  and code out of it; those go in `shared/rules/coding.md`. Do not rename it to `AGENTS.md` or
  `CLAUDE.md`, or agents that work in `shared/` load it as project instructions.
- Update the rules list in `README.md` when you add, remove or rescope a rule.
- Before you edit, read `shared/global.md` (writing) and `shared/rules/coding.md` (privacy, code,
  git), unless they are already loaded. They apply to this repo too.
