# ai-config

Configuration files for AI coding tools.

## Claude Code (`claude/`)

| Path | What it is |
|---|---|
| `global-CLAUDE.md` | Instructions loaded in every session, installed as `~/.claude/CLAUDE.md` |
| `rules/` | Topic rules: `context7.md` loads in every session, `julia.md` for `.jl` files, `python.md` for `.py` and `pyproject.toml` files |
| `skills/` | Skills Claude loads when a task matches, or you call as `/name` |
| `settings.json` | Model, effort, permission mode, plugins |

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
- Context7, which serves current library documentation. A key is optional but raises the rate limit; get one at https://context7.com/dashboard, then:
  ```sh
  claude mcp add --scope user --transport http context7 https://mcp.context7.com/mcp \
    --header "Authorization: Bearer <your-key>"
  ```

### Install

```sh
git clone <repo-url> ~/src/ai-config
~/src/ai-config/claude/install.sh
```

On Windows, turn on Developer Mode (Settings > System > For developers) so the installer can create symlinks, then in PowerShell:

```powershell
git clone <repo-url> ~\src\ai-config
powershell -ExecutionPolicy Bypass -File ~\src\ai-config\claude\install.ps1
```

`install.sh` (or `install.ps1`) puts the files into `~/.claude`:

- `global-CLAUDE.md` (as `CLAUDE.md`), each rule and each skill are **symlinked**, so `git pull` updates them at once.
- `settings.json` is **copied** if `~/.claude/settings.json` doesn't exist. Claude Code edits this file itself (plugins, `/config`), so it isn't linked. If yours already exists and differs, the script prints the `diff` command; merge by hand.
- Any file it would replace is moved to `~/.claude/ai-config-backup-<date>/` first.

Running it again is safe. Set `CLAUDE_CONFIG_DIR` to install somewhere other than `~/.claude`.

### Update

```sh
cd ~/src/ai-config && git pull && claude/install.sh
```

On Windows, run `install.ps1` instead, as in Install.

Rerun the installer after a pull that adds rules or skills, so they get linked. A rule or skill removed from the repo leaves a broken link in `~/.claude`; delete it.

To change a rule, edit it here (or in `~/.claude`, which is the same file), then commit.
