#!/usr/bin/env bash
# Claude Code の状態をタブに出す。
#
#   使い方: agent-status.sh <busy|approve|done>
#   hook の JSON は stdin から受け取る。
#
# Rex の中（REX_BLOCK がある）:
#   - タブ名の頭に 🟡 作業中 / 🔴 確認待ち / 🟢 完了 を付ける（rex window rename）
#   - Rex の Program Status Protocol（OSC 7501）も送る。読み込み中の表示と音は Rex に任せる
# それ以外（Ghostty）:
#   - OSC 2 でタブタイトルに絵文字を出し、音を鳴らす
#
# hook は制御端末を持たないので /dev/tty には書けない。
# Ghostty では terminalSequence で Claude Code に代理で出してもらう。
# OSC 7501 は terminalSequence で許可されていないので、claude の tty（/dev/ttysNNN）に直接書く。
set -uo pipefail

state="${1:-done}"
input=$(cat)

# 「しばらく入力がない」通知は確認待ちではない
if [ "$state" = "approve" ] && [ "$(jq -r '.notification_type // empty' <<<"$input")" = "idle_prompt" ]; then
  exit 0
fi

case "$state" in
  busy)    icon="🟡"; osc="state=working" ;;
  approve) icon="🔴"; osc="state=blocked:kind=permission" ;;
  *)       icon="🟢"; osc="state=done" ;;
esac

if [ -n "${REX_BLOCK:-}" ] && command -v rex >/dev/null 2>&1; then
  # 同じ状態が続くとき（PostToolUse で何度も busy が来るなど）は何もしない
  mark="${TMPDIR:-/tmp}/agent-status-${REX_BLOCK##*:}"
  [ "$(cat "$mark" 2>/dev/null)" = "$state" ] && exit 0
  echo "$state" > "$mark"

  window=$(rex block inspect "$REX_BLOCK" --json 2>/dev/null | jq -r '.block.window_id // empty')
  if [ -n "$window" ]; then
    label=$(rex window ls --json 2>/dev/null | jq -r --arg w "$window" '.windows[] | select(.window_id == $w) | .label')
    base=$(sed -E 's/^(🟡|🔴|🟢) //' <<<"$label")
    if [ -z "$base" ] || [[ "$base" =~ ^Window\ [0-9a-f]{8}$ ]]; then
      cwd=$(jq -r '.cwd // empty' <<<"$input")
      base=$(basename "${cwd:-$PWD}")
    fi
    rex window rename "$window" "$icon $base" >/dev/null 2>&1
  fi

  # claude 本体の tty を親プロセスをたどって探し、OSC 7501 を書く
  pid=$PPID
  for _ in 1 2 3 4; do
    tty=$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')
    if [ -n "$tty" ] && [ "$tty" != "??" ]; then
      printf '\033]7501;%s:app=claude-code\033\\' "$osc" > "/dev/$tty" 2>/dev/null
      break
    fi
    pid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')
    [ -n "$pid" ] || break
  done
  exit 0
fi

# ---- Ghostty ----
cwd=$(jq -r '.cwd // empty' <<<"$input")
name=$(basename "${cwd:-$PWD}")

case "$state" in
  busy)    sound="" ;;
  approve) sound="/System/Library/Sounds/Purr.aiff" ;;
  *)       sound="/System/Library/Sounds/Glass.aiff" ;;
esac

# 音の再生完了を待たない
if [ -n "$sound" ]; then
  afplay "$sound" >/dev/null 2>&1 &
fi

# OSC 2 = タブタイトル。作業中以外は BEL も付けて Dock にバッジを出す。
seq=$(printf '\033]2;%s %s\007' "$icon" "$name")
if [ "$state" != "busy" ]; then
  seq+=$'\a'
fi

jq -nc --arg seq "$seq" '{terminalSequence: $seq}'
