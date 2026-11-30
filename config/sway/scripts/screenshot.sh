#!/bin/sh
# Take a screenshot with grim and announce it with a notification.
#
#   screenshot.sh screen-file   whole screen  -> ~/Pictures/Screenshots/<timestamp>.png
#   screenshot.sh area-file     drag an area  -> ~/Pictures/Screenshots/<timestamp>.png
#   screenshot.sh area-clip     drag an area  -> clipboard
#
# File notifications show the path; clicking the notification opens the image
# in the default viewer (xdg-open). Cancelling the area selection (Esc) does nothing.

dir="$HOME/Pictures/Screenshots"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

fail() {
  notify-send -a Screenshot -u critical "Screenshot failed" "$1"
  exit 1
}

pick_area() {
  # slurp exits non-zero when cancelled; treat that as a silent no-op
  geom=$(slurp) || exit 0
}

notify_file() {
  # Runs in the background: notify-send --wait blocks until the notification
  # is clicked or dismissed, and prints the chosen action.
  (
    action=$(notify-send -a Screenshot -i "$file" --wait \
      -A default=Open \
      "Screenshot saved to file" "$file")
    [ "$action" = default ] && xdg-open "$file"
  ) >/dev/null 2>&1 &
}

case $1 in
  screen-file)
    mkdir -p "$dir" && grim "$file" || fail "grim could not capture the screen"
    notify_file
    ;;
  area-file)
    pick_area
    mkdir -p "$dir" && grim -g "$geom" "$file" || fail "grim could not capture the area"
    notify_file
    ;;
  area-clip)
    pick_area
    grim -g "$geom" - | wl-copy --type image/png || fail "could not copy the screenshot"
    notify-send -a Screenshot "Screenshot copied to clipboard" "Paste it anywhere with Ctrl+V"
    ;;
  *)
    echo "usage: $0 screen-file|area-file|area-clip" >&2
    exit 2
    ;;
esac
