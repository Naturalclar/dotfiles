# Claude Code

Skills live in `.claude/skills/`, the location Claude Code reads project skills
from, so they are available to anyone working in this repository — and to a
cloud session, which clones the repository and never sees `~/.claude` on any
machine.

`make claude` is what carries them to the rest of your work: it links
`configs/claude/settings.json` to `~/.claude/settings.json` and every directory
under `.claude/skills/` into `~/.claude/skills/`, so the skills apply in other
repositories too. The skills are linked one at a time rather than as a whole
directory, so skills installed from anywhere else stay where they are. A skill
directory that already exists in `~/.claude/skills` as a real directory is
reported and skipped rather than overwritten.

The hooks in `settings.json` only ever call tools from `.scripts/`
(`notify-sound`, `tmux-pane-highlight`, `sai-record`), and each of those is a
silent no-op on a machine that lacks what it needs, so the one settings file
serves every machine. Anything that differs per machine is read from the
environment: `sai-record` looks for the sai checkout in `SAI_HOME`, which you
export from the shell (`~/.config/secrets/credentials.sh` is sourced for that)
when it is not at the default under `~/.ghq`. `test/makefile.bats` checks that
no hook command reaches outside `.scripts/` and that no home directory is
spelled out in the file.

Most of `.claude/` is Claude Code's own per-machine state, so `.gitignore`
ignores its contents and re-includes only `skills/`. That takes two lines —
`/.claude/*` then `!/.claude/skills/` — because git does not descend into an
excluded directory, which makes a negation under `/.claude/` silently do
nothing.

A third route, independent of this repository: uploading a skill to your
claude.ai account syncs it into `~/.claude/skills/synced/` for Cowork and cloud
sessions everywhere. Manage those from **Customize** in the desktop app sidebar
or the skills settings on claude.ai.

| Skill | Description |
| --- | --- |
| `tailscale-serve` | Expose a dev server on the machine you are SSH'd into to the rest of the tailnet with `tailscale serve`, so a browser on the machine you are sitting at can reach it. Pairs with `tssh`. |
| `repo-survey` | Read a repository for defects that can be reproduced, and file them as one-PR-sized GitHub issues. Repo-agnostic. |
| `file-split-survey` | Find oversized source files with mixed responsibilities, propose a concrete one-PR split, and optionally file the proposal as a GitHub issue. Repo-agnostic. |
| `issue-triage` | List the open issues and put them in the order they should be worked on, with a reason for each position. Scores each issue with Jev through `jev` when the key is set and the text may leave the machine; ranks by reading otherwise, and says which. The other half of `repo-survey`. Repo-agnostic. |
| `start-issue` | Before implementing an existing issue, re-check it is still open, still accurate, and unclaimed. Derives owner/repo and the default branch rather than hardcoding them. Repo-agnostic. |
| `issue-loop` | Carry a queue of issues to merged: implement each in its own worktree when it does not depend on another, open a PR, review and fix until clean, merge, file what turned up, and repeat until nothing implementable is left. Builds on `issue-triage`, `start-issue`, `pr-status` and `repo-survey`. Repo-agnostic. |
| `verify-on-machine` | Write the checks a person must run where the agent cannot reach — Windows, GUI, hardware — each with its expected output. Repo-agnostic. |
| `break-check` | Prove a test fails when the behaviour it covers is broken, before claiming the regression is covered. Repo-agnostic. |
| `pr-status` | List the open pull requests and report what each is waiting on — CI, conflicts, review — with the next action. Repo-agnostic. |
| `brief-pr` | Explain one PR from its URL: purpose, assumptions, change map, processing flow, reading order, risks, and test evidence. Pins code references to SHAs and distinguishes the author's account from verified behavior. Manual invocation only; generates a private, standalone HTML brief. Repo-agnostic. |
| `docs-audit` | Treat the documentation as a test suite: run the commands it gives, resolve the links it names, and check its claims against the code. Repo-agnostic. |
| `ci-audit` | Check that CI does what it says: every test runs, a hung job dies, a green tick is not two runs of which one was red. Repo-agnostic. |
| `test-prune` | Read every test and list the ones to delete or merge — implementation copies, self-verifying mocks, duplicates, internals-welded tests, case explosions — each judged by what realistic defect ships if it is gone. Report only. Repo-agnostic. |
| `ui-screenshot` | Compare the local branch and working tree with their base, then use `agent-browser` to capture the screens and states with user-visible changes. Writes them inside the working directory, git-ignored, and embeds them in the reply as Markdown images so a browser reading the conversation renders the picture. Repo-agnostic. |
| `skill-prune` | Read one `SKILL.md` and list the sentences whose removal would not change what the agent does — contradictions first — keeping what the repository's rules say every skill keeps or duplicates on purpose. Deletes only after approval, never rewrites, and mirrors the cut when the repository keeps a copy of the skill for another agent. Repo-agnostic. |
| `jev` | Ask Jev (TypeSafe AI's decision-only model) narrow noul / choice / score questions through `.scripts/jev`, and use its calibrated confidence as a threshold. Needs `JEV_API_KEY`; when it is missing, says so rather than answering in Jev's place. |
| `parity-check` | Find concepts written down in more than one place — an alias in two shells, a value in code and in a README — check the copies still agree, and propose the test that keeps them agreeing. Reports how many definitions it actually reached, since a comparison that silently parses only some of them is what let the alias checks pass while names drifted. Repo-agnostic. |

For example, `/brief-pr https://github.com/OWNER/REPO/pull/123` produces a
self-contained HTML code-reading guide; `/pr-status` answers what is blocking open PRs. `brief-pr`
uses GitHub read tools or `gh`, does not execute the target's code or tests,
and never posts reviews or merges. Its standard-library Python renderer
escapes all content, loads no external assets, and saves `brief.html` in a
mode-0700 `brief-pr-*` directory under the OS temporary directory (file mode
0600), outside Git repositories. The response links the local file and gives
browser-opening instructions. Temporary files may be cleaned up by the OS.
No generated real-PR brief belongs in dotfiles or the reviewed repository.
`disable-model-invocation` keeps the skill manual-only.

The idea was informed by [dim0627's brief-pr](https://github.com/dim0627/dotfiles/tree/4b97ca986d336acbf20a24fab08ca2aaca1ed03a/claude/skills/brief-pr).
At that revision, no license grant was found in the repository, README, or
skill files. This implementation is independently written: no source prose,
HTML template, or CSS is copied; the HTML renderer and styling are original. It keeps the focus on understanding a PR and
tracing evidence, without requiring Artifact, a stylesheet, ghq, or monitoring.

A skill is a `SKILL.md` with YAML frontmatter; the `name` has to match its
directory and the `description` is what Claude Code matches against to decide
when to load it. `test/makefile.bats` checks both.

[Back to the README](../README.md).
