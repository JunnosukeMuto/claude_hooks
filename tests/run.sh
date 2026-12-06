#!/usr/bin/env bash
# Run PreToolUse(Bash) hook test cases.
#
# Usage: run.sh [hook-name ...]   (default: every tests/*.cases)
#
# Each tests/<hook-name>.cases pairs with ../<hook-name>.sh. Case file format:
#   deny<TAB><command>    hook must return permissionDecision "deny"
#   allow<TAB><command>   hook must not deny
#   @branch <name>        check out <name> in the scratch repo for later cases
#   # ... / blank line    ignored
# Hooks run inside a throwaway git repo (initially on branch "feature/test"),
# so branch-dependent hooks can be tested without touching a real checkout.
set -euo pipefail

tests_dir="$(cd "$(dirname "$0")" && pwd)"
hooks_dir="$(dirname "$tests_dir")"

if [ "$#" -gt 0 ]; then
  names=("$@")
else
  names=()
  for f in "$tests_dir"/*.cases; do
    names+=("$(basename "$f" .cases)")
  done
fi

total=0
failed=0

for name in "${names[@]}"; do
  hook="$hooks_dir/$name.sh"
  cases="$tests_dir/$name.cases"
  if [ ! -x "$hook" ] || [ ! -f "$cases" ]; then
    echo "SKIP $name: missing $hook or $cases" >&2
    failed=$((failed + 1))
    continue
  fi

  repo="$(mktemp -d)"
  trap 'rm -rf "$repo"' EXIT
  git -C "$repo" init -q -b feature/test
  git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init

  echo "== $name"
  while IFS= read -r line || [ -n "$line" ]; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    if [[ "$line" == "@branch "* ]]; then
      git -C "$repo" checkout -q -B "${line#@branch }"
      continue
    fi

    expect="${line%%$'\t'*}"
    cmd="${line#*$'\t'}"
    decision="$(cd "$repo" && jq -n --arg c "$cmd" '{tool_name:"Bash",tool_input:{command:$c}}' \
      | "$hook" | jq -r '.hookSpecificOutput.permissionDecision // empty')"
    actual=allow
    [ "$decision" = deny ] && actual=deny

    total=$((total + 1))
    if [ "$actual" = "$expect" ]; then
      echo "  ok    $expect  $cmd"
    else
      echo "  FAIL  expected $expect, got $actual  $cmd"
      failed=$((failed + 1))
    fi
  done <"$cases"

  rm -rf "$repo"
  trap - EXIT
done

echo
echo "$((total - failed))/$total passed"
[ "$failed" -eq 0 ]
