# ai-config

Shared instructions, rules and skills for AI coding agents: Claude Code, Codex and Google Antigravity.

| Path | What it is |
|---|---|
| `shared/global.md` | General instructions (how to think and write) loaded in every session; also used in [web chats](#web-chats) |
| `shared/rules/` | Topic rules: `coding.md` (files, code, git) loads in every session, `julia.md` for `.jl` files, `python.md` for `.py` and `pyproject.toml` files |
| `shared/skills/` | Skills an agent loads when a task matches, or you call as `/name` (`$name` in Codex) |
| `claude/settings.json` | Claude Code only: model, permission mode, plugins, reminder hook (repeats the main rules with each prompt) |
| `codex/language-rules.md` | Codex only: tells it when to read `julia.md` and `python.md` |
| `codex/hooks.json` | Codex only: the same reminder hook as in Claude Code |
| `install.sh` | Installs the files above for the agents you name |

## Web chats

The general instructions also work in web chats such as claude.ai, ChatGPT and Gemini. Paste the contents of `shared/global.md` into the chat's setting for custom instructions, and paste them again after changing the file.

| Web chat | Where to paste |
|---|---|
| claude.ai | Settings > Your Claude > Instructions |
| [ChatGPT](https://help.openai.com/en/articles/8096356-chatgpt-custom-instructions) | Settings > Personalization > Custom instructions > ChatGPT |
| [Gemini](https://support.google.com/gemini/answer/16598625) | Settings > Personal context > Your instructions for Gemini; not available for every account or country |

ChatGPT limits the length: 1,500 characters on the Free and Go plans, 5,000 on the others. Check the file with `wc -m shared/global.md`, and shorten the pasted copy if it is over the limit.

## How each agent gets the files

| | Claude Code | Codex | Antigravity |
|---|---|---|---|
| `global.md` | link `~/.claude/CLAUDE.md` | built into `~/.codex/AGENTS.md` | link `~/.gemini/GEMINI.md` |
| `coding.md` | link in `~/.claude/rules/` | built into `~/.codex/AGENTS.md` | link in `~/.gemini/config/rules/` |
| `julia.md`, `python.md` | links in `~/.claude/rules/` | links in `~/.codex/rules/`, named in `AGENTS.md` | links in `~/.gemini/config/rules/` |
| skills | links in `~/.claude/skills/` | links in `~/.agents/skills/` | links in `~/.agents/skills/` |

Codex reads one global instruction file and can't import others, so the installer joins the files that must always apply. **After you edit one of them, rerun `./install.sh codex`.** Codex has no rules that load by file type; it has to open `julia.md` or `python.md` itself.

Each rule starts with a YAML header that serves two agents. Claude Code reads `paths`; a rule without it loads in every session. Antigravity reads `trigger` and `globs`, and ignores a rule that has no valid `trigger`.

## Prerequisites

Without these, the matching rules and plugins don't work.

- The agents you use: [Claude Code](https://code.claude.com/docs/en/setup), [Codex](https://learn.chatgpt.com/docs/codex/cli), [Antigravity CLI](https://antigravity.google/docs/install?tab=cli)
- [uv](https://docs.astral.sh/uv/getting-started/installation/), for Python
- [juliaup](https://julialang.org/install/), for Julia
- For Claude Code, the language servers used by the plugins in `claude/settings.json`:
  ```sh
  julia -e 'using Pkg; Pkg.add("LanguageServer")'   # Julia, into the default environment
  uv tool install basedpyright                       # Python
  ```
  Julia has a separate default environment for each minor version, so add `LanguageServer` again after updating, e.g. from 1.13 to 1.14.
- Context7, which serves current library documentation. Register it in each agent. A key is optional but raises the rate limit; get one at https://context7.com/dashboard. Without a key, leave out the header.

  Claude Code:
  ```sh
  claude mcp add --scope user --transport http context7 https://mcp.context7.com/mcp \
    --header "Authorization: Bearer <your-key>"
  ```
  Codex, in `~/.codex/config.toml`:
  ```toml
  [mcp_servers.context7]
  url = "https://mcp.context7.com/mcp"
  http_headers = { "Authorization" = "Bearer <your-key>" }
  ```
  Antigravity, in `~/.gemini/config/mcp_config.json`:
  ```json
  {
    "mcpServers": {
      "context7": {
        "serverUrl": "https://mcp.context7.com/mcp",
        "headers": { "Authorization": "Bearer <your-key>" }
      }
    }
  }
  ```

## Recommended tools

The agents use these command-line tools in any project.

| Tool | Recommendation | What for |
|---|---|---|
| [ripgrep](https://github.com/BurntSushi/ripgrep#installation) (`rg`) | Strong | Fast text search across files |
| [jq](https://jqlang.org/download/) | Strong | Reading and editing JSON, such as Claude Code's settings |
| [GitHub CLI](https://github.com/cli/cli#installation) (`gh`) | Strong | Pull requests, issues and CI results; run `gh auth login` once |
| [ShellCheck](https://github.com/koalaman/shellcheck#installing) | Useful | Finding bugs in shell scripts |
| [Ruff](https://docs.astral.sh/ruff/installation/) | Useful | Linting and formatting Python outside a uv project: `uv tool install ruff` |
| [Node.js](https://nodejs.org/en/download) | Optional | JavaScript tools (`npm`, `npx`) |
| [Poppler](https://poppler.freedesktop.org/) (`pdftoppm`) | Optional | Reading long PDFs page by page |

## Install

```sh
git clone <repo-url> ~/src/ai-config
cd ~/src/ai-config
./install.sh claude codex   # name the agents you use: claude, codex, antigravity
```

- Links point into this repo, so `git pull` updates them at once.
- `claude/settings.json` is **copied** if `~/.claude/settings.json` doesn't exist. Claude Code edits this file itself (plugins, `/config`), so it isn't linked. If yours already exists and differs, the script prints the `diff` command; merge by hand.
- `codex/hooks.json` is copied to `~/.codex/hooks.json` in the same way. Codex doesn't run a new or changed hook until you trust it: start Codex, enter `/hooks` and approve the reminder.
- Any file it would replace is moved to `ai-config-backup-<date>/` in the agent's folder first.
- Codex ignores `~/.codex/AGENTS.md` if `~/.codex/AGENTS.override.md` exists and isn't empty.

Running it again is safe. `CLAUDE_CONFIG_DIR` and `CODEX_HOME` are respected.

### Windows

There is no installer for Windows. Clone the repo, then copy these files into your user folder `%USERPROFILE%` (for example `C:\Users\<you>`):

| From | Claude Code | Codex | Antigravity |
|---|---|---|---|
| `shared\global.md` | `.claude\CLAUDE.md` | see below | `.gemini\GEMINI.md` |
| each file in `shared\rules\` | `.claude\rules\` | `.codex\rules\` | `.gemini\config\rules\` |
| each folder in `shared\skills\` | `.claude\skills\` | `.agents\skills\` | `.agents\skills\` |
| `claude\settings.json` | `.claude\settings.json`, only if you don't have one yet; otherwise merge by hand | | |
| `codex\hooks.json` | | `.codex\hooks.json`, only if you don't have one yet; otherwise merge by hand | |

For Codex, also create `.codex\AGENTS.md`. Paste into it, in this order, `shared\global.md`, `shared\rules\coding.md` and `codex\language-rules.md`, without the YAML headers.

These are copies, not links, so `git pull` doesn't update them.

## Claude Code plugins

`claude/settings.json` lists the plugins to enable, but each one also has to be installed once per machine:

```sh
claude plugin marketplace add Piebald-AI/claude-code-lsps
claude plugin install julia-lsp@claude-code-lsps
claude plugin install basedpyright@claude-code-lsps
```

Installing also enables the plugin in `~/.claude/settings.json`. Restart Claude Code, then check with `claude plugin list`.

These plugins only connect Claude to a language server; the servers themselves are in Prerequisites. To add a plugin to this setup, add it to `enabledPlugins` in `claude/settings.json` and to the commands above.

## Update

```sh
cd ~/src/ai-config && git pull && ./install.sh claude codex
```

Rerun the installer after each pull: it links new rules and skills, and rebuilds the Codex file. A rule or skill removed from the repo leaves a broken link; delete it.

On Windows, pull, then copy the changed files again. Delete any rule or skill that the repo no longer has.

To change a rule, edit it in `shared/`, rerun `./install.sh codex` if you use Codex, then commit.
