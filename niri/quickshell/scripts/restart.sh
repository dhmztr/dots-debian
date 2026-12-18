#!/bin/sh
# restart the niri shell (no systemd user units on this machine)
pkill -f "quickshell -p $HOME/.config/niri/quickshell"
sleep 0.3
exec setsid -f quickshell -p "$HOME/.config/niri/quickshell" >/dev/null 2>&1
