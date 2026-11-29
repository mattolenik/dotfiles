#!/bin/sh
# Switch to the lowest-numbered empty workspace.
# With "move": take the focused window along to it.
n=$(swaymsg -t get_workspaces | jq '[.[].num] as $used | first(range(1; 100) | select(. as $n | $used | index($n) | not))')
if [ "$1" = "move" ]; then
    swaymsg move container to workspace number "$n", workspace number "$n"
else
    swaymsg workspace number "$n"
fi
