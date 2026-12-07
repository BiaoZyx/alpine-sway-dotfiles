# 仅在登录 shell，且当前是 tty1，且没有图形会话时，启动 Sway。
# 走 sway-session.sh：它会在必要时用 dbus-run-session 包一层，保证有会话总线。
if [[ -z "$DISPLAY" ]] && [[ "$(tty)" == "/dev/tty1" ]]; then
    exec "$HOME/.config/sway/scripts/sway-session.sh"
fi
