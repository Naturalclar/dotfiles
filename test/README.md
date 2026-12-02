# Test Directory

This directory contains test cases for various functions and scripts in the dotfiles repository.

## Running them

Every suite is [bats-core](https://github.com/bats-core/bats-core), which comes
from the `Brewfile` — `make brew` installs it along with the other tools CI
uses. Then run one:

```bash
bats test/scripts.bats
```

or all of them:

```bash
bats test/*.bats
```

CI runs every suite on every push: the bats job in `lint.yml` globs
`test/*.bats`, so a new suite is picked up with no workflow change. It still
needs a section here — `docs.bats` fails if one is missing.

## Contents

### brief-pr.bats

Exercises the brief-pr Python renderer using only fictional inputs: hostile markup stays text, active or malformed links are rejected, navigation and evidence labels remain accessible, missing sections fail, output is private and outside Git repositories, and an input passed by path (rather than redirected into stdin) is read and, with `--remove-input`, deleted only after a successful render. Runs standard-library unittest cases through bats; requires Python 3.

### scripts.bats

Tests for the non-interactive behaviors of the tools in `.scripts/` (`urlencode`, `killport`, `jev` and `disk-audit` against a stub API, help/usage flags, and the outside-tmux guards). These run in CI on every push.

### fish-config.bats

Tests for the parts of `.config/fish/` that mirror `.zsh/`: `.scripts` being on `PATH`, and the UTF-8 locale forcing that keeps multibyte output readable over SSH clients like Termius. Both fail silently when missing — the shell still starts, the scripts just are not there and text breaks — so each is asserted directly, with a stub `locale` used to vary which locales are available. A final test checks that fish and zsh pick the *same* locale from the same input. Needs `fish`; these run in CI on every push.

### prompt.bats

Tests for `_prompt_path` in `.zsh/40-prompt.zsh`, which replaces the working directory in the prompt with `<repo>[/<worktree>]` plus the path from the repository root. Each test covers one of the things the logic is easy to get wrong: `--git-common-dir` coming back relative from a subdirectory, detecting a linked worktree by `<root>/.git` being a file, and doubling `%` so a directory name cannot corrupt the prompt. The function is pulled out of the module on its own, so the rest of the config does not have to be loadable. Needs `zsh`; these run in CI on every push.

### aliases.bats

Tests that keep `.zsh/*.zsh`, `.config/fish/` and `windows/*.ps1` from drifting apart. They enforce the rule documented in `docs/shells.md`: zsh is the source of truth, and an alias defined in **both** shells must expand to the same thing. Fish is not required to carry every zsh alias — only to agree on the ones it does carry. A second check catches an alias defined twice across the `.zsh/*.zsh` modules, where the later definition silently wins. These run in CI on every push.

### makefile.bats

Tests for the symlink targets in the `Makefile` (`dotfiles`, `config`, `claude`, `unlink`, `list`, `help`). Each test points `HOME` at a throwaway directory, so a fresh machine is reproduced without touching the real one, and asserts on the symlinks that were actually produced — `ln -sfn` can fail in ways that still leave `make` green. These run in CI on both macOS and Linux.

### startup.bats

Tests for what a new shell prints. A leftover profiling probe printed a bare millisecond count on every start, which corrupts anything reading that stdout, so the rule is asserted directly: a plain startup emits no number, no timing line and no profile table, while `ZSH_STARTUP_TIME=1` and `ZSH_PROFILE=1` each produce theirs. A last test keeps both markers in `.zshrc` rather than in a module — an end marker parked in one module stops covering whatever is added after it, which is how the old one came to miss three modules. Later tests cover `$DOTFILES` resolving to this repository through the `~/.zshrc` symlink, and a machine without asdf starting without a load error. Needs `zsh`; these run in CI on every push.

### ssh-agent.bats

Tests for the ssh-agent handling in `.zsh/10-os.zsh`. It used to run `eval "$(ssh-agent)"` on every start, so each shell got its own agent: stray processes for every terminal ever opened, and a key added in one window missing from the next. Three properties are pinned — start an agent when none is reachable, reuse it afterwards, and never displace one that is already reachable (which is what SSH agent forwarding looks like) — plus replacing a socket left by a dead agent, and staying quiet where `ssh-agent` is not installed. `ssh-agent` and `ssh-add` are stubbed: real ones would leave agents behind on the machine running the tests, and the stale-socket case needs an agent that can be made to stop answering. These run in CI on every push.

### windows-setup.bats

Tests for how `install.ps1` and the scripts in `powershell/setup/` find each other. CI parses and lints the PowerShell scripts but has no Windows runner to run them, so a step `install.ps1` names that is not there, or a link target built from the wrong directory, would pass CI and fail on the next new machine. Three things are pinned as text: every script `install.ps1` runs exists, the `setup-*.ps1` scripts use `$PSScriptRoot` only to load the helper beside them, and that helper's `$DotfilesRoot` is two levels up — the repository root. Needs nothing but bats; these run in CI on every push.

### docs.bats

Tests that keep the documentation attached to the repository. `AGENTS.md` promised to mirror `CLAUDE.md`, then sat unchanged through the `.zshrc` split and ended up describing a file that no longer worked that way, so it is now a pointer rather than a copy — and these tests keep it one. The rest cover what rots in practice: a suite added without a section here, without a workflow step, or without a mention in `CLAUDE.md`, and a path named in the docs that no longer exists. One more covers the toolchain rather than the prose — every package CI installs for itself, with either `brew install` or `apt-get install`, has to be in the `Brewfile`, so that `make brew` on a new mac produces a machine that can run what CI runs. `fish` was not, and `fish-config.bats` answered by skipping all 12 of its cases, which looks the same as passing (#351). The two tables of exceptions (a formula spelled differently from its apt package, and what macOS already ships) are themselves checked for entries CI no longer installs. These run in CI on every push.

### ci.bats

Tests for the workflow configuration itself, rather than for anything the workflows run. CI failures announce themselves; CI gaps do not, and the one pinned here is duplicate runs. `on: [push, pull_request]` fires both events for a branch pushed to this repository, so every commit on a pull request started two full sets of jobs — wasteful, but worse than that, the same job name could come back green in one set and red in the other (#324, #349). The `concurrency` block did not prevent it and carried a comment saying it did: the group keys on `github.ref`, which differs between the two events, so they never shared a group. So five things are asserted — a push trigger paired with `pull_request` has to be branch-restricted, the default branch still has to be covered after a merge, that comment must not come back, there has to be at least one workflow to check at all, and every job needs a `timeout-minutes`. That last one is the same kind of gap: GitHub's default is 360 minutes, `lint` sources `.zshrc` and so starts an ssh-agent that outlives the shell, and when that hung a job for 34 minutes the timeout was added only to the job that had been bitten (#350). It is asserted for every job, because the next job added is the one nobody will think about. These assert the shape of the configuration; the run count itself is only visible on GitHub, so count the check runs on a pull request for the real thing. These run in CI on every push.

### test-package-scripts

A test package to demonstrate the basic `run-script` function from `.zsh/81-run-script.zsh`. This test shows how to use the function to list and run npm scripts using fzf.

To use this test:

1. Source your .zshrc file to load the function:

   ```bash
   source ~/.zshrc
   ```

2. Navigate to the test directory:

   ```bash
   cd test/test-package-scripts
   ```

3. Run the `run-script` function using one of the methods described in the README.md file in that directory.

### test-colon-scripts

A test package to demonstrate the `run-script` function with scripts that have colons in their names. This tests the functionality in `.zsh/81-run-script.zsh` that allows selecting and running npm scripts using fzf, with proper handling of script names containing colons.

To use this test:

1. Source your .zshrc file to load the updated function:

   ```bash
   source ~/.zshrc
   ```

2. Navigate to the test directory:

   ```bash
   cd test/test-colon-scripts
   ```

3. Run the `run-script` function:

   ```bash
   run-script
   ```

   Or use the alias:

   ```bash
   rs
   ```

   Or use the keyboard shortcut: `Ctrl+N`

4. Select a script with a colon in its name (like `build:dev`) to verify it works correctly.

For more details, see the README.md file in the test-colon-scripts directory.
