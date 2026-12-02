#!/usr/bin/env bats

# Tests that keep the documentation from drifting away from the repository.
#
# AGENTS.md promised to mirror CLAUDE.md and then sat unchanged through the
# .zshrc split, so it described a file that no longer existed in that form and
# sent Windows setup through the wrong script (#305). Two files that promise to
# mirror each other drift the moment one is edited alone, so AGENTS.md now
# points at CLAUDE.md instead of copying it, and that is asserted here.
#
# The other checks are about what actually goes stale in practice: a path that
# was renamed, and a test suite that was added without being documented or run.
#
# Run locally with `bats test/docs.bats` (brew install bats-core).

setup() {
  REPO="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
}

# --- AGENTS.md is a pointer, not a copy --------------------------------------

@test "AGENTS.md sends the reader to CLAUDE.md" {
  grep -q 'CLAUDE.md' "$REPO/AGENTS.md"
}

@test "AGENTS.md carries no second copy of the guidance" {
  # A pointer is a few lines. Anything approaching CLAUDE.md's size means the
  # content came back, and with it the drift.
  local agents claude
  agents=$(wc -l <"$REPO/AGENTS.md")
  claude=$(wc -l <"$REPO/CLAUDE.md")

  [ "$agents" -lt 30 ]
  [ "$agents" -lt "$claude" ]
}

@test "AGENTS.md does not restate CLAUDE.md's sections" {
  # The old copy had its own Commands / CI / Architecture / Code Style
  # headings. Those are the ones that went out of date.
  ! grep -qE '^## (Commands|CI|Architecture|Code Style|Environment Variables)' "$REPO/AGENTS.md"
}

# --- every suite is documented and run ---------------------------------------

@test "every bats suite has a section in test/README.md" {
  local missing=""
  for suite in "$REPO"/test/*.bats; do
    grep -q "^### $(basename "$suite")\$" "$REPO/test/README.md" || missing+=" $(basename "$suite")"
  done
  [ -z "$missing" ] || {
    echo "undocumented suites:$missing"
    false
  }
}

# Comments are stripped first: the workflow explains the glob in a comment that
# names test/*.bats, and matching that would pass whatever the steps do.
ci_globs_suites() {
  local wf
  for wf in "$REPO"/.github/workflows/*.yml; do
    sed 's/#.*//' "$wf" | grep -q 'test/\*\.bats' && return 0
  done
  return 1
}

