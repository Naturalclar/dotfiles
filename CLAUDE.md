# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

- `make` or `make dotfiles` — symlink all dotfiles (`.??*` except `.git`, `.gitignore`, etc.) into `$HOME`
- `make config` — symlink `.config/*` entries into `$HOME/.config/`
- `make claude` — symlink `configs/claude/settings.json` to `~/.claude/settings.json` (Claude Code hooks etc.; machine-local state like `feedbackSurveyState` is intentionally not committed), and each `.claude/skills/*` directory into `~/.claude/skills/` and each `.claude/agents/*.md` into `~/.claude/agents/`. Both are linked individually because those directories are shared with skills and agents installed from elsewhere; an agent file already there that is not a link is skipped, not replaced. Hook commands must be tools in `.scripts/` that no-op when their dependency is missing; per-machine values such as `SAI_HOME` come from the shell environment, never from an `env` block
- `make vscodeExtensions` — sync VSCode extensions via `configs/.vscode/vscodeSync.sh`
- `make list` — show which dotfiles will be symlinked
- `make help` — print all make targets
- Windows setup: run `./install.ps1` (counterpart of `install.sh`) — it calls `bootstrap.ps1` to point the PowerShell `$PROFILE` at `windows/*.ps1` in the clone, then the link scripts in `powershell/setup/` (`setup-*.ps1`), and `powershell/setup/setup-defaults.ps1` for one-time machine settings. Symlinks need Developer Mode or an elevated shell. Linking helpers live in `powershell/setup/DotfilesSetup.ps1`, deliberately outside `windows/` since that is sourced into every shell

## CI

