# ai-config

Configuration files for AI coding tools.

## Claude Code (`claude/`)

| Path | What it is |
|---|---|
| `global-CLAUDE.md` | General instructions (how to think and write) loaded in every session, installed as `~/.claude/CLAUDE.md`; also used on [claude.ai](#claudeai) |
| `rules/` | Topic rules: `coding.md` (files, code, git) and `context7.md` (library docs) load in every session, `julia.md` for `.jl` files, `python.md` for `.py` and `pyproject.toml` files |
| `skills/` | Skills Claude loads when a task matches, or you call as `/name` |
| `settings.json` | Model, effort, permission mode, plugins, reminder hook (repeats the main writing rules with each prompt) |

`global-CLAUDE.md` is not named `CLAUDE.md` so that a Claude session started in this repo doesn't load it as the repo's own instructions.

### Prerequisites

Without these, the matching rules and plugins don't work.

- [Claude Code](https://code.claude.com/docs/en/setup)
- [uv](https://docs.astral.sh/uv/getting-started/installation/), for Python
- [juliaup](https://julialang.org/install/), for Julia
- Language servers used by the plugins in `settings.json`:
  ```sh
  julia -e 'using Pkg; Pkg.add("LanguageServer")'   # Julia, into the default environment
  uv tool install basedpyright                       # Python
  ```
  Julia has a separate default environment for each minor version, so add `LanguageServer` again after updating, e.g. from 1.13 to 1.14.
- Context7, which serves current library documentation. A key is optional but raises the rate limit; get one at https://context7.com/dashboard, then:
  ```sh
  claude mcp add --scope user --transport http context7 https://mcp.context7.com/mcp \
    --header "Authorization: Bearer <your-key>"
  ```

### Recommended tools

Claude uses these command-line tools in any project.

| Tool | Recommendation | What for |
|---|---|---|
| [ripgrep](https://github.com/BurntSushi/ripgrep#installation) (`rg`) | Strong | Fast text search across files |
| [jq](https://jqlang.org/download/) | Strong | Reading and editing JSON, such as Claude Code's settings |
| [GitHub CLI](https://github.com/cli/cli#installation) (`gh`) | Strong | Pull requests, issues and CI results; run `gh auth login` once |
| [ShellCheck](https://github.com/koalaman/shellcheck#installing) | Useful | Finding bugs in shell scripts |
| [Ruff](https://docs.astral.sh/ruff/installation/) | Useful | Linting and formatting Python outside a uv project: `uv tool install ruff` |
| [Node.js](https://nodejs.org/en/download) | Optional | JavaScript tools (`npm`, `npx`) |
| [Poppler](https://poppler.freedesktop.org/) (`pdftoppm`) | Optional | Reading long PDFs page by page |

### Install

```sh
git clone <repo-url> ~/src/ai-config
~/src/ai-config/claude/install.sh
```

`install.sh` puts the files into `~/.claude`:

- `global-CLAUDE.md` (as `CLAUDE.md`), each rule and each skill are **symlinked**, so `git pull` updates them at once.
- `settings.json` is **copied** if `~/.claude/settings.json` doesn't exist. Claude Code edits this file itself (plugins, `/config`), so it isn't linked. If yours already exists and differs, the script prints the `diff` command; merge by hand.
- Any file it would replace is moved to `~/.claude/ai-config-backup-<date>/` first.

Running it again is safe. Set `CLAUDE_CONFIG_DIR` to install somewhere other than `~/.claude`.

On Windows there is no installer. Clone the repo, then copy these files from its `claude\` folder into `%USERPROFILE%\.claude` (for example `C:\Users\<you>\.claude`):

| From `claude\` | To `%USERPROFILE%\.claude\` |
|---|---|
| `global-CLAUDE.md` | `CLAUDE.md` (renamed) |
| each file in `rules\` | `rules\` |
| each folder in `skills\` | `skills\` |
| `settings.json` | `settings.json`, only if you don't have one yet; otherwise merge by hand |

These are copies, not links, so `git pull` doesn't update them.

### Plugins

`settings.json` lists the plugins to enable, but each one also has to be installed once per machine:

```sh
claude plugin marketplace add Piebald-AI/claude-code-lsps
claude plugin install julia-lsp@claude-code-lsps
claude plugin install basedpyright@claude-code-lsps
```

Installing also enables the plugin in `~/.claude/settings.json`. Restart Claude Code, then check with `claude plugin list`.

These plugins only connect Claude to a language server; the servers themselves are in Prerequisites. To add a plugin to this setup, add it to `enabledPlugins` in `claude/settings.json` and to the commands above.

### Update

```sh
cd ~/src/ai-config && git pull && claude/install.sh
```

On Windows, pull, then copy the changed files again, as in Install. Delete any rule or skill that the repo no longer has.

Rerun the installer after a pull that adds rules or skills, so they get linked. A rule or skill removed from the repo leaves a broken link in `~/.claude`; delete it.

To change a rule, edit it here (or in `~/.claude`, which is the same file), then commit.

## claude.ai

To use the general instructions in web chats, paste the contents of `claude/global-CLAUDE.md` into Settings > Your Claude > Instructions on claude.ai. They apply to every conversation. Paste them again after changing the file.
