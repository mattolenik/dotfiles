#!/usr/bin/env bash
# rofi script mode: type a query, press Enter, search the web in Firefox.
# DuckDuckGo bangs work, e.g. "!w labwc" (Wikipedia), "!aw labwc" (Arch Wiki).

SEARCH_URL="https://duckduckgo.com/?q="
BROWSER="firefox"

if [ -z "$1" ]; then
    # First call: no entries, just a hint line under the prompt.
    printf '\0prompt\x1fWeb\n'
    printf '\0message\x1fType a search and press Enter  (!w Wikipedia, !aw Arch Wiki, !yt YouTube)\n'
    exit 0
fi

query=$(jq -rn --arg q "$1" '$q | @uri')
setsid -f "$BROWSER" "${SEARCH_URL}${query}" >/dev/null 2>&1
# No output -> rofi closes.