- **lint.yml** (`Lint and test`) — checks `.zshrc` and each `.zsh/*.zsh` module with `zsh -n`, sources the whole config, then runs shellcheck, actionlint, gitleaks and every `test/*.bats` suite on Ubuntu. The bats job globs the suites rather than naming them, so a new one runs without touching the workflow
- **make.yml** — runs `bats test/makefile.bats` and then `make` itself, on macOS and Ubuntu (the Makefile hits GNU vs BSD differences that only show up per-OS)
- PowerShell scripts are parsed and linted with PSScriptAnalyzer on Ubuntu (`pwsh` needs no Windows runner for that); nothing exercises them on Windows
- Both workflows trigger on `pull_request` and on `push` **restricted to `master`**. Triggering on an unrestricted push as well runs every job twice for each PR commit, and the two sets can disagree; `concurrency` does not prevent that, because its group keys on `github.ref` and the two events carry different refs (#349). `test/ci.bats` pins this

## Architecture

This is a cross-platform dotfiles repo (macOS, Linux/WSL, Windows). The core mechanism is simple: `make dotfiles` creates symlinks from this repo into `$HOME`.

### Key files
- `.zshrc` — loader only; sources `.zsh/*.zsh` in filename order
- `.zsh/*.zsh` — the actual shell config, split by concern. The numeric prefix is load order and matters: `00` options/locale, `10` OS-specific (`uname` detection for Darwin/Linux/Msys), `20` history, `30` runtimes, `40` prompt, `50` PATH, `60` plugins, `70`–`75` aliases and widgets, `80`+ late setup. The split was byte-for-byte at the time it happened; the modules have since been edited on their own
- `.config/nvim/` — Neovim config using LazyVim framework (`config/lazy.lua` bootstraps lazy.nvim, plugins in `lua/plugins/`)
- `.config/fish/` — Fish shell config (experimental, best-effort). zsh is the source of truth for aliases and functions; fish carries only a subset. An alias defined in both shells must behave identically — add it to the matching `.zsh/*.zsh` module first
- `configs/.vscode/` — VSCode settings, keybindings, and extension sync script
- `.claude/skills/<name>/SKILL.md` — Claude Code skills. This is the project-skills location, so they load for anyone working in this repository and for cloud sessions, which never read `~/.claude`; `make claude` links them into `~/.claude/skills/` so they apply elsewhere too. `.gitignore` ignores the rest of `.claude/` — the re-include needs `/.claude/*` plus `!/.claude/skills/`, since git will not descend into an excluded directory. The frontmatter `name` must equal the directory name, and `description` is the trigger text Claude Code matches on; `test/makefile.bats` enforces both, and `test/docs.bats` requires a row in the table in `docs/claude-code.md`
- `.claude/agents/<name>.md` — subagent definitions that skills here call by name (`review-code` uses `blind-reviewer`). Re-included in `.gitignore` the same way as `skills/`, and linked by `make claude`. The frontmatter `name` must equal the file name; `test/makefile.bats` enforces it, and that an agent a skill names exists
- `.scripts/` — custom CLI tools added to PATH (`duck`, `google`, `pmux`, `git-worktree-pull`)
- `powershell/` — komorebi start/stop scripts, and `powershell/setup/`: the `setup-*.ps1` steps `install.ps1` runs, with `DotfilesSetup.ps1`, the symlink helper they share. The helper also sets `$DotfilesRoot`, which those scripts use instead of `$PSScriptRoot` to reach the rest of the repository. Kept out of `windows/`, which `bootstrap.ps1` sources into every shell
- `windows/*.ps1` — PowerShell profile parts, sourced in filename order by the `$PROFILE` loader `bootstrap.ps1` writes. `keybindings.ps1` mirrors the zsh keybinds via PSReadLine; `functions.ps1` holds what they call
- `ahk/` — AutoHotKey scripts (remap keys, language switching, shortcuts)
- `keymaps/` — custom keyboard layout mappings
- `.config/kitty/`, `.config/hypr/`, `.config/i3/`, `.config/waybar/` — terminal and WM configs

### Key tools assumed installed
- **ghq** — repository management (`ghq get`, `ghq list`)
- **peco/fzf** — fuzzy selection (workspace switching, history, script selection)
- **asdf** — version manager for Node.js, Java, etc.
- **lazygit** — terminal git UI (aliased as `lg`)

### Notable shell functions
- `run-script` (alias `rs`, keybind `Ctrl+N`) — fzf-based package.json script selector; auto-detects package manager from lockfile
- `peco-workspace` (alias `ws`, keybind `Ctrl+W`) — cd to ghq-managed repos via peco
- `fzf-workspace` (alias `wf`, keybind `Ctrl+A`) — cd to ghq-managed repos via fzf with README preview
- `peco-history-selection` (keybind `Ctrl+Z`) — search shell history

### Testing
Tests are in `test/`, as bats-core suites (`brew install bats-core`, then `bats test/<name>.bats`). Every suite runs in CI, and each is described in `test/README.md` — add a section there for a new one, and a step in the workflow that runs it:
- `brief-pr.bats` — standalone HTML rendering, escaping, source URLs, and private output for brief-pr
- `scripts.bats` — the non-interactive behavior of the tools in `.scripts/`
- `aliases.bats` — zsh/fish/PowerShell alias parity, and duplicate definitions
- `prompt.bats` — `_prompt_path` from `.zsh/40-prompt.zsh`
- `fish-config.bats` — the parts of `.config/fish/` that mirror `.zsh/`
- `makefile.bats` — the symlink targets, against a throwaway `$HOME`
- `startup.bats` — what a new shell prints, and `$DOTFILES`
- `ssh-agent.bats` — one agent per machine rather than one per shell
- `docs.bats` — the docs still match the repository, and every suite here is documented and run
- `ci.bats` — the workflow triggers, so a PR commit does not run every job twice
- `windows-setup.bats` — the scripts `install.ps1` runs exist, and the ones in `powershell/setup/` find the repository root

Sourcing `.zshrc` in a test starts background processes that can hold the runner's pipes open — stub them, or the job hangs long after the tests pass.

Two directories are for trying `run-script` by hand, each with its own `package.json`:
- `cd test/test-package-scripts && rs` — test basic script selection
- `cd test/test-colon-scripts && rs` — test scripts with colons in names

## Code Style

- Match existing formatting in each file
- Shell scripts: prefer POSIX-compatible syntax when possible
- PowerShell scripts: follow Microsoft best practices
- The zsh config uses vi mode (`set -o vi`, in `.zsh/00-core.zsh`)
- Add zsh settings to the module that matches their concern, not to `.zshrc`

## Environment Variables

Secret API keys go in `~/.config/secrets/credentials.sh` (auto-sourced by `.zsh/80-late.zsh`, gitignored).