@test "every bats suite is run by CI" {
  # Adding a suite and forgetting the workflow step leaves it passing locally
  # and never running anywhere else. A workflow that globs test/*.bats gets
  # that right for every suite at once, so it satisfies this on its own; the
  # per-suite check is what applies if the steps are ever spelled out again.
  ci_globs_suites && return 0

  local missing=""
  for suite in "$REPO"/test/*.bats; do
    grep -qr "bats test/$(basename "$suite")" "$REPO/.github/workflows" || missing+=" $(basename "$suite")"
  done
  [ -z "$missing" ] || {
    echo "suites no workflow runs:$missing"
    false
  }
}

@test "the suites are found by CI rather than listed" {
  # The glob is the thing that makes the check above unnecessary. Losing it
  # silently is what this pins: a suite that never runs looks exactly like a
  # suite that passes.
  ci_globs_suites
}

@test "CLAUDE.md lists every bats suite" {
  local missing=""
  for suite in "$REPO"/test/*.bats; do
    grep -q "$(basename "$suite")" "$REPO/CLAUDE.md" || missing+=" $(basename "$suite")"
  done
  [ -z "$missing" ] || {
    echo "suites missing from CLAUDE.md:$missing"
    false
  }
}

# --- the tools the docs and CI assume are installed ---------------------------

# Everything CI installs for itself, from either package manager, one per line.
#
# Reading only the `brew install` lines left this checking a single package:
# CI runs on Ubuntu, so almost everything it installs comes from apt. fish was
# in the apt line and not in the Brewfile, and nothing noticed -- on a fresh mac
# the 12 cases in test/fish-config.bats skipped, which looks exactly like
# passing (#351).
ci_installed_packages() {
  {
    grep -rhoE 'brew install( [a-z0-9._-]+)+' "$REPO/.github/workflows" |
      sed -E 's/^brew install//'
    grep -rhoE 'apt-get install( -y)?( [a-z0-9._-]+)+' "$REPO/.github/workflows" |
      sed -E 's/^apt-get install( -y)?//'
  } | tr ' ' '\n' | grep -v '^$' | sort -u
}

# Packages whose Brewfile formula is spelled differently from the apt package.
APT_TO_BREW="bats:bats-core"

# Packages macOS ships, so `make brew` has nothing to install for them. Keep
# this list short and justified: every entry is a hole in the check above.
NO_BREW_NEEDED="zsh lsof"

# The Brewfile formula for a package CI installs.
brew_formula_for() {
  local pair
  for pair in $APT_TO_BREW; do
    [ "${pair%%:*}" = "$1" ] && { echo "${pair#*:}"; return; }
  done
  echo "$1"
}

@test "every tool CI installs by hand is in the Brewfile" {
  # `make brew` is how a new machine gets the toolchain, so anything CI has to
  # install for itself is something that machine would otherwise not have.
  # bats-core was missing that way: every suite here told you to install it
  # separately (#307).
  local missing=""
  local package formula
  while IFS= read -r package; do
    case " $NO_BREW_NEEDED " in *" $package "*) continue ;; esac
    formula="$(brew_formula_for "$package")"
    grep -qE "^brew \"$formula\"" "$REPO/Brewfile" || missing+=" $formula"
  done < <(ci_installed_packages)

  [ -z "$missing" ] || {
    echo "formulae CI installs but the Brewfile does not list:$missing"
    false
  }
}

@test "the package tables above list nothing CI has stopped installing" {
  # Both tables are exceptions to the check, so a stale entry silently widens
  # it: drop a package from CI, and its exception stays behind to excuse the
  # next package that happens to share the name.
  local installed stale="" package pair
  installed="$(ci_installed_packages)"
  for pair in $APT_TO_BREW; do
    package="${pair%%:*}"
    grep -qxF "$package" <<< "$installed" || stale+=" $package"
  done
  for package in $NO_BREW_NEEDED; do
    grep -qxF "$package" <<< "$installed" || stale+=" $package"
  done

  [ -z "$stale" ] || {
    echo "listed in APT_TO_BREW/NO_BREW_NEEDED but not installed by CI:$stale"
    false
  }
}

@test "the Brewfile carries the tools the test docs need" {
  # test/README.md sends you to bats; regenerating the Brewfile from
  # `brew leaves` on a machine would silently drop it again.
  grep -qE '^brew "bats-core"' "$REPO/Brewfile"
}

# --- the paths the docs name still exist -------------------------------------

@test "repository paths named in the docs exist" {
  # Catches the rename half of doc rot: `.zshrc` splitting into `.zsh/`,
  # `windows/keyboard.ps1` moving to `powershell/setup/setup-defaults.ps1`, and so on. Only
  # backticked tokens that look like paths into this repository are checked --
  # not $HOME paths, globs or shell snippets.
  local missing=""
  local doc token
  for doc in README.md CLAUDE.md AGENTS.md test/README.md docs/*.md; do
    while IFS= read -r token; do
      case "$token" in
        *'*'* | *'~'* | *'$'* | *' '*) continue ;;
        # A bare extension in prose ("plus `.bat` wrappers"), not a path. Real
        # dotfiles like `.zshrc` exist, so they pass on their own merits.
        .[a-z0-9] | .[a-z0-9][a-z0-9] | .[a-z0-9][a-z0-9][a-z0-9] | .[a-z0-9][a-z0-9][a-z0-9][a-z0-9]) continue ;;
      esac
      [ -e "$REPO/$token" ] || missing+=" $doc:$token"
    done < <(grep -oE '`[.a-zA-Z0-9_/-]+`' "$REPO/$doc" |
      tr -d '`' |
      grep -E '^(\.|configs/|test/|windows/|powershell/|ahk/|keymaps/|docs/|osx/)' |
      sort -u)
  done
  [ -z "$missing" ] || {
    echo "documented paths that do not exist:$missing"
    false
  }
}

@test "every skill is listed in the Claude Code doc's skill table" {
  # A skill nobody knows about is a skill nobody uses -- and unlike a shell
  # function, there is nothing to stumble over in the config. The table in
  # docs/claude-code.md is the only place they are advertised.
  shopt -s nullglob
  local missing=""
  local skill name found=0
  for skill in "$REPO"/.claude/skills/*/; do
    found=$((found + 1))
    name="$(basename "$skill")"
    grep -q "| \`$name\` |" "$REPO/docs/claude-code.md" || missing+=" $name"
  done
  # Without nullglob the loop runs once on the literal `*/` when the directory
  # is gone, and reports a skill named `*` as undocumented -- a real failure
  # with a nonsense cause. Count instead, and say which of the two it is.
  [ "$found" -gt 0 ] || {
    echo "no skill directories found under $REPO/.claude/skills"
    false
  }
  [ -z "$missing" ] || {
    echo "skills missing from the docs/claude-code.md table:$missing"
    false
  }
}

