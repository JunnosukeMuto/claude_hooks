#!/usr/bin/env bash
# このリポジトリのフック（*.sh）を ~/.claude/hooks にコピーする。
# クローン先はどこでもよい。git pull の後に再実行すると最新版に置き換わる。
# ~/.claude/hooks に直接クローンした場合はコピー不要なので何もしない。
# 既にインストール済みのフックは、置き換える前に ~/.claude/hooks-backup/<日時>/ へ退避する。
#
# フックを有効にするには ~/.claude/settings.json の "hooks" に登録が要る。
# 登録内容の見本は settings.example.json。
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
hooks_dir="$HOME/.claude/hooks"
backup_dir="$HOME/.claude/hooks-backup/$(date +%Y%m%d-%H%M%S)"

if [ "$repo_dir" = "$(cd "$hooks_dir" 2>/dev/null && pwd)" ]; then
  echo "already installed: $repo_dir is $hooks_dir"
  exit 0
fi

mkdir -p "$hooks_dir"

for hook in "$repo_dir"/*.sh; do
  name="$(basename "$hook")"
  [ "$name" = install.sh ] && continue

  if [ -e "$hooks_dir/$name" ]; then
    mkdir -p "$backup_dir"
    mv "$hooks_dir/$name" "$backup_dir/$name"
  fi

  cp -p "$hook" "$hooks_dir/$name"
  echo "installed: $name"
done

if [ -d "$backup_dir" ]; then
  echo "backup: $backup_dir"
fi
