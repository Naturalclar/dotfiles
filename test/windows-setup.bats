#!/usr/bin/env bats

# Tests for how install.ps1 and the scripts in powershell/setup/ find each
# other and the rest of the repository.
#
# CI parses and lints the PowerShell scripts but never runs them: there is no
# Windows runner. A script that install.ps1 names but that is not there, or a
# link target built from the wrong directory, parses cleanly and lints cleanly,
# and shows up only on the next new Windows machine. Both are plain text
# properties, so they are checked as text here.
#
# Run locally with `bats test/windows-setup.bats` (brew install bats-core).

setup() {
  REPO="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
}

# Every path install.ps1 hands to Invoke-Step, one per line, with the foreach
# variable expanded and `\` turned into `/`. Comments are dropped first: the
# header names setup-ahk.ps1 precisely to say it is *not* run.
install_steps() {
  local code names prefix name
  code=$(sed 's/^[[:space:]]*#.*//' "$REPO/install.ps1")

  # Invoke-Step 'literal.ps1'
  printf '%s\n' "$code" |
    sed -n "s/.*Invoke-Step '\([^']*\.ps1\)'.*/\1/p" | tr '\\' '/'

  # foreach ($script in 'a.ps1', 'b.ps1') { Invoke-Step "prefix\$script" }
  prefix=$(printf '%s\n' "$code" |
    sed -n 's/.*Invoke-Step "\(.*\)\$script".*/\1/p' | tr '\\' '/')
  names=$(printf '%s\n' "$code" | tr '\n' ' ' |
    sed -n 's/.*foreach (\$script in \([^)]*\)).*/\1/p' |
    grep -oE "'[^']+\.ps1'" | tr -d "'")
  for name in $names; do
    printf '%s%s\n' "$prefix" "$name"
  done
}

@test "the step extraction finds what install.ps1 runs" {
  # Guards the two tests below: an extraction that returns nothing would let
  # them pass over an empty list.
  run install_steps
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -ge 7 ]
  [[ "$output" == *"bootstrap.ps1"* ]]
  [[ "$output" == *"powershell/setup/setup-nvim.ps1"* ]]
  [[ "$output" == *"powershell/setup/setup-defaults.ps1"* ]]
}

@test "every script install.ps1 runs exists" {
  local missing="" step
  while IFS= read -r step; do
    [ -f "$REPO/$step" ] || missing+=" $step"
  done < <(install_steps)
  [ -z "$missing" ] || {
    echo "install.ps1 runs scripts that are not there:$missing"
    false
  }
}

@test "the setup scripts reach the repository through \$DotfilesRoot" {
  # $PSScriptRoot is powershell/setup/ in these scripts, not the repository
  # root it was when they lived there. Using it for a link target points the
  # link at a path that does not exist, and New-DotfilesLink only warns. The
  # one legitimate use is dot-sourcing the helper that sits beside them.
  shopt -s nullglob
  local bad="" script found=0
  for script in "$REPO"/powershell/setup/setup-*.ps1; do
    found=1
    if grep -v '^[[:space:]]*#' "$script" |
      grep -F '$PSScriptRoot' |
      grep -vqxF '. "$PSScriptRoot\DotfilesSetup.ps1"'; then
      bad+=" $(basename "$script")"
    fi
  done
  [ "$found" -eq 1 ]
  [ -z "$bad" ] || {
    echo "scripts that build a path from \$PSScriptRoot:$bad"
    false
  }
}

@test "the helper defines \$DotfilesRoot as the repository root" {
  # Two levels up from powershell/setup/. Moving the directory without
  # changing this leaves every link target wrong at once.
  local helper="$REPO/powershell/setup/DotfilesSetup.ps1"
  [ -f "$helper" ]
  grep -qxF '$DotfilesRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)' "$helper"
  [ "$(cd "$(dirname "$helper")/../.." && pwd)" = "$REPO" ]
}
