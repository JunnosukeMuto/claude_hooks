#!/usr/bin/env bash
# Deny CDK commands that write to AWS (deploy/destroy/bootstrap/...).
# Runs as a PreToolUse hook on Bash.
#
# Read-only / local subcommands (synth, diff, ls, list, doctor, context,
# docs, notices, metadata, init, migrate, drift) are left alone so that
# pr-create's `cdk synth` / `cdk diff` steps keep working.
# Matches `cdk ...`, `npx cdk ...`, `npx aws-cdk@x ...`, `pnpm cdk ...` etc.
# Commands hidden behind npm scripts (e.g. `npm run deploy`) are not detected.
set -euo pipefail

input="$(cat)"
cmd="$(jq -r '.tool_input.command // empty' <<<"$input")"

[ -z "$cmd" ] && exit 0

write_subcmds='deploy|destroy|bootstrap|import|watch|rollback|gc|refactor'
pattern="(^|[;&|(\`[:space:]])(cdk|aws-cdk(@[^[:space:]]*)?)[[:space:]]+([^;&|]*[[:space:]])?(${write_subcmds})([[:space:]]|$)"

if [[ "$cmd" =~ $pattern ]]; then
  sub="${BASH_REMATCH[5]}"
  jq -n --arg reason "cdk ${sub} はAWSへの書き込みのため禁止されています。実行が必要な場合はユーザー本人が行ってください。" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$reason}}'
fi

exit 0
