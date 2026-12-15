#!/usr/bin/env bash
# Rex + Claude Code のオーケストレーション環境をインストールする。
# 何度実行してもよい。内容が違う既存ファイルは .bak-日時 に残してから置き換える。
set -euo pipefail

src="$(cd "$(dirname "$0")" && pwd)/files"
claude_dir="$HOME/.claude"
settings="$claude_dir/settings.json"
stamp=$(date +%Y%m%d-%H%M%S)

# ---- 事前確認（ここで止まった場合、何も変更していない） ----
for cmd in rex claude jq git; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "エラー: $cmd が見つかりません。README の「1. 事前準備」を確認してください。" >&2
    [ "$cmd" = rex ] && echo "Rex をインストール済みの場合は、Rex のターミナルで実行してください。" >&2
    exit 1
  fi
done
if [ -s "$settings" ] && ! jq -e 'type == "object"' "$settings" >/dev/null 2>&1; then
  echo "エラー: $settings を JSON として読み込めません。修正してから再実行してください。" >&2
  exit 1
fi

# ---- ファイルの配置 ----
put() { # put 元 先
  mkdir -p "$(dirname "$2")"
  if [ -e "$2" ]; then
    if cmp -s "$1" "$2"; then echo "変更なし: $2"; return; fi
    cp -p "$2" "$2.bak-$stamp"
    echo "バックアップ: $2.bak-$stamp"
  fi
  cp "$1" "$2"
  echo "配置: $2"
}

put "$src/skills/orchestrate/SKILL.md" "$claude_dir/skills/orchestrate/SKILL.md"
put "$src/hooks/agent-status.sh" "$claude_dir/hooks/agent-status.sh"
chmod +x "$claude_dir/hooks/agent-status.sh"

# キー割り当ては、既存の設定があれば変更しない
if [ -e "$HOME/.config/rex/init.lua" ]; then
  echo "変更なし: ~/.config/rex/init.lua は既にあるため、そのままにしました"
else
  put "$src/rex/init.lua" "$HOME/.config/rex/init.lua"
fi

# ---- settings.json に hook を追加 ----
# agent-status.sh を呼ぶ hook がまだないイベントにだけ追加する。ほかの設定は変更しない。
[ -s "$settings" ] || echo '{}' > "$settings"
merged=$(jq --slurpfile add "$src/hooks.json" '
  reduce ($add[0] | to_entries[]) as $e (.;
    if any(.hooks[$e.key][]?.hooks[]?; (.command // "") | contains("agent-status.sh"))
    then . else .hooks[$e.key] += $e.value end)
' "$settings")
if [ "$(jq -S . <<<"$merged")" = "$(jq -S . "$settings")" ]; then
  echo "変更なし: $settings"
else
  cp -p "$settings" "$settings.bak-$stamp"
  printf '%s\n' "$merged" > "$settings"
  echo "hook を追加: ${settings}（バックアップ: ${settings}.bak-${stamp}）"
fi

# ---- Rex 公式の skill と hook ----
rex skill setup --agent claude

echo
echo "完了しました。起動中の Claude Code は再起動してください。"
echo "次は README の「3. 動作確認」です。"
