# Linux desktop calendar (Fastmail CalDAV)

Sway on Linux, synced two-way with Fastmail over CalDAV. No GUI calendar app and no AI:
events are added with a rule-based parser and viewed in `fantical` (or `ikhal` in a shell).

```
Fastmail (CalDAV) <── vdirsyncer (systemd timer, 15 min) ──> ~/.local/share/calendars/fastmail/*.ics
                                                                       │
                                     khal / ikhal ─────────────────────┤
                                     qcal (fuzzel, $mod+c) ── khal new ┘
```

## Packages

```sh
sudo pacman -S khal vdirsyncer      # both in [extra]
```

The parser and launcher also use `fuzzel`, `notify-send`, `secret-tool` (gnome-keyring), and
`python3` (standard library only).

## Files

| Path | Tracked here? | Purpose |
|---|---|---|
| `~/.config/vdirsyncer/config` | no | CalDAV ↔ local `.ics` sync definition |
| `~/.config/khal/config` | no | Calendar discovery, ISO date formats, default calendar |
| `~/.local/bin/qcal` | no | Rule-based natural-language event entry (Python, stdlib only) |
| `~/.config/systemd/user/vdirsyncer.service.d/metasync.conf` | no | Adds `metasync` after each sync |
| `~/.local/bin/fantical`, `fantical-toggle` | no | Desktop calendar popup (repo `~/widgets/fantical`) and its toggle script |
| `config/sway/config` | yes | `$mod+c` → `fantical-toggle`; floating rule for fantical |
| `config/yambar/sway.yml`, `config/yambar/config.yml` | yes | Clicking the clock toggles fantical |
| `~/.local/share/calendars/fastmail/` | no | Synced data, one directory per Fastmail calendar |
| `~/.local/share/vdirsyncer/status/` | no | vdirsyncer sync state |

## vdirsyncer

- Remote: `type = "caldav"`, `url = "https://caldav.fastmail.com/"`, username is the Fastmail
  login address.
- Password: a Fastmail **app password** that has *Calendars (CalDAV)* access
  (Fastmail → Settings → Privacy & Security → App passwords). vdirsyncer reads it from
  gnome-keyring, so it is never written to disk in plain text:
  ```ini
  password.fetch = ["command", "secret-tool", "lookup", "service", "vdirsyncer", "account", "fastmail"]
  ```
  To store or replace it:
  ```sh
  secret-tool store --label='Fastmail vdirsyncer' service vdirsyncer account fastmail
  ```
- `collections = ["from b"]` copies every Fastmail calendar to a local directory and never
  creates calendars on Fastmail.
- `metadata = ["color", "displayname"]` and `conflict_resolution = "b wins"`: if an event was
  edited on both sides between syncs, Fastmail's version wins.
- A 401 Unauthorized error almost always means the username is not the Fastmail login, or the
  app password lacks CalDAV access.

### Commands

| Command | Does |
|---|---|
| `vdirsyncer discover` | Refreshes the saved list of calendars. Run it after adding a calendar on Fastmail. **Not automated**, by choice. |
| `vdirsyncer sync` | Syncs events only. |
| `vdirsyncer metasync` | Syncs calendar names and colors only; it never touches events. |

Neither `sync` nor `metasync` does the other's job.

### Automatic sync

The packaged `vdirsyncer.timer` (enabled) runs `vdirsyncer.service` 5 minutes after boot and
every 15 minutes after that. The override adds metasync:

```ini
# ~/.config/systemd/user/vdirsyncer.service.d/metasync.conf
[Service]
ExecStartPost=/usr/bin/vdirsyncer metasync
```

A daily `discover` timer was tried and removed. Run discover by hand. If you delete a calendar
on Fastmail, its local directory stays behind (and keeps showing in khal) until you delete it.

## khal

- `type = discover` over `~/.local/share/calendars/fastmail/*`. Calendar names come from each
  directory's `displayname` file, which `metasync` writes. Without it, khal shows the calendar
  IDs (UUIDs) as names.
