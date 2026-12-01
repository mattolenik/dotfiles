#!/usr/bin/env bash
# rofi script mode: type a query, press Enter, search the web in Firefox.
# DuckDuckGo bangs work, e.g. "!w labwc" (Wikipedia), "!aw labwc" (Arch Wiki).
#
# Also used inside the combi "Apps" mode (after drun): the "Search the web"
# row is permanent, so it shows under any app matches and is the only,
# highlighted row when no app matches.

SEARCH_URL="https://duckduckgo.com/?q="
BROWSER="firefox"
ROW="Search the web"

case "${ROFI_RETV:-0}" in
    0)  # Initial call: prompt, hint (Web tab only), and the permanent row.
        printf '\0prompt\x1fWeb\n'
        printf '\0message\x1fType a search and press Enter  (!w Wikipedia, !aw Arch Wiki, !yt YouTube)\n'
        printf '%s\0icon\x1fweb-browser\x1fpermanent\x1ftrue\n' "$ROW"
        exit 0
        ;;
    1)  query=$ROFI_INPUT ;;  # Selected the row: search what was typed.
    *)  query=$1 ;;           # Custom input (Enter/Ctrl+Enter with no row).
esac

[ -z "$query" ] && exit 0
query=$(jq -rn --arg q "$query" '$q | @uri')
setsid -f "$BROWSER" "${SEARCH_URL}${query}" >/dev/null 2>&1
# No output -> rofi closes.
