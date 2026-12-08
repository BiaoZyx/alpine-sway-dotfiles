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
    # gawk 按多字节字符处理：CJK/全角范围算 2 列，其余算 1 列
    text=$(printf '%s' "$title" | awk '
    BEGIN { FS="" }
    function w(c) {
        return (c >= "\u1100" && c <= "\u115F") || \
               (c >= "\u2E80" && c <= "\uA4CF") || \
               (c >= "\uAC00" && c <= "\uD7A3") || \
               (c >= "\uF900" && c <= "\uFAFF") || \
               (c >= "\uFE10" && c <= "\uFE6F") || \
               (c >= "\uFF00" && c <= "\uFF60") || \
               (c >= "\uFFE0" && c <= "\uFFE6") ? 2 : 1
    }
    {
        total = 0
        for (i=1; i<=NF; i++) total += w($i)
        if (total <= 40) { print; exit }
        out=""; used=0
        for (i=1; i<=NF; i++) {
            cw = w($i)
            if (used + cw > 39) break
            out = out $i; used += cw
        }
        print out "…"
    }')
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

# Pango / JSON 转义：逐字符处理，避免 gsub 的反斜杠歧义
esc=$(printf '%s' "$text" | awk '
BEGIN { FS="" }
{
    for (i=1; i<=NF; i++) {
        c = $i
        if      (c == "&") printf "&amp;"
        else if (c == "<") printf "&lt;"
        else if (c == ">") printf "&gt;"
        else if (c == "\\") printf "\\\\"
        else if (c == "\"") printf "\\\""
        else printf "%s", c
    }
}')
printf '{"text":"%s","class":"%s"}\n' "$esc" "$cls"
