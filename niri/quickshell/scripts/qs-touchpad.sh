#!/bin/sh
# Enable/disable the laptop touchpad by inhibiting its kernel input device
# (/sys/class/input/inputN/inhibited). Works under any compositor: libinput
# simply stops getting events. Write access needs a udev rule giving group
# "video" write access to it (without one it prints "noperm").
#
#   qs-touchpad.sh status|on|off|toggle [notify]
# prints the resulting state: on | off | none (no touchpad) | noperm
set -u

devs=""
for d in /sys/class/input/input*; do
    case "$(cat "$d/name" 2>/dev/null)" in
        *[Tt]ouch[Pp]ad*) devs="$devs $d" ;;
    esac
done
[ -n "$devs" ] || { echo none; exit 1; }

cur=on
for d in $devs; do
    [ "$(cat "$d/inhibited" 2>/dev/null)" = 1 ] && cur=off
done

case "${1:-status}" in
    on)     want=0 ;;
    off)    want=1 ;;
    toggle) if [ "$cur" = on ]; then want=1; else want=0; fi ;;
    *)      echo "$cur"; exit 0 ;;
esac

for d in $devs; do
    if ! printf '%s' "$want" > "$d/inhibited" 2>/dev/null; then
        echo noperm
        exit 1
    fi
done

if [ "$want" = 1 ]; then state=off; else state=on; fi
echo "$state"
if [ "${2:-}" = notify ]; then
    notify-send -t 1500 -h string:x-canonical-private-synchronous:touchpad \
        "Touchpad" "$( [ "$state" = on ] && echo enabled || echo disabled )" 2>/dev/null || true
fi
