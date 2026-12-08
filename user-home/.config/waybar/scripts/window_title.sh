#!/bin/sh
# @file    window_title.sh
# @brief   取代内置 sway/window：取焦点窗口标题；无标题（空工作区）时
#          随机挑一句俏皮英文问候语，并在“本次空状态”期间保持固定，
#          直到再次进入空状态（离开后又回来）才重新随机。
#          由 sway 事件信号 + interval 3 触发刷新。
set -eu

TREE=$(timeout 2 swaymsg -t get_tree 2>/dev/null || printf '{}')

title=$(printf '%s' "$TREE" | jq -r '
  [.. | objects | select(.focused == true and (.name // "") != "" and (.app_id // "") != "")][0].name // ""
' 2>/dev/null || printf '')

STATE_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/waybar-greetings"
STATE_FILE="$STATE_DIR/current"

cls="has-title"
# layer-shell 程序（fuzzel/rofi 等）不出现在 sway 窗口树的焦点节点里，
# 会被误判成空工作区；这里单独识别，显示程序名而不是俏皮语。
if [ -z "$title" ]; then
    for app in fuzzel rofi wfi wmenu; do
        if pgrep -x "$app" >/dev/null 2>&1; then
            title="$app"
            break
        fi
    done
fi

if [ -n "$title" ]; then
    # 有真实标题：按“显示宽度”截断（中日韩全角=2，其余=1），保持总宽 40，
    # 超长时最后一格用 … 代替，避免中文标题被切得参差不齐。
    text=$(printf '%s' "$title" | python3 -c '
import sys, unicodedata
s = sys.stdin.read().rstrip("\n")
def width(c):
    return 2 if unicodedata.east_asian_width(c) in ("W", "F") else 1
total = sum(width(c) for c in s)
if total <= 40:
    print(s)
else:
    out, used = [], 0
    for c in s:
        w = width(c)
        if used + w > 39:   # 留 1 列给省略号
            break
        out.append(c); used += w
    print("".join(out) + "…")
')
    # 清除空状态记忆：下次再进入空工作区时会重新随机选一句
    rm -f "$STATE_FILE" 2>/dev/null || true
else
    cls="no-title"
    # 当前空工作区标识（用工作区编号）
    ws=$(printf '%s' "$TREE" | jq -r '
      [.. | objects | select(.type == "workspace" and .focused == true)][0].name // "1"
    ' 2>/dev/null || printf '1')
    [ -n "$ws" ] || ws=1

    # 读取“本次空状态”钉住的 (工作区, 标语)
    saved_ws=""
    text=""
    if [ -r "$STATE_FILE" ]; then
        saved_ws=$(sed -n '1p' "$STATE_FILE" 2>/dev/null || printf '')
        text=$(sed -n '2p' "$STATE_FILE" 2>/dev/null || printf '')
    fi

    # 工作区变了，或还没钉住过 -> 随机挑一句并写入状态
    if [ "$saved_ws" != "$ws" ] || [ -z "$text" ]; then
        set -- \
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
            "Waiting for something wonderful."
        text=$(printf '%s\n' "$@" | awk 'BEGIN{srand()} {a[NR]=$0} END{print a[int(rand()*NR)+1]}')
        mkdir -p "$STATE_DIR" 2>/dev/null || true
        printf '%s\n%s\n' "$ws" "$text" >"$STATE_FILE"
    fi
    # 否则：同一空状态，直接复用已钉住的标语（不来回切换）
fi

# Pango / JSON 转义：避免标题里的 < > & " \ 破坏 markup 或 JSON
text=$(printf '%s' "$text" | python3 -c '
import sys, json, html
s = sys.stdin.read().rstrip("\n")
print(json.dumps(html.escape(s, quote=False), ensure_ascii=False)[1:-1])
')
printf '{"text":"%s","class":"%s"}\n' "$text" "$cls"
