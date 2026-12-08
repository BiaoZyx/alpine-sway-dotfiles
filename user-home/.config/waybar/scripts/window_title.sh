#!/bin/sh
# @file    window_title.sh
# @brief   空工作区时的俏皮语模块。真实窗口标题由 waybar 原生 sway/window
#          模块显示（它用 Pango 按实际宽度截断，无需本脚本参与）。
#          本脚本只在 waybar 处于 .empty 状态时才被 CSS 显示出来，
#          随机挑一句英文俏皮话，并在“本次空状态”期间保持固定。
set -eu

STATE_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/waybar-greetings"
STATE_FILE="$STATE_DIR/current"

# 当前空工作区标识（用工作区编号），用于判断是否是“新的一次空状态”
TREE=$(timeout 2 swaymsg -t get_tree 2>/dev/null || printf '{}')
ws=$(printf '%s' "$TREE" | jq -r '
  [.. | objects | select(.type == "workspace" and .focused == true)][0].name // "1"
' 2>/dev/null || printf '1')
[ -n "$ws" ] || ws=1

saved_ws=""
text=""
if [ -r "$STATE_FILE" ]; then
    saved_ws=$(sed -n '1p' "$STATE_FILE" 2>/dev/null || printf '')
    text=$(sed -n '2p' "$STATE_FILE" 2>/dev/null || printf '')
fi

if [ "$saved_ws" != "$ws" ] || [ -z "$text" ]; then
    text=$(printf '%s\n' \
        "Just you and the void. Nice." \
        "Where did all the windows go?" \
        "Empty workspace, full possibilities." \
        "Nothing to see here. Yet." \
        "A quiet desk is a happy desk." \
        "Zen mode activated." \
        "Houston, we have no windows." \
        "All clear. Too clear?" \
        "A blank canvas. Paint something." \
        "The calm before the tabs." \
        "Nobody here but us pixels." \
        "Silence. Glorious silence." \
        "Room for one more idea." \
        "Minimalism, achieved." \
        "This space intentionally left blank." \
        "Waiting for something wonderful." \
        | awk 'BEGIN{srand()} {a[NR]=$0} END{print a[int(rand()*NR)+1]}')
    mkdir -p "$STATE_DIR" 2>/dev/null || true
    printf '%s\n%s\n' "$ws" "$text" >"$STATE_FILE"
fi

printf '{"text":"%s"}\n' "$text"
