#!/bin/sh
# Emits sway scratchpad windows as yambar script-module tags, one transaction
# per sway window/workspace event. yambar can't render variable-length lists,
# so windows fill fixed slots s1..s$SLOTS:
#   sN (bool) slot used, sN_id (int) con_id, sN_icon (string) Nerd Font glyph,
#   sN_shown (bool) currently visible on a workspace (vs hidden in the scratchpad)
# Plus `any` (bool) when at least one scratchpad window exists.
SLOTS=6

emit() {
  swaymsg -t get_tree | jq -r --argjson slots "$SLOTS" '
    def icon:
      (.app_id // .window_properties.class // "" | ascii_downcase) as $a
      | if   $a | test("firefox|librewolf|zen") then "󰈹"
        elif $a | test("chrom")                then ""
        elif $a | test("foot|kitty|alacritty|ghostty|wezterm|terminal") then ""
        elif $a | test("code|codium")          then "󰨞"
        elif $a | test("thunar|nautilus|nemo|dolphin|files") then "󰉋"
        else "󰣆" end;
    [ .. | objects
        | select((.type == "con" or .type == "floating_con") and (.scratchpad_state // "none") != "none")
        | {id, icon: icon} ] as $all
    | [ .. | objects | select(.name == "__i3_scratch") | .. | objects | .id ] as $hidden
    | (range(1; $slots + 1) as $i
       | $all[$i - 1] as $w
       | "s\($i)|bool|\($w != null)",
         "s\($i)_id|int|\($w.id // 0)",
         "s\($i)_icon|string|\($w.icon // "")",
         "s\($i)_shown|bool|\($w != null and ($hidden | index($w.id) | not))"),
      "any|bool|\($all | length > 0)",
      ""'
}

emit
swaymsg -t subscribe -m '["window","workspace"]' | while read -r _; do emit; done
