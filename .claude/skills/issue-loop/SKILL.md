---
name: issue-loop
description: Work a set of GitHub issues through to merged — implement each one, in its own worktree when it does not depend on another, open a PR, have it reviewed, fix what the review finds until nothing is left, merge, file whatever new issues turned up, and go round again until the queue is empty. Use when the user says "それぞれのissueを着手して", "issueを全部片付けて", "issueを順に対応してマージまでやって", "open な issue を全部対応して", "work through the open issues", "implement these issues and merge them", or names several issues and asks for them to be carried to merge. Not for a single issue (that is start-issue plus the work) and not for ranking without implementing (issue-triage).
---

# issue-loop

Take a queue of issues and carry every one of them to a merged PR, without the
user steering each step. One round is:

**pick → implement → PR → review → fix → merge → file what turned up**

and the rounds repeat until nothing implementable is left.

The deliverable is merged work plus a report of what did not merge and why. The
failure modes are the two ends of the same scale: stopping after the first PR to
ask "shall I continue?", and merging something red, unreviewed, or half-fixed
because the loop wanted to move on. The user asked for the loop so they would
not have to answer the first question; they did not ask for the second.

## 0. Build the queue

- **The user named issues** → those, and only those, are the starting queue.
- **They said "the issues" / "all of them"** → the open issues, in the order
  `issue-triage` gives. Leave its *needs a decision* and *close candidates*
  groups out of the queue and carry them to the final report: they block on the
  user, not on effort.

Run `start-issue` steps 0, 2 and 3 for each (derive the repository and default
branch, read the issue as it is now, check nobody else is on it). Drop what is
closed or already has an open PR, and say so.

Only run this on a repository the user maintains. It comments, pushes, merges
and files issues; none of that is appropriate on a project they are visiting.

## 1. Sort into independent and dependent

Two issues are **dependent** when any of these hold:

- one says it is blocked by, or builds on, the other;
- they will edit the same file, or the same test, or the same generated output;
- one changes something the other one's fix assumes (a function signature, a
  config key, a CI job).

Read the files each issue names before deciding — the title is not enough to
know what a fix will touch. **When unsure, treat them as dependent.** A wrongly
serialised pair costs some waiting; a wrongly parallelised pair costs a conflict
resolved by a session that only knows one side of it.

- **Independent issues start now, in parallel, each in its own worktree.**
- **A dependent issue waits** until the one it depends on has merged, then
  starts from the updated default branch. Do not stack a PR on an unmerged
  branch: when the base PR changes in review, the stacked one is built on code
  that no longer exists.

Write the grouping down before starting (a short list in the reply is enough),
so the order can be checked against it later.

## 2. One worktree per issue

```sh
# From the main checkout; ${default} is the one start-issue step 0 derived.
issue=<number>
branch=<branch>
wt="$(git rev-parse --show-toplevel)-${issue}"   # a sibling: <repo>-<issue>

git fetch origin "+${default}:refs/remotes/origin/${default}"
git worktree add -b "${branch}" "${wt}" "origin/${default}"
```

This replaces `start-issue` step 1: a new branch in a new directory has nothing
to lose, and the main checkout is never touched. If `${branch}` already exists,
that step's check still applies before reusing it — do not `-B` over a branch
that holds unmerged work.

Where subagents are available, give each worktree to its own subagent (Claude
Code: an agent with worktree isolation) with the issue number, the branch, and
this skill's steps 3–5. Without them, work the worktrees one after another; the
isolation still pays, because a red PR waiting on CI does not block the next
issue.

Keep the number in flight to what can actually be reviewed and merged — three
or four at once is usually the ceiling. Twelve open PRs that all need a rebase
after the first merge is slower than four at a time.

Leave the 🚧 comment from `start-issue` step 4 on each issue as its work begins.

## 3. Implement, and open the PR

- **One issue, one PR.** The PR body says `Closes #N` and how the fix was
  checked — the issue's own "how to check it" command and its real output.
- Run the project's tests and linters locally before pushing. For a new or
  changed test, `break-check` it.
- Redo `start-issue` step 5 before opening the PR: fetch, and look for the issue
  number in the default branch's log. Other sessions merge while this one works.
- Something that cannot be exercised here (another OS, a GUI, hardware) does not
  block the PR, but the PR body carries the `verify-on-machine` checks, and it
  is not merged by this loop — see step 5.

## 4. Review, fix, review again

