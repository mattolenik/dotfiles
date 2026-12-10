# Linux desktop: sway + yambar

How the Linux desktop on this machine (CachyOS) is put together: what runs, where every
config file lives, why it's set up the way it is, and every hotkey and mouse interaction.

The main session is **sway** (tiling Wayland compositor) with **yambar** as the status bar,
**rofi** as the launcher and menus, **notifications** (`~/widgets/notifications`) for notifications, and **ghostty** as the
terminal. A **labwc** (stacking) session also exists and shares the bar, rofi and palette;
sway was set up to feel like it.

```
                         ┌────────────────────────────────────── sway ──────────────────────────────────────┐
 login ── sway session ──┤ exec sh -c 'until /home/matt/.local/bin/statusbar; do sleep 2; done'      (bar)  │
                         │ exec sh -c 'until /home/matt/.local/bin/notifications; do sleep 2; done' (notify)│
                         │ keybindings ──► rofi (apps, web, windows, power)                                 │
                         │             ──► scripts/screenshot.sh (grim, slurp)                              │
                         │             ──► scripts/new-workspace.sh                                         │
                         │             ──► ~/.local/bin/fantical-toggle (cal.)                              │
                         └──────────────────────────────────────────────────────────────────────────────────┘
 yambar ──► memswap.sh (/proc/meminfo), pulse (volume), network ──► wifi-panel-toggle, clock ──► fantical-toggle, power ──► powermenu.sh
```

---

## 1. Where the configuration lives

