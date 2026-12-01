#!/usr/bin/env bash
# Wi-Fi menu (rofi + nmcli). Opened by clicking the bar's network readout.
# Networks are de-duplicated (strongest access point wins) and sorted by signal,
# with the current one first and highlighted. Saved networks connect directly;
# a new secured network asks for its password (hidden input).
#
#   wifimenu.sh            open the menu (uses a recent scan if there is one)
#   wifimenu.sh --rescan   force a fresh scan first ("Rescan" row does this)
#   wifimenu.sh --print    print the rows instead of opening rofi (debugging)

sig_icons=($'\Uf091f' $'\Uf0922' $'\Uf0925' $'\Uf0928')  # weak → strong
i_lock=$'\Uf033e' i_on=$'\Uf05a9' i_off=$'\Uf05aa' i_disc=$'\Uf092e'
i_scan=$'\Uf0450' i_cog=$'\Uf0493'

rescan=auto print=
case "$1" in
    --rescan) rescan=yes ;;
    --print)  print=1 ;;
esac

notify() { notify-send -a Wi-Fi -i network-wireless "$@"; }
# nmcli -t/-g escape ':' and '\' with a backslash.
unescape() { printf '%s' "$1" | sed 's/\\\(.\)/\1/g'; }
is_open() { [[ -z $1 || $1 == "--" ]]; }

# Saved Wi-Fi connections: SSID -> connection name.
declare -A saved
while IFS= read -r name; do
    name=$(unescape "$name")
    ssid=$(nmcli -g 802-11-wireless.ssid connection show id "$name" 2>/dev/null)
    [ -n "$ssid" ] && saved[$(unescape "$ssid")]=$name
done < <(nmcli -t -f NAME,TYPE connection show |
         awk '/:802-11-wireless$/ { sub(/:802-11-wireless$/, ""); print }')

# Visible networks. SSID goes last so colons inside it can't shift fields.
declare -A sig sec
active=
while IFS= read -r line; do
    inuse=${line%%:*};    rest=${line#*:}
    signal=${rest%%:*};   rest=${rest#*:}
    security=${rest%%:*}; ssid=$(unescape "${rest#*:}")
    [ -z "$ssid" ] && continue                      # hidden network
    [ "$inuse" = "*" ] && active=$ssid
    if [ -z "${sig[$ssid]}" ] || [ "$signal" -gt "${sig[$ssid]}" ]; then
        sig[$ssid]=$signal sec[$ssid]=$security
    fi
done < <(nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID device wifi list --rescan "$rescan" 2>/dev/null)

rows=() acts=()
add() { rows+=("$1"); acts+=("$2"); }

if [ "$(nmcli -t -f WIFI radio)" != enabled ]; then
    add "$i_on  Turn Wi-Fi on" on
else
    order=()
    [ -n "$active" ] && order+=("$active")
    while IFS=$'\t' read -r _ ssid; do
        [ "$ssid" != "$active" ] && order+=("$ssid")
    done < <(for s in "${!sig[@]}"; do printf '%s\t%s\n' "${sig[$s]}" "$s"; done | sort -t$'\t' -k1,1rn)

    for ssid in "${order[@]}"; do
        s=${sig[$ssid]}
        icon=${sig_icons[$(( s >= 75 ? 3 : s >= 50 ? 2 : s >= 25 ? 1 : 0 ))]}
        lock=; is_open "${sec[$ssid]}" || lock="  $i_lock"
        add "$icon  $ssid$lock" "net:$ssid"
    done
    [ -n "$active" ] && add "$i_disc  Disconnect" disconnect
    add "$i_scan  Rescan" rescan
    add "$i_off  Turn Wi-Fi off" off
fi
add "$i_cog  Network settings (nmtui)" settings

if [ -n "$print" ]; then printf '%s\n' "${rows[@]}"; exit 0; fi

lines=$(( ${#rows[@]} < 12 ? ${#rows[@]} : 12 ))
idx=$(printf '%s\n' "${rows[@]}" |
    rofi -dmenu -i -no-custom -format i -p Wi-Fi ${active:+-a 0} \
        -theme-str "window {width: 420px;} listview {lines: $lines;} entry {placeholder: \"\";}")
[ -z "$idx" ] && exit 0
act=${acts[$idx]}

case "$act" in
    on)       nmcli radio wifi on ;;
    off)      nmcli radio wifi off ;;
    rescan)   exec "$0" --rescan ;;
    settings) setsid -f ghostty --class=me.olenik.nmtui -e nmtui >/dev/null 2>&1 ;;
    disconnect)
        dev=$(nmcli -t -f DEVICE,TYPE device | awk -F: '$2 == "wifi" { print $1; exit }')
        nmcli device disconnect "$dev" >/dev/null && notify "Disconnected from $active" ;;
    net:*)
        ssid=${act#net:} created=
        [ "$ssid" = "$active" ] && exit 0
        if [ -n "${saved[$ssid]}" ]; then
            out=$(nmcli connection up id "${saved[$ssid]}" 2>&1)
        elif is_open "${sec[$ssid]}"; then
            out=$(nmcli device wifi connect "$ssid" 2>&1); created=1
        else
            pw=$(rofi -dmenu -password -p Password -mesg "$ssid" </dev/null \
                -theme-str 'window {width: 420px;} listview {lines: 0;} entry {placeholder: "";}')
            [ -z "$pw" ] && exit 0
            out=$(nmcli device wifi connect "$ssid" password "$pw" 2>&1); created=1
        fi
        if [ $? -eq 0 ]; then
            notify "Connected to $ssid"
        else
            # A failed first connect leaves a half-made profile behind; drop it.
            [ -n "$created" ] && nmcli connection delete id "$ssid" >/dev/null 2>&1
            notify -u critical "Couldn't connect to $ssid" "$out"
        fi
        ;;
esac
