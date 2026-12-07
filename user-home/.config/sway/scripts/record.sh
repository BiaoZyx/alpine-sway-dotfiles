#!/bin/sh
# @file    record.sh
# @author  BiaoZyx
# @email   BiaoZyx@outlook.com
# @date    2026-11-20
# @brief   录屏：统一处理目录、时间戳、区域选择与停止信号
set -eu

dir="$HOME/Videos/Screenrecord"
file="$dir/recording_$(date +%Y-%m-%d_%H-%M-%S).mp4"

case "${1:-}" in
    start)
        mkdir -p "$dir"
        notify-send -t 3000 "开始录屏" "wf-recorder"
        exec wf-recorder -f "$file"
        ;;
    area)
        mkdir -p "$dir"
        notify-send -t 3000 "开始录屏" "wf-recorder"
        geometry=$(slurp)
        # 用户按 Esc 取消选区时直接退出，不要把空区域交给 wf-recorder
        [ -n "$geometry" ] || exit 0
        exec wf-recorder -g "$geometry" -f "$file"
        ;;
    stop)
        notify-send -t 3000 "录屏结束" "已保存到 ~/Videos/Screenrecord"
        pkill -SIGINT -x wf-recorder
        ;;
    *)
        printf 'usage: %s <start|area|stop>\n' "$0" >&2
        exit 1
        ;;
esac