@test "block-drawing art in the docs is inside a code fence" {
  # Markdown joins consecutive lines into one paragraph and collapses runs of
  # spaces, so unfenced ASCII art renders as a single mangled line -- which is
  # what GitHub was showing for the README banner. Fenced, it survives.
  local missing=""
  local doc
  for doc in README.md docs/*.md test/README.md; do
    while IFS='|' read -r line_no _; do
      missing+=" $doc:$line_no"
    done < <(awk '
      /^[[:space:]]*```/ { fenced = !fenced; next }
      !fenced && /█/     { print NR "|" }
    ' "$REPO/$doc")
  done
  [ -z "$missing" ] || {
    echo "art outside a code fence:$missing"
    false
  }
}

@test "every script is listed in the scripts doc's table" {
  # .scripts/ exists to be read from the table rather than from the source
  # (#246); a tool missing from it may as well not exist. Matched by name
  # rather than by counting rows, because `duck` and `google` share one.
  local missing=""
  local script
  for script in "$REPO"/.scripts/*; do
    grep -q "\`$(basename "$script")\`" "$REPO/docs/scripts.md" || missing+=" $(basename "$script")"
  done
  [ -z "$missing" ] || {
    echo "scripts missing from the docs/scripts.md table:$missing"
    false
  }
}

@test "no heading is trapped inside a code fence" {
  # A fence that never closes -- or one opened with more backticks than the
  # line meant to close it -- swallows everything after it. The file still has
  # an even number of fence lines, so counting them does not help; what gives
  # it away is a `## heading` rendering as code (#319).
  local missing=""
  local doc
  for doc in README.md CLAUDE.md AGENTS.md test/README.md docs/*.md; do
    while IFS= read -r line_no; do
      missing+=" $doc:$line_no"
    done < <(awk '
      {
        t = $0
        sub(/^[ \t]*/, "", t)
        n = 0
        while (substr(t, n + 1, 1) == "`") n++
        # Three or more backticks is a fence; fewer is an inline code span.
        if (n >= 3) {
          rest = substr(t, n + 1)
          if (open == 0) { open = n }
          else if (n >= open && rest ~ /^[ \t]*$/) { open = 0 }
          next
        }
      }
      open && /^#{1,6} / { print NR }
    ' "$REPO/$doc")
  done
  [ -z "$missing" ] || {
    echo "headings rendered as code:$missing"
    false
  }
}
