#!/usr/bin/env bash
# Deny `git push`/`git merge` commands that would push or merge directly
# into a protected branch (main/master). Runs as a PreToolUse hook on Bash.
#
# - git merge: denied when the currently checked-out branch (the merge
#   target) is main/master.
# - git push: denied when the explicit target ref resolves to main/master,
#   or (if no explicit ref is given, e.g. bare `git push`/`git push origin`)
#   when the current branch is main/master.
# All other push/merge commands are left alone (normal permission flow applies).
set -euo pipefail

input="$(cat)"
cmd="$(jq -r '.tool_input.command // empty' <<<"$input")"

[ -z "$cmd" ] && exit 0

deny() {
  local reason="$1"
  jq -n --arg reason "$reason" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$reason}}'
  exit 0
}

is_protected() {
  case "$1" in
    main|master|refs/heads/main|refs/heads/master) return 0 ;;
    *) return 1 ;;
  esac
}

current_branch() {
  git rev-parse --abbrev-ref HEAD 2>/dev/null || true
}

# --- git merge: block when the current branch (merge target) is protected ---
if [[ "$cmd" =~ (^|[\;\&\|][[:space:]]*)git[[:space:]]+merge([[:space:]]|$) ]]; then
  branch="$(current_branch)"
  if is_protected "$branch"; then
    deny "main/masterブランチへの直接mergeは禁止されています。PRを作成してください。"
  fi
  exit 0
fi

# --- git push: block when the target ref (or, if unspecified, the current branch) is protected ---
if [[ "$cmd" =~ (^|[\;\&\|][[:space:]]*)git[[:space:]]+push([[:space:]]|$) ]]; then
  rest="${cmd#*git push}"
  tokens=()
  for tok in $rest; do
    [[ "$tok" == -* ]] && continue
    tokens+=("$tok")
  done

  explicit_target=""
  if [ "${#tokens[@]}" -ge 2 ]; then
    # tokens[0] = remote, tokens[1] = refspec (branch or src:dst); ignore any extra tokens
    ref="${tokens[1]}"
    explicit_target="${ref##*:}"
  fi

  if [ -n "$explicit_target" ]; then
    if is_protected "$explicit_target"; then
      deny "main/masterブランチへの直接pushは禁止されています。PRを作成してください。"
    fi
    exit 0
  fi

  # No explicit branch given (bare `git push` / `git push origin` / `git push -u origin`)
  branch="$(current_branch)"
  if is_protected "$branch"; then
    deny "main/masterブランチへの直接pushは禁止されています(現在${branch}ブランチにいます)。PRを作成してください。"
  fi
fi

exit 0
