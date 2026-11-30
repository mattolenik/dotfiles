#!/usr/bin/env bash
# Power menu (rofi). Works under sway and labwc.

lock="󰌾  Lock"
suspend="󰤄  Suspend"
hibernate="󰋊  Hibernate"
logout="󰍃  Log out"
reboot="󰜉  Reboot"
shutdown="󰐥  Shut down"

choice=$(printf '%s\n' "$lock" "$suspend" "$hibernate" "$logout" "$reboot" "$shutdown" |
    rofi -dmenu -i -no-custom -p Power \
        -theme-str 'window {width: 280px;} listview {lines: 6;} entry {placeholder: "";}')

notify_fail() {
    msg="$1"
    if [ -n "$SWAYSOCK" ]; then
        swaynag -t warning -m "$msg"
    else
        rofi -e "$msg"
    fi
}

case "$choice" in
    "$lock")      swaylock -f -c 000000 ;;
    "$suspend")   systemctl suspend ;;
    "$hibernate")
        can=$(busctl call org.freedesktop.login1 /org/freedesktop/login1 \
                org.freedesktop.login1.Manager CanHibernate 2>/dev/null)
        if [ "$can" = 's "yes"' ]; then
            systemctl hibernate
        else
            notify_fail "Hibernate isn't available (logind says ${can:-unknown}). It needs an on-disk swapfile at least as big as RAM."
        fi
        ;;
    "$logout")
        if [ -n "$SWAYSOCK" ]; then swaymsg exit; else labwc --exit; fi ;;
    "$reboot")    systemctl reboot ;;
    "$shutdown")  systemctl poweroff ;;
esac