A PR is reviewed by **someone who did not write it**: a fresh subagent or
reviewer session that gets the issue and the diff and nothing of the
implementation conversation, plus whatever human and bot reviewers the
repository already has. The author re-reading its own diff is not a review.

The reviewer checks the diff against the issue (does it fix what was reported,
and only that), correctness, the tests (do they fail without the fix), and the
repository's own guidance (`CLAUDE.md`, `AGENTS.md`, contribution docs).

Then, for each round:

1. Collect every finding — reviewer, PR comments, failing checks.
2. Fix it in the worktree, or answer it on the PR with the reason it is not
   being changed. An unanswered comment is an open finding.
3. Push, wait for CI, and have the PR reviewed again. **A fix is new code**, so
   the re-review reads the new commits, not just the list of old findings.

A finding that is real but outside the issue is not fixed in this PR — it goes
to step 6. That is what keeps the PR one-issue-sized and the loop converging.

**Stop reviewing a PR and report it** when the same finding comes back a third
time, or after five rounds, or when the reviewer and the fix disagree on what
the issue wants. That is a decision for the user, and the loop carries on with
the other issues in the meantime.

## 5. Merge when it is clean — and only then

Clean means all of:

- every check has **concluded** and passed. Judge all runs, as `pr-status`
  describes: a check still queued is not a pass, and two runs of one job that
  disagree are not green;
- no conflict with the default branch;
- the last review round found nothing, and no comment is unanswered;
- the repository's own rules are met. If branch protection wants a human
  approval, the PR stops at "ready, waiting for approval" and is reported. Never
  `--admin`, never bypass a required check, never dismiss a review.

Merge with the method the repository's history shows (squash, merge commit or
rebase — look at `git log` on the default branch). Then:

```sh
# From the main checkout again -- a worktree cannot be removed from inside it.
git worktree remove "${wt}"
git branch -D "${branch}"
git fetch origin "+${default}:refs/remotes/origin/${default}"
```

Confirm the issue closed. Then look at the PRs still open: any that now conflict
get rebased onto the new default branch and go back through CI and one review
round — a rebase that needed a conflict resolved is new code. Issues that were
waiting on this one are now free to start (step 2).

Do not merge, and report instead, when the PR needs a check on a machine this
session cannot reach, or when getting it green would mean weakening a test,
skipping a job, or loosening a lint rule. Red CI caused by the base branch is
its own issue (step 6), not something to merge through.

## 6. File what turned up

During implementation and review, things appear that are not this issue's: a
bug next door, a flaky test, a finding the reviewer raised out of scope, a base
branch that was already red. Each one becomes an issue **if it clears
`repo-survey`'s bar** — it is wrong, it was reproduced, one PR closes it, and it
needs no decision from the user. Search open and closed issues for a duplicate
first, and use `repo-survey`'s issue format.

What does not clear the bar is mentioned in the final report, not filed.
Preferences, "could be cleaner", and unreproduced suspicions filed as issues
are how this loop fails to terminate: every round would generate the next.

Newly filed issues join the queue.

## 7. Go round again

Back to step 0 with what is now open: the newly filed issues, the ones that were
waiting on a merge, and anything the user added meanwhile. Re-read rather than
remember — the queue is what the repository says, not what this session filed.

**The loop ends when** a round starts with no implementable issue: everything
is merged, or is waiting on the user. Do not ask whether to continue between
rounds; do stop, at any point, when the user says so.

## Final report

One screen, grouped by outcome:

- **Merged** — issue, PR, one line each.
- **Filed** — new issues from step 6, and which of them were then merged in a
  later round.
- **Waiting on you** — PRs needing approval or an on-machine check, review
  disagreements, issues needing a decision. One sentence each on what to decide
  or run.
- **Not started** — and why (closed, someone else's PR, dependent on something
  that did not merge).

Say what was checked. "CI green on all 16 checks" and "reviewed by a fresh
subagent, two rounds" are claims the reader can weigh; "looks good" is not.

## Do not

- Put two issues in one PR, or grow a PR to cover a finding outside its issue.
- Run issues in parallel that touch the same files, or stack PRs on unmerged
  branches.
- Let the author be the only reviewer.
- Merge with a check red, pending, or skipped — or make it green by weakening
  what it checks.
- Bypass branch protection, required reviews, or the user's own "do not merge".
- File issues that are opinions, to keep the loop busy.
- Leave worktrees and merged branches behind.
- Run this on a repository the user does not maintain.
