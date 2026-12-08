#!/bin/sh
# @file    window_title.sh
# @brief   取代内置 sway/window：取焦点窗口标题；无标题（空工作区）时
#          随机显示一句俏皮英文问候语。由 sway 事件信号触发刷新。
set -eu

TREE=$(timeout 2 swaymsg -t get_tree 2>/dev/null || printf '{}')

title=$(printf '%s' "$TREE" | jq -r '
  [.. | objects | select(.focused == true and (.name // "") != "" and (.app_id // "") != "")][0].name // ""
' 2>/dev/null || printf '')

if [ -n "$title" ]; then
    # 有标题：截断到 40 字符（与原 max-length 一致）
    text=$(printf '%s' "$title" | cut -c 1-40)
else
    # 空工作区：从俏皮话列表随机挑一句
    set -- \
        "Just you and the void. Nice." \
        "Where did all the windows go?" \
        "Empty workspace, full possibilities." \
        "Nothing to see here. Yet." \
        "A quiet desk is a happy desk." \
        "Zen mode activated." \
        "Houston, we have no windows." \
        "All clear. Too clear?"
    text=$(printf '%s\n' "$@" | awk 'BEGIN{srand()} {a[NR]=$0} END{print a[int(rand()*NR)+1]}')
fi

# Pango / JSON 转义：避免标题里的 < > & " \ 破坏 markup 或 JSON
text=$(printf '%s' "$text" | python3 -c '
import sys, json, html
s = sys.stdin.read().rstrip("\n")
# 先做成合法 JSON 字符串，再替换 XML 特殊字符（Pango 需要）
print(json.dumps(html.escape(s, quote=False), ensure_ascii=False)[1:-1])
')
printf '{"text":"%s"}\n' "$text"
