# 仅在登录 shell，且当前是 tty1，且没有图形会话时，启动 Sway
if [[ -z "$DISPLAY" ]] && [[ "$(tty)" == "/dev/tty1" ]]; then
    exec sway
fi