Everything that is configured by hand is tracked in the dotfiles repo,
`~/.dotfiles` (github.com:mattolenik/dotfiles), and linked into place with
[rcm](https://github.com/thoughtbot/rcm): `~/.dotfiles/config/X` → `~/.config/X`. The links
are per file, not per directory. **After adding a new file to the repo, run `rcup`** (or make
the symlink yourself) or the live location won't see it.

| Repo path (`~/.dotfiles/…`) | Live path | What it is |
|---|---|---|
| `config/sway/config` | `~/.config/sway/config` | sway: look, input, every keybinding, window rules, startup |
| `config/sway/scripts/new-workspace.sh` | `~/.config/sway/scripts/…` | Jump to (or move a window to) the lowest empty workspace |
| `config/sway/scripts/screenshot.sh` | `~/.config/sway/scripts/…` | Screenshots + notifications |
| `~/widgets/statusbar` (separate repo) | `~/.local/bin/statusbar` | Bar used **under sway** (eframe/egui layer-shell; scratchpad icons with hover previews) |
| `config/yambar/sway.yml` | `~/.config/yambar/sway.yml` | Former sway bar (adds workspaces); kept as fallback |
| `config/yambar/config.yml` | `~/.config/yambar/config.yml` | Bar used **under labwc** (yambar's default path) |
| `config/yambar/memswap.sh` | `~/.config/yambar/memswap.sh` | Feeds memory/swap numbers to the bar |
| `config/yambar/scratchpad.sh` | `~/.config/yambar/scratchpad.sh` | Feeds scratchpad windows to the bar (sway) |
| `config/rofi/config.rasi` | `~/.config/rofi/config.rasi` | Launcher modes and theme |
| `config/rofi/scripts/websearch.sh` | `~/.config/rofi/scripts/…` | rofi "Web" mode (DuckDuckGo in Firefox) |
| `config/rofi/scripts/powermenu.sh` | `~/.config/rofi/scripts/…` | Lock / suspend / hibernate / log out / reboot / shut down |
| `~/widgets/wifi-panel` (separate repo) | `~/.local/bin/wifi-panel`, `wifi-panel-toggle` | Wi-Fi popup (eframe + nmcli): pick a network, join, details, radio on/off |
| `~/widgets/notifications` (separate repo) | `~/.local/bin/notifications`, `notifications-toggle` | The notification daemon (replaced mako): bubbles at the top right and a panel of recent notifications opened from the bell at the bar's far right. See §7. |
| `~/widgets/weather` (separate repo) | `~/.local/bin/weather`, `weatherd`, `weather-toggle`, `weather-detach` | Weather popup (eframe) and `weatherd`, the background service that fetches Open-Meteo every 15 min for the bar and the widget |
| `config/systemd/user/weatherd.service` | `~/.config/systemd/user/weatherd.service` | Runs `weatherd` (`systemctl --user enable --now weatherd`; logs: `journalctl --user -u weatherd`). Its only state is the chosen place, `~/.local/state/weather/location`, set from the widget. |
| `config/labwc/{rc.xml,menu.xml,autostart}` | `~/.config/labwc/…` | The labwc session |
| `CALENDAR.md` | — | Full docs for the calendar setup (see §8) |

Not tracked / system-provided:

| Path | Notes |
|---|---|
| `/etc/sway/config.d/50-systemd-user.conf` | Included at the end of the sway config. Exports `WAYLAND_DISPLAY`, `SWAYSOCK`, `XDG_CURRENT_DESKTOP=sway` to systemd/D-Bus so user services and portals work. |
| `/etc/sway/config` | Sway's stock config. **Not loaded** (ours replaces it). |
| `~/.local/share/dbus-1/services/org.freedesktop.Notifications.service` | Installed from `~/widgets/notifications/assets/`. D-Bus reads this directory before `/usr/share`, so when nothing owns the notification name it starts `notifications`, not mako or plasma. mako is still installed but no longer started. |
| `~/.local/bin/qcal`, khal / vdirsyncer configs | Calendar; see `CALENDAR.md`. |

---

## 2. Design principles

- **One palette everywhere.** sway borders, yambar, rofi and the notifications all use the
  same dark palette (Catppuccin Mocha colours), so nothing looks bolted on.
- **Feels like labwc, uses sway where sway is better.** Same launcher keys, natural scrolling,
  tap-to-click, Alt+Tab window switcher; but tiling, workspaces and scratchpad come from sway.
- **Mouse-friendly tiling.** No visible borders; the gaps between tiled windows are drag
  handles for resizing. The bar is clickable: workspaces, volume, calendar, power.
- **Small shell scripts over big tools.** Screenshots are grim + slurp + a script, not a
  screenshot app; the bar's memory readout is a tiny awk loop; menus are rofi.
- **Everything is reproducible from the repo.** Configs and scripts live in `~/.dotfiles`; the
  only manual step on a new machine is `rcup` plus installing packages.
- **Same-width bar segments.** Things that change state (volume muted/unmuted) are built to
  keep the same width so the rest of the bar never jumps.

### Palette

| Name | Value | Used for |
|---|---|---|
| fg | `#cdd6f4` | Normal text |
| dim | `#6c7086` | Secondary text (date, muted volume, empty swap) |
| accent | `#89b4fa` | Highlights: "Apps" button, clock time, focused workspace, rofi border |
| warn | `#f9e2af` | Warnings: swap in use, sway mode indicator, rofi match highlight |
| red | `#f38ba8` | Power button, urgent workspace/window |
| line | `#45475a` | Bar separators, bar bottom border, unfocused workspace, rofi selection |
| surface | `#313244` / `#1e1e2e` | Unfocused window colours, labwc bar background |
| black | `#000000` | sway wallpaper, sway bar background, window gaps |

---

## 3. sway

Config: `~/.dotfiles/config/sway/config`. Reload after editing with **Super+Shift+C** (no
logout needed; `exec` lines don't rerun on reload). Check for errors first with
`sway -C -c ~/.config/sway/config`.

### Look

- Wallpaper: solid black (`output * bg #000000 solid_color`).
- Window font: `pango:sans 10`.
- **Borders as gaps:** `default_border pixel 4`, coloured black like the background, and
  `hide_edge_borders both`. Result: no visible borders, just 4px black gaps *between* tiled
  windows, which are drag handles for resizing. Floating windows have no border.
- Title bars (tabbed/stacked layouts): focused `#45475a` with white text, unfocused `#1e1e2e`
  with dim text, urgent red.

### Input

- Mice and touchpads: natural scrolling.
- Touchpads: tap-to-click.

### Startup (run once at login)

| Line | Why |
|---|---|
| `exec sh -c 'until /home/matt/.local/bin/statusbar; do sleep 2; done'` | The bar (replaces swaybar; was yambar). The loop restarts it 2 s after a crash; it stops when the bar exits cleanly (sway quit, or another instance already holds the lock). |
| `exec sh -c 'until …/notifications; …'` | Notification daemon (`~/widgets/notifications`), restarted 2 s after a crash. Needed for screenshot, calendar and weather notifications. D-Bus also starts it on demand. |
| `include /etc/sway/config.d/*` | System snippet that exports the session environment to systemd/D-Bus. |

### Window rules

| Window | Rule |
|---|---|
| Firefox Picture-in-Picture | Floating + sticky (stays on every workspace) |
| Steam Friends List / Settings / News | Floating |
| Any `pop-up` role or `dialog` type | Floating |
| `fantical` (app_id `me.olenik.fantical`) | Floating, sticky, 380×640, top right under the clock. Detach (`fantical-detach`) makes it a 380 px tiled column; same × and Escape rules as `weather` |
| `wifi-panel` (app_id `me.olenik.wifi-panel`) | Floating, sticky, 380×392, under the bar's network item |
| `activity-monitor` (app_id `me.olenik.activity-monitor`) | Floating, sticky, 640×1100, right-aligned under the bar. Detach (`activity-monitor-detach`) makes it a 640 px tiled column; same × and Escape rules as `weather` |
| `weather` (app_id `me.olenik.weather`) | Floating, sticky, 640×1000, right-aligned under the bar (like fantical). Its Detach button (`weather-detach`) makes it a 640 px tiled column at the right or left edge of the workspace, by which half of the screen the popup is in; one-way. Its × button (far right) closes it; once detached, Escape no longer does. If sway has `focus_follows_mouse no`, a floating popup also closes when you click off it (with focus-follows-mouse it can’t tell a click from the pointer passing over, so it doesn’t) |

The positions above apply when a popup is opened by a key. Opened by clicking the statusbar, each popup (wifi-panel, volume-panel, activity-monitor, weather, fantical) is moved to sit centred under the item clicked, kept 10 px inside the screen edges.

---

## 4. Hotkeys

`Super` is the Windows/logo key (`$mod`). Movement keys are vim-style `h j k l` **or** the
arrow keys, everywhere they appear.

### Apps and session

| Keys | Action |
|---|---|
| Super+Return | Terminal (ghostty) |
| Super+Space / Super+D | App launcher (Woodhouse) |
| Alt+Tab / Alt+Shift+Tab | Window switcher (Woodhouse), next / previous |
| Super+C | Toggle the fantical calendar popup (quick-add field focused) |
| Super+Shift+Q | Close the focused window |
| Super+Q | Quit the focused app (SIGTERM to its process; a terminal dies with whatever runs in it) |
| Super+Shift+C | Reload sway config |
| Super+Shift+E | Exit sway (asks first) |

### Focus and moving windows

Focus changes on click only (`focus_follows_mouse no`), not when the pointer passes over a window.

| Keys | Action |
|---|---|
| Super+H/J/K/L or Super+arrows | Focus left / down / up / right |
| Super+Shift+H/J/K/L or Super+Shift+arrows | Move window left / down / up / right |
| Super+A | Focus the parent container |
| Super+Tab | Toggle focus between tiled and floating windows |

### Workspaces

| Keys | Action |
|---|---|
| Super+1 … Super+9, Super+0 | Go to workspace 1–9, 10 |
| Super+Shift+1 … Super+Shift+0 | Send the focused window to workspace 1–10 |

(For "next/previous workspace" and "new empty workspace", use the bar buttons, §6.)

### Layout

| Keys | Action |
|---|---|
| Super+B | Next window splits horizontally (side by side) |
| Super+V | Next window splits vertically (stacked) |
| Super+E | Toggle the current container between horizontal/vertical split |
| Super+S | Stacking layout |
| Super+W | Tabbed layout |
| Super+F | Fullscreen |
| Super+Shift+Space | Toggle floating (sway's usual Super+Space is the launcher here) |
| Super+R | Resize mode: H/J/K/L or arrows resize by 10px, Return/Esc to leave. The bar shows the mode name in yellow while it's active. |

### Scratchpad

| Keys | Action |
|---|---|
| Super+Shift+Minus | Send the focused window to the scratchpad (hidden) |
| Super+Minus | Show / cycle / hide scratchpad windows |
| Super+Ctrl+Minus | Tile the focused (shown) scratchpad window into the current workspace, taking it out of the scratchpad |

### Screenshots

| Keys | Action |
|---|---|
| Print | Whole screen → file |
| Shift+Print | Drag an area → clipboard |
| Ctrl+Print | Drag an area → file |

Details in §7.

### Media and hardware keys

These also work while the screen is locked (`--locked`).

| Key | Action |
|---|---|
| Mute / Volume Down / Volume Up | Toggle mute, −5%, +5% on the default output (pactl) |
| Mic Mute | Toggle mute on the default input |
| Play, Pause / Prev / Next / Stop | Media control (playerctl) |
| Brightness Down / Up | −5% / +5% (brightnessctl) |

### Mouse

| Gesture | Action |
|---|---|
| Drag the gap between two tiled windows | Resize them |
| Super+right-drag | Move a window (floating or tiled) |
| Super+left-drag | **Disabled** on purpose (was resize; use the gaps instead) |
| Bar interactions | See §6 |

---

## 5. Woodhouse (launcher and window switcher)

Repo: `~/widgets/woodhouse` (Rust, egui on a layer-shell overlay). Runs as the systemd user
service `woodhouse.service` (unit in `config/systemd/user/`, symlinked like weatherd; no
`[Install]`, sway starts it with `exec systemctl --user start woodhouse` after its
`include` line). Logs: `journalctl --user -u woodhouse`. Install: `cargo install --path . --root ~/.local`.

| What | How to get there | What it does |
|---|---|---|
| **Launcher** | Super+Space, Super+D, or the bar's "Apps" button | One list of apps, running windows, `$PATH` commands and a "search the web" row. Enter launches or focuses the running app; Shift+Enter opens a second instance; Up on an empty query shows past searches; `!w` etc. are DuckDuckGo bangs. Ctrl+Enter runs the typed text as a shell command. Thumbnails are live. Esc clears the typed text; Esc on an empty search closes. |
| **Switcher** | Alt+Tab / Alt+Shift+Tab | Windows in most-recently-used order, minimized last. Tap to go back one; hold Alt to step, release to switch. |

## 5b. rofi (power menu and labwc launcher)

Config: `~/.dotfiles/config/rofi/config.rasi`. Under sway rofi is now only the power menu;
under labwc it is still the launcher and window switcher.

| Mode | How to get there | What it does |
|---|---|---|
| **Power menu** | Bar's red power button | Lock (swaylock, black), Suspend, Hibernate, Log out, Reboot, Shut down. (`powermenu.sh`) |

The power menu works under both sway and labwc. Hibernate first asks logind whether it's
possible and explains why not if it isn't (needs an on-disk swap at least as big as RAM).

---

## 6. yambar (the status bar)

> **Under sway the bar is now `statusbar`** (`~/widgets/statusbar`, Rust + egui, installed to
> `~/.local/bin/statusbar`, started by `exec sh -c 'until /home/matt/.local/bin/statusbar; do sleep 2; done'` in the sway config (sway's PATH lacks ~/.local/bin; the loop restarts it after a crash)). It draws the
> items listed below itself. The scratchpad shows each window's app icon with a hover
> preview, and has no 6-slot limit. The yambar files are kept: to go back, put
> `exec yambar -c ~/.config/yambar/sway.yml` in the sway config instead of the statusbar exec line,
> then `pkill -f 'until /home/matt/.local/bin/statusbar'; pkill -x statusbar; swaymsg exec 'yambar -c ~/.config/yambar/sway.yml'`
> (stop the restart loop first, or it brings the bar back).
> labwc still uses yambar. The rest of this section describes yambar's configs.

Two configs that are kept **identical except for**:

| | `sway.yml` (sway) | `config.yml` (labwc) |
|---|---|---|
| Left side | Apps, workspaces, workspace buttons, title | Apps, title |
| Background | `000000ff` (solid black, matches sway) | `1e1e2ef2` (slightly translucent) |
| Bottom border | none | 2px `#45475a` |
| Volume strike "mask" colour | `000000ff` | `1e1e2eff` |

**When you change one, make the same change in the other.**

### Layout

```
sway:   󰀻 Apps │ 1 2 3 │ 󰁍 󰁔 󰐕 │ window title          󰻠  7% │  2.9/31.2G  󰓡 0.0G │ 󰕾 15% │ Mon Nov 30  13:51 │ 󰐥
labwc:  󰀻 Apps │ window title                          (same right side)
```

- Height 48px, font `MesloLGM Nerd Font:size=19` (a monospaced Nerd Font, so every
  character, icons included, is the same width).
- 10px between modules, 17px margin at each end.
- `│` separators in the faint `line` colour between every segment. The one before the window
  title is part of the title module, so it disappears when nothing is focused.

### Segments and interactions

| Segment | Shows | Mouse |
|---|---|---|
| **󰀻 Apps** | Launcher button | Click: Woodhouse launcher |
| **Workspaces** (sway) | Each workspace number. Focused = blue block, urgent = red, other visible = grey block, hidden = dim text. Resize mode name appears in yellow when active. | Click: go there. Right-click: send the focused window there. Scroll: previous/next workspace. |
| **󰁍 󰁔 󰐕** (sway) | Workspace buttons | 󰁍 / 󰁔: previous / next workspace on this output. 󰐕: go to the lowest-numbered empty workspace. Right-click 󰐕: take the focused window with you. |
| **│ 󰈹 ** (sway) | Scratchpad windows | One glyph per scratchpad window, from its app_id (generic 󰣆 otherwise), only when the scratchpad isn't empty. Hidden windows in the normal colour, shown ones in blue. (statusbar: app icons with hover previews, no limit.) | Click: bring a hidden window up floating (or focus a shown one). Right-click: restore it tiled into the current workspace, out of the scratchpad. |
| **Window title** | Focused window's title (max 80 characters) | — |
| **󰤨 Network** | yambar's built-in `network` module. Wi-Fi (`wlan0`): signal-strength icon (4 steps, updated every 5s) and SSID; dim `󰤮 offline` when not associated. Ethernet (`enp4s0`): `󰈀 wired` only while a cable is in. Other interfaces are hidden. Interface names are hard-coded in the config. | Click: toggles the `wifi-panel` popup (networks by signal, current one in blue with ✓; click to connect, new secured networks ask for a password; details card, Disconnect/Forget, radio toggle, rescan, Network settings opens `nmtui`) |
| **󰻠 CPU** | Total CPU usage %, updated every 2s | — |
| ** Memory** | Used / total RAM in GiB. "Used" = total − available, so disk cache doesn't count (matches `free`). | — |
| **󰓡 Swap** | Swap used in GiB. Grey when empty, yellow when anything is swapped out. | — |
| **󰕾 Volume** | Default output volume. When muted: muted-speaker icon, grey number with a line through it. | Click: toggles the `volume-panel` popup (outputs, apps, microphone with level, now playing; mute is in the panel); Esc or clicking off closes. Scroll: ±5%. |
| **󰃟 Brightness** | Monitor brightness over DDC/CI (`ddcutil`). Hidden when no monitor answers. Changes made with the monitor's own buttons show after the next scroll. | Scroll: ±5%. |
| **󰖐 Weather** (statusbar) | Condition icon and temperature (°F) of the place chosen in the weather widget, from `weatherd`. Grey when the data is over an hour old; `󰖐 --` when it's over 6 h old, no place is set, or `weatherd` isn't running. | Click: toggles the `weather` popup (today with hourly precipitation, 7 day tiles; click a day to see it, Esc goes back; click the place name or press `/` to change it, `r` refreshes) |
| **Date  Time** | `Mon Nov 30` (dim) and `13:51` (blue) | Click either: toggles the `fantical` calendar popup |
| **󰐥 Power** | Red power icon | Click: rofi power menu |
| **󰂚 Notifications** (statusbar) | Far right, after power. `󰂚 N` in blue: N notifications in the panel. `󰂜` grey: none. `󰂛` grey: do not disturb. | Click: toggles the notifications panel (`notifications-toggle`). Right-click: do not disturb on/off (`notifications-toggle dnd`). |

### How the trickier parts work

- **Memory and swap** come from `memswap.sh`, not yambar's `mem` module: that module can't
  report swap and its `:gib` formatter only shows whole numbers. The script runs continuously
  (yambar `script` module), reads `/proc/meminfo` every 2s, and prints tags: `mem_used`,
  `mem_total`, `mem_pct`, `swap_used`, `swap_total`, `swap_pct` (GiB as floats with one
  decimal, percentages as ranges). Unused tags are there for future tweaks, e.g.
  `{swap_used:.1}/{swap_total:.1}G`.
- **CPU** uses the built-in `cpu` module. It produces one item per core plus the total
  (`id == -1`); the config only renders the total. (Per-core bars were tried and removed.)
- **Scratchpad windows** come from `scratchpad.sh` (yambar `script` module). It re-reads
  `swaymsg -t get_tree` on every sway window/workspace event and picks cons whose
  `scratchpad_state` isn't `none` (that includes shown ones; those under `__i3_scratch` are
  hidden). (yambar fallback only: it fills fixed slots `s1`..`s6`, `sN`, `sN_id`, `sN_icon`, `sN_shown`, plus `any`; add app glyphs in the script's `icon` function. statusbar has no such limit.)
- **Muted volume strikethrough.** yambar can't strike text, and the Unicode combining-stroke
  character isn't composed by its text renderer (it showed as `1–5–%–`). Instead the number
  gets two stacked underline decorations: one in the dim colour, 25px tall (reaching the middle
  of the text), then one in the opaque bar background, 23px tall, covering all but a 2px line.
  Decorations are drawn behind the text, so the digits sit on top of the line.
- **Volume never changes width.** The muted variant is built from two pieces (icon + struck
  number), and yambar normally puts 2px between pieces. It's wrapped in an explicit
  `list` with `spacing: 0` so it's exactly as wide as the unmuted string. Verified by measuring
  the rendered bar.
- **Separators** are one YAML anchor at the top of each file:
  ```yaml
  separator: &separator
    content:
      string: {text: "│", foreground: *line}
  ```
  and each gap is just `- label: *separator`.
- **Icons** are Nerd Font codepoints: CPU `nf-md-cpu_64_bit` (U+F0EE0), RAM `nf-fa-memory`
  (U+EFC5), swap `nf-md-swap_horizontal` (U+F04E1). Search others at nerdfonts.com, or check
  what the installed font has with fontTools.

### Working on the bar

```sh
# Check a config for errors (doesn't start a bar)
yambar --validate -c ~/.config/yambar/sway.yml

# Restart the running bar after editing (sway)
pkill -x yambar; yambar -c ~/.config/yambar/sway.yml &

# Docs
man 5 yambar-modules-cpu     # also -mem, -script, -pulse, -i3, -clock, -label …
man 5 yambar-particles       # string, list, map, ramp …
man 5 yambar-decorations     # background, underline, overline, border, stack
man 5 yambar-tags            # formatters like {x:.1} {x:gib} {x:3}
```

yambar is not restarted by a sway reload; restart it by hand. At startup the log may show a
few `tag swap_pct not found` warnings before `memswap.sh` sends its first numbers; they're
harmless.

---

## 7. Screenshots and notifications

Script: `~/.dotfiles/config/sway/scripts/screenshot.sh`, using **grim** (capture), **slurp**
(drag to select an area), **wl-copy** (clipboard) and **notify-send** → **notifications**.

| Keys | Mode | Result | Notification |
|---|---|---|---|
| Print | `screen-file` | Whole screen → `~/Pictures/Screenshots/YYYY-MM-DD_HH-MM-SS.png` | "Screenshot saved to file", the path, and a thumbnail. **Click it to open the image** in the default viewer (`xdg-open`). |
| Shift+Print | `area-clip` | Drag an area → clipboard as PNG | "Screenshot copied to clipboard" |
| Ctrl+Print | `area-file` | Drag an area → file, as above | Same as Print |

- Press **Esc** while dragging to cancel. Nothing is saved and no notification appears.
- If capturing fails, a critical notification says so.
- The script can also be run by hand: `~/.config/sway/scripts/screenshot.sh area-file`.
- "Default viewer" is whatever `xdg-mime query default image/png` says (currently Chromium).
  To use Gwenview instead: `xdg-mime default org.kde.gwenview.desktop image/png`.

**notifications** (`~/widgets/notifications`, replaced mako) handles all desktop
notifications (freedesktop spec 1.3). Bubbles stack at the top right under the bar, newest on
top, at most 5. Low urgency stays 4 s, normal 8 s; critical (red border) and timeout-0
notifications stay until clicked. Hovering a bubble holds it.

- **Left-click** a bubble: runs its default action (here: open the screenshot) and removes it;
  without one, it just hides the bubble. **Right-click**: dismisses it. Other actions are buttons.
- A bubble that times out stays in the **panel** (click the bell at the bar's far right, or
  `notifications-toggle`). Same clicks there, plus ✕ per card, *Clear all* and *Do not
  disturb* (no bubbles except critical; everything still lands in the panel). Esc, a click
  anywhere else, or a second bell click closes it. The panel keeps the newest 100, in memory only.
- From a terminal: `notifications-toggle` (panel), `notifications-toggle dnd`, and
  `busctl --user call org.freedesktop.Notifications /org/freedesktop/Notifications me.olenik.Notifications GetState` (count, dnd).

---

## 8. Calendar (Fastmail)

Fully documented in `~/.dotfiles/CALENDAR.md`. The parts that touch sway and the bar:

- **Super+C** or **click the date or time** in the bar: toggles `fantical`, a floating popup
  at the top right with the quick-add field focused (e.g. "Dentist tomorrow 3pm").
  `qcal` and `ikhal` are still installed for shell use.
- Events sync two-way with Fastmail every 15 minutes (vdirsyncer systemd timer).

---

## 9. labwc session

The stacking-window session, selectable at login. It shares rofi, the power menu and the
palette, and starts yambar with the default `~/.config/yambar/config.yml` from
`~/.config/labwc/autostart`. Its keybindings and menu are in `~/.config/labwc/rc.xml` and
`menu.xml`. It doesn't start a notification daemon itself; D-Bus starts `notifications` on the first notification. The screenshot keys are sway-only.

---

## 10. Common tasks

| Task | How |
|---|---|
| Apply a sway config change | Super+Shift+C (check first: `sway -C -c ~/.config/sway/config`) |
| Apply a yambar change | `pkill -x yambar; yambar -c ~/.config/yambar/sway.yml &` |
| Add a new script/config file | Put it under `~/.dotfiles/config/…`, `chmod +x` if it's a script, run `rcup` |
| Commit changes | `cd ~/.dotfiles && git add … && git commit && git push` |
| No notifications appear | `busctl --user status org.freedesktop.Notifications` shows who owns the name; it should be `notifications`. If nothing does, `notify-send test` starts it through D-Bus. |
| Bar shows wrong/old content | It's a separate process: restart it (sway reload doesn't) |
| Find a key's current binding | `swaymsg -t get_config \| jq -r .config \| grep -n <key>` |