- Date and time formats are ISO (`%Y-%m-%d`, `%Y-%m-%d %H:%M`) so the arguments qcal passes to
  `khal new` can't be misread.
- `default_calendar = Matt Olenik` (the main calendar). The others are Family, House Stuff,
  Calendar, Contacts (birthdays), Holidays in United States, and Tasks.
- khal warns about a few malformed old events (recurrences that end before they start or never
  occur). It skips those events; the warning is harmless.
- `khal printcalendars` lists the names. `ikhal` is the interactive TUI: `?` shows help, `n`
  adds an event.

## qcal (quick add)

`~/.local/bin/qcal` parses English with fixed regular-expression rules (no `dateparser`, no
LLM), so the same input always gives the same event. It then runs `khal new` and starts
`vdirsyncer sync` in the background.

```sh
qcal "Dentist tomorrow 3pm"          # create
qcal -n "Lunch fri noon @ Joe's"     # dry run: print the parse and the khal command
qcal --launcher                      # fuzzel prompt → confirm/edit/cancel → notification
qcal -h                              # full syntax
```

Syntax, in any order; the leftover words become the title:

| Kind | Examples |
|---|---|
| Date | `today` `tonight` `tomorrow` `fri` `next fri` `in 3 days` `dec 5` `5th of march` `12/5` (month/day) `2026-12-05` |
| Time | `3pm` `3:30p` `noon` `15:00`. A bare `9:30` is 24-hour. |
| Range | `3-4pm` `11-1pm` (11am–1pm) `8pm-1am` (ends the next day) `dec 20 - dec 27` `jan 12-14` |
| Duration | `for 90 min` `2h` `1h30m` `half an hour` (default 1h) |
| Repeat | `daily` `weekly` `monthly` `yearly` `every tuesday` … `until 6/1/27` |
| Calendar | `#fam` `#house`: a case-insensitive prefix, then substring, match against `khal printcalendars` |
| Alarm | `!15m` `!1h` `!1d` |
| Location | `@ Joe's Cafe` (whatever follows `@` that isn't a date or time) |
| Notes | `:: free text` |

Rules: with no time, the event is all-day. With a time but no date, it goes on today, or on
tomorrow if that time has already passed. A bare weekday means its next occurrence (today
counts); `next <weekday>` adds 7 days. A date without a year that has already passed this year
goes to next year.

Checked against khal 0.14.1: `--` before the title keeps titles that start with `-` intact. An
all-day span's end date is inclusive (`dec 20 - dec 27` covers the 27th).

## Fantical (desktop calendar)

A small Rust popup (repo `~/widgets/fantical`, installed to `~/.local/bin/fantical`). Clicking
the yambar clock or pressing `$mod+c` runs `fantical-toggle`, which opens it at the top right
or closes it if already open; otherwise it stays open until Escape. It shows an agenda and month
grid, and has a quick-add field (syntax: see the spec,
`~/widgets/fantical/docs/superpowers/specs/2026-11-30-fantical-design.md`). Some calendars
(e.g. holidays, birthdays) are read-only. It reads the `.ics` files under
`~/.local/share/calendars/fastmail/`, writes new events there as `.ics`, and triggers
`vdirsyncer sync`.

## Desktop integration

- **sway:** `bindsym $mod+c exec ~/.local/bin/fantical-toggle`, and
  `for_window [app_id="me.olenik.fantical"] floating enable, sticky enable, resize set 380 640, move position 4730 0`
  (fixed for the single 5120×1440 output; coordinates are relative to the area below the bar).
- **yambar** (the running bar uses `sway.yml`): the clock's date and time strings have
  `on-click: /home/matt/.local/bin/fantical-toggle`.
- ikhal is no longer on the clock; `qcal` stays installed for shell use.

## Alternatives considered

- Fantastical: no Linux client.
- Morgen: native Linux app with Fastmail support; kept as a GUI fallback.
- Todoist: two-way calendar sync with Google and Outlook only.
- gcalcli: Google Calendar only.
- Merkuro and KOrganizer (installed with KDE): work, but connect to Fastmail separately through
  Akonadi and don't use the vdirsyncer data.
