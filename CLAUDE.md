# Linux-Setup

Personal Hyprland desktop configuration for CachyOS/Arch. This repo is the **source of
truth**; the live system is a deployed copy of it.

## The deploy model — read this first

```
Linux-Setup/Hyprland_Setup/<app>/   ──[ install.sh ]──>   ~/.config/<app>/
                                    <──[ install.sh --pull ]──
```

`Hyprland_Setup/install.sh` is the **only** entry point. It handles first-time install
and routine updates — there is no separate `update.sh` (folded in at commit `4adec1a`).

```
./install.sh          # install packages + deploy repo configs to the live system
./install.sh --pull   # copy live configs back into the repo, for review + commit
./install.sh --help
```

**Edit configs here, in `Hyprland_Setup/<app>/` — not in `~/.config/<app>/`.** Deploy
uses `cp -rf`, so live edits are destroyed on the next run. If you *have* made live
edits, `--pull` brings them back before you lose them. Changes are not live until
`install.sh` runs.

## Adding things — everything is a list at the top of install.sh

| To add | Edit |
|---|---|
| An app config | `CONFIGS=(…)` — add the directory name, create `Hyprland_Setup/<name>/` |
| A repo package | `PACMAN_PKGS=(…)` |
| An AUR package | `PARU_PKGS=(…)` |
| A **retired** config path | `ORPHANS=(…)` — see below |

A name in `CONFIGS` with no matching directory is skipped with a warning, not a fatal
error. There is no `install_lib/` any more — its one Python helper existed only for
the `PRESERVE` table, which is gone (see **Nothing is machine-specific any more**).

**Deleting something from the repo does not delete it from the machine.**
`deploy_configs` copies with `cp -rf`, which adds and overwrites but never removes, so a
dropped config lives on under `~/.config` looking exactly as live as the rest. Whenever
you retire a deployed file or directory, add its `~/.config`-relative path to `ORPHANS`;
`remove_orphans()` runs straight after the deploy and `rm -rf`s each one. Two guards in
that loop matter: an empty entry is skipped (it would expand to `~/.config` itself), and a
path the repo *still ships* is skipped with a note — without which a stale entry would
silently delete what `deploy_configs` wrote one step earlier and the config would just stop
existing. Beyond that, entries are removed unconditionally, so list only paths this repo
put there.
Currently retired: `rofi`, `swaync`, `hypr/scripts/clipboard-menu.sh`,
`hypr/scripts/wallpaper-selector.sh`, `hypr/modules/utils/wallpaper_utils.lua`,
`hypr/scripts/monitor-toggle.sh`, the two `noctalia.css`, the three
`quickshell/Tray*.qml`, `swappy`, and the three files the clock menu replaced
(`quickshell/WeatherPill.qml`, `CalendarPopup.qml`, `ForecastPopup.qml`). `ORPHANS`
never uninstalls a *package*. The only packages `install.sh` ever removes are GPU drivers
whose hardware is gone (see **GPU drivers follow the hardware**).

Non-`~/.config` destinations are still explicit in `deploy_configs()`:
`voidsddm` → `/usr/share/sddm/themes`, `sddm.conf.d` → `/etc` (both sudo),
`udev/*.rules` → `/etc/udev/rules.d` (sudo, then a `powercap` re-trigger — see the
power-profile menu's CPU power), and
`applications/*.desktop` → `~/.local/share/applications`. Both of the last two are copied
file by file because those directories are shared with every other package's entries (and
so are never pulled back). `herdr-app/` is copied file by file too, into
`~/.config/herdr-app`, because Herdr owns the rest of that directory. Unlike those two it
*is* pulled back, file by file (see **Herdr**).
`applications/superfile.desktop` is the one entry there: the `superfile` package ships
none, and without `MimeType=inode/directory` plus `Categories=FileManager` `spf` cannot
be offered in SUPER+D or opened by `SUPER+E`. `Terminal=true` is what puts it in kitty.

`superfile/` in `CONFIGS` is **`config.toml` alone**, deliberately. spf writes its own
`hotkeys.toml` and `theme/` beside it on first run (verified against scratch
`XDG_CONFIG_HOME`/`XDG_DATA_HOME`: both appear, and the shipped `config.toml` is left
untouched), so shipping them would only pin today's defaults. Two lines in it are the
reason it is shipped at all: `editor = "nvim"` — the default is `$EDITOR`, which a spf
started by `SUPER+E` never has, since nothing in that chain is a fish shell — and
`zoxide_support = true`, which is why `zoxide` is in `PACMAN_PKGS`. The repo's
`wallpapers/` holds a single starter image (the collection lives in its own repo);
`get_wallpapers` copies each file into `~/Pictures/wallpapers` only if that name is not
already there, unprompted, so a fresh machine has one wallpaper and nothing live is ever
overwritten.

Both of those copies `mkdir -p` their destination first, for the same reason: `cp -r
src dest` creates `dest` **as a copy of `src`** when `dest` does not exist. A machine
without `/usr/share/sddm/themes` aborts the deploy half-done under `set -e`; one without
`~/Pictures` silently ends up with the images loose in `~/Pictures`, where neither
`WallpaperPicker.qml` nor `wallpaper-random.sh` — both of which read
`~/Pictures/wallpapers` — can see them.

## Nothing is machine-specific any more

This used to be the subtle part of the script. `PRESERVE` named lines in deployed configs
that were true only of this hardware; every deploy captured them before the copy and wrote
them back after, behind one y/N prompt per group, with `LEGACY_MOVES` to carry them across
a renamed path and a Python helper to rewrite the lines. All of it is gone. Three things
lived there, and each was removed by making the value **answerable** rather than by
defending it:

| was | is |
|---|---|
| `BUILT_IN_SINK` / `HEADPHONE_SINK` / `SPEAKER_SINK` / `BLUETOOTH_SINK` | chosen in the bar's audio menu, stored in `~/.cache/quickshell-audio.json` |
| `config.mainMonitor` | derived from the DRM connector name at runtime |
| the `path =` line of `hyprlock.conf` | still real, but the only one — a named pair of functions rather than a table |

**The order that produced this is worth reusing:** make the value discoverable at runtime;
failing that, ask once in the UI that displays it and store the answer outside `~/.config`;
and only then consider preserving a committed line. The audio sinks took the second route,
the monitor the first.

`save_lock_wallpaper` / `restore_lock_wallpaper` are what is left. `SUPER+W` writes the
chosen wallpaper into `hyprlock.conf` (via `wallpaper-set.sh`) and `deploy_configs` is
about to copy the committed one over it, so the live value is read before and written back
after. It declines to restore a path that no longer resolves, which leaves the field to
`normalize_hyprlock_wallpaper` — that runs later and can do better than a dead path.

**install.sh asks no questions.** The last one, "Do you want to get wallpapers?", went
when the wallpaper collection moved to its own repo and `wallpapers/` shrank to one
starter image that is now always seeded. The
"is this the first install" branch went with the rest: the three settings that were behind
it (`avahi-daemon`, the `xdg-terminal-exec` symlink, gnome-text-editor whitespace) are
idempotent, so `apply_system_tweaks` just runs them every time. The prompt only ever
existed because they sat beside the optional Tailscale/PIA installers, and answering it
wrong on a real first install left a machine subtly unfinished with nothing to say so.
Tailscale and PIA are no longer installed from here at all — each is one `pacman`/`paru`
line followed by an interactive login this script could never do anyway, the notes are in
`tailscale_commands.md` and `pia_install.md`, and both bar modules already hide
themselves when the tool is absent.

`migrate_audio_icons()` survives all this. It carries `HEADPHONE_SINK`/`BLUETOOTH_SINK`
out of an old machine's `audio-output-toggle.sh` into the audio menu's icon choices before
`deploy_configs` overwrites that file, and is self-limiting: it only fires while the live
script still declares them, so after one update it is a no-op for ever. **A retired
machine-specific value needs a migration, not just a deleted entry** — dropping the entry
stops defending the value, and the very next deploy overwrites it.

## The laptop panel, the lid, and SUPER+SHIFT+Z

`hypr/modules/utils/monitor_utils.lua` is all of it. There is no configured monitor name.
(Its sibling `workspace_utils.lua` holds the part about moving windows in bulk, which two
of these keys share — see `workspace_utils.lua`, and `SUPER+CTRL+1`–`0` below.)

**The panel is identified by its DRM connector.** The kernel only ever names a display
wired to the board `eDP` (every current laptop), `LVDS` (pre-2013) or `DSI` (tablets, some
ARM laptops), and never uses those for anything you can plug in — and Hyprland names
monitors after the connector they are on (verified: `/sys/class/drm/card1-DP-2` is the
monitor Hyprland calls `DP-2`). So `internal_panel()` reads
`/sys/class/drm/card<N>-<connector>/status` and returns the first internal one that says
`connected`. It probes a fixed list of candidate names rather than listing the directory,
because Lua has no `readdir` and shelling out for one is not worth it.

That replaced `config.mainMonitor`, which had to be hand-set per machine and preserved
across every deploy — and which was **stale on the machine it came from**: it said `DP-1`
where the monitor is `DP-2`, so `SUPER+SHIFT+Z` had been pointing at a disconnected
connector with nothing to report it. That is the argument against hardware names in a
committed line, in one line.

The rules:

| | |
|---|---|
| lid closed, no external screen | logind suspends; this code does nothing |
| lid closed, external connected | panel off, its workspaces move to the external |
| lid opened | ACPI wakes it, `panel_on` brings the panel back |
| `SUPER+SHIFT+Z` | the same off/on, by hand |
| `SUPER+CTRL+Z` | swap which side the two monitors are on |
| `SUPER+M` | this workspace's windows go to an empty workspace on the other monitor |

**Half of that is systemd-logind's default and is deliberately not configured here.**
`HandleLidSwitch=suspend` fires when the lid closes, *except* that logind counts "more than
one display connected" as docked and then applies `HandleLidSwitchDocked=`, which defaults
to `ignore` (`man logind.conf`). So logind suspends exactly when there is no external
screen and stands aside exactly when there is — the first two rows, for free, with nothing
to install. `HandleLidSwitchExternalPower` defaults to unset, which means *ignored*, so
being on AC does not change it. `install.sh`'s `check_lid_handling()` warns — never edits,
never fatal, and only on a machine that has a lid — if any of the three has been set
otherwise, because both failure modes are silent: a lid that suspends a docked laptop
mid-work, or one that does nothing and cooks the machine in a bag.

**A lid close within 30 s of a resume does nothing, and that is not a bug.**
`HoldoffTimeoutSec` (logind.conf, default 30 s — confirmed live as
`HoldoffTimeoutUSec=30000000`) makes logind ignore lid events for 30 s after startup or
resume, so the kernel has time to probe hotplugged devices: without it a laptop woken in
a dock would suspend itself again before it noticed the external monitor. This was
reported as "the lid doesn't sleep any more" and is the easiest false alarm to raise,
because the natural way to test the lid is to close it *right after* testing
`SUPER+SHIFT+L` — which is the one window where it is guaranteed not to fire. Both
closes in that report landed 9.5 s and 20 s after `Operation 'suspend' finished`.

**`journalctl -b | grep -i "Lid closed"` is what tells the two apart.** logind logs
`Lid closed.` when it *sees* the switch, whether or not it acts, so the line being
present with no suspend after it means logind declined — holdoff, or a display it counts
as a dock — while the line being absent means the event never reached logind at all
(a udev `power-switch` tag problem, a different class of fault entirely). Check the four
properties with
`busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandleLidSwitch HandleLidSwitchDocked HandleLidSwitchExternalPower HoldoffTimeoutUSec`
before touching anything — on this machine they are all default and all correct.

Eight things in the Lua:

- **The monitors that are staying are pinned where they are BEFORE the panel goes away,
  because Hyprland moves them and does not bring their layer surfaces along.** An
  external at `x=1920` slides to `x=0` once the panel at `x=0` is disabled — and
  `hyprctl layers` then reads, for a monitor `hyprctl monitors` places at `x=0`:

  ```
  Monitor DP-2
    awww-daemon  xywh: 1920 0 2560 1440   <- x should be 0
    quickshell   xywh: 1925 2 2550 30     <- x should be 5
  ```

  Right size, wrong place: the bar and the wallpaper are drawn one screen-width to the
  right of the screen they belong to, so the bar is a stub against the right edge and
  most of the wallpaper is off the side. **Neither program is at fault** — the surfaces
  are exactly where Hyprland put them, which is why "restart the bar" is the wrong
  instinct here (`qs ipc call bar refresh` rebuilds the surface and Hyprland places the
  new one at the same wrong x). Only the *removal* direction is affected: bringing the
  panel back moves the external's layers with it correctly, because a monitor being
  added runs a full re-layout and one going away does not.

  **Writing a monitor's current position explicitly is the only thing that re-applies
  the rule and drags its layers back.** A write that does not *change* the rule is
  short-circuited, so `position = "auto"` on a monitor already set to auto does nothing
  at all (measured — the layers stayed at 1920); neither `transform` nor
  `hl.dsp.force_renderer_reload()` moves them either.

  So `panel_off` pins first rather than repairing after. **Preventing the move beats
  chasing it**: nothing moves, so there is no window in which a surface is misplaced and
  no dependence on when Hyprland re-applies anything. The version that wrote the
  position and then restored `auto` a moment later — to avoid leaving anything pinned —
  is the shape to avoid: issued back to back the two writes **collapse into one** and the
  fix does not happen at all. It only ever worked with seconds between the writes, which
  a keypress does not have, and that is exactly the kind of timing-shaped fix this file
  has already been burned by. The pin is written to the position auto had chosen, so it
  changes no layout today, and it is a runtime rule that `hyprctl reload` clears. With
  the panel off the remaining screen keeps its old origin instead of sliding to 0,0 — a
  gap in the coordinate space to its left, which nothing can see.
- **`pin_monitors` restates `mode` and `scale`, and leaving them out silently rescales a
  monitor.** `modules/monitors.lua` is a **catch-all** rule — `output = ""`, mode
  `highrr`, position `auto`, scale `1` — and a monitor-*specific* rule takes precedence
  over it **wholesale rather than merging with it**. So a specific rule naming only a
  position drops that monitor's scale to Hyprland's own auto scale, which for a
  1920x1080 laptop panel is **1.5**. Measured exactly that way: one
  `hl.monitor({ output = "eDP-1", mode = … })` took the panel from scale 1 to 1.5, its
  layer surfaces resizing to 1280x720 to match — which looks like the very bug above and
  is not one. Note the merge rule from `panel_on` below still holds *within* one
  output's rule; what does not merge is the catch-all into a specific one.
- **`handle_remove_monitor` must ignore the panel's own removal, or it undoes
  `panel_off()` one event later.** `monitor.removed` fires for a monitor *this code*
  disabled, not just for a cable coming out — Hyprland makes no distinction (verified:
  `hl.monitor({ output = "eDP-1", disabled = true })` logs `monitor.removed: eDP-1`
  immediately). So `panel_off()` disabled the panel, the handler called `panel_on()`, and
  the panel came straight back. `SUPER+SHIFT+Z` looked like a key that did nothing while
  quietly cycling a real DRM output every press.
  **Every reported symptom was that one fight.** The panel never turned off; each press
  was a disable/enable of the panel, which is a monitor replug as far as the rest of the
  session is concerned, so it re-ran the layout and left WirePlumber holding one more
  ghost sink node per press — the duplicate outputs in the audio menu, the same ghosting
  `AudioService.uniqueByName()` already filters after an HDMI replug.
  **It only started when `panel_on()` began working.** Before the `disabled = false` fix
  below, `panel_on()` could not re-enable anything, so this handler had always been
  calling a function that did nothing and the loop could not close. That is the **third**
  time in this repo that repairing a dead line was itself the regression — see the
  `monitor.added` duplicate bar, and hypridle's DPMS. The lesson has now cost three
  outages: when a dead line comes back to life, look for what has been quietly relying
  on it doing nothing.
- **`panel_on()` must not restate `position`, and `panel_off()` is what records it.**
  The merge that makes `disabled = false` necessary cuts both ways: the position and
  scale are still in the rule, so naming them again can only overwrite them with
  something worse. `position = "auto"` did exactly that — "auto" means *place me to the
  right of everything already placed*, so every restore appended the panel to the far
  right instead of putting it back. Measured: a panel at `x=0` beside one external came
  back at `x=3840`, and each further toggle pushed it further out. **That is what the
  growing row of "monitors that do not exist" actually was** — one panel being re-added
  further and further off the side, carrying its workspaces with it, which is why they
  were on neither the laptop nor the external.
  A disabled monitor is not in `hl.get_monitors()` and its position cannot be read back,
  so `panel_off()` writes `position` and `scale` into the rule on the way down, while the
  monitor is still enabled and the values are still true. `panel_on()` then restores them
  by saying nothing about either. Verified over six toggle cycles: the panel returns to
  `x=0` every time and no output accumulates.
- **Workspace handles are collected before any move, never during.** Moving a workspace
  destroys and recreates workspace objects, which leaves every *other* handle in an
  already-fetched list dangling — and **a dangling handle does not error, it reads every
  field as `nil`**. So the obvious single loop crashed on the second eligible workspace:
  `ws.id > 0` compiles to `0 < ws.id`, so a nil id raises "attempt to compare number with
  nil" (note the order — that wording is what says the *left* side is the number, i.e.
  the nil is `ws.id`), and the whole of `panel_off` died before it disabled anything.
  Measured directly: with three workspaces up, moving the first made the third's captured
  handle report `id = nil`. One loop now collects the ids, a second dispatches the moves.
- **`panel_on()` must pass `disabled = false`, and omitting it is why the key only ever
  worked one way.** `hl.monitor()` **merges** its spec into the rule already stored for
  that output rather than replacing it, so the `disabled = true` `panel_off()` wrote
  stays in force for every later call that does not say otherwise — a `mode`, a
  `position` and a `scale` are then applied to a rule that is still disabled, and the
  panel stays dark. Measured on 0.56.2 against a `hyprctl output create headless` output,
  which is the safe way to test this (disabling the only real screen to test the restore
  is how you end up with nowhere to type the fix): after
  `hl.monitor({ output = o, disabled = true })`, the old spell — `{ output = o, mode =
  "highrr", position = "auto", scale = "1" }` — returns **`ok`** and the output stays
  gone; the same spec with `disabled = false` brings it back. The `ok` is the trap. There
  is no error in any log, which is exactly what made `SUPER+SHIFT+Z` look like a dead
  keybind on the way back rather than a wrong argument, and it is the same failure shape
  as the `{ state = "on" }` dispatcher field below: a spec Hyprland accepts and does not
  act on.
- **`panel_off()` refuses while the panel is the only enabled monitor.** That is the whole
  "docked" condition, and it is the difference between a key that does nothing and a
  machine with every display disabled and no way to see the shortcut that undoes it.
  `panel_on()` is deliberately **not** guarded the same way — unplugging the external while
  the panel is off has to be recoverable, which is exactly what `monitor.removed` calls it
  for.
- **Workspaces are moved explicitly, before the output goes away.** Hyprland relocates a
  disabled monitor's workspaces itself, but not predictably to a monitor of your choosing,
  and "where did my windows go" is the whole question when the lid shuts. Special
  workspaces (negative id) are skipped: they are per-monitor overlays, so moving one is
  meaningless. Note `ws.monitor` is a monitor *object*, not a name — and see the
  collect-then-dispatch rule above before touching that loop.
- **The on/off state is read, never tracked.** `hl.get_monitors()` lists what is enabled,
  so presence in it *is* the state. This used to be a Lua boolean, which went stale the
  moment anything changed a monitor by another route — a reload, a hotplug, `hyprctl` by
  hand.
- **`monitor.added` refreshes the bar, and must never restart it.** The handler is one
  line — `qs ipc call bar refresh`, a second later — and the distinction between that and
  what used to be here is the whole point of the bullet. `shell.qml` is `Variants { model:
  Quickshell.screens }`, so it does build a `Bar` for a new monitor on its own; the
  refresh is for the state around that, a bar built while the compositor is still settling
  the output, and the bar already on screen whose workspaces have just been rearranged
  under it.
  **The old handler restarted quickshell outright** (`killall quickshell; setsid
  quickshell &`), and that was actively harmful, because **`monitor.added` also fires for
  the monitors already connected when Hyprland starts**, about 70 ms *before*
  `hyprland.start` runs `autostart.lua`. So on every login the handler's `killall` found
  nothing to kill, its `setsid` started a bar, and `autostart.lua` then started a second
  one: **two identical bars, one of them orphaned to `systemd --user`** (which is how you
  tell them apart in `ps` — the `setsid` one has ppid 1-ish, the autostart one is a child
  of `/bin/sh -c "quickshell & awww-daemon & hypridle"`). It was invisible for as long as
  the line was broken: `hl.dsp.exec_cmd` only *describes* a command and `hl.dispatch` is
  what runs it, so the original dropped its dispatcher on the floor and did nothing at
  all. Fixing that bug in `f7fd196` is what made the duplicate bar appear, which is the
  lesson — a dead line is not a correct line, and repairing one can be a behaviour change.
  **That same early event is what makes an IPC call safe where a restart was not**: `qs
  ipc call` into a bar that does not exist yet prints "Target not found" and exits **0**
  (verified), so the login-time firings cost nothing, where `setsid` started a process.
  The refresh rebuilds only the `Variants`, so the notification history, the audio
  rotation and the five overlays all survive it — a restart threw every one of them away.
  **The `sleep 1` is load-bearing**: `monitor.added` fires before the new `wl_output`
  reaches quickshell, so a rebuild without it would run against a screen list that does
  not have the new monitor in it yet. It is an `exec_cmd` rather than a direct call for
  exactly that reason — the wait belongs in its own process, not on Hyprland's config
  thread.

### Modes: `config.monitorMode`, and why there is no "highest of both"

Every monitor rule this repo writes takes its mode from **one** value,
`config.monitorMode` in `hypr/modules/config.lua`. `modules/monitors.lua` applies it to
every output as the catch-all, and `utils/monitor_utils.lua` restates it in the four
places it writes a monitor-specific rule — it has to, because a specific rule overrides
the catch-all wholesale, and a rule that named no mode would silently drop that monitor
to Hyprland's default. Five copies of the literal is how they drift apart, so there are
none.

**`highrr` and `highres` genuinely conflict, and the gap is large.** Verified live on the
external here, which offers both `3840x2160@60` and `2560x1440@240`:

| | picks |
|---|---|
| `highrr` | **2560x1440@240** — highest refresh rate, then the best resolution at it |
| `highres` | **3840x2160@60** — highest resolution, then the best refresh rate at it |

There is no keyword for "highest of both" because on hardware like this no such mode
exists. The repo takes **`highrr`**: motion over pixels, and it costs nothing on a
monitor with only one refresh rate, which still comes up at full resolution. Changing
that policy is one line, and it then applies everywhere by construction.

**Nothing here is tied to a resolution, a refresh rate or a scale.** Measured across the
whole range rather than assumed:

- **Sizes and refresh rates just flow through.** A monitor's layer surfaces follow its
  logical size on their own — verified by driving the external through 2560x1440 →
  1920x1080 → back, with the wallpaper resizing each time unaided.
- **Mismatched fractional scales are handled, and that is what the division is for.**
  With the panel at scale 1.5 (logical 1280) beside the external at 1.25 (logical 2048),
  a swap left a gap of exactly **0**; using the raw 2560 would have left a 512px hole.
  A panel off/on in that state came back at its recorded position *and* its recorded
  scale of 1.5, still gap 0.
- **The one lag worth knowing about is `awww` after a *scale* change** — not a size
  change. Changing a monitor's scale left the wallpaper surface at the old logical size
  while the bar resized correctly; re-running `awww img` fixed it. No keybind here
  changes a scale (`panel_on` restores the recorded one, the swap carries each monitor's
  own across), so nothing triggers it in normal use, and it is deliberately not
  defended against with a speculative re-apply on every keypress.

### Auto-HDR is off (`render.cm_auto_hdr = 0`)

`look.lua` overrides Hyprland's default of `1`, which switches a monitor to HDR when a
fullscreen window reads as HDR. Fullscreening YouTube in Brave did that on every toggle, so
the panel went fully black each way. Measured on 0.57.0 with an RTX 5070 Ti, 4 toggles each:

| `cm_auto_hdr` | kernel `Infoframe changed` lines | Hyprland stall per toggle | panel |
|---|---|---|---|
| `1` | 4, each in the same second as its toggle | up to ~280 ms | black |
| `0` | 0 | none measured | no black |

**A screenshot or recording cannot show this.** `grim` frames never went black and the
transition settled in about 330 ms, because the blanking happens after the compositor's
output. `journalctl -k -g 'Infoframe changed'` is what shows it, in real time.
`hyprland.log` is no help for timing: it reached the file well after the toggles.

**Why Brave's surface reads as HDR is not established.** The video did not look like HDR
content, and no other fullscreen app was tested.

The cost is that a fullscreen HDR game no longer switches the monitor to HDR by itself.

### NVIDIA 620.70.06 broke every login, and 620.73.04 does not

The 2026-11-11 update (NVIDIA 615.78.08 → 620.70.06, kernel 7.3.1 → 7.3.3, Hyprland
0.57.1 → 0.57.2) made every login a frozen black screen with an oversized cursor. No
config change fixed it. The machine was recovered by booting the pre-update snapshot,
and its NVIDIA card was then replaced with an AMD one (see **GPU drivers follow the
hardware**). Nothing in this repo works around 620.

**The card went back in on 2026-11-24 and 620.73.04 logs in fine.** `setup_gpu_drivers`
installed the `nvidia-open-dkms` profile, which brought driver 620.73.04 with kernel
7.3.5, Hyprland still 0.57.2. A real SDDM login came up first time, and the kernel
logged no flip timeout, no `-22` and no `nv_flip` warning. The hold had already been
released by the AMD swap, and none is in place now. The rest of this section is kept
for the next driver that brings the bug back.

**Driver 620 loses page-flip events, and a bare config reproduces it.** A minimal config
(one catch-all monitor rule and a background colour) failed the same way, so nothing in
this repo's config is involved. Hyprland's first frame never completes:

```
nvidia-drm: Flip event timeout on head 0
nvidia-drm: Infoframe changed on CRTC 0 (hdr=1 colorspace=0 vsif=0), adding planes on CRTC to atomic commit
nvidia-drm: Failed to apply atomic modeset.  Error code: -22
nv_flip == NULL
WARNING: nvidia-drm/nvidia-drm-crtc.h:371 at __nv_drm_handle_flip_event
```

aquamarine's trace showed DP-2 stuck with `isPageFlipPending true` after one flip event,
while DP-3 flipped at 60 Hz. The last boot before the update logged none of these lines.
Blaming the driver rather than Hyprland 0.57.2 is an inference: none of the 0.57.2 fixes
touch DRM, and aquamarine was not part of the update. Running 0.57.2 on driver 615
settles it.

**Two workarounds were tried. Neither fixed an SDDM login, and both were reverted.**

- **HDR and colour management off**, from
  [hyprwm/aquamarine#487](https://github.com/hyprwm/aquamarine/issues/487), which reports
  the same lines: `render.cm_enabled = false`, plus `supports_hdr = -1` and
  `supports_wide_color = -1` on every monitor rule. The `hdr=1` line went away. The flip
  timeouts and the black screen did not. That line is a symptom.
- **`AQ_NO_ATOMIC=1`**, set with `hl.env` in `env.lua`, which makes aquamarine use legacy
  KMS. From a TTY it looked like a fix: the kernel logged nothing, and the real config
  came up at 170 Hz and 240 Hz. Hyprland's log confirmed the setting was read from the
  config. **An SDDM login with it still failed**: flip timeouts began 5 s after login,
  then the `-22`. Either the setting did not apply under `start-hyprland`, or the
  handoff from SDDM's greeter breaks the legacy path as well. That boot's log was lost to
  a reboot, so which one is unknown.

**A TTY test reproduces the failure, but a passing one proves nothing.** A run like
`timeout -k 5 20 Hyprland -c <minimal.lua>` from a TTY takes over that VT for 20 s and
then hands it back. On the default atomic path it showed exactly the failure a real login
did. On the legacy path it passed while a real login failed. So a pass from a TTY means
"not obviously broken", and only an SDDM login confirms a fix.

**If a hold is needed again, it is `IgnorePkg` in `/etc/pacman.conf`**, which this repo
does not deploy, so it is per machine. It has to include the kernel, because each NVIDIA module package is
built for one exact kernel, and the module for 7.3.3 is 620:

```
IgnorePkg = nvidia-utils lib32-nvidia-utils opencl-nvidia lib32-opencl-nvidia nvidia-settings libxnvctrl linux-cachyos linux-cachyos-headers linux-cachyos-nvidia-open linux-cachyos-lts linux-cachyos-lts-headers linux-cachyos-lts-nvidia-open
```

`install.sh` never undoes the hold while NVIDIA is in the machine. Under `--noconfirm`,
pacman installs an ignored package that is named explicitly, or required at a version
only the update has. `PACMAN_PKGS` names none of the twelve. The NVIDIA `chwd` profile
names them all, but `setup_gpu_drivers` installs a profile only for a device that has no
driver, so on unchanged NVIDIA hardware it never runs `chwd -i`. Once no NVIDIA card or
driver is left, it takes the twelve names out of `IgnorePkg` itself (see **GPU drivers
follow the hardware**).

**The retry is how a hold comes off, and 620.73.04 passed it.** Remove the line, update,
and log in. If the screen goes black, switch to a TTY with `Ctrl+Alt+F3` instead of rebooting:
Hyprland's log is in `$XDG_RUNTIME_DIR/hypr/*/hyprland.log`, and a reboot wipes it.
`journalctl -k -b -1` survives a reboot, and its flip-timeout lines are enough to show
that the same bug is back.

**Recovering from a bad update:**

- **Booting a snapshot from the Limine menu is not a rollback.** The root filesystem is
  the snapshot mounted read-only, with changes held in RAM: `findmnt /` shows an
  `overlay`, and `/proc/cmdline` names `subvol=/@/.snapshots/<N>/snapshot`. Anything
  installed then is lost at the next boot, and the next normal boot is the broken system
  again.
- **`sudo limine-snapper-restore` makes it permanent.** Run with no options, it calls
  `limine-snapper-sync --restore` on the snapshot you are booted into.
- **`/home` is its own subvolume (`@home`), so a rollback leaves it alone.** This repo and
  `~/.config` keep whatever was deployed before the rollback.

**Hyprland 0.57.2 was not the cause on its own.** The same 0.57.2 build fails on
620.70.06 with kernel 7.3.3 and works on 620.73.04 with kernel 7.3.5. The driver and the
kernel cannot be told apart from here, because each NVIDIA module package is built for
one exact kernel and they update together. The working boot still logs one `Infoframe
changed on CRTC 0 (hdr=1 …)` line, 6 s after the driver loads, and nothing after it. That
line was always a symptom, as the HDR workaround above showed.

### `SUPER+CTRL+Z` swaps the two monitors left-to-right

`swap_monitors()` puts the right-hand screen on the left and the left-hand one on the
right. It is the arrangement that moves — **the windows stay on the screen they were
already on**, which is what separates it from `hl.dsp.workspace.swap_monitors`, a
dispatcher that exchanges two monitors' active *workspaces* and leaves the screens where
they are. Easy to reach for the wrong one by name alone.

**It does nothing unless exactly two monitors are enabled.** One has no other side to be
on, and with three or more "swap the two of them" names no particular pair — guessing one
would move a screen the keypress never mentioned. The count comes from `hl.get_monitors()`,
which lists what is *enabled*, so a laptop whose panel is off after `SUPER+SHIFT+Z` counts
as one and the key is inert: "connected and enabled", read at the moment of the press
rather than tracked. A pair stacked vertically (same x) is also left alone — there is no
left and right there to exchange, and inventing a horizontal layout is not what was asked
for.

Three things the geometry has to get right:

- **Width is divided by scale.** Hyprland lays monitors out in **logical** pixels, so a
  2560px screen at scale 1.25 occupies 2048 of the layout; placing the other monitor at
  the raw 2560 would leave a 512px hole between them. `m.size` is the raw pixel size too,
  so there is nothing to read that avoids the division.
- **The origin is whatever the left edge already was, not 0.** A pair that is not flush
  against x=0 keeps its place instead of jumping to the origin — and that is not
  hypothetical, it is exactly what `panel_off`'s pinning leaves behind (see the
  layer-surface bullet above: with the panel off the remaining screen keeps its old
  origin).
- **Both monitors are written explicitly, which is also what keeps their bars and
  wallpapers with them.** A monitor whose rule is re-applied gets its layer surfaces
  repositioned; one that is merely *moved* as a side effect of someone else's re-layout
  does not. A swap names both sides, so both re-apply and the misplacement that bullet
  describes cannot happen here. Verified over three consecutive swaps: positions
  reversible with no gap, and every layer surface landing on its own monitor each time.

`mode` and `scale` are restated for the reason `pin_monitors` restates them — a
monitor-specific rule overrides `modules/monitors.lua`'s catch-all wholesale.

The bind is **not** `locked`, unlike `SUPER+SHIFT+Z` beside it: that one has to work for a
lid closing on a locked session, and rearranging screens you cannot see is not something to
do from a lock screen. `KeybindsHelp.qml` carries the entry, as it must for every bind.

### `SUPER+M` sends the current workspace's windows to the other monitor

`dump_to_other_monitor()` takes every window on the focused monitor's active workspace and
puts it on an **empty workspace on the other monitor**, leaving the keyboard focus and the
pointer exactly where they were. It is the "clear this screen, I want to look at that lot
over there" key, and the counterpart to `SUPER+SHIFT+Left-click`, which sends one window.

**Inert unless more than one monitor is enabled**, read from `hl.get_monitors()` at the
moment of the press like everything else here — so a laptop whose panel is off after
`SUPER+SHIFT+Z` counts as one and the key does nothing. Inert too on a workspace with
nothing on it: there is nothing to move, and every step below would still run.

**"The other monitor" is the next one to the right, wrapping round from the rightmost.**
With two that is simply the other one, which is the case the key exists for; with three it
is at least an order you can predict and repeat rather than whichever
`hl.get_monitors()` happened to list first. Unlike `swap_monitors` it does **not** refuse a
third monitor — "swap the two of them" names no pair when there are three, where "send this
lot next door" still names something.

**The workspace is filled, then moved, then shown, and that order is the whole of it.**
Each step was a wrong answer first, all measured on 0.56.2:

- **The moves are silent** — `workspace_utils.move_windows`, below, where the
  `follow = false` spelling of that is written up. The focus staying here is not only
  tidiness: `input.lua` sets `follow_mouse = 1`, so focus left on the far screen with the
  pointer still on this one is undone by the first twitch of the mouse. That is the
  difference between this key and `SUPER+CTRL+1`–`0`, which does end on the windows it
  moved.
- **A workspace that does not exist yet is created on the monitor of the window moved into
  it** (verified: a window on `DP-2` sent to workspace 9 took workspace 9 to `DP-2`), so it
  is built here and moved across with `hl.dsp.workspace.move` afterwards. Building it on the
  target first is the tempting order and costs more: an empty workspace only exists while
  something displays it, so it has to be created by *focusing* the other monitor and
  focusing back — which warps the pointer there and back (measured 1918,736 → 3520,556 →
  1918,736). Filling it first means it always has windows in it and nothing has to hold it
  open.
- **`hl.dsp.workspace.move` relocates a workspace but does not show it.** The target monitor
  goes on displaying whatever it was displaying, which is the one outcome worse than doing
  nothing: the windows are gone from this screen and not visible on that one.
  **`monitor:set_workspace()` is what displays it**, and unlike focusing the monitor it
  moves neither the focus nor the pointer (verified: cursor unmoved, `focused` unchanged,
  the target's active workspace changed). It takes a spec *table* holding a workspace
  **object** — `m:set_workspace(6)` raises "attempt to index a number value",
  `m:set_workspace({ workspace = 6 })` returns `ok` and does nothing, and a table naming an
  id that does not exist yet does nothing either, which is the second reason the workspace
  is filled before it is shown.

**The id is the lowest free one**, where "free" excludes a workspace holding windows and
also an empty one that *another* monitor is displaying — an empty workspace exists only
while something shows it, so taking it would blank that screen. An empty workspace already
on the target is the exception and is reused, since showing it there is what the key is
about to do anyway. The current workspace can never be picked: it holds windows, or the
function returned before asking.

Window **addresses** are collected before the first move (`workspace_utils`, below), and
the workspace and monitor handles `set_workspace` needs are fetched *after* them — both
sides of the same dangling-handle rule.

Not `locked`, like the swap beside it. `KeybindsHelp.qml` carries the entry, as it must for
every bind.

### `workspace_utils.lua`, and `SUPER+CTRL+1`–`0`

Two keys move a whole workspace's worth of windows: `SUPER+M` sends them to the other
monitor, and `SUPER+CTRL+1`–`0` sends them to a workspace you name. Everything they share
about *how* a pile of windows is moved is in `hypr/modules/utils/workspace_utils.lua`, so
the traps are written down once and `monitor_utils` calls in for the window-moving half.
That is the same reason `config.monitorMode` is one value rather than five copies of
`highrr`.

- **`window_addresses(id)` collects addresses, not window handles, and all of them before
  the first move.** A move re-lays-out, which can leave a handle from an already-fetched
  list dangling — and a dangling handle does not error, it reads every field as `nil`. It
  is the collect-then-dispatch rule `move_workspaces_off_panel` is written up for, where it
  cost a crash on the second iteration; an address is a plain string and cannot go stale.
- **`move_windows(addresses, id)` moves them silently, and the field for that is
  `follow = false`, not `silent = true`.** `silent` is what the *legacy* dispatcher is
  called (`movetoworkspacesilent`) and it is not a field here: passing it returns **`ok`**
  and moves the focus along with the window — the same shape as the `{ state = "on" }` trap
  in `hypridle.conf`, a spec Hyprland accepts and does not act on. Verified both ways on
  0.56.2 against a scratch window. Silent is right even for the caller that wants to end up
  on the target, because focus moved once at the end is one switch where a following move
  per window is one per window.

`move_all_to(id)` is the keybind: every window on the current workspace goes to workspace
`id`, **and the focus goes with them**.

**That is the opposite of `SUPER+M`, and what settles it is what is left on screen.**
`SUPER+M` puts the windows on the other monitor and shows them there, so staying put still
leaves them in sight; this sends them to a workspace that is by definition not the one on
screen, so staying put would blank it. A key that looks like it closed everything you had
open is a bad key even when it is recoverable — and the recovery, SUPER plus the same
number, is exactly the press this saves. It also matches the bind next door: `SUPER+SHIFT+N`
moves one window to workspace N and follows it.

It does nothing when the target *is* the current workspace, and nothing on a workspace with
no windows on it. **Nothing is asserted about where workspace `id` is**: if it already
exists on another monitor the windows go there and the focus follows onto that monitor
(verified — focusing a workspace that lives on another output focuses that output rather
than dragging the workspace across), which is the honest reading of "move them to workspace
5" when workspace 5 is over there. A workspace that does not exist yet is created on the
monitor of the window moved into it, so the usual case lands on the screen you pressed the
key from.

**It is the third bind in `binds.lua`'s `for i = 1, 10` loop**, rather than a loop of its
own beside it. All three keys on the number row now cover the same ten workspaces — go
there, send the focused window there, send every window here there — so there is no number
that means workspace 10 under one modifier and nothing at all under another. `0` is
workspace 10, from the same `i % 10` the other two take. (Note `i` is a fresh local per
iteration in Lua, so the `CTRL` bind's closure captures that pass's number and not the
loop's last one — the one thing the other two, which pass a dispatcher rather than a
function, did not have to care about.)

### `hyprctl dispatch` takes a Lua expression, and `hyprctl keyword` does not work at all

This config is Lua, and that changes the shell-facing interface in a way that fails
silently:

```
hyprctl dispatch dpms on        → error: return hl.dispatch(dpms on) — ')' expected
hyprctl keyword monitor "eDP-1,disable"
                                → keyword can't work with non-legacy parsers. Use eval.
hyprctl dispatch 'hl.dsp.dpms({ action = "on" })'   → ok
hyprctl dispatch 'hl.dsp.dpms({ state = "on" })'    → ok, and it TOGGLES
```

`hyprctl dispatch` compiles its argument as Lua and passes the result to `hl.dispatch`, so
it needs a dispatcher *expression*. `PowerMenu.qml` already had this right
(`hyprctl dispatch 'hl.dsp.exit()'`); **`hypridle.conf` did not**, and all three of its
`hyprctl dispatch dpms on/off` lines had therefore never once run — the 360 s screen blank
and the DPMS restore after a resume were both dead. Verified against 0.56.2.

**The field on a togglable dispatcher is `action`, and the wrong field name is worse than
a wrong value.** `hypridle.conf`'s repaired lines said `state`, which is not a field any
dispatcher has. Hyprland reads it with `tableToggleAction(L, idx, "action")`
(`config/lua/bindings/LuaBindingsInternal.hpp:148`), which returns a plain enum rather
than an optional, so an absent or misspelled field falls back to the first member of
`eTogglableAction` — `TOGGLE_ACTION_TOGGLE = 0`
(`config/shared/actions/ConfigActions.hpp:30`). So `{ state = "on" }` is a **toggle**,
and nothing says so: verified on 0.56.2 against a harmless togglable dispatcher that both
an unknown field name (`hl.dsp.group.lock({ state = "on" })`) and a garbage value
(`{ action = "banana" }`) return `ok`. There is no error in any log to find.

Two defences, since the type stubs are no help — `/usr/share/hypr/stubs/hl.meta.lua` types
every dispatcher as `fun(...)`, so an editor will not catch this either. Copy the shape
from upstream's own sample config (`/usr/share/hypr/hypridle.conf` has the correct
`{action = "on"}` form), and check the C++ signature in `/usr/include/hyprland/src/`,
which is installed and is the actual answer.

The `dpms` lines above are kept as the *syntax* example because they are the clearest
ones, but **do not take them as a suggestion to put DPMS back in `hypridle.conf`.**
Repairing those three dead lines is what made the display unrecoverable after a suspend or
an idle blank,
on two machines; they have been removed rather than fixed. See **There is no DPMS in this
file** under **Idle and lock (hypridle)** before touching this. It is the second time in
this repo that reviving a dead line was itself the regression — `monitor.added` and its
duplicate bar was the first.

This is also why the panel logic is Lua and not a script in `hypr/scripts/` like the rest
of this repo's work: a shell script *cannot* drive monitors here. `hl.monitor()` and
`hl.get_monitors()` can, and being in-process they are synchronous with no IPC round trip.
`hyprctl eval <lua>` is the escape hatch for driving any of it from outside.

## The bar (quickshell)

**waybar has been removed** — its config, CSS and package are gone, and `quickshell` is
the only bar. Its four helper scripts were still load-bearing, so they moved to
`hypr/scripts/` (a bar-neutral home that is already deployed and already gets the
`chmod +x` sweep): `audio-output-toggle.sh`, `tailscale.sh`, `pia.sh`, `weather.sh`.
`media.sh` was deleted outright — MPRIS replaced it. The waybar config, its CSS and the
old script paths are recoverable from commit `45cf455` if a codepoint or format string
is ever needed.

`config.bar` in `hypr/modules/config.lua` still selects which bar launches, read by
`autostart.lua` (which falls back to `"quickshell"`) — and by nothing else, now that the
monitor-hotplug restart in `utils/monitor_utils.lua` is gone. Keeping it means swapping
bars later is still a one-liner. It was never preserved across a deploy: with waybar gone
there is only one value it can hold, so preserving it only made the old `machine` prompt
claim to ask about a choice that no longer existed.

`Hyprland_Setup/quickshell/` has one file per module: `Bar.qml` lays out left/center/right,
`Pill.qml` is the shared rounded-module background, and `Theme.qml` is a `pragma Singleton`
holding the Catppuccin Mocha palette.

**The layout:** workspaces and media on the left; the clock in the middle, with the
date (`Nov 23`) to its right; the status modules on the right. **The time is the exact
centre of the bar**, so the clock is anchored to `horizontalCenter` on its own rather
than placed in a `Row`. The weather used to sit beside it and moved into its drop-down —
see **The clock menu** below.

**The pill hugs the time and the date, and `Bar.qml` offsets it by `timeShift`** — half
of the date plus its gap — so the time, not the pill, lands on the centre line. The
earlier date beside the time centred the *group*, which put the time off-centre by half
the date's width. Padding the pill out symmetrically would centre the time with no
offset, but the open-menu highlight would then carry an empty date-sized stretch on the
left. Measured on the 3440 px monitor: the time's ink centre is within a pixel of the
bar's centre line. A weekday on the left was tried and dropped in favour of the date
alone.

**The media is on the left, not beside the clock, because its width is unbounded.** It
was briefly to the right of the clock, when the weather sat on the clock's other side. A
short weather on one side and a long track title
on the other made the middle of the bar look heavy on the right, and the middle changed
shape every time playback started or stopped. On the left the only other module is the
workspace dots, so a title has the most room there. The left `Row`'s spacing is 10, not
the 2 the right-hand modules use: the album art is a circle like the workspace dots, and
at 2 it looks like one more workspace. `Bar.qml` gives `MediaGroup` a `maxWidth` up to
the clock's left edge, less 8 px, and the title elides through `Pill.maxLabelWidth`. That cap is -1 by default, which means no cap,
so no other module is affected.

**The clock is the one bold module.** The time is drawn bold at `fontSize + 2`, so
`ClockPill` draws its own `Text` through `contentWidth` rather than a label, which is one
regular font at one size. The date is bold too, at `fontSize`, a step darker than the
time (`Qt.darker(blue, 1.2)`), and it sits on the time's baseline because two sizes
centred on each other leave the smaller text floating above the line. It reads the
midnight-truncated `today`, so it changes once a day rather than once a second. A module that draws its own content has to apply `contentOffset` itself, as the
time does — 0 today, since the uneven padding that lined the date up with the weather
went with them.

**`qs ipc call bar refresh` rebuilds every `Bar`**, and it is the only IPC target that
does not belong to a module. `shell.qml` holds a `barsLoaded` flag that the `Variants`
model reads (`barsLoaded ? Quickshell.screens : []`), so flipping it false and back true
100 ms later destroys and recreates the bars against whatever the screen list now says.
Nothing else in the process is touched — the notification history, the audio rotation and
the five overlays all outlive it, which is the difference between this and restarting
quickshell. `hl.on("monitor.added", …)` in `binds.lua` is its only caller; see **The
laptop panel, the lid, and SUPER+SHIFT+Z** for why a *restart* there put two bars on the
screen at every login.

### `MenuPopup.qml` is the frame every drop-down wears

**A popup is drawn as a continuation of the bar slab, not as a card under it**, and that is
one file. `MenuPopup` is to the module drop-downs what `OverlayPanel.qml` is to the full-screen
overlays. Before it, every one of the thirteen there were then repeated the same four-line anchor
block and the same six-line frame `Rectangle` — so "make the popups look attached" was a
thirteen-file edit, and the values had already drifted apart (popup radius 12, slab radius
8, toast radius 14). `Theme.popupRadius` / `borderWidth` / `popupPad` are those literals.

Four things make the join invisible, and each was a separate defect:

- **The gap is negative by a pixel, and it is measured from the bar.** It used to be
  `anchor.margins.top: 6` off the *pill* — a 22px pill centred in a 30px bar, so a line
  that read "6" produced a 2px gap below the slab. `MenuPopup` anchors to the bar window
  instead (`anchor.window`, never `anchor.item`) with `anchor.rect.y` = the bar's own
  height **minus one**. That last pixel is not a fudge, it is measured: placed at exactly
  `barWindow.height` the bar's last row is screen y31, the popup's first row is y33, and
  **y32 is a full-width row of wallpaper** — the surface lands one pixel below the edge it
  was given. Read as a border along the top of the menu, which is what it looks like.
  A one-pixel overlap cannot show, because both surfaces are `Theme.base` there and the
  popup's top border is erased; a one-pixel gap is the seam the whole component exists to
  remove, so the error is deliberately taken in the direction that cannot be seen. Check
  the join by dumping pixel rows (`grim` a 20px strip, `magick … txt:`), not by eye — one
  pixel of wallpaper is visible but far too thin to judge.
- **The top two corners are square** (`topLeftRadius`/`topRightRadius` 0, Qt 6.7+), so only
  the bottom pair is rounded, at the slab's own `Theme.barRadius`.
- **The border is erased along the top edge.** The bar has no border of its own, so a
  `surface1` line across the join reads as a seam. A 1px `Theme.base` strip covers it.
- **The popup is clamped inside the slab.** Left to the compositor, a menu wider than its
  module slides to the *screen* edge and overhangs the bar's 5px inset — the one placement
  that cannot look attached to it. `anchor.rect.x` clamps to
  `[barRadius, barWidth - popupWidth - barRadius]`; stopping short of `barRadius` rather
  than 0 is what stops a square top corner meeting the slab's rounded one and leaving a
  sliver of wallpaper in the join.

**`anchor.rect` is what makes both of those possible, and its trick is that gravity centres
the popup on the anchor rect** — so a rect of the popup's *own width* pins x instead of
centring it. Verified against quickshell 0.3.1.

**`QsWindow` is how a popup reaches the bar it hangs from**: `anchorItem.QsWindow.window` is
the containing `Bar`, and `QsWindow.itemRect(item)` is the module's rect in bar
coordinates. Nothing in this repo used either before.

**`itemRect()` is a *constant* method, and that is a silent trap.** It registers no
dependency of its own, so a plain binding on it runs exactly once — before the item is in a
window, when it errors with "Cannot call itemRect before item is a member of a window" and
yields `0x0` — and keeps that answer for ever. Measured: both test popups sat at the clamp
floor until the binding was given explicit reads of the item's x/y/width/height to depend
on. The `reanchor` counter beside them is bumped on the way open, for a move none of those
catch (a module to the left changing width while the menu was shut).

**The popup takes the keyboard alone, and the bar joins `HyprlandFocusGrab.windows`
only afterwards.** The two requirements pull opposite ways and both are measured:

| `windows` | keyboard (`frame.activeFocus`) | hover on the bar |
|---|---|---|
| `[root]` | **true, ~100 ms** | none at all |
| `[root, barWindow]` from the start | **never** — false after 3 s | works |
| no grab at all | **never** | works |

So the bar must be in the list or the hand-off cannot fire, the grab is what grants
keyboard focus in the first place, and a grab that *starts* with the bar in it never
hands focus over — in either order, armed late or immediately. Hyprland gives keyboard
focus to whichever grabbed surface the pointer is under, and the bar is a layer surface
with `keyboard_interactivity none`, so focus lands there and goes nowhere. `frame.focus`
stays `true` throughout, which is what makes it look like anything but a focus problem:
the symptom is that Escape and `MediaMenu`'s Space do nothing until you move the pointer
off the bar, which reads as a lag.

**Adding the bar *after* focus has landed keeps it** (verified: `activeFocus` stays true
across the change), so `barJoined` latches on `frame.activeFocus` actually becoming true —
measured at ~10 ms. It is a latch on the real thing rather than a timer, because a timer
is a guess at how long focus takes on an unknown machine and joining early does not
produce a slow hand-off, it produces a menu that never answers Escape. It must not be a
plain *binding* on `activeFocus` either: the pointer moving onto the bar drops focus,
which would drop the bar out of the grab, which regains focus, which re-adds it — an
oscillation. It is cleared when the menu closes.

**That measurement is also a warning about how to test a grab.** `hl.dsp.cursor.move`
generates no hover events at all while *any* focus grab is active, whatever is in its window
list — verified: the bar logged nothing under `[root, barWindow]`, the configuration in
which hover hand-off is known to work with a real mouse. So a synthetic cursor cannot answer
"does the bar still get hover events", and the question has to be settled with a hand on the
mouse.

**Only the opening direction animates** — a `Translate` from -8 plus opacity, 130 ms. There
is no closing animation because `visible: open` unmaps the surface the instant the menu
closes, so there is nothing left to animate. Deliberate, not an oversight.

**Keys reach the consumer through a signal, because they cannot reach it any other
way.** The frame is the focus item, and QML propagates key events *up* from the focus item
to its parents — never down — so a `Keys` handler declared on a child of the frame (which
is where every menu's body lives) would simply never fire. `MenuPopup` therefore claims
Escape in one `Keys.onPressed` and offers everything else as `keyPressed(event)`, the same
idiom `OverlayPanel` uses to hand its body `navKey`; a consumer sets `event.accepted` for
what it takes. **`MediaMenu` takes Space as play/pause** — the transport control you reach
for without aiming at a button. Nothing else claims a key today, and `WifiMenu` is the one
to be careful around: its password field takes focus while it is up, so keys go to the
field and the frame never sees them, which is correct.

Two hooks exist for the popups that do not own their own `open`:

- **`requestClose()` is a function, not a signal handler, precisely because a function can
  be overridden and a signal handler cannot** — a derived component's handler runs *in
  addition to* the base's (see the `ScriptPill` note below). `NotificationMenu` overrides it
  because its `open` is bound to `NotificationService.menuMonitor`; `ListPopup` overrides it
  because its `open` is derived from `requested`; `AudioMenu` overrides it to drop the
  inline icon palette on the way out. Assigning `open` on any of those would destroy the
  binding and the menu would never open again.
- **`closeOnDismiss` is what stops the base assigning `open`** for exactly those two.

### `MenuService.qml` — one drop-down at a time, and the hover hand-off

There is one `Bar` per monitor and so one copy of every menu per monitor, and nothing in QML
stops two being open at once. `MenuService` is the single place that decides: `MenuPopup`
claims on the way open and releases on the way closed, and the outgoing menu is closed
through `requestClose()` rather than by assigning `open`, for the reason above.

**With a menu already open, crossing another module switches to its menu**, the way a
desktop menubar does. `Pill.qml` owns that: `menu` names the drop-down a module owns,
`menuOpen` drives the open highlight, and `openMenu` is "open my menu" — called by the click
*and* by the hand-off, so a module with side effects on opening (`NetworkPill` fetches its
public IP and re-reads the signal, `PowerProfilePill` takes an immediate stats reading)
defines them once instead of letting the two paths drift. The 90 ms timer is not politeness:
without it, sweeping the pointer along the bar strobes every menu it crosses on the way to
somewhere else.

**A pill tints `surface0` when its menu is open, and also when hovering it *would* switch
menus.** Pills are otherwise the same colour as the slab, so before this nothing on the bar
said which module you had opened. The second half is the affordance — nothing on this bar
reacted to hover at all, so a hover that does something has to look like it will.

**Three ids had to be renamed.** `PiaPill`, `UpdatePill`, `PowerProfilePill` and
`NotificationPill` all declared `id: menu`, which now collides with `Pill.menu`.

`RecorderPill`'s panel sets `managed: false` — it is the one popup still driven by hover, so
it takes no part in the arbitration, and it hides while a real menu is up rather than
drawing a readout across it. `BatteryPill`'s is click-to-open, so it participates like a
menu; its open flag moved from the popup onto the pill, because a `property bool open` on a
`ListPopup` now shadows `MenuPopup`'s and the panel would never show.

`tailscale.sh` and `pia.sh` are driven by `ScriptPill.qml`, which runs them with
`Process` and parses the waybar-style JSON they still print. **`tailscale.sh` asks
`tailscale status --json` once and derives every field from that one capture** — the
BackendState test, the peer list and the exit node each used to run their own, three
daemon round trips a tick for ever to answer one question (measured: 15 forks a poll
against 6). Building the object in one `jq` also makes the output *valid* JSON, which it
was not: the peer list is joined with raw carriage returns and the old `echo` emitted them
unescaped, which is what `ScriptPill`'s control-character pass exists to survive. That
pass stays as a defence. Nothing reads `tooltip` anyway — `TailscaleMenu` gets its
peers from its own `tailscale status --json` — so the field is kept only because dropping
it is a separate decision. Audio/battery/network/
bluetooth/workspaces/media use Quickshell's native services instead, so the bar is
event-driven rather than polling.

`ListPopup.qml` is the Catppuccin panel used by the modules with no menu — a title plus
`{ text, detail, accent }` rows, wearing `MenuPopup`'s frame like everything else. It
replaced the stock QtQuick `ToolTip`s, which ignored the palette. Its optional
`maxDetailWidth` elides the right-hand column, for rows whose detail is a filename long
enough to stretch the panel across the screen (`RecorderPill` needs it).

**It opens either way, and `dismissable` is the switch.** `RecorderPill` drives it with
`requested: root.hovered`, using the `hovered` alias `Pill.qml` exposes.
`BatteryPill` sets `dismissable: true` and drives `requested` from a flag its click
toggles, which turns on the three things a hover panel must not have: `grabFocus` while
visible, a `HyprlandFocusGrab`, and `Keys.onEscapePressed` — together, dismissal by
Escape or by a click anywhere outside. The panel reports both through one `dismissed()`
signal and the client clears its own flag; the popup never owns the flag, so a client can
gate it on more than the click (`BatteryPill` also requires `present`).

Two traps in that, both measured:

- **A hover panel must never take `grabFocus`.** It would hold the keyboard for as long
  as the pointer crossed the pill, so the flag gates it rather than it being unconditional.
- **A popup whose focus grab is already active at construction never appears**, and it
  reports no error. The grab activates before the surface is mapped, is cleared
  immediately, and closes the popup — so the panel sits there with `visible = true` while
  drawing nothing, which is the most misleading failure in this file. It bit twice, and an
  earlier note here blamed the scratch harness for it; that was wrong. The give-away was
  `BatteryPill` appearing to work under the same treatment, which it only does because its
  `requested` also depends on `present` (UPower resolves a moment *after* construction, so
  the grab activates late and survives). **To force a dropdown open for a screenshot, set
  its flag from a `Timer` a second or two in, never as an initial value** — otherwise you
  are testing a path a real click never takes.

**A module with a menu has no hover panel — the rule now holds without exception.**
`AudioPill`, `BluetoothPill`, `NotificationPill`, `TailscalePill`, `PiaPill`,
`NetworkPill` and `PowerProfilePill` each used to carry one, and every one of them was a
second rendering of something the same pill now opens on a left-click: the audio panel
named the default output and input and their
volumes, which `AudioMenu` lists in full with a switch beside every row; the bluetooth
panel listed the devices `BluetoothMenu` lists with something to click; the notification
panel was the unread count and the DND state, which are the menu's own header; and the
tailscale and PIA panels became menus outright when they grew buttons.

The last two were different, and worth the distinction: their panels held content that was
genuinely *not* anywhere in a menu. `NetworkPill`'s IP, public IP and up/down rates are
nowhere in a list of SSIDs, and `PowerProfilePill` had no menu at all — its vitals had a
panel because nothing else on the bar would have them. Neither was deleted; both **moved
into a menu**, `NetworkPill`'s as a status block above `WifiMenu`'s list and
`PowerProfilePill`'s as the body of a new `PowerProfileMenu` under a profile picker. In
both cases the panel's rows answer "what is going on", which is the question you have when
you open a menu without meaning to change anything, so the top of the menu is where they
belong.

What is left on `ListPopup` is the two modules with no menu — battery and recorder. That
is the line to hold when adding one: a panel is for a
module with nowhere else to put a number, and a module that grows a menu takes its
panel's rows with it. `UpdatePill` is the worked example of that last clause: its panel
was a `ListPopup` capped at a dozen rows, and every row of it moved into `UpdateMenu`
when the module grew one.

**Of the two, only battery opens on a click**, because it is the only one you read rather
than glance at: "empty in 5h 24m" is a number you want to sit with, and a hover panel
closes the moment the pointer drifts off the pill. The recorder's panel is a filename, so
it stays on hover. The dividing line is not how much the panel holds but whether you
would want to keep it open — which is also the line a panel crosses on its way to
becoming a menu.

Two things to keep in mind if a panel is ever added back to a module that has a menu: the
popups were
suppressed with `requested: root.hovered && !menu.open` so a panel could not sit over the
menu it duplicates, and `AudioPill` tracked `Pipewire.defaultAudioSource` in its
`PwObjectTracker` only for that panel — the label reads the sink alone, and `AudioService`
already tracks every node the menu draws.

**The clock menu.** `ClockMenu.qml` is the clock's **left-click dropdown**, and it is the only place the weather
appears. The weather used to be on the bar beside the time, as a `WeatherPill` with a
forecast menu of its own, and the calendar was the clock's menu. Both moved in here, so
one click answers what day, what time and what weather. The date went with them for a
while and is back on the bar now, to the right of the time (see **The layout**
above). It is three `MenuCard`s in one
`MenuPopup` frame:

| card | holds |
|---|---|
| the header | the place and the date on the left, the time and its zone on the right, `SunTrack` under them |
| `CalendarCard` | the year's progress, the month grid with previous/next/back-to-today, and the Google Calendar footer |
| `ForecastCard` | the weather now, the next 24 hours (`HourlyChart`), the seven-day table, the reading's age and the Refresh button |

`MenuCard.qml` is a recessed `mantle` card in a `surface0` border, with its children in a
`ColumnLayout`. Mantle rather than a lighter surface because the controls inside the
cards — the calendar's arrows, the Refresh chip — fill and hover in `surface0`, which would
vanish on a `surface0` card. The dividers inside a card are `surface0` for the same
reason the menus' are `surface1`: one step up from what they sit on.

**The header's time is the bar's time.** `ClockPill` owns the one `SystemClock` and feeds
the menu `now` and the midnight-truncated `today`, so the bar and the menu cannot show two
different minutes. The place is wttr.in's area name with the region dropped (`North
Surrey`), and before the first reading the weekday stands in for it. The zone is
`Qt.formatDateTime(now, "t")`, the abbreviation from the system's tzdata (`MST`).
**Not `"tttt"`**: Qt's long zone names come from its own locale data, and measured with
`qs -p` it still calls America/Vancouver "Pacific Standard Time" after BC moved to
permanent UTC-7 on 1 Nov 2026 — the same lag `haakonlife` hit in Node's ICU.

**The header's hour is computed, not formatted** (`getHours() % 12 || 12`). Qt's `h` is
12-hour only when the *same* format string contains `AP`, and the AM/PM is a separate,
smaller `Text`, so `"h:mm"` on its own read `13:39` beside a `PM`. It went unseen at
first because the first test ran at 7:49 AM, where 12- and 24-hour agree.

**`SunTrack.qml` is the whole day, midnight to midnight**: a `surface0` line, the daylight
between sunrise and sunset in `surface2`, the part of it the sun has already crossed in
full `yellow`, and a dot for now — yellow while the sun is up, lavender while it is down,
`subtext0` when there is no sunrise to judge by. The two times sit under the ends of the
daylight, pushed apart where a short day would make them touch. Three things in it:

- **Grey plus full yellow, not a translucent yellow.** The first version drew the daylight
  as `yellow` at 35% opacity, and on the card's near-black that is khaki — the mud the
  aquarium's dimmed warm fish turned (see **The tank**).
- **Everything is placed by time of day on the system clock.** `weather-forecast.sh` turns
  sunrise and sunset into Unix seconds, and the dot is the same `now` the time is drawn
  from. A weather location in another zone (a VPN exit) can therefore put the daylight
  across midnight on this clock, and `segments()` draws it as two pieces rather than as a
  negative width. Verified in a scratch `qs -p` with forced times: afternoon, night, a
  110-minute day, daylight from 22:00 to 09:00, and no data.
- **The glyphs are Material Design's `md-weather_sunset_up`/`_down`** (U+F059C/U+F059B,
  so surrogate pairs). Weather Icons' sunrise and sunset (U+E34C/U+E34D) are wider than
  their advance and ran into the digits.

The header takes today's sunrise from the forecast row whose `date` is today, falling back
to `days[0]`: a cache that outlived midnight with no network is yesterday's, and
yesterday's sunrise is a minute out, not wrong.

`CalendarCard.qml` is what `CalendarPopup.qml` was: the current month as a grid, today
picked out with a filled blue disc, the leading and trailing days of the neighbouring
months dimmed so every week is complete, and whole weeks outside the month dropped so a
short month leaves no blank row. The arrows step a month either way, a third button comes
back to today's month, and opening the menu comes back there too. `ClockPill` feeds it a
**midnight-truncated** date: `SystemClock` ticks every second, and a `date` property only
signals a change when the value differs, so the grid rebuilds once a day instead of once a
second. The "Monday, 16 November" line under the month went with the move — the header
says it.

**The cells stretch to the forecast card's width**, which is the widest of the three, so
the grid is a `Grid` positioner inside an `Item` whose `implicitWidth` is the constant
7 × 28. A `GridLayout` would be a binding loop: its implicit width is the sum of its
cells, and the cells take their width from the space they are given. Today's disc is sized
off the cell's *height*, so it stays a circle.

**Google Calendar is a link in the calendar's footer**, where the pill's double-click used
to be: `clicked` arrives before `doubleClicked`, so leaving it on the double-click would
open the menu on the way to the browser.

**`WeatherService.qml` is the weather**, a `pragma Singleton` that polls
`hypr/scripts/weather-forecast.sh` every ten minutes and whenever the clock menu opens. It
lived inside `WeatherPill` until the pill went, and a singleton is the better home anyway,
for the reason `UpdateService` is one: a poll per `Bar` ran the script once per screen.
The poll on opening is there because a suspend stops the timer's clock, so after a night's
sleep the background tick can be most of an interval behind; with a warm cache it is a
`cat`. `tempColor()` colours the temperature by how warm it is (sky at 0 °C or below, then
teal, green, yellow and peach, and red above 32 °C; a °F reading is converted first) and
`WeatherCodes` colours the glyph by condition, so in both cases the colour says something.

`ForecastCard.qml` is what `ForecastPopup.qml` was, and it reads and calls `WeatherService`
directly, the way `UpdateMenu` reads `UpdateService`.

**The weather now is the top of `ForecastCard`, large**: the condition's glyph at
`fontSize + 22` and the temperature bold at `fontSize + 14`, the condition in words under
it, and today's high, low and chance of rain on the right. Those three come from the
table's own `Today` row, so the block and the row cannot disagree. It started in the
header as a body-size temperature and glyph beside the time, and next to a 24px clock that
was too easy to miss — the header is where the eye goes for the time, so the weather got a
block of its own rather than a bigger slot there. Hidden until the first reading, when the
card says "Fetching forecast…" instead.

**`HourlyChart.qml` is the next 24 hours under it**: the temperature as a `yellow` line
through every hour with a fill that fades out downwards, and every third hour marked —
its temperature above the line, then the condition's glyph, then the time, the glyph on
top of the time as asked. Eight columns is what fits a time (`11pm`, Qt's `hap`) per
column in the card's width, which is why the labels are every third hour and the line
every hour. Four things in it:

- **The first column is the current reading, labelled `Now`**, not the current hour's
  forecast: that hour is already partly over, and a "Now" that disagreed with the big
  temperature above it would be the one number on the card you could catch out.
- **Hours already over are dropped, against the card's half-minute tick**, so a cache that
  outlived an hour (no network) draws from the present, and an open menu loses an hour as
  it passes. Short of a day, the labels stop where the data does and the line is held
  flat to the right edge rather than ending in mid-air.
- **The scale never spans less than 4 °C (7 °F)**, so a day that moves by a degree reads
  as flat rather than as a cliff.
- **The fill is a gradient, not one alpha** — `yellow` at a third over near-black is
  khaki, the trap `SunTrack`'s first daylight fell into. It is a `Shape` on
  `Shape.CurveRenderer` with two `PathPolyline`s, the renderer `WallpaperPicker`'s
  tiles use.

Verified in a scratch `qs -p` against live data and three made-up cases: a night start
in °F with rain and snow, a stale cache with five hours left, and a flat day.

**At night the sun glyphs become a moon.** `WeatherCodes.condition(code, isDay)` takes
Open-Meteo's `is_day`, which the script now asks for on the current reading and on each
hour, and swaps codes 0–2 (clear, mainly clear, partly cloudy) for `weather-night_clear`
(U+E32B) and `weather-night_alt_partly_cloudy` (U+E379), in `lavender`. Clouds, rain and
snow look the same either way and keep their glyphs. The seven-day table passes no flag,
so a whole day is drawn as day; a sun at 2 am in the hourly row was the case this is
for, and it applies to the big current glyph too.

Its footer says how old the reading
is, and carries the **Refresh button** that re-fetches immediately
(`weather-forecast.sh --force`, which sets `FORECAST_MAX_AGE=0` so the age check can never
pass) — the same `surface0` chip `BluetoothMenu` and `WifiMenu` use for Scan. That was the
weather pill's right-click once, and a footer could only *describe* it in words. It does
not close the menu — the point of pressing it is to watch the numbers land. The age stays
on screen throughout and the *button* is what says "Refreshing…", so the one row that
exists to report the reading's age does not stop reporting it mid-fetch. The age comes from
the script, as `updated` — the **cache file's mtime**, not the time of the poll that read
it. Almost every poll is served from the ten-minute cache, so a QML-side "last fetched"
clock would report when the bar last ran a `cat`; the mtime is when the data actually
arrived, and it survives a bar restart. It is also what makes a failed refresh legible: the
script prints the stale cache on a network error, so the footer keeps showing the old age
instead of claiming to have just updated. `Process.command` is bound to a `force` flag, so
`refresh()` must not fire while the process runs — a second press mid-fetch is ignored.
The footer's "N min ago" is re-rendered by a 30 s timer gated on the menu being open.

The table supplies its own body rather than reusing `ListPopup`, because a forecast day is
six aligned columns and `ListPopup` only puts one label opposite one detail. Its columns
are sized from `TextMetrics.advanceWidth` (**not** `.width`, which is the ink bounding box
and is a fraction narrower than the space the same string lays out in — every condition
elided by one pixel), so the table does not reflow as the numbers change width.

**`hypr/scripts/weather.sh` is gone**, and so is the TUI it opened. Its one remaining case,
`--openWeather` — a floating kitty running the weathr TUI — was the weather pill's
right-click, and the right button was given the refresh instead, so nothing called the
script at all. Retiring it took all three of the usual steps: the file deleted, the path
added to `ORPHANS` so `cp -rf` does not leave it on a machine that already has it, and
`rules.lua`'s `weathr-float` float rule dropped, since only that script ever set the
class. **`weathr-bin` is out of `PARU_PKGS` too**, so a new machine does not install a TUI
nothing on the desktop launches; a machine that already has it keeps it, because
`install.sh` never uninstalls. `weathr/config.toml` stays in `CONFIGS` — it costs nothing
to deploy and is the settings waiting if `weathr` is ever installed by hand.

**`weather-forecast.sh` takes everything from Open-Meteo** (free, no key), which publishes a
WMO code for the current hour and for each day. wttr.in publishes three days, not seven,
and its one-line format exposes no condition code at all — only an emoji — so a reading
fed from wttr.in could not show the same icon as a table fed from anywhere else. The
location still comes from wttr.in, so only one service does the IP geolocation. The script
also probes `wttr.in/?format=%t` for whether this location is °C or °F — wttr.in picks that
from the location and exposes it nowhere in its JSON — and asks Open-Meteo for the same
unit. It prints raw numbers (WMO code, temperature, min/max, precipitation chance, sunrise
and sunset, and per hour the code, temperature and `is_day`) and leaves the formatting to the QML, like `system-stats.sh`. Weather is
cached for ten minutes (matching both `WeatherService`'s poll and Open-Meteo's own update
rate) and the location for a week, so most ticks are a `cat` rather than a request; on a
network failure it prints the stale cache, or nothing at all, and the menu keeps its last
good reading rather than blanking.

Two things in it are newer than the rest:

- **Sunrise and sunset arrive as the location's wall time with no offset**
  (`2026-11-16T08:23`, because of `timezone=auto`), so the script subtracts the
  `utc_offset_seconds` Open-Meteo reports beside them and prints Unix seconds. An
  unparseable time becomes null and is dropped like any other missing reading.
- **The hours are timed from the first one, an hour apart**, rather than each wall time
  being converted with today's offset. The first hour is the current one, so today's
  offset is right for it, and stepping in real hours stays right across a DST change
  inside the window, where per-hour conversion would put every hour past the change an
  hour out. It asks for `forecast_hours=27`, which counts from the current hour: three
  more than the chart draws, so a ten-minute-old cache across an hour boundary still
  fills it.
- **The forecast cache carries a version, `v`**, and a cache without the current one is
  stale whatever its age. Without that, a deploy that adds a field shows nothing new for up
  to ten minutes, which reads as the feature being broken. Bump `FORECAST_VERSION` whenever
  the QML starts reading a new field — 2 added sunrise and sunset, 3 the hours and
  `is_day`. Verified: a pre-version cache is re-fetched on the
  next run, and the run after is served from cache.

`WeatherCodes.qml` is the singleton holding the WMO table — code to glyph, short label and
colour. It is a singleton because `ForecastCard` reads it for the current
block, `HourlyChart` for every labelled hour and the table for every day, and they must
never disagree. An unmapped code returns the "N/A" glyph,
not a sun.

`WifiMenu.qml` is the **left**-click dropdown on the network module, and it is two halves.
The top is the **status block** — the SSID and its strength on wifi, then ↓/↑ throughput,
the interface IP, the public IP and the MAC — which is the hover panel this module used to
have, moved in whole. `NetworkPill` still works all of it out and the menu only draws it,
the split `PiaMenu` and `TailscaleMenu` use; the title is the *active interface's* name
(`eth0`, `wlan0`), which the one-glyph pill has no room to say.

Below that is the network list: deduplicated per SSID, strongest first, capped at 8, each
with a four-bar signal meter, the strength as a percentage, a lock for secured networks
and a "saved" marker for known ones.
Left-click a row to connect (`connect()`, or `connectWithPsk()` behind an inline
password field for a secured network never joined before), right-click a saved row to
`forget()` it. The header toggles `Networking.wifiEnabled`, and an "Open nmtui…" footer
keeps the old escape hatch.

**Scanning is opt-in, behind the Scan button**, exactly as `BluetoothMenu`'s discovery is.
It used to be a `Binding` on the device's `scannerEnabled` tied to `open` alone, so every
glance at "what am I connected to" powered up a scan — and the list re-sorted itself by
signal under the pointer while you were aiming at a row. `scanRequested` now gates that
`Binding` alongside `open` and is cleared on close, so the next opening starts quiet
rather than silently resuming. The button's label reads the device's own `scannerEnabled`,
not the request, so a scan NetworkManager refused cannot leave it claiming to run, and the
"Networks" header carrying it is visible whenever the radio is on rather than only when
the list is populated — gating it on the list would hide the only control that fills it.

**The list really is empty until the button is pressed, and that must not be "fixed" by
scanning a little bit anyway.** `NetworkDevice.networks` is populated **only while
`scannerEnabled` is true** — verified on this machine: 0 with the scanner off while
NetworkManager itself was holding 41 access points (`nmcli device wifi list --rescan no`),
10 within 1.5 s of enabling it, 0 again the moment it was disabled. There is no cached
list to fall back on, and the empty state says "No networks yet — press Scan" rather than
the old unconditional "Scanning…", which would now be a lie.

That gating is also why the status block's SSID and signal do **not** come from
`networks` any more — see `NetworkPill` below.

The signal meter is drawn with rectangles rather than a nerd font glyph — no private-use
codepoint to get wrong, and it scales with the strength value (which is 0..1, not 0-100).
The percentage beside it is the same number the status block shows, on the same
green/yellow/red thresholds, so the two readouts of one value cannot disagree; four bars
cannot separate two networks that both light three of them. It sits in a fixed
right-aligned column so the lock and "saved" markers land at the same x on every row.

`PowerPill.qml` is the rightmost module: a power button whose **left**-click opens
`PowerMenu.qml` (Lock, Sleep, Log out, Restart, Shutdown). Left-click rather than
right-click because opening the menu is the button's only purpose. The commands mirror
the equivalent keybinds in `binds.lua` — in particular Sleep locks before suspending
(`lock.sh --suspend`), matching `SUPER+SHIFT+L`, rather than
suspending an unlocked session. The action list is a plain array at the top of
`PowerMenu.qml`, so adding or removing an entry is one line.

`PowerProfilePill.qml` is one glyph saying which power profile is in force, and
`PowerProfileMenu.qml` is its **left-click dropdown**: the three profiles as named rows
at the top, then the machine's vitals — CPU and memory use, GPU load and VRAM, root
filesystem use, CPU/GPU temperature, and power consumption — because none of those
warrant a pill of their own.

**The profiles were a cycle on the pill and the vitals were a hover panel, and each fixed
the other.** Clicking stepped saver → balanced → performance, so reaching a named profile
took up to three clicks and you had to read a glyph to know where you were; the vitals had
a panel because a panel was the only place they could go, and a panel is the one thing on
this bar you cannot click into. Turning the panel into a menu gave the picker somewhere to
live: three rows with a radio dot, one click to any of them, and the same glyph the pill
draws beside each so the bar and the menu cannot disagree. Performance is omitted entirely
where `hasPerformanceProfile` is false — a row that cannot be selected is worse than one
that is not offered, which is why the cycle skipped it too. **The cycle survives on the
right button**, the menu/shortcut split `BluetoothPill` and `NotificationPill` use: it is
still the fastest way to step the profile once you know the order.

`PowerProfiles.degradationReason` gets a line under the picker when it is not `None`
(`LapDetected`, `HighTemperature`). Without it, picking Performance on a throttled machine
looks like a click that did nothing.

`hypr/scripts/system-stats.sh` gathers everything but the CPU figure and prints one JSON
object of raw numbers (bytes, percent, millidegrees, microwatts), leaving all formatting
to the QML. It discovers sensors by **name, not index**: hwmon numbering is assigned in
probe order and changes between boots, and the DRM card index moves the same way. A
value it cannot read is omitted from the JSON rather than reported as `0`, so the menu
drops that row instead of showing a confidently wrong reading. That script runs on a
2 s timer gated on `menu.open`, with one immediate read on the way open, so an idle bar
spawns no processes — it was gated on `hovered` for the same reason.

**The GPU is the discrete card, chosen by `gpu_score()`, never the first card.** On a
machine with an iGPU beside a discrete card the iGPU enumerates first, and i915/xe expose
no load, no VRAM and no hwmon — so taking the first card silently dropped the GPU, VRAM,
GPU-temp *and* power rows at once (measured on an i915 UHD 770 + amdgpu RX 9070 XT
desktop). The rule before this was "the first card exposing VRAM or utilisation", which
the proprietary NVIDIA driver never does — on the UHD 770 + RTX 5070 Ti desktop it
picked the iGPU, read nothing, and a blind `nvidia-smi` fallback filled every row in, so
the numbers were right only because the iGPU had none of its own. Scoring now: NVIDIA,
AMD with `mem_info_vram_vendor` (amdgpu hides that attribute when it cannot name the VRAM
chips, which an APU's carve-out of system RAM never has — from the kernel source, not
verified on AMD hardware here) and an Intel card with its own hwmon (Arc) are discrete;
an AMD APU ranks below them; an Intel iGPU last. Ties go to the most VRAM. **An NVIDIA
card is read through `nvidia-smi --id=<pci bus id>`**, so a second NVIDIA card cannot
answer for it, and the sysfs path is used for everything else (amdgpu, Arc, nouveau).
**A card whose `power/runtime_status` is `suspended` is skipped**: asking amdgpu or
`nvidia-smi` for a number wakes a sleeping laptop dGPU, and a 2 s poll would then hold it
awake for as long as the menu is open. The next-best awake card is reported instead.

**The CPU and GPU rows carry the model name**, dimmed between the label and the number.
The script prints what the hardware says — `cpu_name` from `/proc/cpuinfo`, `gpu_name`
from the `nvidia-smi` query it already makes, or from `lspci -vmm` for any other card
(cached per bus id in `$XDG_RUNTIME_DIR/system-stats-pcinames.$UID`, since lspci parses
all of `pci.ids` per call; hence `pciutils` in `PACMAN_PKGS`). Trimming is display, so
it is the menu's `shortCpu()` / `shortGpu()`: `Intel(R) Core(TM) i7-14700K` →
`i7-14700K`, `GB203 [GeForce RTX 5070 Ti]` → `RTX 5070 Ti` (lspci's product is the part
in brackets). Both were checked in `qs -p` against Intel, AMD, Xeon and Core Ultra
names. One chip sold as several cards (`RX 7900 XT/7900 XTX/…`) is left whole and
elided rather than guessed at.

**CPU power comes from RAPL, and it needs the udev rule.** coretemp and k10temp report
temperature only; package power on Intel and AMD Zen is the `intel-rapl:N` domains under
`/sys/class/powercap` (the name is historical — AMD's are called that too). Those are
microjoule *counters*, so `rapl_power()` differences two samples: the previous one is kept
in `$XDG_RUNTIME_DIR/system-stats-rapl.$UID`, and with no usable one (first run, or older
than 10 s because the menu was shut) the script takes a 0.25 s sample of its own — which
is why the first read on opening takes ~290 ms and the 2 s polls ~40 ms. The counter wraps
at `max_energy_range_uj` (~262 kJ on this CPU, about an hour under load) and the delta
adds the range back. **`energy_uj` is root-only by default** (CVE-2020-8694, "Platypus":
fine-grained energy is a side channel), so `udev/70-rapl-energy.rules` re-opens it **to
`wheel`**, package domains only, and `deploy_configs` re-triggers `powercap` so it applies
without a reboot. A user not in `wheel` simply gets no CPU power row. The menu shows
`CPU power` and `GPU power` beside their temperatures; `Power` is still the battery's
whole-system draw when discharging, else their sum.

**The pill samples and the menu draws, and the formatters cross that line as
functions.** `humanBytes`, `usage`, `loadColor`, `tempColor`, `temp` and `watts` are
passed into the menu as `property var`s rather than copied into it: they encode this
module's idea of what counts as hot and what counts as loaded, and two copies of a
threshold drift apart. Verified that a QML method bound into another object's `var`
property stays callable and still resolves its own scope — `usage` calls `humanBytes`
unqualified and gets the pill's.

CPU utilisation is the exception, because `/proc/stat` counts jiffies since boot and so
only yields a percentage as a **delta between two samples** — there is nothing to read
once. It is sampled in the QML with `FileView` (the `NetworkPill` throughput pattern: no
process, so it can run continuously) and differenced, which is also what lets the menu
open with a real number instead of a row that appears two seconds later. It is the reason
the sampling could not simply move into the menu with the rows: a delta needs two reads,
and a menu that is shut most of the time cannot take them. Two traps: a
`reload()` hands back the *previous* contents once at startup, so a zero total-delta must
be skipped rather than divided by, and `idle` is fields 4+5 (idle **and** iowait).

`BluetoothMenu.qml` is the **left**-click dropdown on the bluetooth module, built to match
`WifiMenu`: paired devices first (click to connect/disconnect, right-click to forget),
then a "Nearby" section of discovered devices (click to pair). The header toggles the
adapter, and "Open blueman…" remains as the escape hatch.

**Discovery is opt-in, behind the Scan button** in the "Nearby" header row. It used to
start the instant the menu opened — so every glance at the paired list powered up the
radio, and the Nearby list churned under the pointer while you were aiming at a paired
device. `scanRequested` now gates the `Binding` on the adapter's `discovering` alongside
`open`, and is cleared when the menu closes so the next opening starts quiet rather than
silently resuming. Two details: that "Nearby" row is visible whenever the adapter is on
rather than only when devices have been found — gating it on the list, as the old label
was, would hide the only control that can populate it — and the button's label reads the
adapter's own `discovering`, not `scanRequested`, so a scan the adapter refused cannot
leave the button claiming to be running. The header's separate "scanning" indicator went
with it; two words for one state in a panel this small is noise.

**Right-click on the pill toggles the adapter** without opening anything. The menu
header's own toggle stays as the discoverable way to do it; the right-click is the
shortcut for when you already know.

**Every pill that owns a menu opens it on the primary button** —
`AudioPill`, `BluetoothPill`, `NetworkPill`, `NotificationPill`, `PowerPill`,
`ClockPill`, `TailscalePill`, `PiaPill`, `PowerProfilePill` and
`UpdatePill` all do, and
the media module's
cover art does too. Audio,
bluetooth and notifications bind the right button as well (mute, adapter, DND), and so do
updates (force a re-check, which is what the left button did before there was a menu) and
power-profile (cycle it, likewise); `NetworkPill`'s is unbound, since the wifi radio toggle
already sits in `WifiMenu`'s header and nothing else on the network module wants a
shortcut, and **`ClockPill`, `TailscalePill` and `PiaPill` bind no second button at
all** — the weather pill's right-click forced a re-fetch, `tailscale file get` was
tailscale's and PIA's started its daemon; all three are controls inside a menu now, the
way the calendar took the clock's old double-click into its own footer.

**Nothing on this bar opens a panel on hover any more except `RecorderPill`.** The
calendar and the forecast were hover panels and are dropdowns now, for one reason: a
hover panel is dismissed only by moving the pointer, so it cannot answer Escape and
cannot be closed by clicking past it. Every dropdown dismisses on a click anywhere
outside via the `HyprlandFocusGrab` in `MenuPopup` (`windows: [root, barWindow]`,
`active: root.open`, `onCleared: dismissed()`). A layer-shell popup receives no event
for an outside click on its own, so without the grab the only way to close the menu was
to right-click the module again. The grab coexists with `WifiMenu`'s `grabFocus`, which
the password field needs for keyboard input — verified that revealing the field does not
clear the grab and dismiss the menu.

Devices whose name is a bare MAC are filtered out — they are BLE beacons and there are
usually a dozen of them. The row glyph is picked from the device's freedesktop `icon`
(`input-gaming` → gamepad, `audio-*` → headphones, `phone` → phone), falling back to the
bluetooth glyph.

`AudioMenu.qml` is the **left**-click dropdown on the audio module, built to match
`BluetoothMenu`. Outputs carry a **switch**, inputs a **radio button**, and the
difference is the whole design: more than one output can be switched on at once, because
the switches *are* the `SUPER+O` rotation, while there is only ever one default input.
Clicking an output row is separate from its switch — the row makes that output the
default right now, the switch decides whether `SUPER+O` will ever land on it. pavucontrol
is the footer, where blueman's is in `BluetoothMenu`.

**The `Output` and `Input` headers each carry a `VolumeSlider` and the percentage it
sets** — the default sink's level and the default source's, the same two numbers the
pill draws and the `XF86Audio*` keys move. There is one slider per *section*, not one per
row: a row names an output, and a slider on a row that is not the default would be
offering to set the level of something nothing is playing through. The sink's readout
moved down out of the `Audio` header to get there, so the level is rendered once rather
than twice; it is still the click target that mutes, as it was up there.

`VolumeSlider.qml` is drawn by hand — a track, a fill and a handle — like the switch and
the radio button beside it. Nothing in this bar imports `QtQuick.Controls`, and a styled
`Slider` would be more machinery than three rectangles. Three things in it:

- **It writes the `PwNodeAudio` directly**, the object `AudioPill`'s wheel already sets,
  so there is no state of its own to fall out of step with the node.
- **The handle's travel is `width - handleSize`, and the track is inset by half a handle
  at each end**, so the fill's right edge and the handle's centre are the same x at every
  value. Verified at both ends and the middle: `x` at the left inset gives exactly 0, the
  midpoint 0.5, the right inset 1, and out-of-range x clamps rather than overshooting.
- **A drag unmutes**, the way `AudioPill`'s wheel does. A slider that moves and makes no
  sound reads as a broken slider, and the percentage beside it is the mute toggle for
  when muting was what was wanted. Its wheel is the same 1% a notch the pill and the
  volume keys use.

`AudioService.qml` is a `pragma Singleton` owning the rotation, the icon choices and the
file both are persisted to. It is a singleton for the reason `NotificationService` and
`RecorderService` are: there is one `Bar` — and so one `AudioPill` and one `AudioMenu` —
per monitor, they all have to agree, and only one of them may write the file.

**The state file is `~/.cache/quickshell-audio.json`, and it has a second reader**, and in
KDE Plasma a second writer: `KDEplasma_Setup/audio-outputs.sh`, a checklist that runs only
while the bar is not.
`hypr/scripts/audio-output-toggle.sh` is still what `SUPER+O` runs and still what performs
the cycle; the bar only decides what is in it. That split is deliberate — the script keeps
working with the bar down, it is already where the machine's sink roles are written, and
the cycle then exists once rather than in both places. Its shape:

```
{ "outputs": [ { "name": …, "description": …, "enabled": true, "icon": … }, … ] }
```

**`icon` is why there is nothing machine-specific left in `audio-output-toggle.sh`.** That
script used to declare `BUILT_IN_SINK` / `HEADPHONE_SINK` / `SPEAKER_SINK` /
`BLUETOOTH_SINK` and `AudioService` used to `grep` two of them out of it, because a sink's
role cannot be inferred from its name — on this machine the headphones are the PCI analog
jack and the speakers are USB, and other machines invert that. The answer therefore had to
be edited into a shell script, could only be one of two roles, and needed four `PRESERVE`
entries to survive a deploy. It is a click in the menu now: the glyph on each output row
is a button that drops a palette of seven icons underneath it (`AudioService.iconChoices` —
volume, speakers, headphones, earbuds, bluetooth, display, TV), and the choice is remembered with
everything else about that sink. The palette is laid out inline rather than as a popup —
a second layer-shell surface over a menu that already holds the keyboard is a lot of
machinery for six glyphs.

`volume` is the default and the only choice that is not a fixed glyph: it means "not
chosen", and `AudioPill` draws the volume ramp for it exactly as it always has. Any other
choice is a fixed glyph, because an output you have named is better identified than
measured. An unset icon is left **out** of the file rather than written as its inferred
value, so the inference can improve later without machines being pinned to whatever it
said on the day their record was created.

`defaultIconKey` infers only what a name can actually settle — `bluez` → bluetooth,
`hdmi`/`displayport` → display, everything else → volume. Headphones-versus-speakers is
deliberately not guessed; that is the distinction the picker exists for.

**The OSD gets the same icon.** `audio-output-toggle.sh` reads the chosen key back out and
sends `-i audio-<key>-symbolic`, which `NotificationToasts.qml` matches to pick its glyph
(Qt never renders the SVG behind an icon *name* — see **OSDs are not messages**). Without
that the popup naming the new output would disagree with the pill showing it.

**The shell side of that inference lives in `hypr/scripts/audio-lib.sh`**, sourced by
`audio-output-toggle.sh` and `volume-notify.sh` — `icon_key` (the record lookup plus the
same fallback `defaultIconKey` makes), `icon_name` (the volume ladder and the mute case),
and `get_volume`/`get_mute`/`get_default_sink`. It exists because the two scripts had
each carried their own copy and **the copies had already drifted**: both checked `hdmi`
and neither checked `displayport`, so a DisplayPort sink drew the display glyph on the
pill and a volume glyph in the OSD beside it — the exact disagreement passing the icon
name through exists to prevent. Two copies of one inference is one too many; the third is
in QML and cannot be helped, so one shell copy is the floor. A change to
`AudioService.defaultIconKey` is a change to `icon_key`, and the comment above it says so.

Four things follow from how that file is read:

- **A sink with no record counts as enabled.** A machine that has never opened the menu
  still cycles everything, and a sink plugged in for the first time joins the rotation
  rather than being silently skipped — the opposite default would make a new headset look
  broken.
- **Records outlive the sink, but the menu does not list them.** A record is kept for a
  device that is not plugged in, with the description and the switch it had, which is what
  lets an unplugged headset come back into the rotation exactly as it was left. It is
  *not* drawn: `AudioService.outputs` is the present sinks alone, because a switch on an
  absent output controls nothing — `audio-output-toggle.sh` cycles what `pactl` currently
  lists, so `SUPER+O` can never land on it, and a row that cannot be made the default and
  cannot change the cycle is a control with no effect. `records` is therefore the memory
  and `outputs` is the menu, deliberately not the same list. The `unplugged` rows and the
  right-click `forget()` that went with them are gone; nothing prunes the file now, which
  is the accepted cost — a name and a boolean per output this machine has ever seen.
- **Every output switched off falls back to cycling all of them.** That is a state the
  menu can reach, and a dead `SUPER+O` is a worse answer than ignoring the filter once.
- Sinks are sorted by **node id**, which is the number `pactl` prints as the sink index —
  so the menu lists outputs top-to-bottom in exactly the order the script cycles them.

**A sink name is unique in this menu but not in PipeWire, so both readers of that file
deduplicate by name.** Unplugging and replugging a monitor while the session runs leaves
WirePlumber's old HDMI sink node behind beside the new one — verified after two hotplugs:
three nodes (ids 54, 107, 108) with the same `node.name`, the same device and the same
`api.alsa.path`, every one of them reported by `pactl list short sinks` and by
`Pipewire.nodes`. They are the same ALSA pcm, so the extras are ghosts. `AudioService`'s
`uniqueByName()` keeps the first (lowest node id, so the menu's order does not shuffle as
ghosts come and go) and everything downstream is keyed by name already, which is why that
one filter is the whole fix on the bar side. In `audio-output-toggle.sh` the duplicates
were worse than cosmetic: `present_sinks` fed the cycle two adjacent copies of one name,
so `SUPER+O` stepped from the first to the second, set the default to the name it already
had, and stayed on that output for ever — hence the `awk '!seen[$0]++'` there. Neither
side tries to make the ghosts go away; `systemctl --user restart wireplumber` is what
clears them, and nothing here should need that to be right.

**Four identical HDMI outputs is a different problem, and it is not fixed here.** The
ghosts above share a `node.name` and `uniqueByName()` collapses them. A GPU's HDMI audio
codec instead exposes a pin per connector the chip *could* drive — four on this machine —
and ALSA ships a UCM profile (`HiFi`) declaring a PCM for every one of them, so
WirePlumber creates four **differently named** sinks
(`…HiFi__HDMI1__sink` … `HDMI4`). Nothing in the bar can dedupe those, and they show up
in pavucontrol too, which is the tell that it is not a bar problem.

PipeWire already knows which one is real — with one monitor connected
`pactl list cards` reports `HDMI1 … pcm=3, available` and HDMI2/3/4 `not available`, and
the kernel agrees (`/proc/asound/card0/eld#0.0` has `monitor_present 1` and names the
display, `eld#0.1`–`0.3` have `monitor_present 0`). The UCM profile is what ignores all
of it: its PCMs are static.

So the fix is one WirePlumber drop-in, `wireplumber/wireplumber.conf.d/50-hdmi-single-sink.conf`
(hence `wireplumber` in `CONFIGS`), setting `api.alsa.use-ucm = false` for that card. That
hands it back to ACP, the classic profile set, which exposes **one** sink on
`output:hdmi-stereo` and switches its active port from exactly the availability above —
the sink even picks up the monitor's ELD name (`… Digital Stereo (HDMI) [27E3QKS]`).
Verified: four sinks before, one after, with the built-in analog card left on its own UCM
profile untouched and the HDMI path confirmed to still open (a silent `pw-cat` took the
sink to `RUNNING`).

Two things that make that rule work, both of which cost a wrong attempt first:

- **It matches on `device.product.name`, not `alsa.mixer_name`.** The mixer name is the
  better discriminator on paper — `ATI R6xx HDMI` against the analog card's
  `Realtek ALC257` — but `monitor.alsa.rules` runs when the device is created from
  **udev** properties, and the mixer name is not known until the card has been opened.
  A rule matching it is silently a no-op: the sinks stayed at four and
  `api.alsa.use-ucm` never appeared on the device at all, which is how to tell a rule
  that did not match from one that did not work.
- **It must not match by card or PCI path.** Both cards here are called
  `HD-Audio Generic` and `device.name` carries the slot
  (`alsa_card.pci-0000_07_00.1`) — a value true of one machine, which is what **Nothing
  is machine-specific any more** exists to keep out of a committed file. The pattern
  `~.*HDMI.*` over the product name picks out AMD's GPU HDMI audio and cannot reach an
  analog card; on a machine with no such device it matches nothing and does nothing.
  **It does not match NVIDIA's, and does not need to.** The RTX 5070 Ti's audio function
  is `GB203 High Definition Audio Controller`, and the device carries no
  `api.alsa.use-ucm` (checked with `pw-dump`, 2026-11-24). That card already comes up on
  ACP, as one `hdmi-stereo` sink. Intel's has not been checked.

`reload_session` restarts wireplumber for the same reason it restarts the bar and
hypridle: the `.conf.d` is read once at startup, so without it a changed rule waits for
the next login and the deploy looks like it did nothing. **It restarts it before the
bar, and that order is load-bearing** — see `reload_session()` under **install.sh
conventions**. The stale `records` the old four sinks left in
`~/.cache/quickshell-audio.json` are inert — `records` is the memory and `outputs` is
the menu, and only present sinks are drawn.

Three traps in the service:

- **Nothing may be saved before the file has been read.** Sinks arrive one at a time as
  PipeWire enumerates them at startup, so the first `onSinksChanged` fires long before
  `onLoaded` — saving there would clobber the saved rotation with defaults. Hence the
  `loaded` flag, set from `onLoaded` **and `onLoadFailed`**: no file yet is the normal
  case on a new machine, and if that path does not unblock saving, saving never starts.
- The save is behind an 800 ms timer for the same reason: a node's description lands after
  the node itself, so a save per change is a burst of writes ending in the only complete
  one.
- **The bar saves from memory, not by merging with the file.** So a second instance left
  running — easy to produce while testing, since `reload_session` is the only thing that
  reliably kills the old one first — will happily write its own stale `records` back over
  an edit made outside it, which would read as a switch turning itself off. There is one
  bar per session in normal use, so this is a note on how to test the file safely (edit it
  only while no bar is running), not a bug to fix.

Note QML rejects a second handler for the same signal on the same object, which is worth
remembering here: `onSinksChanged` is the one place both the debounced save and anything
else reacting to a sink appearing have to live.

`PiaPill.qml` specialises `ScriptPill`: `pia.sh` drives the state, and `PiaMenu.qml` is
its **left-click dropdown**. The pill runs everything and holds the answers; the menu
draws them and signals back, the split `TailscaleMenu` uses.

`PiaMenu`'s first row is the **`piavpn.service` daemon**, from `pia.sh --service`
(`systemctl is-active`, whose non-zero exit for anything but "active" is not a failure —
the word it prints is the answer). It is worth a row because `piactl` talks to that
daemon: with it stopped every `piactl get` fails, `pia.sh --status` can only report
`error`, and the pill sits at its disconnected mark with nothing saying why. **When it is
down, that row and a `Start service` button of its own are the whole menu** — every row
below reads `piactl` and would be showing blanks. That button is separate from the
header's `Connect`/`Disconnect`, which is dimmed and inert rather than replaced by it:
the two are not alternatives (starting the daemon is what makes connecting possible), and
a button that changes what it does under the pointer is worse than one that is visibly
unavailable. The unit name lives in `pia.sh`, not the QML, beside the
`piactl` path discovery.

**Starting it opens a terminal.** Starting a system unit needs a password, and when this
was written the session ran **no polkit agent**, so `systemctl start piavpn.service` from
the bar failed with "interactive authentication required" and a click did nothing
visible. So `pia.sh --start-service` runs `sudo systemctl start` inside a
`kitty --class pia-start`, where the prompt can be answered; it holds the window open on
failure so the error is readable, and `rules.lua` floats that class small and centred
rather than tiling a full-size terminal for one line of input. **`hyprpolkitagent` now
runs** (see **The polkit agent**), so a plain `systemctl start` from the bar would get a
password dialog instead. The terminal has not been replaced. The button is offered
only once a poll has actually reported the daemon down — never while it is up, and never
before the first poll — so the offer is not a guess. It was the pill's right-click, where
the same rule was enforced by leaving `rightClickCommand` empty.

**The rest of the menu is `Connect`/`Disconnect` and a shortlist of regions.** Both were
gestures on the pill: connect was a double-click, and a region could not be picked from
the bar at all. Four things to know:

- **`piactl` cannot bring up a tunnel by itself.** `piactl connect` fails outright unless
  the PIA GUI client is running or background mode is on (`piactl background enable`) —
  it says so in `piactl --help`. A menu button that silently does nothing is the worst
  version of that, so `pia.sh` reports every `connect`/`disconnect`/`set region` failure
  through `notify-send`, with that precondition attached to a failed connect. The bar owns
  `org.freedesktop.Notifications`, so the failure pops as a toast and stays in the centre.
  It sends **no `-i`**, for the reason `BatteryWatcher` sends none — see **Low-battery
  warnings**.
- **The transitional state is real, not a local flag.** `pia.sh --status` reports
  `connecting` and `disconnecting` itself, so unlike `TailscaleMenu`'s `toggling` there is
  nothing to hold and nothing to expire. What the pill does add is `act()`: every menu
  action runs `pia.sh` and then starts *two* polls, because `ScriptPill.pollFast()` only
  re-runs `--status` while the region and the IPs come from separate processes — and those
  are exactly the rows a region change moves.
- **Only `--status` and the service check poll while the menu is shut.** The region, both
  IPs and the protocol appear nowhere on the pill, and `pia-region.sh` is a curl against
  PIA's server list plus a python match, so `refreshDetails()`'s 20 s timer is gated on
  `piaMenu.open` — the rule `PowerProfilePill` already follows for `system-stats.sh`, with
  the same immediate read in `openMenu()` so the menu opens on fresh numbers. Measured
  over 25 s of an idle bar before that gate, this module was the largest single source of
  process churn in the session: nine `pia.sh --status`, four `piactl get` and one
  `pia-region.sh`, every one of the last five updating a row nobody could see.
  `refreshService()` is what stays unconditional, because `serviceAbsent` blanks the label
  and `Pill` hides a module with no label — so it decides whether the module is in the bar
  at all. Two minutes is enough for it: the question it really asks is "is PIA installed",
  and the two moments the daemon's own state can change (`startService()`, `act()`) each
  drive their own burst. **Once it says `absent`, the `--status` poll stops too.**
  `command` is bound to `serviceAbsent ? "" : …`, and `ScriptPill`'s timer runs only while
  `command` is non-empty. Without that gate, a machine with no PIA started a `bash -lc`
  login shell every 3 s per `Bar` to feed a module that was already hidden. The
  two-minute service check is what brings the poll back if PIA is installed mid-session.
  `TailscalePill` is gated the same way: `tailscale.sh --installed` prints `present` or
  `absent` every two minutes, and `command` is empty while it says `absent`.
- **Picking a region connects.** `piactl connect` doubles as "reconnect to apply new
  settings" (`piactl --help`), so `--set-region` runs it either way: to apply the change
  when connected, and because choosing a place to connect to means you want to be there
  when not.
- **The region row shows a radio dot, not a checkmark**, and `auto` is pinned above the
  rest — it is the only entry that is not a place, and letting it fall off a
  most-recently-used list would take away the way back to letting PIA choose.

`PiaService.qml` is the `pragma Singleton` behind that shortlist, for the reason
`AudioService` is one: one `Bar` per monitor means one `PiaPill` and one `PiaMenu` each,
they have to agree, and only one may write `~/.cache/quickshell-pia.json`.

**The shortlist is what you have used, not a committed list of places.** PIA publishes 190
regions and the useful five are a property of the *person* — precisely the kind of value
this repo does not put in a config line (see **Nothing is machine-specific any more**).
So picking a region records it, and the menu offers the five most recent under `auto`.
`seedRegions` is a five-entry array that only fills the gap before you have five of your
own, so a fresh machine gets a usable list on day one rather than a lone `auto` with
nothing under it; each real pick pushes a seed out. Twice the shortlist is retained, so a
region that scrolls off comes back to the top when it is chosen in the PIA client instead
of being forgotten. The full picker is that client, in the menu's footer — this is a
shortcut, deliberately not a replacement.

Two details in there:

- **Region ids are formatted, not looked up.** `piactl` prints `us-salt-lake-city` and
  PIA's own name for it is "US Salt Lake City", so `regionName()` upper-cases a leading
  two-letter token and title-cases the rest. The published server list
  (`~/.cache/pia-serverlist.json`, which `pia-region.sh` already fetches) does carry real
  names, but **its ids only agree with `piactl`'s for about three quarters of the
  regions** (verified: 149 of 189 match on the `dns` prefix, 57 on a naive `_`→`-`), so
  joining the two would leave a quarter of the menu unnamed.
- **`knownRegions` drops anything with a space in it.** That is not pedantry: an older
  deployed `pia.sh` that has never heard of `--regions` prints its usage line on *stdout*,
  which becomes a one-entry region list that filters the entire shortlist away. Verified —
  it is exactly what the first headless run of `PiaService` did against the live
  `~/.config` copy. An empty answer (daemon down) keeps the last good list rather than
  emptying the menu.

`pia.sh` grew `--connect`, `--disconnect`, `--regions`, `--set-region <id>` and
`--open-client` for all of this. `--open-client` launches the GUI the way the shipped
`/usr/share/applications/piavpn.desktop` does — `XDG_SESSION_TYPE=X11`, from
`/opt/piavpn/bin` — because the client is a Qt app that expects X11 and runs under
XWayland; dropping that env is how it fails to start with nothing on screen to say why.
`--regions` prints raw ids and leaves the formatting to the QML, like `system-stats.sh`
and `weather-forecast.sh`.

**Neither PIA nor Tailscale is installed by `install.sh` any more, and both modules hide
themselves when their tool is absent.** This matters because "not installed" and
"installed but stopped" look identical from the outside: `systemctl is-active` prints
`inactive` for a unit that does not exist (verified — it prints `inactive` and exits 4),
and `tailscale status` fails the same way whether the daemon is down or the binary is
missing. Left alone, a machine that declined both prompts would carry a permanently
white tailscale mark and a `PIA` whose menu offered to start a unit that is not there
— a button that asks for a password and then fails. So `pia.sh --service` checks
`systemctl cat` first and prints its own word, **`absent`**, which blanks `PiaPill`'s
label and so takes the module out of the bar — menu and all; `--start-service` refuses
the same way rather than prompting, for the machine where it is reached some other way.
For tailscale the check is `tailscale.sh --installed`, which prints **`absent`** when
`command -v tailscale` fails. `TailscalePill` then drops `hasContent` (the logo is drawn,
not labelled, so an empty label is not what hides it — see below) and stops its `--status`
poll. Both are gated on `absent` rather than only on the poll's output. Once the poll
stops, `rawAlt` keeps its last value, so tailscale removed mid-session would otherwise
leave the module up, and a stale `connected` would keep the peer poll running.
`--status` still prints **nothing** without tailscale, as a second line of defence.
Neither script uninstalls or installs anything — they only decline to claim a state they
cannot see.
`piactl get region` reports the *selected* region, which is usually `auto` and so says
nothing about where you landed. `hypr/scripts/pia-region.sh` resolves the real one by
matching the exit IP against PIA's own published server list (first party, no
geolocation service), cached in `~/.cache/pia-serverlist.json` and refreshed weekly, so
the Region row reads e.g. `US Seattle  (auto)`. It prints nothing rather than guessing:
a /24 is shared by more than one region about a quarter of the time and a few of those
span countries (`82.139.195.0/24` is both Algeria and Egypt), so an exact IP match wins
and an ambiguous subnet is reported as unknown. `vpnip`/`pubip` rows are dropped when
piactl returns `Unknown`. Disconnected shows "Not connected" in red plus the real
public IP.

`TailscalePill.qml` specialises `ScriptPill` the same way, and reads its peer list from
`tailscale status --json` directly rather than from the script's tooltip, which wraps
hostnames in pango markup and joins them with carriage returns.

`TailscaleMenu.qml` is its **left-click dropdown**: Status, the exit node if one is
routing, the peer list, a `Connect`/`Disconnect` button in the header and the
`tailscale file get` footer. That menu is the module's only gesture — the pill sets
none of `ScriptPill`'s three command properties, so the right button and the double-click
both land on `run("")`. It was a `ListPopup` hover panel, and **growing a button is
what forced it to stop being one** — a hover panel is driven by `requested: root.hovered`,
so it closes as the pointer leaves the pill, which is on the way to everything inside it.
Something you click has to be a dropdown, so it dismisses like the rest: `open`,
`grabFocus`, Escape, `HyprlandFocusGrab`.

The button replaced a **double-click** on the pill. Two things followed from moving it:

- **The menu owns no state and runs no commands.** It reports `connected`/`exitNode`/
  `peers` and signals `toggleRequested()`/`getFileRequested()` back; the pill runs
  `tailscale.sh` and knows how to make the state settle. Which is why `ScriptPill` grew
  `pollFast()` — the 15×1 s burst after a toggle was inline in `onDoubleClicked`, and
  **a subclass cannot reach `fastPoll` by id**: QML ids are scoped to the file that
  declares them, so a derived component inherits the properties and none of the ids.
- **`toggling` is a state the pill has to hold**, because `tailscale up`/`down` takes
  seconds and `tailscale.sh --toggle` sleeps 5 more on top. Without it the button says
  `Connect` through the whole wait and reads as a click that did nothing. It is cleared by
  `onConnectedChanged` — the new state arriving *is* the end of the toggle — with a 20 s
  `Timer` behind it for a toggle that never lands (`tailscale up` waiting on a login),
  which would otherwise leave the button disabled for the rest of the session.

**A peer that offers itself as an exit node carries a chip on its row** — `Use exit`,
or `Stop exit` in red on the one currently routing (whose name also turns `sapphire`,
the colour of the `Exit node` row above). The two flags are different fields in
`tailscale status --json`: `ExitNodeOption` is "approved to route", `ExitNode` is "routing
for us now". The chip runs `tailscale.sh --exit-node <ip> <name>` (no ip clears it), which
is `tailscale set --exit-node=` — targeted by Tailscale IP, since a short hostname can be
ambiguous, and needing no sudo because this user is the tailscale operator
(`tailscale set --operator=$USER`, the same thing `--toggle` relies on). A failure goes
through `notify-send`, as `pia.sh`'s do. An offline exit node keeps its chip, dimmed and
inert. Unlike `toggling`, the pill's `exitNodeBusy` is cleared by the `Process` exiting —
a definite end — so it needs no guard timer; every chip reads `…` while one is in flight.

**Both are just their mark — the tailscale logo and a padlock, green when
connected and `Theme.text` when not.** They used to spell the state out in words
(`Tailscale: on | Exit-node: …`, `PIA: Connected`), which made them two of the widest
modules on the strip, saying what their menus already say in full. The colour is now
the entire readout, so `labelColor` carries the state — no `<font>` markup, and the
`altText`/`altColors`/`prefix` machinery `ScriptPill` used to compose one is gone with
it. `ScriptPill` now only polls and parses, exposing `rawText`/`rawAlt` for the subclass
to draw.

**PIA's mark is a padlock from the nerd font, and its own artwork could not be used.**
The package ships exactly one image — `/usr/share/pixmaps/piavpn.png`, a 256px
full-colour raster of their padlock mascot, face and all — and the connected/disconnected
variants the client shows in a tray are inside its Qt resource bundle, not on disk. So the
shipped file is the wrong thing twice: one image where two states are wanted, and
multicolour, which is the trap `AudioPill` already hit with emoji — it would ignore
`labelColor` and be the only coloured thing on the bar. The mark is Material Design's
`md-lock` / `md-lock-open` / `md-lock-outline` instead (U+F033E / U+F033F / U+F0341,
so surrogate pairs), which is the shape PIA's logo already is, in the family every other
module draws from. **The state is the shackle as well as the colour**: closed and green
connected, open and `Theme.text` not, outlined and yellow in between. That yellow
*connecting* state was dropped when the module became one colour-coded mark, on the
grounds that the hover panel named the transitional state in words — that panel is a menu
now, and a menu you have not opened says nothing, so the third colour came back with a
glyph of its own.

**Tailscale's mark is drawn, not written.** Nerd Fonts ships no tailscale glyph and
nothing on the system installs the artwork, so `TailscalePill` lays out the 3x3 dot grid
from tailscale's own favicon as a `Grid` of nine circular `Rectangle`s: the middle row
plus the dot below it — the "t" — at full opacity, the other five behind it at 0.4, both
taking `labelColor` so the module is still one colour saying one thing. The favicon's
dots are radius 3 on a 9 pitch, a gap of half a dot; keep that ratio if the size changes
or the grid stops reading as the logo and starts reading as a keypad.

That is what the two hooks on `Pill` are for. A pill sizes and shows itself from its
label, which a module drawing its own content has none of, so `Pill.contentWidth`
(default -1, meaning "measure the text") and `Pill.hasContent` (default
`label.length > 0`) let one override each. Without `hasContent` the module would be
permanently hidden rather than merely blank, which is the same failure an empty label
produces and much harder to read as a cause.

**The visibility hook is `hasContent`, not `active`** — `NetworkPill` already uses
`active` for its own active device, and one object carrying two unrelated `active`s is a
trap waiting for whoever edits it next. The shadowing itself is harmless (verified: a
derived property of the same name does *not* capture the base's `visible: hasContent`
binding, which resolves against `Pill`'s own), so this is about the reader, not a bug.

The palette in `Theme.qml` is still stored as **strings** rather than `color` values —
QML converts on assignment, and `ScriptPill.altColors` was not the only thing that
interpolated one into markup (`ForecastCard`'s high/low and `SunTrack`'s labels still do).

Twelve things to know before editing the QML:

- **Nerd font icons must be written as `\uXXXX` escapes.** The glyphs are private-use
  codepoints; pasting them literally silently produces empty strings, which makes the
  pill vanish (`Pill` hides itself when its label is empty). Take codepoints from an
  existing module or from `git show 45cf455^:Hyprland_Setup/waybar/config`, rather than
  retyping the character.
- **Quickshell services are lazy.** `Hyprland.workspaces`, `Networking.devices` and
  `Bluetooth.devices` stay empty until something actually binds to them; the modules
  hold a property referencing the service for this reason. Pipewire additionally needs
  `PwObjectTracker` for live volume/mute updates.
- **`NetworkPill` is one glyph and no text**: the ethernet port or the wifi arcs when
  something is up, the same two struck through when nothing is — which of those two the
  disconnected state draws comes from `wifiCapable`, i.e. whether the machine has a wifi
  device at all, connected or not (verified: `wlan0` stays in `Networking.devices` while
  it is down, so nothing has to ask NetworkManager separately). All four are Material
  Design Icons, the family `AudioPill` draws from and the one that has a slashed
  counterpart for each state, so the shape says which medium and the slash says whether
  it is up while `labelColor` still reddens the whole thing when nothing is connected.
  The SSID, signal, IP and rates it used to spell out are all in `WifiMenu`'s status
  block, which is where you go for a number.
- **`NetworkNode.signalStrength` is 0..1, not 0-100** (verified against a live scan:
  0.92, 0.45). The old bar label appended a `%` to it directly and would have read
  "0.92%" — it never showed, because this machine is wired and the wifi branch never
  ran. `WifiMenu`'s meter had it right all along.
- **A `NetworkDevice` has `networks`, not a `network`, and `networks` is empty unless
  something is scanning.** There is no property naming the network it is joined to (its
  whole surface is `type`, `name`, `networks`, `address`,
  `connected`, `state`, `nmManaged`, `autoconnect`; verified in
  `/usr/lib/qt6/qml/Quickshell/Networking/quickshell-network.qmltypes`), and
  `signalStrength` is on `WifiNetwork`, a member of that list, not on the device — so the
  obvious answer is `active.networks.values.filter(n => n.connected)[0]`, which is what
  `NetworkPill.activeNetwork` was. Reading the `.network` that does not exist is not an
  error in QML, just `undefined`, so the panel silently showed its "Wi-Fi" fallback
  instead of the SSID and dropped the Signal row altogether — that much was a real bug and
  was fixed.
  **The list itself is the deeper trap**, and an earlier note here got it wrong: it said
  `networks` needs no scan to populate. It does. Measured directly — 0 entries with
  `scannerEnabled` false while NetworkManager held 41 access points, 10 entries 1.5 s
  after enabling it, 0 again on disabling. That was survivable only while `WifiMenu`
  scanned for as long as it was open; once scanning became opt-in, an `activeNetwork`
  derived from `networks` would have made the SSID and Signal rows vanish from the one
  place they are now shown.
  So `NetworkPill` reads them from **NetworkManager's own cache** instead:
  `nmcli -t -f IN-USE,SIGNAL,SSID device wifi list --rescan no`, taking the row that
  starts with `*`. `--rescan no` is what makes it a read rather than a scan. It runs on
  the same schedule as the IP lookup — on an active-device change, when the menu opens,
  and on the 30 s backstop. Note nmcli's signal is **0-100** where quickshell's is 0..1,
  hence the divide, and that `-t` escapes a colon inside a value as `\:` — the parse is
  `splitEscaped()`, not a regex, for the reason in the next bullet.
- **`NetworkDevice.address` is the MAC, not the IP** — no IP is exposed anywhere on the
  device, so `NetworkPill` shells out to `ip -4 -br addr` when the active device changes.
  Networking exposes no byte counters either, so the status block's up/down rates come
  from `/sys/class/net/<iface>/statistics/{rx,tx}_bytes`, sampled once a second with
  `FileView` (no process spawn) and differenced. The baseline resets on an interface
  change so the first sample cannot report a bogus spike.
- **The public IP is fetched when the menu opens, never polled.** It is the one row that
  has to be asked of somebody else's server, and the menu is its only consumer, so
  `refreshPublicIp()` hangs off `onClicked` — it hung off `onHoveredChanged` until the
  panel it fed became a menu, which is the same move `PowerProfilePill`'s stats made.
  `hypr/scripts/public-ip.sh` caches for ten minutes, so a run of openings is a `cat`
  apiece, and prints **nothing** rather than guessing — an empty answer means "ask again
  later", so the module keeps its last good reading. Three details in that script:
  it tries two providers (icanhazip, then ipify) because either can be down; it checks
  the *shape* of the answer rather than curl's exit status, since a captive portal
  answers every request successfully with a login page; and it prints a stale cache when
  the network is down but **not** under `--force`. `--force` is only ever asked because
  the link changed, which makes the cached address the one answer that is certainly
  wrong — `onActiveChanged` clears `publicIp` and re-arms `publicIpStale` for exactly
  that reason.
- `AudioPill` draws the icon the audio menu has for the current sink (`AudioService`,
  above), falling back to the volume ramp for the default `volume` choice. It used to
  `grep` a role map out of `hypr/scripts/audio-output-toggle.sh`; nothing is inferred or
  read from a script here any more. It has no hover panel — the menu it opens says all of
  that, with controls (see above); its `PwObjectTracker` now holds only the default sink,
  whose volume and mute the label itself reads. Its glyphs
  are Material Design Icons from the nerd font (volume off/low/medium/high, mute,
  headphones, bluetooth-audio) — **not** the speaker/headphone emoji it used to draw. A
  real emoji codepoint is served by the colour emoji font, which ignores `labelColor` and
  renders a glossy multicolour blob beside the flat monochrome glyphs of every other
  module.
  **Left-click opens `AudioMenu`, right-click mutes** — the same menu/shortcut split
  `BluetoothPill` uses. The left button has been all three: switching sinks (before
  `SUPER+O` got the OSD that names the new output), then mute, now the menu. Mute is set
  straight on the node (`audio.muted = !audio.muted`), the way `onScrolled` already sets
  volume, rather than shelling out to `volume-notify.sh mute`: no process, and no OSD,
  because the glyph you just clicked is already the feedback. Scroll is still volume —
  **1% a notch, matching what the `XF86AudioRaise/LowerVolume` keys do** through
  `volume-notify.sh` (`wpctl set-volume … 1%+`), so a wheel notch and a key press are the
  same step; it was
  5%, which made the wheel a coarser control than the keyboard for no reason.
  pavucontrol moved off the right-click into the menu's footer, beside blueman's.
- **`ScriptPill` must escape control characters before `JSON.parse`.** `tailscale.sh`
  joins its peer list with raw carriage returns, which are illegal inside a JSON string;
  parsing them threw and blanked the module the instant tailscale came up. It also keeps
  the last good value on a parse error rather than clearing.
- **A derived component's signal handler does not replace the base's — both fire.**
  Verified: a `console.warn` in `ScriptPill.onRightClicked` and another in
  `PiaPill.onRightClicked` both printed. `PiaPill` used to rely on it — it set
  `rightClickCommand` for the base's handler to run and used its own only to start a poll
  timer, because running the command in both places would have opened two terminals.
  Neither subclass sets any of the three command properties now (both menus own their
  actions), so nothing depends on it today; it is written down because a base handler
  **cannot** be suppressed by redeclaring it, which is the trap the next subclass will
  hit. (`Connections` is not needed for this.)
- **QML's JS engine does not support lookbehind, and does not say so.** Verified on this
  Qt: `line.split(/(?<!\\):/)` throws nothing, matches nothing, and hands the whole line
  back as a single field — so the value parsed out of field 1 came back `NaN` and the
  symptom was an empty row, not an error. It was written to split `nmcli -t` output on
  unescaped colons; `NetworkPill.splitEscaped()` walks the string instead. Assume any
  regex feature newer than the basics needs proving in a `qs -p` scratch file before it is
  relied on.
- **Bind `visible`, don't set it from `onXChanged`.** A handler never fires for a
  property that is already true at construction, which is why `ListPopup` gates
  visibility through a bound `delayPassed` flag.

`RecorderPill.qml` is the screen recorder's indicator: hidden entirely unless a
recording is running (`Pill`'s own empty-label behaviour), then a red dot and the
elapsed time, click to stop. It does **not** blink — a pulsing dot is the convention,
but nothing else on this bar animates and a blink in the corner of the eye for the
length of a screencast is worse than a steady red. See **The screen recorder** below
for the backend.

`NotificationPill.qml` sits between `NetworkPill` and `PowerProfilePill`: a bell showing
whether notifications are muted and how many are unread, opening the notification centre
on click. The bar is the notification daemon now, so that module and the popups it shares
a service with have a section of their own — see **Notifications (quickshell)** below.

Not carried over from waybar: the clock's `{calendar}` tooltip is a plain date, and
`format-alt` click-to-cycle is not implemented.

**There is no system tray, deliberately.** `TrayPill.qml` plus `TrayMenu.qml`/
`TrayMenuItems.qml` were a StatusNotifierItem host drawing each app's own DBus menu in
the Catppuccin frame, and they were dropped again — the bar is a status readout, and the
apps that publish an icon (blueman, steam) are better reached from their own windows.
`BluetoothPill` is the bluetooth control here, not blueman's applet. All three files are
in `install.sh`'s `ORPHANS`, which is what deletes them from a machine that already had
them deployed; recoverable from commit `fdefb86` if the tray is ever wanted back.

Media: clicking either the album art or the title opens `MediaMenu.qml` — the cover at
a size worth looking at, above previous / play/pause / next, in the same
`base`-inside-`surface1` frame as `PowerMenu`/`BluetoothMenu`, dismissed by Escape or a
click outside via `HyprlandFocusGrab`. The cover is masked to a rounded square by the
same `MultiEffect` the 22px pill circle uses, and is drawn at the panel width **or at the
artwork's own resolution, whichever is smaller** — it is never upscaled. A Chromium
player publishes a 120–150px cover, and stretching that across the panel is a visibly
interpolated square; a player with real artwork still fills the full width, and the panel
keeps its own width either way, so the menu does not resize per track. **`sourceSize` is
deliberately unset**: under `PreserveAspectCrop` it is a decode *target*, not a cap, so Qt
scales a 120px cover **up** to meet it and `implicitWidth` then reports the request rather
than the artwork — which is the one number that sizing rule needs. (Under the default fill
mode it really is a cap, which is what makes this worth writing down.)

It replaced click-to-toggle plus double-click-to-skip: `clicked` arrives before
`doubleClicked`, so the single click had to sit in a 250 ms timer and every skip toggled
playback on its way through. A button is greyed to `overlay0` and inert when the player
says its `canGoPrevious`/`canGoNext`/`canTogglePlaying` is false, and the menu closes
itself when `player` goes null — the module hides when nothing is playing, and a menu left
open would hang off an invisible anchor.

**Under the artist is a seek bar**, with the elapsed time and the length on either side
of it. Click or drag it to seek, when the player says `canSeek`. **`MprisPlayer.position`
is not live, and a binding on it freezes.** Players send no signal while the position
moves at normal speed, and Quickshell emits `positionChanged` only on a jump (a seek, a
new track). So the elapsed time and the fill used to stay where they were when the menu
opened. Reading the property always returns the current value, but a binding only
re-reads when the signal fires. Quickshell's documented fix is to emit the signal
yourself while you are watching, which a 1 s `Timer` does. It runs only while the menu
is open, the track is playing and `positionSupported` is true. Once a second is enough
for an `m:ss` readout, and the fill's 150 ms `Behavior` smooths the steps.

## The overlays — launcher, clipboard, wallpapers, keybinds, defaults (SUPER+SPACE / V / W / K / D)

**rofi is gone from the repo entirely** — `Hyprland_Setup/rofi/`, the `rofi`
entry in `CONFIGS` and in `PACMAN_PKGS`, and `config.menu` in
`hypr/modules/config.lua` all went with it, because it drew all three of these
menus and now draws none. `hypr/scripts/wallpaper-selector.sh` (a `rofi -dmenu
-show-icons` grid) is gone, and so is `hypr/modules/utils/wallpaper_utils.lua`,
whose `set_random` duplicated the apply logic in Lua and ran
`io.popen`/`os.execute` synchronously on Hyprland's config thread.
`clipboard-menu.sh` — the `rofi -dmenu` clipboard list — is replaced by
`hypr/scripts/clipboard-history.sh` (below). All four of those paths are in
`install.sh`'s `ORPHANS` list, which is what removes them from a machine
upgrading from the rofi layout; the rofi *package* is left installed, since
`install.sh` uninstalls nothing.

`OverlayPanel.qml` is the one window all five wear: dimmed backdrop, a centred
`base` card in a `surface1` border, a lavender title with a subtitle and a count
beside it, a `surface0` filter box under that, and a hint line along the bottom.
`WallpaperPicker.qml`, `AppLauncher.qml`, `ClipboardMenu.qml`,
`KeybindsHelp.qml` and `DefaultsMenu.qml` supply only the body — a filmstrip, a
list of apps, a list of clipboard entries, a two-column keybind table, a set of
per-category application cards.

The **geometry** lives in `OverlayPanel` for the same reason the colours do. The
padding, the 58px header and the gaps above the body and the footer are what make
two overlays look like the same menu; three private copies would drift apart the
first time one was adjusted. A consumer sets `panelWidth` and `bodyHeight` and
gets everything else.

Children are declared in the consumer's file and land in the panel's body via
`default property alias content: body.data`, so they can freely reference that
file's ids (including its root `OverlayPanel`) — which is how the wallpaper
picker's `panelWidth` can be derived from its own grid.

Keyboard flows one way: the filter box holds focus and owns every keystroke.
`OverlayPanel` claims Escape (close) and Enter (`accepted()`), then offers the
rest to the body as `navKey(event)`; a body **sets `event.accepted`** for the
keys it handles (arrows, Home/End, Delete) and lets everything else fall through
and type into the box. There is no second focus item to fight over.

All five live **inside the bar process**, not in a `qs -p` of their own, so
opening one is instant. (It does **not** keep decoded images between openings, which
an earlier note here claimed — see the wallpaper picker's thumbnail cache below.)
`shell.qml` holds each in a `LazyLoader` (`loading: true`, built in the
background at startup) beside an `IpcHandler`; the keybinds are just `qs ipc call
{wallpaper,launcher,clipboard,keybinds,defaults} toggle`. The bar is the only quickshell
instance and runs the default config path, so `qs ipc call` finds it with no
`-c`. **Opening one closes the others** (`closeOverlays()` in `shell.qml`): each
takes the keyboard with `WlrKeyboardFocus.Exclusive`, and two exclusive layer
surfaces up at once leaves the keystrokes going to whichever the compositor
happened to pick.

### The app launcher (SUPER+SPACE)

Applications come from Quickshell's own `DesktopEntries` scanner, so there is no
`.desktop` parsing here and `entry.execute()` honours Exec field codes,
`Terminal=true` and the startup working directory. `noDisplay` entries are
dropped.

`score()` ranks a match rather than just filtering: a prefix of the name (0)
beats a hit at a word boundary inside it (1), which beats one mid-word (2),
which beats `genericName` (3), `keywords` (4), `comment` (5) and finally
`execString` (6) — the last being how you find an app you only know by its binary
name. Ties break on launch count, then alphabetically.

Launch counts persist in `~/.cache/quickshell-launcher.json` via `FileView`
(`printErrors: false` — it does not exist until the first launch, and that is not
worth an error on every bar startup). An empty query is therefore the most-used
apps in order, which is what `rofi -show drun` did; dropping it would have been a
downgrade.

`launch()` **closes the overlay before calling `execute()`**, so the exclusive
keyboard grab is gone by the time the new window maps and asks for focus.

### The clipboard history (SUPER+V)

`hypr/scripts/clipboard-history.sh` is the whole backend — `--list` (JSON,
newest first), `--copy <id>`, `--delete <id>`, `--edit <id>`. No cliphist output
is parsed in QML. Image entries carry a cached thumbnail path instead of cliphist's
`[[ binary data 547 KiB png 998x608 ]]` placeholder; thumbnails live in
`~/.cache/cliphist-thumbs` keyed by the cliphist id (never reused, so a cached
file cannot go stale) and are pruned against the live history on each `--list`.

Five things in that script are load-bearing:

- **`entry_line` reads `cliphist list` from a process substitution, not a pipe.**
  `grep -m1` closes its input at the first match, killing `cliphist list` — still
  hundreds of lines from done — with SIGPIPE; under `pipefail` the pipeline then
  exits 141 for a lookup that *succeeded*. `do_copy`'s
  `line=$(entry_line …) || return 1` read that as "not found", so **no `--copy`
  ever worked**. The symptom is deceptive: every paste gives the newest entry, so
  it reads as "only the most recent one can be copied" rather than as the copy
  doing nothing at all. `< <(cliphist list)` makes the exit status grep's alone.
- **Only the binary lines are ever read into a shell variable.** Clipboard text
  is arbitrary bytes and a bash string cannot hold a NUL, so slurping the whole
  history into one truncates entries *and* warns about it on every run. The text
  entries only travel down a pipe into `jq`, which keeps them intact.
- **`grep` needs `-a`.** With a NUL anywhere in the history it decides the input
  is binary and prints "binary file matches" instead of the lines.
- **`$ids | index(.id)` does not work in jq** — the pipe rebinds `.` to the array,
  so `.id` is looked up on it and the whole program dies with "Cannot index array
  with string". Hoist the argument out first (`.id as $id`).
- `${f##*/}`, not `basename`, in the prune loop. A few dozen cached thumbnails is
  a few dozen forks otherwise, and that was the entire cost of a `--list` (1.0s
  down to 0.02s).

**An id can be dead by the time it is clicked.** Copying an entry makes
`cliphist store` (behind `wl-paste --watch`) delete it and re-store it under a
new id — verified: `--copy 484` left it as 494, and a second `--copy 484` exited 1
with the clipboard untouched. So a list read before the last copy (this menu's,
or a Ctrl+C of text already in the history) pastes whatever was there before.
`--copy <id> <preview>` falls back to the newest entry with that exact preview,
and the menu re-reads the list after every copy. `--edit` takes the same
fallback; both resolve through `resolve_entry`.

The hover surface's movement threshold advances its anchor only on a move that
counts; updating it on every event meant a slow, one-pixel-per-event drift never
crossed the threshold and the highlight lagged behind the pointer. The launcher
and the wallpaper picker had the same bug.

`Delete` removes an entry and leaves the menu open, so a run of junk can be
cleared without reopening between each one. The row disappears from the model
immediately and the reload afterwards reconciles with what cliphist actually
holds — waiting for the process to return would make the key feel dead.

**A right-click depends on what the row is**, matching WarrenTool's clipboard
manager. On an image it closes the menu and opens the image in the SUPER+S
screenshot editor (`--edit`). On text it removes the entry, as `Delete` does. The
footer adds a `right-click  mark up` hint only while an image is selected, at the
end of the line so the rest of the hints stay put as the selection moves.
`--edit` decodes the entry down a pipe into `screenshot.sh --open -` and writes
nothing itself, so the capture naming and the no-bar fallback stay in
`screenshot.sh` (see **The screenshot editor**). The entry is left alone: the
editor's Copy goes through `wl-copy`, and `wl-paste --type image --watch` stores
the marked-up image as a new entry beside the original.

`install.sh`'s `ORPHANS` list is what deletes the old `clipboard-menu.sh` from a
machine upgrading from the rofi layout — `cp -rf` never removes files the repo
has dropped.

### The wallpaper picker (SUPER+W)

A full-screen overlay holding a **single row** of tall, **slanted** thumbnails
that **scrolls sideways** — a filmstrip. It is a horizontal `ListView`; every
tile is the same parallelogram (a `tileWidth` x `tileHeight` box with its top
edge pushed `tileSkew` to the right), and neighbours nest slope against slope
because the view's `spacing` is `tileGap - tileSkew` — negative. Up/Down page
by a screenful, as PageUp/PageDown do, since one row has nothing above or below.
**The mouse wheel steps the selection one tile per notch** rather than scrolling
the strip, so the strip can never be scrolled out from under the selected tile.

**The selected tile is `tileGrow` wider than the rest and stands `tileRise`
proud of the strip top and bottom**, with a `peach` outline and full opacity
where the rest sit at 0.72. Its sloping sides are the *same lines* as a normal
tile's, extended, so it still nests against its neighbours. One `grow` property
(0→1, animated) scales all of it. Only the width is laid out — the `ListView`
moves the neighbours aside — while the rise is drawn into a margin above and
below the strip that nothing else uses. The slot is padded by `tilePad` (how far
the extended slopes reach sideways, plus room for the outline), because the
`ListView` clips: without it the wide tile's top-right corner was cut off at the
right end of the strip and its bottom-left at the left.

**A step reveals the tile twice** (`reveal()` and the `revealAgain` timer):
`positionViewAtIndex` measures the tile at the width it has *now*, which is
still the narrow one at the moment the cursor lands. The first call brings it on
screen; the second, once it has finished widening, stops the extra width hanging
off the right-hand edge. `sourceSize` stays fixed rather than following the
animated size, or every frame of the widening would decode the file again.

Four things in how a tile is drawn:

- **The parallelogram is a `Shape` with `ShapePath.fillItem`**, on
  `Shape.CurveRenderer` — the default renderer leaves the slopes jagged.
- **The fill is a layered `Item` around the `Image`, not the `Image` itself.**
  An `Image` is a texture provider on its own, but its texture is the whole
  decoded file: `PreserveAspectCrop` is applied in the scene graph afterwards, so
  an `Image` handed straight to `fillItem` would map the whole uncropped file onto
  the tile (reasoned from the API, not measured — the layered form is what was
  tested). `layer.enabled` renders the already-cropped picture to a texture of
  exactly the tile's size, and that is what gets cut.
- **Hit-testing undoes the slope before asking `indexAt`.** Bounding boxes
  overlap by the skew, so a box test on the raw pointer picks the wrong tile
  anywhere along a slope. `indexUnder()` shifts the pointer by the slope at its
  height, after which each tile owns `[item.x, next.x)` — widths vary now that
  the selected one is wide, so positions come from the delegates rather than
  from `i * tilePitch`. `indexAt` can still return the left one of two
  overlapping boxes, so the next tile takes the point if it starts at or before
  it. Hovering is stable under the widening: the tile under the pointer grows
  from its left edge, and anything after it moves by exactly what the old
  selection gave back.
- **The selected tile is raised (`z: 1`)** because its outline straddles the
  sloping edge and would otherwise be painted under the next tile's.

`columns` (which counts the selected tile at its full width) derives the panel width from whole tiles only, because a partly-visible
tile at the right edge reads as a rendering glitch rather than as "there is more
this way". The one exception is built in: the next tile's lower-left corner always
reaches into the strip, because that is where its slope starts. Tile shape is the
four constants at the top of the file; everything else follows from them.

`hypr/scripts/wallpaper-set.sh <path>` is the one place a wallpaper is applied —
`awww img` plus the `path =` rewrite in `hyprlock.conf`, so the lock screen
follows the desktop. `wallpaper-random.sh` (SUPER+SHIFT+W) and the picker both
`exec` it. That `path =` line is the one `save_lock_wallpaper` /
`restore_lock_wallpaper` carry across a deploy, so a deploy does not undo a pick.

**The tiles are drawn from a thumbnail cache, never from the wallpapers themselves.**
`hypr/scripts/wallpaper-thumbs.sh` keeps one JPEG per wallpaper in
`~/.cache/wallpaper-thumbs/<filename>.jpg`, sized to cover the selected tile at 2x
(`1020x800^`). It regenerates a thumbnail when the wallpaper is newer, prunes those
whose wallpaper has gone, converts in parallel (`xargs -P $(nproc)`), and prints how
many it changed. Measured here: the whole 114-image, 1.1 GB collection in 2.7 s cold,
5 ms when nothing changed, 19 MB of cache.

That replaced decoding the originals on every opening, which is why the picker loaded
visibly slower than WarrenTool's Windows one. Three things made it slow, and the first
is the one an earlier note here had backwards:

- **Qt's pixmap cache does not keep tiles between openings.** Images whose delegate
  is gone drop into an *unreferenced* pool of a couple of MB that expires in about
  30 s — smaller than one ~3.7 MB tile. So almost every SUPER+W decoded everything
  again. WarrenTool keeps its decoded images alive with the window, which is the whole
  difference after the first opening.
- **Most of the collection is 4K PNG**, 15–20 MB each, and PNG has no reduced-size
  decode, so `sourceSize` only saved memory and never saved time: each tile was a full
  decompress.
- **`asynchronous: true` images share one reader thread**, so they decoded one at a
  time, and only for the tiles inside the view plus `cacheBuffer`.

How the QML uses it:

- **The script runs at bar startup, on every opening, and (debounced) when
  `FolderListModel`'s count changes.** Startup is what has the cache warm before the
  first SUPER+W; the opening run is what catches a wallpaper replaced in place under
  the same name. One run at a time — a request mid-run is queued once.
- **Tiles have no source until the first run has finished** (`thumbsChecked`). The
  `LazyLoader` builds the picker hidden at startup, and without the gate every tile
  failed on a thumbnail not written yet and decoded the original instead — the very
  work the cache exists to avoid — with a `Cannot open` warning apiece.
- **The URL carries `?v=<thumbGeneration>`**, bumped when a run reports changes.
  Qt ignores the query when opening a local file but keys its cache on it (verified
  with `qs -p`: a missing file, created afterwards, loads under `?v=1`), so a tile
  that failed earlier retries, and a replaced wallpaper does not keep its old picture.
- **A thumbnail that cannot be loaded falls back to the original** (`useOriginal`),
  slowly, as every tile used to — so a file magick could not convert still shows.

### The keybind list (SUPER+K)

`KeybindsHelp.qml` is the cheat sheet: every bind in `hypr/modules/binds.lua`
with a sentence saying what it is *for*, grouped into seven sections, keycaps
drawn as `surface0` chips in a fixed-width left column so every description
starts at the same x.

**The table is hand-written and has to be kept in step with `binds.lua`.** It is
deliberately not generated from `hyprctl binds -j`: that reports the dispatcher
and its argument (`exec, ~/.config/hypr/scripts/audio-output-toggle.sh`), which
is what a bind *does*, not what it is *for* — and "what it is for" is the entire
reason to open the panel. Hyprland's bind syntax has nowhere to hang a human
description and the Lua wrapper adds none, so the prose has to live somewhere.
`binds.lua` carries a comment beside the `SUPER+K` line pointing at it.

It is **two columns sized to fit**, not a scrolling list. The first cut was one
column of 38 rows in a fixed-height body, which clipped a row mid-word at the
bottom edge — a reference you have to scroll blind through is a worse one than
the file it summarises. `bodyHeight` is bound to the taller column's
`implicitHeight`, so the card also shrinks as the filter narrows it rather than
leaving a field of empty panel under three matching rows. (No binding loop: the
columns are anchored to the body's top and take a fixed `columnWidth`, so
nothing in them reads the height they set.)

`splitAt` packs **whole sections** into the left column while moving the next one
across still brings the two closer together. Splitting a section across the
gutter would strand a heading at the foot of one column with its binds at the
head of the other; the cost is that one tall section can leave the columns
visibly uneven under a filter, which is the better trade.

Unlike the launcher, the clipboard and the wallpaper picker there is nothing to
activate, so there is no selected row, no per-row `MouseArea` and no `navKey` handler —
Enter is just a second Escape, and every other key falls through to the filter box.

### Five traps shared by the three selectable bodies

- **A per-row/per-tile `MouseArea` cannot drive hover selection.** Arrow keys
  scroll the view, which drags items under a stationary pointer, and the
  synthetic hover that produces yanks the cursor straight back off the item the
  keyboard just moved to. One stationary `MouseArea` anchored over the view
  resolves the index with `view.indexAt(x + contentX, y + contentY)` instead (the
  wallpaper picker does the same sum by hand, for its slanted tiles). It
  must be a **sibling** of the `ListView` — a child goes into the
  flickable's content item and scrolls with it, reintroducing the bug.
- Mapping the window in still delivers one motion event for wherever the pointer
  already was, so the hover surface ignores the first event and any that has not
  actually moved; otherwise the opening selection is thrown away before it is
  seen.
- **The wallpaper picker's `Behavior on contentX` must be suppressed for the
  opening jump.** Animating contentX from 0 to column 200 walks the view through
  every position in between, and each frame queues a screenful of thumbnails the
  loader then chews through before it reaches the ones actually on screen.
  `selectCurrent()` sets `grid.jumping` around `positionViewAtIndex` for exactly
  this.
- Qt decodes only jpg/png/gif out of the box; `qt6-imageformats` (in
  `PACMAN_PKGS`) adds webp and avif — for the fallback to the original; the cached
  thumbnails are always JPEG, written by `magick` (`imagemagick`, also in
  `PACMAN_PKGS`). A tile whose image fails falls back to its filename, so a missing decoder does not look like a thumbnail that never loaded.
- The current wallpaper is read from `hyprlock.conf` with a `FileView`, not from
  `awww query` — same value, no process. It marks that tile with a green dot and
  is where the cursor lands on open.

### The default applications menu (SUPER+D)

`DefaultsMenu.qml` is the fifth overlay: which app opens web links, text and code,
video, images and folders — and the folder one is also what `SUPER+E` opens.
`hypr/scripts/default-apps.sh` is the whole backend — `--list` (candidates and the
current default per category, as JSON), `--get` (the defaults alone), `--set <category>
<desktop_id> [name]`, `--resolve <category>` (the path of the resolved `.desktop`, which
`launch-file-manager.sh` opens), and two one-shot migrations, `--prune` and
`--ensure-filemanager` (both below). The QML draws and never classifies, the
`system-stats.sh` split.

**An app is a candidate because its own `.desktop` file says so, never because it is
named in a list here.** The classifier is one line per category over the entry's
`MimeType=` key: `x-scheme-handler/https` is a browser, `text/plain` an editor,
any `video/*` a player, any `image/*` a viewer. That is the repo's usual order —
make the value discoverable at runtime rather than committing a table — and here it
is not a preference but the difference between working and not. Measured over the
112 desktop files on this machine, in 37 ms:

| `x-scheme-handler/https` | brave-origin, firefox — and nothing else |
|---|---|
| `image/*` | gimp, imv, imv-dir, satty, swappy, swayimg, libreoffice-draw, kdenlive, kitty-open |
| `video/*` | mpv, kdenlive |
| `text/plain` | codium, micro, nvim, org.gnome.TextEditor, vim, libreoffice-writer |

**File explorers are the one category the MIME type cannot settle alone.**
`inode/directory` is declared by anything that can *open a folder*, and measured on
this machine that is four entries — `thunar`, `org.kde.dolphin`, **`codium`** and
**`kitty-open`**. Worse, with no explicit default **GIO resolves folders to
`codium.desktop`**, so every `xdg-open` of a directory was quietly opening an IDE, and
a `SUPER+E` that simply followed GIO would have done the same the moment
`config.fileManager` went. So a file explorer must also *say* it is one:
`Categories=FileManager`, which thunar, dolphin, nautilus, nemo, pcmanfm, yazi, lf and
ranger all set, and which leaves exactly `Dolphin` and `Thunar` here. `PROBES` takes the
entry's categories as well as its MIME types for that one line.

The first version of this file guessed instead, from ~100 lines of hardcoded
application names (`["brave-origin", "brave-browser", "brave", "firefox", …]`) with
an exclusion list bolted on after each wrong answer — `"meld"`, `"gimp"`,
`"assistant"`, because a `genericName` containing "viewer" matched Meld's "Diff
Viewer" and Qt Assistant's "Documentation viewer". Every one of those disappears
here: Meld and Qt Assistant declare no `image/*`, so nothing has to know their names.

Three things follow from that rule, each of which was a separate bug in the guessing
version:

- **`NoDisplay=true` must not be filtered, and `Quickshell.DesktopEntries` filters it
  for you.** `swayimg`, `swappy` and `imv` all set it, and `DesktopEntries.applications`
  masks such entries at the C++ level — so the QML could not see the three viewers that
  matter most here and needed a hardcoded `["swayimg", "swappy", "imv"]` probe list
  through `DesktopEntries.byId()` to get them back. The script reads the directories
  itself and so has no such hole; it finds `satty`, `micro` and `vim` too, which no probe
  list mentioned. `NoDisplay` means "keep it out of the app menu", not "cannot be a
  default". What *is* filtered is `Hidden=true`, which is the spec's "the user deleted
  this entry".
- **Chromium web apps fall out for free.** All 7 PWAs installed here declare no
  `MimeType` at all, so an `isWebApp()` filter is not needed to keep them out of the
  browser list. `is_web_app()` survives as belt-and-braces (an `Exec` containing
  `--app-id=`/`--app=`, or a `StartupWMClass` starting with `crx_`) and today matches
  nothing the MIME filter had not already dropped.
- **A capable app in the wrong role is demoted, not hidden.** GIMP really can open a
  PNG, and hiding capable apps is the mistake that lost swayimg in the first place. The
  script sorts current-default first, then entries whose `Categories` match the role,
  then alphabetically; only `WebBrowser` is excluded outright, and only from the three
  non-browser lists, because a browser appears in all of them.

`Terminal=true` is deliberately not filtered either — `nvim`, `vim` and `micro` are
real editors, and GIO launches them through the `xdg-terminal-exec` → kitty symlink
`apply_system_tweaks` already installs.

**The editor's MIME list is written out in full on purpose, and the reason is other
file managers.** Measured: `gio mime application/x-bat` and `gio mime text/x-uri` both
answer `codium.desktop` although neither type is in `mimeapps.list` — GIO walks
`/usr/share/mime/subclasses` up to `text/plain`. So Thunar, Nautilus, Nemo and Caja
need only that one line. But `xdg-mime query default` returns **empty** for those same
two types; it does no inheritance walk at all. Naming each type explicitly is what
makes the setting hold in a resolver that does not inherit, and `text/plain` on top is
what catches a language nobody listed — both, not either.

That list replaced a sweep of `/usr/share/mime/globs2` by regex, which matched **265**
types by name and so claimed a pile of things an editor has no business owning —
`application/postscript` most clearly, which now falls to GIMP. Note the sweep could not
have been fixed by filtering it through the MIME subclass tree: `application/postscript`
*is* a `text/plain` subclass. `application/x-desktop` is deliberately absent from the new
list too, though it came from the old script's curated half rather than the sweep; since
it is also a `text/plain` subclass, GIO still reaches the editor for it by inheritance,
so dropping it removes the explicit claim rather than changing what opens. (Thunar
special-cases `.desktop` files rather than consulting the MIME default — that is
upstream behaviour this repo has not verified, so do not rely on the association either
way.)

**Trimming the list is only half of it — the entries already written need a migration.**
`cp -rf` ships the new script, and the new script simply stops writing those 265 types;
the ones already in `~/.config/mimeapps.list` stay exactly where they are, which is the
same rule `ORPHANS` exists for. `default-apps.sh --prune` is what removes them: it
reproduces the old `awk` regex verbatim, subtracts the curated list, and deletes the
difference from both sections — so by construction it only ever touches types this repo
put there, since nothing else writes 265 associations at once. Measured on this machine:
**650 lines down to 226**, and a second run removes nothing. `install.sh` calls it from
`prune_mime_sweep()` after `fix_permissions` (which is what makes the deployed script
executable), and it is deliberately the *deployed* script that is asked, because only it
knows which associations the current list still keeps. `--set editor` runs it too, so the
stale entries cannot outlive the next time an editor is chosen on a machine that never
reruns the installer.

**Folders have their own resolver, and it is the one both `SUPER+E` and the badge
read.** For the four MIME categories the default is simply GIO's answer. For file
explorers `resolve_default()` is: the explicit `inode/directory` entry in
`mimeapps.list` if that `.desktop` is still installed, else GIO's answer **only if it
names a file explorer**, else the first file explorer installed. `--list` reports that
and `launch-file-manager.sh` opens it via `--resolve`, so the badge and the key cannot
disagree. An explicit entry to an uninstalled app is skipped because GIO skips it too —
without that check the launcher would hand `gio launch` a path that does not exist.

**Retiring `config.fileManager` took a migration, and it closes the VSCodium hole at the
same time.** `config.fileManager = "thunar"` was what `SUPER+E` ran, and it was the only
record of which file explorer this machine used — `deploy_configs` overwrites
`config.lua` with a copy that no longer has the line. With nothing carrying it across,
the resolver falls to the first file explorer alphabetically, which is **Dolphin**, not
the Thunar the key opened yesterday. So `install.sh` reads it out of the *live* copy in
`save_file_manager()` before the deploy, and `ensure_file_manager_default()` hands it to
`default-apps.sh --ensure-filemanager` after `fix_permissions`. That writes an explicit
`inode/directory` (and its legacy alias `x-directory/normal`) default in two cases only:

- there is no explicit folder default and the legacy command matches an installed file
  explorer — by desktop id, the last dotted part of it (`org.kde.dolphin` for
  `dolphin`), or the first word of `Exec`/`TryExec` after any `env VAR=…`;
- there is no explicit folder default and GIO's answer is not a file explorer — the
  VSCodium case, and what a fresh machine hits, since `vscodium-bin` is in `PARU_PKGS`.
  The first installed file explorer is written.

It **never** overrides an explicit entry, and never overrides GIO when GIO already names
a real file explorer. Verified in a sandbox copy of this machine's file: before, GIO said
`codium.desktop` and the resolver `org.kde.dolphin.desktop`; after, GIO, `xdg-mime` and
the resolver all say `thunar.desktop`; a second run prints nothing; and after picking
Dolphin in the menu, a run with the legacy `thunar` still changes nothing. Once it has
written, the explicit entry exists and every later run is a no-op, so it needs no
version check.

**Everything is written to `$XDG_CONFIG_HOME/mimeapps.list`**, in both
`[Default Applications]` and `[Added Associations]` — the XDG-standard file every one
of those file managers reads, which is why honouring `XDG_CONFIG_HOME` rather than
hardcoding `~/.config` is part of the same answer. Two details in the writer:
`configparser` is built with `strict=False`, because a `mimeapps.list` another tool
wrote may repeat a key and strict mode raises rather than taking the first; and an
extension-less value left by an older version is repaired to `<id>.desktop` on the way
past, since **GIO rejects an association without the suffix** — which is what made an
earlier version of this menu appear to set a default that silently never took.

`--get` and `--list` read the default back with **`gio mime <type>`**, not by parsing
`mimeapps.list`, falling back to the parse only if gio is missing. That is the resolver
Thunar actually runs, so the "Default: …" badge cannot disagree with what a double-click
will do — a default inherited from a system-wide file or from the subclass tree reads as
a real answer rather than "No default set".

The menu itself is `OverlayPanel` like the other four, with six category pills across
the top (All plus the five), a scrolling body of two-column cards and a `countLabel`. `←
→` change category, `↑ ↓`/PageUp/PageDown/Home/End scroll, Escape closes. Like
`KeybindsHelp` and unlike the launcher, **there is no selected row** and Enter is a
second Escape; the pills get their own `MouseArea`s, which is safe only because they sit
in a static `Row` and not inside the flickable (see **Five traps shared by the three
selectable bodies**). A click updates the badge optimistically and `--list` reconciles
when the write exits; a second click while one write is in flight is queued rather than
run alongside it, so two python writers can never race for `mimeapps.list`.

### `SUPER+E` goes through `launch-file-manager.sh`

It asks `default-apps.sh --resolve filemanager` for a path and runs
`gio launch <path> "$HOME"` — so it opens whatever the menu's badge says, with no
second copy of the resolution logic to drift. `gio launch` rather than an `Exec`
parse for the reasons in the browser section below (`Terminal=` for yazi or ranger,
`DBusActivatable` for nautilus, flatpak), and `$HOME` is passed so every file explorer
opens in the same place rather than in whatever directory Hyprland spawned it from.
With no file explorer installed at all it says so through `notify-send` and exits
non-zero rather than guessing. `config.fileManager` is gone from `config.lua`; its value
is carried across by the migration above. `config.terminal` is untouched.

### Anything that opens a browser goes through `launch-browser.sh`

`SUPER+B`, `SUPER+G` (Gemini) and `CalendarCard`'s "Open Google Calendar" footer all
run `hypr/scripts/launch-browser.sh`, so **nothing in this repo names a browser** —
`config.browser` is gone from `config.lua` with the last reader. Three usages: bare
(open the browser), a URL, and `--app=<url>` for a standalone app window.

**The default is resolved, never assumed**: `xdg-settings get default-web-browser`,
then `x-scheme-handler/https` out of `$XDG_CONFIG_HOME/mimeapps.list`, then
`gio mime x-scheme-handler/https`, then the first entry `default-apps.sh --list`
classifies as a browser — and if all four come up empty it says so through
`notify-send` and exits non-zero. It does **not** fall back to a named browser. An
earlier version ended `desktop="brave-origin.desktop"`, which is exactly the
machine-specific committed line **Nothing is machine-specific any more** exists to
forbid; printing nothing rather than guessing is what `public-ip.sh` and
`pia.sh --service` already do.

**Taking the first token of `Exec=` as the binary does not work, and fails silently.**
That is what the first version did (`sed -nE 's/^Exec=([^ %]*).*/\1/p'`), and three of
these five real shapes break under it — the engine `case` then matches neither family
and the fallback runs `env https://…`:

```
brave-origin %U                                   -> chromium ['brave-origin']
/usr/lib/firefox/firefox %u                       -> gecko    ['/usr/lib/firefox/firefox']
env MOZ_ENABLE_WAYLAND=1 /usr/bin/zen-browser %u  -> gecko    ['env','MOZ_ENABLE_WAYLAND=1','/usr/bin/zen-browser']
flatpak run … com.brave.Browser --file-forwarding -> chromium ['flatpak','run',…,'com.brave.Browser',…]
"/opt/My Browser/bin/mb" %U                       -> unknown  ['/opt/My Browser/bin/mb']
```

So `exec_argv()` keeps the whole line — an `env VAR=…` or `flatpak run …` prefix is
load-bearing — strips the field codes (parking `%%` first, since it is a literal
percent) and lets the shell split it, which is what handles the quoted path. And
`detect_engine()` matches over `Exec` **plus** the desktop id, `StartupWMClass` and
`TryExec`, so a wrapped browser is still placed: chromium family takes `--app=<url>`,
gecko takes `--new-window <url>` (Firefox has no standalone-app mode; a new window is
the honest equivalent, so `SUPER+G` under Firefox gives a Gemini window, not a
chromeless one), and an unrecognised engine gets the plain URL.

**Only `--app=` builds its own argv. The other two go through `gio launch`**, which
expands the entry's `Exec` correctly for every packaging shape — field codes,
`Terminal=`, `DBusActivatable`, flatpak — with `gtk-launch` and then a direct exec
behind it. Injecting a *flag* is the one thing no launcher will do, which is why an
earlier attempt to route everything through `gtk-launch` had to be reverted: it treats
trailing arguments as files or URLs, never as flags.

Two smaller traps in that file:

- **`XDG_DATA_DIRS` replaces the `/usr` defaults when it is set**, and `desktop_path()`
  has to honour that rather than appending `/usr/share/applications` alongside. Listing
  both meant a sandbox pointed at a scratch directory silently reached the system copy
  instead — which, while testing this, launched the real browser.
- **`sed … | head -1` is wrong here.** `head` closing the pipe SIGPIPEs the producer and
  under `pipefail` reports 141 for a lookup that *succeeded* — the trap that made
  `clipboard-history.sh --copy` silently never work. `sed -n '…{p;q}'` instead.

`xdg-utils` is in `PACMAN_PKGS` for these two scripts: they call `xdg-settings` and
`xdg-mime` directly and nothing else here installs it. `gio` needs no line — it is
glib2, which thunar and gtk hard-depend on.

## Notifications (quickshell)

**swaync has been removed** — its config, CSS and package entry are gone, and the bar is
the notification daemon. Only one process can own `org.freedesktop.Notifications`, and
swaync's own interface (`org.erikreider.swaync.cc`) publishes a count and a DND flag but
no way to ask it what the notifications *say* — so a bar module that lists them has to be
the server. `~/.config/swaync` is in `ORPHANS`; the swaync *package* is left installed,
since `install.sh` uninstalls nothing. The old stylesheet is recoverable from commit
`5168f36` if a colour or a padding value is ever wanted back.

Four files, all in `Hyprland_Setup/quickshell/`:

- `NotificationService.qml` — a `pragma Singleton` wrapping `NotificationServer`. It owns
  the state; the other three only read it.
- `NotificationPill.qml` — the bar module, immediately right of `NetworkPill`.
- `NotificationMenu.qml` — the centre: the list plus the mute toggle.
- `NotificationToasts.qml` — the popups, including the volume/brightness OSDs.

### The two lists

`NotificationService` keeps **`entries`** (what the menu shows, kept until dismissed —
this is "unread") and **`popups`** (what is on screen right now, dropped on a timer)
separately. A notification leaves `popups` when its toast times out and stays in
`entries`, which is the whole difference between "you missed it" and "it is still
shouting at you". The timeouts are the ones the swaync config used — 8 s, 3 s for low,
and critical never expires.

Quickshell **destroys a notification as soon as the `notification` signal handler
returns** unless something sets `tracked`. Everything here is tracked, including an OSD,
which is then dropped explicitly when its toast expires — so a leak shows up as a
notification that will not clear, not as one that vanishes.

### OSDs are not messages

`volume-notify.sh`, `brightness-notify.sh` and `audio-output-toggle.sh` all send
`-h string:x-canonical-private-synchronous:…`. That hint is the marker for "status
readout", and it does two things: a new one **replaces** the popup carrying the same tag
rather than stacking (holding the volume key leaves one card counting up, not thirty),
and the reading never joins `entries` — a volume tap is not something to review later.
The spec's own `transient` hint counts the same way.

`notify-send` sends no `replaces_id`, so without that hint there is nothing else to
deduplicate on. Both it and `value` — the 0-100 that draws the progress bar — have no
dedicated property on `Notification` and must be listed in the server's **`extraHints`**
or they never arrive.

**DND silences apps, not your own keypresses.** An OSD still pops while muted, and so
does a critical notification; everything else is recorded silently. swaync suppressed
all three, which made the volume keys feel broken while muted. The flag is persisted to
`~/.cache/quickshell-notifications.json`, so a mute survives a bar restart.

### Retiring swaync is a deploy step, not just a deleted directory

`ORPHANS` removes `~/.config/swaync` and `autostart.lua` no longer starts it, and on a
machine upgrading from the swaync layout **neither is enough**. `retire_swaync()` in
`install.sh` runs between `remove_orphans` and `reload_session` and closes two holes:

- swaync is still **running**, started by the old `autostart.lua` at login, and still
  holds `org.freedesktop.Notifications`. The bar `reload_session` restarts a moment later
  cannot claim the name, so it comes up with a bell that never receives anything — which
  reads as the new module being broken rather than as a leftover daemon. It is `pkill`ed.
- `/usr/share/dbus-1/services/org.erikreider.swaync.service` declares
  **`Name=org.freedesktop.Notifications`**. Any `notify-send` issued while the name is
  unowned — the gap between login and the bar registering, or the second `reload_session`
  spends restarting it — D-Bus-activates swaync, which then keeps the name for the rest of
  the session. Verified: with the unit unmasked, one `notify-send` against an unowned name
  starts swaync every time. Both of swaync's `.service` files delegate to
  `SystemdService=swaync.service`, so `systemctl --user mask swaync.service` is what shuts
  the activation path (no sudo, undo with `unmask`).

The function is guarded on `command -v swaync`, so it is a no-op on a new machine, and it
does not uninstall the package — `install.sh` never uninstalls.

`reload_session` finishes with `check_notification_owner`, which polls
`busctl --user status org.freedesktop.Notifications` for up to five seconds and names the
owner. Losing the bus name is otherwise a *silent* failure — an empty bell and popups in
the wrong style — so it is worth a line of output saying who actually has it.

### Things that bit, in order

- **`ExclusionMode.Ignore` means "ignore *other* surfaces' exclusive zones" as well as
  "claim none".** The toast window used it and drew straight over the bar. It wants
  `ExclusionMode.Normal` with `exclusiveZone: 0`: reserve nothing, but still respect the
  bar's zone, which is what puts the first card below the bar.
- **Hover comes from a `HoverHandler`, not `MouseArea.containsMouse`.** A hovered child
  MouseArea (an action button, the close button) takes the hover away from a MouseArea
  underneath it. That resumed the expiry timer while the pointer was still on the card,
  and — because the close button is only visible on hover — hid the button at the moment
  it was aimed at, which flickers. A handler on the item keeps reporting for the whole
  subtree.
- **The OSD glyph is drawn from the nerd font, not from the `-i` icon.** Those are
  Adwaita `*-symbolic` SVGs: GTK recoloured them from the stylesheet, but Qt renders them
  with the near-black fill baked into the file, which is invisible on a `base` card. The
  icon *name* is still load-bearing — `NotificationToasts.qml` matches `muted` /
  `volume-low` / `volume-medium` / `headphone` / `brightness` in it — so the scripts still
  have to name the right one. The glyphs are the same Material Design ones `AudioPill`
  draws, so the popup and the bar never disagree.
- **`Notification.expireTimeout` is in milliseconds** (verified: `notify-send -t 10000`
  arrives as `10000`), with -1 meaning "server decides" and 0 meaning "never".
- **`closeOverlays()` must not run before the SUPER+N toggle decides.** It closes the
  notification menu too, so calling it unconditionally made every press re-open the menu
  it had just closed. It only runs on the way *open*.
- One toast window, following `Hyprland.focusedMonitor`, **not** a `Variants` over
  screens — two screens would each pop the same notification. `HyprlandMonitor` exposes no
  `screen`, so the match is by name against `Quickshell.screens`.

### The module and its menu

The pill is a bell: outline when there is nothing, filled when there is, struck through
and dimmed to `overlay0` when muted. It goes yellow with a count, red if anything unread
is critical. Left-click opens the menu, **right-click mutes** without opening anything —
the same shortcut/menu split `BluetoothPill` uses (left opens the picker, right toggles
the adapter). There is no hover panel: it was the unread count and the DND state, both of
which the menu's own header carries.

The menu is `PowerMenu`'s frame: a header, the Do-not-disturb row with a switch, the
list, and `Clear all`. A row is left-click to run the sender's `default` action (and
clear it), right-click to just clear it, which is the split `ClipboardMenu` uses. Any
other action the sender offered becomes a button. The list is a `ListView` capped at
420px and clipped, so a busy morning cannot produce a menu taller than the screen.

`open` is **not** owned by the menu: `NotificationService.menuMonitor` holds which
monitor's copy is up, because there is one bar per monitor and SUPER+N must open exactly
one of them. `NotificationPill` gets its `monitorName` from `Bar.qml`, the way
`WorkspacesPill` does.

SUPER+N is `qs ipc call notifications toggle` and SUPER+SHIFT+N is
`… notifications dnd`; `close` and `clear` are there too.

### Low-battery warnings

`BatteryWatcher.qml` raises them, and it goes out through `notify-send` like any other
app's notification rather than by reaching into `NotificationService` directly. That is
the point: the bar owns `org.freedesktop.Notifications`, so a warning sent this way pops
as a toast, lands in the notification centre, and — being `critical` — never expires, so
one raised while the lid was shut is still on the list when you open it.

It is instantiated **once, in `shell.qml`**, deliberately not inside `BatteryPill`.
There is one `Bar` (and so one `BatteryPill`) per monitor, and a per-monitor watcher
would raise every warning twice on a two-screen machine — the same trap
`NotificationService.menuMonitor` exists to dodge, and the reason `NotificationToasts`
is not a `Variants` over screens either.

Four things worth knowing:

- **No `-i` icon, on purpose.** The battery icons in the theme are `*-symbolic` SVGs
  with a near-black fill baked in, which is invisible on a `base` card — the trap the
  volume OSD already hit. With no icon at all, `NotificationToasts` falls back to its
  own glyph in the urgency accent: a red warning triangle for the critical ones, which
  is what this should look like anyway.
- **The `x-canonical-private-synchronous` hint is *not* used**, even though it is how
  the volume OSD avoids stacking. That hint marks a notification transient, and a
  transient one never joins `entries` — the exact opposite of what a battery warning is
  for. Each threshold fires at most once per discharge cycle instead, so a full drain
  leaves three cards, not thirty.
- **The deepest threshold crossed wins, not the first match.** `levels` is descending
  and the loop keeps the last hit. A resume from suspend can land the reading below two
  thresholds at once, and "Battery low — 4%" is the wrong card to raise.
- `lastFired` re-arms whenever the state stops being `Discharging`, so unplugging again
  later warns again. On this desktop UPower reports no battery at all and the whole
  thing is inert.

## The screen recorder (SUPER+CTRL+S)

`hypr/scripts/screen-record.sh` is the whole backend — `--toggle` (slurp a region and
start with desktop audio, or stop what is running), `--toggle-mic` (the same with the
default input instead, unbound), `--stop`, `--status`. One key does both halves, so
there is nothing to remember about how to stop.

**Desktop audio is the default sink's `.monitor` source**, passed to wf-recorder as
`--audio=<sink>.monitor` (bare `--audio` is the default *input*, i.e. the mic). The sink
is read with `pactl get-default-sink` once, when the recording starts, so a `SUPER+O`
mid-recording does not follow — the audio stays on the output it started on. With no
default sink the recording goes ahead video-only rather than failing. Verified: a 3 s
test gives an h264 + aac file.

`RecorderService.qml` is a `pragma Singleton` holding the state, and `RecorderPill.qml`
draws it. The pill has to be a singleton's client rather than owning the state because
there is one bar per monitor and they all have to agree about whether a recording is
running.

The pieces that took thought:

- **The state file lives under `XDG_RUNTIME_DIR`, not `~/.cache`** like every other
  cache this repo writes. `/run/user/<uid>` is wiped at logout, so a state file orphaned
  by a crash cannot outlive the session and leave the bar insisting it is still
  recording. Within a session, `is_recording` additionally `kill -0`s the recorded pid,
  so a dead recorder self-heals to idle on the next `--status` or `--toggle`.
- **`RecorderService` reads that file with a `FileView`, not a `Process` on a timer** —
  the `NetworkPill` rule that an idle bar should spawn nothing. The script calls
  `qs ipc call recorder refresh` after every state change, so even the file read only
  happens when something actually happened; `watchChanges: true` is the backstop for a
  change landing while the bar is restarting.
- **`--toggle` `setsid -f`s the script back into itself as `--supervise`.** The
  keybind's process dies as soon as Hyprland has spawned it, and wf-recorder has to
  outlive that. `--supervise` runs wf-recorder in the **foreground** so there is a
  parent to `wait` on it and write the idle state however it ends — our own `--stop`, a
  crash, or a kill from somewhere else. A `( wait $pid ) &` beside it does not work:
  `wait` only accepts children of the shell that runs it, and a subshell cannot wait on
  its parent's child.
- **Stop is `SIGINT`, never `SIGTERM`.** wf-recorder finalises the mp4 container on an
  interrupt; a TERM leaves a file that will not play. (Verified: 3 s of `-g "0,0
  200x200"` plus a `kill -INT` gives a valid 2.88 s h264 file.)
- `slurp` exits non-zero when the selection is cancelled with Escape. That is a normal
  way to change your mind, so it exits 0 with no notification rather than reporting a
  failure.
- The finished path goes to `wl-copy` as well as into the notification, because the path
  is the useful half — it pastes straight into a chat window or an `mpv` command.

`wf-recorder` is in `PACMAN_PKGS`; the region select reuses the `slurp` that `SUPER+S`
already needed.

## The screenshot editor (SUPER+S)

`hypr/scripts/screenshot.sh` slurps a region, grims it to
`$XDG_RUNTIME_DIR/screenshot-capture-<ns>.png` and opens it with
`qs ipc call screenshot open <png>`; `quickshell/ScreenshotEditor.qml` is the editor,
modelled on WarrenTool's Windows one. It replaced swappy: `swappy/` is out of
`CONFIGS`, the package out of `PACMAN_PKGS`, and `~/.config/swappy` is in `ORPHANS`
(the package stays installed, since `install.sh` uninstalls nothing).

The toolbar is pen, highlighter, arrow, rectangle, ellipse, text and pixelate; eight
swatches (the seven accents plus `crust`, the one that shows on a white page); a size from
1 to 20; undo, redo and clear; zoom out, the zoom (a click fits the whole shot) and zoom
in; then Save and Copy. Keys: `1`–`7` pick a tool, `-`/`+` the size, `Ctrl+=` / `Ctrl+-`
zoom and `Ctrl+0` fits, `Ctrl+Z` / `Ctrl+Shift+Z` / `Ctrl+Y`, `Ctrl+C` or Enter copies,
`Ctrl+S` saves, Delete clears, Escape closes. The wheel zooms on the pointer and a
right-drag moves the zoomed shot (see **Zoom** below). WarrenTool's OCR tool is not
here — that is `SUPER+ALT+S`.

Copy and Save render the annotated image to `$XDG_RUNTIME_DIR/screenshot-edited-*.png`
and hand it back to `screenshot.sh --copy` / `--save`, which own `wl-copy` and
`~/Pictures/Screenshots` (swappy's old `save_dir`), so no shell string is built in QML.
Both close the editor. Zoomed in, Copy passes `--copy` the part in view as well, and the
script cuts it out (below); Save always saves the whole shot. The backdrop deliberately
does **not** close it on a click, unlike the other overlays — one stray click is not
worth losing the annotations to.

Things that took measuring, all against quickshell 0.3.2:

- **Two Canvases at the capture's native size, scaled down as one `Item`.** Strokes are
  recorded in image pixels (the `MouseArea` sits inside the scaled item, so its
  coordinates already are), and `Canvas.save(path, size)` writes a full-resolution file
  — verified 2560x1440 out for a 2560x1440 capture. Sizes are divided by the fit
  factor, so a 5 looks like a 5 on screen however far a 4K capture was shrunk.
- **`paper` (Image-backed) paints only on commit, incrementally, and in full only on
  undo**; `live` (FBO-backed) holds the shape being dragged and is cleared each
  frame. An Image canvas uploads its whole texture on every paint, which at 4K is the
  difference between a pen that follows the mouse and one that does not.
- **Pixelate reads `paper`'s own pixels** (`getImageData`), so it mosaics whatever is
  under it, earlier annotations included, in drawing order. Five samples per block,
  not every pixel.
- **The highlighter multiplies, then screens a 35% tint over that.** Plain
  transparency, the obvious version, failed on white: at 35–55% the pastel yellow came
  out a faint cream and the text under it went grey. Multiply alone is a real
  highlighter on a light page (white takes the colour, black text stays black) and is
  invisible on a dark one. Together, white gets the full swatch and a Mocha-dark capture
  a visible band with its text still light — checked for yellow, green, red and blue on
  both. Each pass is one `stroke()` of the whole path, so a stroke does not darken where
  it crosses itself. Its width is `size × 3 + 6` (21 at the default 5), a line of text.
- **The highlighter's preview is the committed result, and that takes a copy of
  `paper`.** Multiply and screen blend with what is beneath, and `live` is empty. So the
  preview strokes the shape opaque, fills it with a `getImageData` copy of `paper` via
  `source-in` (clipped to the stroke's box), and blends onto that. The copy is taken on
  the first preview frame, dropped if `paper` repaints mid-drag (an undo), and released
  on release. Verified with QtTest-driven drags against a scratch copy of the editor:
  preview and committed differ only on the stroke's one-pixel antialiased edge, and the
  redo and full-repaint paths match the incremental one pixel for pixel.
- **The highlighter thins its points to half a stroke-width apart**, its last point
  following the cursor until it is kept. Each preview frame strokes the whole path three
  times: on a 4K capture, keeping every sample cost ~23 ms a frame by the 120th and kept
  climbing; thinned, a 3000px drag holds 7.8 ms against the pen's ~7.
- **Clear is an op**, which redraws the bare capture, so Undo brings everything back.
- **The export waits for a paint, and must not wait on `onPainted`.** Committing an
  open text box queues a paint, so the save is triggered from the end of `onPaint` via
  `Qt.callLater`. `painted` is *not* emitted for a `requestPaint()` that drew nothing
  new — which is the usual export — and waiting on it made Save silently do nothing.
- **Every capture gets a unique filename**: the Canvas caches a loaded image by URL, so
  a reused path would show the previous screenshot. The script deletes earlier
  captures and exports before each new one. It matters to a test harness too: opening
  the same path twice leaves the size probe's `source` unchanged, so it never reports a
  size and the editor sits at 0x0 — copy the test image to a fresh name per run.
- With no bar running, `qs ipc call` still exits 0 ("Target not found"), so the script
  checks `pgrep -x quickshell` first and otherwise copies the raw capture to the
  clipboard rather than losing it.

### Zoom

WarrenTool's zoom, ported (its commit `d2c9183`). Zoom is **screen pixels per pixel of the
capture**, from `fit` (the whole shot, the least there is) up to 1600%, in WarrenTool's
steps — 25, 33, 50, 67, 100, then **whole numbers only** (2, 3, 4, 6, 8, 12, 16) so every
pixel is an even square; a step landing just short of fitting fits instead. **The stage
keeps its size**: `layers` is scaled by the zoom and moved by the view's offset inside a
clipped `stage`, so the card never grows. The wheel zooms on the pointer (the capture's
pixel under it stays under it), a touchpad's slivers add up to a 120 notch, and the
toolbar buttons and `Ctrl+=`/`Ctrl+-` zoom on the middle. A right-drag pans, and so do two
hand-drawn scroll bars (`PanBar`) floating over the stage's right and bottom edges, shown
only zoomed in, with a click either side of the thumb paging.

**Stroke sizes stay divided by `fit`, not by the zoom.** A stroke is part of the picture:
zooming enlarges it with everything else, and one drawn at 800% is the same size in the
capture as one drawn with the whole shot showing — which is also what WarrenTool does.
The markup is raster at the capture's resolution here (WarrenTool's is vector), so zoomed
in it is as blocky as the capture under it, and so is the copy.

What makes the squares even and the copy exact:

- **The canvases are `smooth: false` from 100% up**, which makes their texture
  nearest-neighbour; below 100% they stay smooth, as before.
- **Everything is on whole pixels.** The view offset is rounded (`panTo`), and the card
  and the stage are centred with `Math.round` rather than `anchors.centerIn`, which puts
  an odd-sized difference on a half pixel.
- **Copy cuts the view out of the full-size export with `magick`**, not with a grab.
  `viewCrop()` returns the crop of the capture covering the view and, above 100%, the
  factor and the second crop; `screenshot.sh --copy <png> <crop> <times> <view>` runs
  `-crop … -sample <times*100>% -crop …`. `-sample` is point sampling, so a whole-number
  factor replicates each pixel exactly as the screen does. Between fit and 100% it is the
  crop alone, at full size. **Verified against `grim` of the stage** with random-noise
  captures, where any pixel out of place shows: 0 pixels differ at 200%, 600% and 1600%
  on 800x500 (including a 1600% view that starts mid-square, `+11+7`) and at 200% and 600%
  on 4000x2500; the between-fit copy equals its crop of the export exactly.
- **Logical pixels, strictly.** On a fractionally scaled monitor a 200% square would be
  2.5 device pixels and the squares would not be even. Every monitor here is scale 1, so
  this is a note, not a defence.

Two traps:

- **The wheel and the right-drag live on a `MouseArea` *under* the stage**, and that only
  works because the drawing `MouseArea` takes the left button alone and has no `onWheel`:
  a `MouseArea` with no wheel handler leaves the event unaccepted, and a press of a button
  it does not accept goes on to the next item down. Give the drawing area a wheel handler
  or the right button and the zoom or the pan silently stops.
- **The pixelate marquee is a `Rectangle`, and it needs `border.pixelAligned: false`.**
  It used to be lines on `live`, but that canvas is at the capture's resolution, so at
  1600% a one-screen-pixel line there is a faint 16px band. A `Rectangle` in `layers` with
  `border.width: 1 / zoom` is one screen pixel at any zoom — except that `pixelAligned`
  (on by default) rounds the width in the item's own units, where 1/16 is 0, and Qt then
  draws **no border at all**, with no warning. Measured both ways: no outline, then a
  one-pixel `Theme.text` line on the drag's corner at 1600%.

**To test it**, run a copy of the editor in its own `qs -p` with `WlrKeyboardFocus.None`
(so it cannot take the session's keyboard), `wl-copy`/`notify-send` shimmed onto `PATH`,
and an `IpcHandler` driving QtTest's `TestEvent` (`import QtTest`): its `mouseWheel`,
`mousePress`, `mouseMove` and `mouseRelease` go through Qt's real event delivery, which
is the part a direct call to `setZoom` would not test. Then `grim` the stage and
`magick compare -metric AE` it against the copy, leaving out the 10px the scroll bars
cover.

**`screenshot.sh --open <image>` opens an existing image as if it had just been
captured**, and `-` reads it from stdin. The clipboard history's right-click on an
image is its caller (see **The clipboard history**). It goes through the same
unique-name and no-bar steps as a capture, and first runs the image through `magick`
to make it the shape grim gives the editor:

- **Transparency is flattened onto white**, as WarrenTool's `Capturer.Load` does.
  Pixelate averages rgb and ignores alpha, and a fully transparent pixel reads as
  black, so a transparent area would mosaic to black blocks.
- **Every format comes out as PNG.** The clipboard can hold webp, bmp, tiff or ico,
  and the Canvas loads only what Qt's image plugins can.
- **`[0]` takes the first frame.** Without it a GIF or ICO is written as one numbered
  file per frame and the capture path never exists.

## Reading a region: QR code or OCR (SUPER+ALT+S)

`hypr/scripts/screen-read.sh` is the whole of it: `slurp` a region, `grim` it to a
temporary PNG under `XDG_RUNTIME_DIR`, and copy what it says. **A QR code wins** — its
payload, usually a URL, goes to the clipboard — and a region with no code in it is OCRed
with `tesseract`, which is all the key did when it was an inline
`grim | tesseract | wl-copy`. Either way a toast says what was copied (`QR code copied` /
`Text copied`), so you see where a link goes, or what the OCR made of the region, before
pasting it. It became a script because the one capture is read twice.
Given a path as its argument it reads that image instead of asking for a region, which
is how to test the decoding without a hand on the mouse.

Five things in it:

- **Only the QR symbology is enabled** (`-Sdisable -Sqrcode.enable`), so a block of text
  or a table edge cannot be read as a 1D barcode and take the OCR path away.
- **`zbarimg` exits 4 for "no code found"**, which is the normal case for this key, so
  the call is `|| true` and the test is on the output being empty.
- **zbar cannot read a light-on-dark code at all** — a negated QR gives exit 4 where the
  original decodes — and dark-theme pages draw them that way. A miss is retried on
  `magick -negate`, piped in as `png:-`. imagemagick is a hard dependency of `zbar`, so
  it needs no package line of its own.
- **The toast body is escaped, and has to be.** `NotificationToasts.qml` draws a body as
  `Text.StyledText`, so an unescaped `&lt=` in a URL or a `<` in OCRed code is eaten as
  markup and line breaks collapse. `announce()` escapes `&`, `<`, `>`, turns newlines into
  `<br>`, and caps the body at 400 characters — the card shows four lines anyway.
- **An empty OCR result is not copied.** The old pipeline piped whatever tesseract said
  into `wl-copy`, so a miss wiped the clipboard.

`zbar` is in `PACMAN_PKGS` for this script. It was already on this machine, but only as a
dependency of `gst-plugins-bad` — the "arrived as somebody else's dependency" case.

## Pending updates

`hypr/scripts/updates.sh` is the backend, `UpdateService.qml` holds the answer and
`UpdatePill.qml` draws it: a box glyph immediately left of `PowerPill`, with a
count when something is waiting. `UpdateMenu.qml` is its **left-click dropdown** — the
pending packages split into `Repositories` and `AUR`, `Update` and `Check` buttons in the
header and the age of the reading in the footer.

**It was a `ListPopup` hover panel and the menu took its rows whole**, which is the rule
this bar already holds to. Two things the panel could not do and the menu can: it had to
truncate at a dozen rows with a `+N more`, because a panel that follows the pointer cannot
be scrolled, where the menu's `Flickable` shows a hundred-package upgrade in full; and the
repo/AUR split is a real heading rather than a colour, since a menu has room for one.
The `Flickable` is over a `Column` rather than a `ListView` precisely because of those
headings — a `ListView` delegate is one shape per row.

**The `Check` button is the re-check that used to be the pill's left button**, and it does
not close the menu: the point of pressing it is to watch the list change. Its label reads
`UpdateService.refreshing` — the state, not the request — so a check already running
cannot leave the button claiming to be idle, the rule `WifiMenu`'s Scan button follows.
The rows have a hover highlight and no click handler at all.

**The `Update` button runs the upgrade in a terminal, never in the bar.** It closes the
menu and `execDetached`s `kitty --class update-floating -e updates.sh --upgrade`, and
`rules.lua`'s `float-update` rule floats that class at 900x650, centred. A system
transaction needs a password, and paru asks for it with `sudo`, on a terminal; the polkit
agent does not help there. On top of that, pacman asks real questions
mid-run (replaces, conflicts, `[Y/n]`). A `Process` in the bar has no way to answer them
and would hang, with the bar as the parent of the transaction that is upgrading
`quickshell` and `hyprland` underneath it. A terminal can answer both. Never in-process.

`updates.sh --upgrade` runs `paru -Syu`, then `qs ipc call updates refresh`, then holds
the window on "Press any key to close." so the output can be read. The same refresh is
also on an `EXIT` trap, so closing the window mid-run still makes the bar re-check: bash
runs `EXIT` traps when a SIGHUP kills it (verified, exit 129). The button is green and
bold while anything is pending, and grey but still clickable at zero.

**Never `pacman -Sy` to get a count.** A bare `-Sy` refreshes the sync databases without
upgrading, which leaves the machine one single-package install away from a partial upgrade.
`checkupdates` (pacman-contrib) exists precisely to avoid that — it syncs a *copy* of the
database under `${TMPDIR:-/tmp}/checkup-db-$UID` and needs no privilege. It is a hard
dependency, hence its line in `PACMAN_PKGS`; without it the script prints nothing and the
pill never appears, which reads as a broken module rather than a missing package.

**`fakeroot` is in `PACMAN_PKGS` for the same module, and it is the less obvious half.**
`checkupdates` shells out to it (`fakeroot -- pacman -Sy --dbpath …`) and dies without it,
but **`pacman-contrib` does not depend on it** — verified, it depends on `pacman` alone —
and nothing else this repo installs drags it in either: `paru` depends on `git` and
`pacman` only. On this machine `fakeroot` is present solely because `base-devel` is, and
no line here installs that group. The failure is the silent kind: exit 1 with the message
on stderr, which `updates.sh` discards, so a machine without it gets a module that never
appears at all.

Four things that took measuring:

- **`checkupdates` exits 2 for "nothing pending" and 1 for "could not tell"** (verified in
  `/usr/bin/checkupdates`, v1.13.1). Collapsing the two — which a bare `|| true` does — is
  what turns a broken checker into a permanent, confident "up to date".
- **`paru -Qua` exits 1 with empty stdout *and* empty stderr when there are simply no AUR
  updates**, verified on this machine, so its exit code cannot tell that from an RPC
  failure. What settles it is ordering: the AUR check only ever runs after `checkupdates`
  has already succeeded, and that needed a real network sync — so the repo check is the
  canary and an empty AUR answer is a genuine "none". (No `--devel`: it would fetch every
  `-git` package's upstream ref on each poll.)
- **Freshness is the cache's own `updated` field, not its mtime** — the one place this
  deliberately differs from `weather-forecast.sh`. `--revalidate` rewrites the file
  *without* having synced anything, so an mtime would then claim a check that never
  happened and suppress the next real one.
- **`md-package_up` is unusable at `Theme.fontSize`.** It is a solid square and its arrow
  collapses into a blob at 12px. The module draws `md-package_variant` open / closed
  instead — one shape, with the state as the difference, the pairing `PiaPill`'s shackle
  already uses. Render a candidate at the real size before choosing it; the name is no
  guide.

**The two timers are asymmetric on purpose.** A full check syncs the database and runs
every **six hours**, matching the script's cache, because Arch's repos move a few times a
day and polling harder is four network syncs an hour to learn nothing. But a pill *showing
a count* goes wrong the moment you run `paru -Syu` in a terminal the bar knows nothing
about — and that direction is answerable locally for free, so `--revalidate` runs every
ten minutes **while the count is non-zero** and never otherwise. Only the stale direction
is cheap to detect, so only the stale direction is polled. `--revalidate` drops any cached
entry whose installed version is no longer the `old` it recorded: one `pacman -Q` over the
pending names, no network, and stale-whatever-it-is-now is the right test rather than
comparing against `new`.

`qs ipc call updates refresh` is how an upgrade outside the bar reports back.
`updates.sh --upgrade` is its one caller. A `paru -Syu` typed in your own terminal still
waits out the ten minutes. A pacman `PostTransaction` hook would fix that: it would drop
the count the instant any upgrade finishes. Nothing in this repo installs one yet. It
would be an `/etc` file, and it would have to re-enter the user session
(`XDG_RUNTIME_DIR`), because hooks run as root.

**The pill is hidden until the first answer parses, but not hidden at zero.** "Nothing
pending" and "the check has never worked" are different states and neither may be drawn as
the other — the `public-ip.sh` / `pia.sh --service` rule. A module that disappears when it
is happy cannot be told from one that has quietly died, which is exactly the distinction
this module exists to make, so zero is a dimmed closed box rather than nothing at all.

## The lock screen (aquarium)

The lock is a pixel-art fish tank in Catppuccin Mocha pastels on pure black, **one tank
across every monitor** (fish swim from screen to screen), visited now and then by a shark
(sometimes a great white) or a scuba diver, with a clock and password box on every screen. **hyprlock is no longer what locks this
machine, but it must stay installed**: it is the fallback, and its PAM service and its
`hyprlock.conf` are both still in use (below).

`hypr/scripts/lock.sh` is the **only** way anything locks: `hypridle.conf`'s `lock_cmd`,
`SUPER+L`, `SUPER+SHIFT+L` (`--suspend`) and `PowerMenu.qml` all call it. Everything else
is `Hyprland_Setup/aquarium/`, which `CONFIGS` deploys to `~/.config/aquarium`:

| | |
|---|---|
| `lock.qml` | the real root; what `lock.sh` runs |
| `Lock.qml` | the `WlSessionLock`, and quitting once unlocked |
| `LockContext.qml` | what the monitors share: password, PAM, idle state |
| `LockSurface.qml` | one monitor: its stretch of the tank, the clock, the password box |
| `Ocean.qml` | the one simulation every monitor shares: fish, jellies, crabs, sharks, diver |
| `Aquarium.qml` / `PixelSprite.qml` | one screen's view of the `Ocean`; neither knows about locking |
| `make_sprites.py` | generates `sprites/`, stdlib only; the PNGs are committed |
| `preview.qml`, `preview-all.qml` | the tank with no lock: a window (S shark, B great white, D diver), or every monitor for one visit |
| `lock-test.qml`, `lock-test.sh` | the lock with a timer that unlocks it; see **Testing a lock** |

It runs as its own `qs -p` instance, never inside the bar, so restarting the bar cannot
take the lock down. **`install.sh`'s `killall quickshell` does not reach it** — it matches
the process name, which is `qs` here and `quickshell` for the bar.

**`hyprlock.conf` is still load-bearing, for two reasons.** It is what the fallback draws,
and it is where `SUPER+W`'s pick is recorded: `WallpaperPicker.qml` reads its current
wallpaper from that `path =` line, and `save_lock_wallpaper` carries it across a deploy.
The aquarium itself ignores wallpapers. Leave all of that alone.

**The password check is hyprlock's PAM service** (`/etc/pam.d/hyprlock`), so the lock is
exactly as strict as before — including `pam_faillock`, where three wrong passwords lock
the account for ten minutes by default. Anything PAM says goes on screen, which is the
only way that lockout would be explained. A private `pam_unix`-only service would quietly
drop faillock.

### `lock.sh`: a lock command that fails must not fail open

A lock that quietly does not lock leaves the desktop open, so every path through that
script either has a lock up or has handed over to hyprlock. It starts the aquarium and
waits for `Lock.qml` to touch a marker, which happens when the compositor reports the
session secure. The aquarium gets 3 s; a real two-monitor lock takes about 250 ms. Missing
files, broken QML, a hang, a crash or a kill while locked all end at hyprlock, and a
critical notification says so after the unlock, since nothing can be drawn over a lock.

- **`allow_session_lock_restore` is what makes the fallback possible** (`modules/look.lua`).
  Without it Hyprland refuses every new locker while a dead one still holds the session,
  which is a locked screen with nothing to type into.
- **That same option means Hyprland no longer enforces one lock at a time, so `lock.sh`
  does, with `flock`.** With restore on a second locker can take over from a live one, and
  worse, the *older* one can still release the session while the newer one is on screen —
  measured: the older lock's unlock turned the screen back to the desktop with the newer
  lock process still running. Getting there still takes a correct password, but two locks
  must never run.
- **Only `lock.sh` itself may hold the guard**, hence `9>&-` on everything it starts. If a
  long-lived child inherited the fd, the guard could outlast the lock and every later call
  would exit without locking — the one failure this file exists to rule out.
- **`--suspend` waits for the marker**, instead of the `hyprlock & sleep 0.5` it replaced.
  The fallback path alone still sleeps 0.5 s, because hyprlock writes no marker.

### Three traps

- **`inhibit_sleep = 3` in `hypridle.conf` must stay explicit.** The default, `2`, picks
  "wait until locked" only if `lock_cmd` contains the literal word `hyprlock`, and otherwise
  only waits for `before_sleep_cmd` to return, which `loginctl lock-session` does at once.
  Measured from hypridle's own startup line with each config. So pointing `lock_cmd` at any
  other script silently makes a lid close suspend before the lock is up and wake on the
  desktop. logind only holds a suspend for 5 s (`InhibitDelayMaxUSec`), which is why
  `lock.sh`'s limit is 3 s: hyprlock has to fit in what is left.
- **Releasing a `WlSessionLock` does not emit `lockStateChanged`** (Quickshell 0.3.2:
  `secure` goes false and the surfaces go, and the handler never runs). Quitting from that
  handler left a `qs` behind after every unlock, so `Lock.unlock()` starts the quit itself.
  The 300 ms before it are not politeness: a client that exits still holding the lock
  leaves the session locked.
- **`Lock.qml` turns `Quickshell.watchFiles` off.** Quickshell hot-reloads a config whose
  files change, so without this a deploy over a locked session would rebuild the lock
  screen under it. Verified against a control with it left on, which did reload.

### The tank

Laid out in "tank pixels" and scaled by a **whole number** (`floor(height / 270)`: 1080p
by 4, 1440p by 5), so every pixel is the same size and nothing is resampled. Each sprite
is a texture the scene graph moves about, and one 15 Hz timer writes positions, which is
why it is cheap: two fullscreen 1440p tanks measured 2% of a core and under 1 W of GPU on
top of idle. (That was before the screens shared one tank. The simulation plus both
screens' redraws now measures 0.22 ms a tick offscreen, 0.3% of a core; the GPU side has
not been re-measured.) Each frame of a sprite is its own always-loaded `Image` with only `visible`
changing, so a tail flick re-reads nothing.

- **The component is `PixelSprite`, not `Sprite`, because QtQuick already has a `Sprite`**,
  and an explicit module import beats a same-directory file. The error it produces is
  "Cannot assign to non-existent property", which does not point at the name.
- **The water is not drawn at all** — it is the black `Rectangle` — and the light rays were
  removed rather than dimmed, since anything over it stops it being black. Keep the
  scenery dark or transparent: the distant hills are a one-pixel outline filled with black.
- **The black is pure; the Mocha is everywhere else.** It was neon with a glow first, then
  tried in full Mocha with `base` to `crust` water, which matched the desktop but lost the
  contrast. Pastels on black kept both. An outline is a dim rim in the fish's own colour, since
  a dark one vanishes on black.
- **The fish at the back of the tank are recoloured, not dimmed** (`distant()`, the `_far`
  sprites). A darkened warm pastel is brown, so at 60% opacity on black every far clownfish
  and goldfish turned the colour of mud. They are cool grey shapes that keep a quarter of
  their own colour, and they swim at 70% speed.
- **A jellyfish beat has to change strength with direction.** With one fixed thrust it only
  ever drifts one way and pins itself to the top of the tank.
- Clock digits are `glyph_*.png`, a 5x7 font at 3 tank pixels per dot. Text from PAM is real
  text instead, outside the scaled item, because PAM can say anything and scaling a `Text`
  up blurs it.
- **A black plate sits behind the clock and the password box**, because pastel fish are as
  bright as the digits and read as part of them when they cross. It is invisible on black
  water and fades out with the rest. The cost is that a fish passing it is cut off in a
  straight line.

### One tank across the monitors, and its visitors

`Ocean.qml` is the simulation and `Aquarium.qml` is only a view of it. Each lock surface
gets the same `Ocean` from `Lock.qml` and draws its own stretch of the water. The screens
are laid side by side **ordered by their position** (`ShellScreen.x`, then `y`), and only
the outer edges of the leftmost and rightmost screens are glass. A fish swimming off one
screen comes in on the next.

- **Only what travels is shared**: the fish, jellyfish, crabs and shark. Scenery and bubbles
  stay in place, so each screen keeps its own, as it always did.
- **Each screen keeps its own whole-number scale**, so a fish changes size as it crosses
  from a 1080p panel (x4) to a 1440p monitor (x5). Matching them would mean resampling,
  which is the one thing the tank never does. Positions are rounded in world pixels before
  each screen subtracts its offset, so a fish on the seam is drawn on the same column by both.
- **Screens of different heights each show the whole water column.** The world is as tall
  as the shortest one, and a taller one stretches the depth over its own water (`yScale`,
  1 on equal screens), so a fish keeps roughly the same height on screen as it crosses.
  This is common: `floor(height / 270)` makes a 1280x800 laptop's tank 400 pixels tall
  against a 1080p monitor's 270. The first version aligned them by the sand instead, which
  left the top third of that laptop with no fish.
- **Stress-tested offscreen** for 22 simulated minutes each (shark every 4–8 s), on: one
  1080p screen; two 1440p; 1280x800 + 1080p; four mixed screens given out of order, with a
  negative x, a portrait 1440x2560, a 2560x1080 ultrawide and a 4K; a vertical stack; and
  800x600. Nothing left the water and the shark always left the tank. A vertical stack is
  treated as if its screens stood side by side, so the fish cross from the right edge of
  one to the left edge of the next. Re-run on the same layouts plus 3440x1440 when the
  great white came in, with half the visits big: each shark stayed between the surface and
  the sand, was the only one drawn, and always left.
  **A fish's turn can carry it fully past the outer glass for a moment** (up to ~40 px),
  because a turn is a glide down to a crawl. That is how it has always behaved: the same
  harness on the code from before the great white counted as many such ticks, and none of
  them were fish fleeing.
- **The roster is dealt for the whole width.** The fish count is per 480 tank pixels of
  *all* the screens, and there are two tetra schools per screen's worth, so two screens
  carry as many fish between them as they did as two tanks.
- **A screen arriving or leaving deals the fish again**, after a 150 ms settle, because the
  surfaces of one lock come up a few milliseconds apart and building on the first one alone
  would put every fish on one screen. A resize with the same screens only moves the glass.
  Verified in a nested Hyprland: removing an output under the lock and adding one back
  re-dealt across two screens and then three, with no errors. The re-deal sends the shark
  away until its next visit.
- **The `Ocean` is measured through the first view.** Every screen draws the same sprites,
  so `place()` reads sizes from `views[0]`'s Repeaters. This happens after the models are
  assigned, when every view has instantiated them.

**The shark** (`shark_*.png`, 62x27) is a visitor. Its first visit
comes 20–60 s in, and later ones every 60–150 s (`sharkFirst`/`sharkGap`). It comes in
through the glass on one side and crosses every screen at 22 tank px/s, about 45 s across
two 1440p monitors. It may double back once, and only while it is in the middle half, so
it never turns back out the way it came in. It never catches anything. It drifts towards
the nearest near fish ahead of it and sometimes lunges to 50.

**The fish flee it.** The fear zone is an ellipse around the shark that reaches 70 px in
front of it and 24 px behind, so fish scatter ahead of it and close in behind it. A
frightened fish darts: it flips on the spot instead of slowing down to turn, swims at
`28 + 1.3 x base`, and heads up or down out of the shark's line. It also leaves its
school, and the school re-forms once the panic (1.2–2.2 s after the last scare) wears off.
Fish at the back of the tank flee too, but the shark does not hunt them. A fish cornered
against the glass stays inside and escapes by depth. Jellyfish and crabs ignore the shark.

**A quarter of the shark's visits are a great white instead** (`shark_big_*.png`, 104x49,
the largest sprite; `bigSharkChance`). It is drawn at its own size in `make_sprites.py`,
not scaled up from the shark: a 2x sprite would make every one of its pixels four of the
tank's, which is the resampling the tank never does. It has a darker back than the shark
(`overlay0` against `overlay2`), so the two cannot be taken for each other at a glance,
and its white belly meets the back along a jagged line, with gills, a black eye and teeth.
It is still the shark's visit, so the two never meet, the diver takes turns with it the
same way, and it uses the same timings. Everything else is in `sharkKinds`, one row per
shark:

| | shark | great white |
|---|---|---|
| cruise / lunge (px/s) | 22 / 50 | 18 / 40 |
| fear zone ahead / behind / above and below | 70 / 24 / 30 | 100 / 32 / 40 |
| a frightened fish darts up or down | 24–44 | 32–56 |
| hunts a fish up to … ahead, … off its line | 110 / 50 | 150 / 70 |
| tail beat / bob | x1 / 1.5 px | x0.7 / 2 px |

It takes about 50 s to cross the 3440x1440 monitor here. Over two simulated hours with
the real timings on that monitor, 9–12 of about 50 shark visits were the great white:
one every 10–13 minutes.

`setSharkKind()` sets the size before `enterShark()` places anything, since where it
starts outside the glass depends on its width. `Aquarium.qml` has one sprite per shark and
hides the one not in use, as it does for the diver's poses.

**The diver** is the other visitor. Its first visit comes 45–120 s in, and later ones
every 150–300 s (`diverFirst`/`diverGap`). It has two poses: `diver_rise_*` (21x32,
upright) to sink in feet first through the surface and rise back out, and `diver_swim_*`
(53x17, flat) for the visit. It sinks in at a random point along the whole width, swims
two or three legs of 60–180 px at 10 px/s, pausing 2–5 s after each, then rises straight
up. A visit is about 90 s. Its flutter kick is `wiggle()` for the flat pose and `kick()`
for the upright one, which shears rows instead of columns. The wetsuit is blue, not black,
because a black one would vanish on black water.

- **It is tracked by its centre**, not its corner, because the two poses are different
  shapes. `x`/`y`/`w`/`h` are the current pose's box, recomputed every tick, so `show()`
  in `Aquarium.qml` draws it like anything else. Each view has one sprite per pose and
  hides the one not in use.
- **Its breath is shared, not per screen**: a pool of 20 bubbles in `Ocean.breath`. A
  breath every 3–5 s lets out 3–5 bubbles from the regulator, and they rise to the surface
  wherever the diver is, across the seam if need be. The pool peaked at 17 in use over two
  simulated hours. A breath that finds the pool empty is skipped rather than grown,
  because a Repeater's model is fixed between builds.
- **The fish keep their distance; they do not flee** (`shy()`). A fish inside an ellipse
  22 px beyond the diver's box turns away at its normal pace and moves up or down out of
  the diver's level. Its vertical move is a nudge on top of its own drift, because a
  puffer drifting at its own rate was still on the diver's head when the diver arrived.
  School followers and fish at the back are left alone, as with the shark's prey: a school
  goes where its leader goes.

**The two visitors take turns** (`leave()`). Neither comes in while the other is in the
water, and the one leaving gives the other a 10–25 s quiet spell. If the other has been
kept waiting past its time, it goes next. Without that, whichever visitor had the shorter
gap came back every time before the other got in: the first version gave one 17 visits
and the other none in a 22-minute run. Over two simulated hours with the real timings:
47 shark visits, 23 diver visits, never both at once.

To see them: `qs -p …/preview.qml` and press **S**, **B** (the great white) or **D**.
Neither preview leaves the shark to chance: S is always the shark and B the great white.
`preview-all.qml` brings the shark in after 3–5 s and quits after a minute; with
`AQUARIUM_VISITOR=bigshark` it brings the great white and quits after 90 s, and with
`AQUARIUM_VISITOR=diver` the diver, quitting after 100 s. `lock-test.qml` has
`qs ipc -p …/lock-test.qml call locktest shark` (or `bigshark`, or `diver`).

Idle: 10 s after the last key or mouse movement the clock and box fade and the cursor hides,
and a half-typed password is cleared. `SystemClock` ticks every second though the display
reads to the minute, because a timer stops during suspend and a minute-long tick could show
the wrong time for up to a minute after waking.

### Testing a lock

A bug here is a locked-out session, so nothing gets tried on the real one first.

- **A nested Hyprland is the safe place, and it can do what the real session should not**:
  kill the lock mid-way, freeze it, add and remove outputs under it (`hyprctl -i <sig>
  output create headless`). Start it with `HYPRLAND_NO_SD_VARS=1 HYPRLAND_NO_SD_NOTIFY=1
  Hyprland -c <scratch.lua>` so it leaves the session's systemd environment alone, and give
  it a bright `misc.background_color`: `grim` still works under a lock, and one pixel then
  says whether it is locked.
- **`lock-test.qml` takes the PAM service from the environment.** A scratch directory holding
  `auth required pam_permit.so` or `pam_deny.so` exercises both outcomes with no password and
  without counting towards faillock. `lock.qml` has no such override, and no IPC.
- **Shadow `systemctl` and `notify-send` in `PATH` when testing `lock.sh --suspend`.** A real
  `systemctl suspend` from a nested test suspends this machine, not the nested one.
- **`lock-test.sh [seconds]` is the one for the real session.** It unlocks itself when the time
  is up, kills a hung lock 15 s after that, and falls to hyprlock if the lock ends badly.
- A test that has to kill a lock leaves the nested session locked; start another lock to take
  over, as the fallback would. Use `pgrep -x`, not `pgrep -f`, which matches its own shell.

**Verified on the desktop:** a real suspend and resume through this lock (NVIDIA, two
monitors). **Not yet verified on a laptop:** closing the lid, and the tank's power draw.

## Idle and lock (hypridle)

`hypr/hypridle.conf` is two rules — a `lock_cmd`, a `before_sleep_cmd`, and a single
300 s listener that locks. A second 300 s listener only creates and removes
`$XDG_RUNTIME_DIR/pip.idle`, Pip's "you have gone quiet" marker (see **Pip, under the
agents list** in the Herdr section); it touches nothing about the display or the session. Every path funnels through `lock_cmd`, which is `lock.sh` (see
**The lock screen (aquarium)**), and that is what stops a second lock stacking on the first.

`before_sleep_cmd` **was `logindtl lock-session`** — `loginctl` misspelled, so it
silently did nothing and a lid-close or `systemctl suspend` resumed straight to an
unlocked desktop. The only thing that ever locked this machine was the manual
`SUPER+SHIFT+L`, which runs hyprlock itself and so hid the bug. That fix stands.

### There is no DPMS in this file, and re-adding it is the trap

This file used to carry three `hyprctl dispatch dpms on/off` lines — an
`after_sleep_cmd` restore and a 360 s blank with its `on-resume`. Under a Lua config
`hyprctl dispatch dpms on` compiles as `hl.dispatch(dpms on)` and is a syntax error, so
**all three were dead for this config's entire history** and hypridle had never once
driven DPMS. Commit `4fa4ae2` rewrote them into the correct Lua-expression form. They
went live, and both paths that then started running left a machine with a black screen
and no way back short of a hard reset:

- **`after_sleep_cmd`** — resume from `SUPER+SHIFT+L` or a lid close came back with the
  display dead. **On the laptop and on the desktop**, which is what rules out
  `monitor_utils.lua`: `internal_panel()` finds no eDP/LVDS/DSI connector on a desktop,
  so every entry point there returns early and the file is inert. `hypridle.conf` is the
  only thing the two machines share that changed.
- **the 360 s blank** — the screen went dark on idle exactly as designed, then would not
  come back for any input. Reproduced accidentally, mid-session, and it cost a hard reset.

**The first of those two is now explained, and it was a typo.** The repaired lines were
written `hl.dsp.dpms({ state = "on" })`, and the field is **`action`** — an unrecognised
field falls back to `TOGGLE_ACTION_TOGGLE`, silently, returning `ok` (see **`hyprctl
dispatch` takes a Lua expression** above for the verification). All three lines were
therefore *toggles*. `after_sleep_cmd` fires on a resume with the screen already on, so it
toggled DPMS **off** — and `misc:key_press_enables_dpms` and
`misc:mouse_move_enables_dpms` both default to false (confirmed with `hyprctl getoption`),
so no key and no mouse movement could turn it back on. Only a monitor hotplug could, which
is why replugging the cable was the fix. The expression itself was valid Lua and returned
a real `HL.Dispatcher`, which is exactly why the `pcall` check cleared it.

**The 360 s blank is still unexplained, and that is why these lines stay out.** Two
toggles alternate, so blank-on-timeout and restore-on-resume should have cancelled out on
paper; they did not. Either the parity had already been flipped by an earlier
`after_sleep_cmd` toggle in the same session, or a genuine DPMS off does not come back on
this hardware — and the second possibility is the one that matters, because a correct
`{ action = "off" }` line would hit it just the same. Settling it costs an outage per
observation. Fixing the typo would remove the *resume* failure with confidence and leave
the *idle blank* a coin flip, and a backlight saving does not buy that.

**So the lines are gone rather than restored to their broken form** — a dead line that
looks live is exactly what produced this (see the `monitor.added` duplicate-bar story,
which is the same lesson: *repairing* a dead line is a behaviour change, and the change
can be the bug). The comment block in `hypridle.conf` says so at the point of temptation.

If DPMS is ever wanted back, it has to be proven recoverable **first**, and only ever
tested behind a detached timer that re-enables it unconditionally a few seconds later —
otherwise the test is the outage. The cost of doing without it is that the panel stays
powered behind the lock all night. That is the cheaper of the two failures.

## Brave: GPU video decoding

`brave/brave-origin-flags.conf` holds two flags, and `deploy_configs` copies it to
`~/.config`. This section is about `--enable-features=VaapiOnNvidiaGPUs`. The other,
`--password-store=basic`, keeps Brave's cookie key the same under KDE Plasma (see
**KDE Plasma beside Hyprland**). Without the first Brave decodes on the CPU even though
`libva-nvidia-driver` works: `ffmpeg` opens the driver fine, and Brave simply never loads
it. Measured in a throwaway profile on Brave Origin 1.98.63 and driver 615.78.08 (RTX 5070 Ti):

| YouTube, 1440p60 | no flag | flag |
|---|---|---|
| decoder | `VpxVideoDecoder` (VP9) | `VaapiVideoDecoder` (AV1) |
| CPU | 65% | 16% |
| NVDEC | 0% | 5–7% |
| dropped frames | 0 | 0 |

Local 1440p60 VP9, AV1 and H.264 clips went from 47–65% CPU to 7–11%, and screenshots of all
three showed correct colours. `LIBVA_DRIVER_NAME` is not needed: libva found the driver with
it unset.

**Web app launchers skip the flags file.** Only `/usr/bin/brave-origin` reads it, and Brave
writes its `~/.local/share/applications/brave-*.desktop` entries with
`Exec=/opt/brave-origin-bin/brave-origin`, the inner script. `fix_brave_webapp_launchers()`
rewrites that line on every deploy. A web app installed since the last deploy still has the
old line, and so does any launcher Brave has rewritten.

**The first process owns the flags.** With a flagless process running, a second launch through
the flags file exited 0 and left the flag on 0 of 13 processes. So one unrepaired launcher
opened first silently means CPU decoding for that session, and a new flag does nothing until
every Brave window, web apps included, has been closed.

**On AMD the flag is not needed, and it does no harm.** Brave uses VA-API there by default.
The flag lifts a block that applies only to NVIDIA's driver, as its name says. Measured in a
throwaway profile on Brave Origin 1.99.56 with an RX 9070 XT and Mesa 26.2.6, playing local
1440p60 clips. CPU is the total across all of Brave's processes:

| local 1440p60 | no flag | flag |
|---|---|---|
| VP9 | `VaapiVideoDecoder`, 7% | `VaapiVideoDecoder`, 7% |
| AV1 | `VaapiVideoDecoder`, 6% | `VaapiVideoDecoder`, 6% |
| H.264 | `VaapiVideoDecoder`, 5% | `VaapiVideoDecoder`, 5% |

No run dropped a frame. So the file stays as it is: needed on NVIDIA, inert elsewhere.

**To check a running Brave on NVIDIA**, look for the driver in its GPU process:
`grep nvidia_drv_video /proc/<pid of --type=gpu-process>/maps`. **That check cannot work on
AMD.** Mesa's `radeonsi_drv_video.so` is a symlink to the same `libgallium-*.so` that holds
the OpenGL driver, and the maps list the file the link points to. So the maps look the same
whether Brave is decoding or only drawing. Ask Brave instead: start it with
`--remote-debugging-port`, send `Media.enable`, and read `kVideoDecoderName` from the
`Media.playerPropertiesChanged` events. That is how the AMD table was measured. Do not read a
Brave process's `/proc/<pid>/environ`: it held none of the session's variables, while its
parent bash wrapper's did.

**Not yet verified:** a video playing across suspend and resume, and Brave decoding on an
Intel GPU.

## Superwhisper (dictation)

Hold **Right Ctrl** to dictate. Superwhisper is not a package: its own installer puts it
in `~/.local/share/superwhisper`, runs it as `superwhisper.service`, and installs a timer
that updates it every 6 h. **The binds are generated by Superwhisper, not written in this
repo**: saving its shortcut settings (the GUI, or `superwhisper shortcuts set hold
RightControl`) writes `~/.config/superwhisper/shortcuts.lua` — `hl.bind`s plus an
`hl.on('input.keyboard.key')` handler that pipes key edges to its daemon over a
`shortcut-bridge` process.

`setup_superwhisper()` in `install.sh` does three things:

- **Installs it only where it is missing**, from `https://tux.superwhisper.com/install.sh`
  (downloaded to a temp file, then run). It is never re-run to update — the vendor's
  timer does that — so the network script runs once per machine. The installer is
  unattended: it `sudo pacman -S --needed --noconfirm`s its own dependencies.
- **Runs after `deploy_configs`, and that order is load-bearing.** The installer finishes
  with `superwhisper shortcuts apply`, which refuses without `hypr/bindings.lua` (below).
- **Seeds the keys from `SUPERWHISPER_SHORTCUTS` only on a machine with no
  `shortcuts.lua` yet**, checked *before* the installer runs, because a successful install
  writes one with Superwhisper's own defaults. After that the settings window owns them.
  Enforcing them on every deploy was considered and rejected: it silently undoes a key
  changed in the GUI, which is exactly how keys get changed — the first draft of this
  feature reverted a RightControl picked there back to RightAlt. Setting a key makes
  Superwhisper `hyprctl reload`, so from a TTY the step installs and leaves seeding to the
  next run inside the session.

**`minisign` is in `PACMAN_PKGS` for the installer's sake.** It verifies the release
tarball's minisign signature only if `minisign` is *already* on the machine, and its own
dependency list installs it only afterwards — so without that line, every first install
skipped the signature and relied on SHA-256 over HTTPS.

Superwhisper writes into three directories in `CONFIGS`, and each file is in
`.gitignore` so `--pull` cannot commit it: `hypr/bindings.superwhisper-*.bak` (a backup on
every shortcut save), `wireplumber/wireplumber.conf.d/superwhisper-keep-inputs-ready.conf`
(its "keep microphone ready" setting adds and removes it — a committed copy would force
that setting back on with every deploy), and `fish/conf.d/superwhisper.fish` (a PATH line
the installer adds only when `~/.local/bin` is not on PATH).

`hypr/bindings.lua` is the hook, and `hyprland.lua` requires it **last**, so an error in a
generated file Hyprland did not write cannot stop `look`/`input`/`rules` loading. It
exists for two reasons, both measured:

- **Superwhisper assumes Omarchy's layout and refuses to save without it.** With no
  `~/.config/hypr/bindings.lua`, `shortcuts apply` exits 1 ("Shortcuts need Hyprland's Lua
  configuration, and …/bindings.lua does not exist") and writes no `shortcuts.lua` at all,
  so the key chosen in the GUI does nothing and nothing says why.
- **What Superwhisper writes into it is an absolute `/home/<user>` path** — a
  `-- Superwhisper managed shortcuts BEGIN/END` block appended to the live copy, which
  `dofile`s the generated file. That is a machine-specific line, so the repo's file loads
  the generated one itself from `$XDG_CONFIG_HOME` (or `$HOME/.config`), guarded on it
  existing. A deploy overwrites the live file and drops the block, and the binds survive
  because of the loader; when both are present the generated file's own
  `package.loaded["superwhisper.shortcuts"]` guard makes the second load a no-op
  (verified: two Superwhisper binds, not four). **Leave the block out of a commit after
  `--pull`.**

`KeybindsHelp.qml` and the README name Right Ctrl, which is a copy of a value that lives
in Superwhisper's settings and in `SUPERWHISPER_SHORTCUTS`; change all of them together.

## Herdr (terminals and coding agents)

The Herdr app (`herdr-app`) is a GPU desktop app for terminals and coding agents.
herdr-core (`hc`) runs the terminals, and they keep running when the window closes. Like
Superwhisper, it is not a package. `setup_herdr()` runs the vendor installer
(`https://releases.herdr.dev/app/install.sh`) **only where the app is missing**. The
installer puts the app in `~/.local/share/herdr-app`, puts `herdr-app` in `~/.local/bin`,
writes a launcher entry, and installs herdr-core from its own installer if there is none.
After that the app updates itself and the core. No sudo, and a failure is a warning.

**The repo ships seven files, deployed one by one, not through `CONFIGS`:** the look,
which is `herdr-app/settings.json` (the `catppuccin-latte`/`catppuccin-mocha` light/dark
pair, plus JetBrainsMono Nerd Font and Cantarell, both already in `PACMAN_PKGS`) and the
two theme files in `herdr-app/themes/`; and Pip, which is `mods/pip/main.js`,
`mods/pip/mod.json` and the layout that gives it a spot, `layouts/main-pip.json` (see
below). Herdr ships no Catppuccin theme. `~/.config/herdr-app` is mostly Herdr's own,
rewritten on every start: about a megabyte of docs and type files, its icons, mods and
layouts, `view.json`/`window.json`, agent state under `data/`, telemetry and a live
socket. Herdr also writes `gpui-kit.d.ts` (812 KB) and `jsconfig.json` into *every* mod
folder, Pip's included. A whole-directory `--pull` would bring all of that into git. So
`deploy_configs` copies the named files out, and `pull_configs` copies back only those.
Copying Pip's folder back by hand does the same thing, and it did once (`a7ac875`), so
those two files are in `.gitignore` too. To ship a new theme, copy it into
`herdr-app/themes/` by hand once.

Things to know, from the `AGENTS.md` Herdr writes into that directory:

- **Herdr applies `settings.json` and themes live**, so a deploy takes effect in a running
  window with nothing to restart. An invalid file is ignored, Herdr keeps the last good one,
  and it writes the reason to `settings.error`.
- **The app writes `settings.json` itself**, for example when the zoom keys are used, so
  that file behaves like `btop.conf`: a deploy resets what was changed in the app, and
  `--pull` is how such a change gets into the repo.
- **The theme picker's choice lives in `layouts/.state/`, which is not shipped.** Herdr's
  `main` layout sets no theme of its own, so on a fresh machine `settings.json` decides it.
  On this machine the picker and `settings.json` name the same pair.
- **The themes are deployed whether or not the app is installed yet**, so the first start
  after `setup_herdr` already has them. The deploy runs before the installer, and the
  installer does not touch `~/.config/herdr-app`.

### Pip, under the agents list (`herdr-app/mods/pip`)

Pip is a pixel critter in its own block between the Agents list and the sidebar footer,
driven entirely by Herdr's own agent status (`agents()`, which re-renders the mod on every
change). Nothing has to tell it anything:

| Herdr says | Pip |
|---|---|
| an agent is `blocked` | comes to the middle and knocks: paws on the glass, a rattle, a "Claude needs you!" sign in the theme's `blocked` colour, naming the space |
| an agent is `done` | dances under bursts of confetti, with a "Claude's done!" sign in `done`'s colour |
| any agent `working` | gets to work, and every 40-75 s walks off to do something else: types at a laptop, reads a book, stacks blocks, hunts a bug, or thinks until a lightbulb goes on (below) |
| nothing going on | wanders, blinks, faces you; every 20-45 s kicks a ball about, chases a butterfly, smells a flower, digs something up, or yawns and stretches (below) |
| you are away | naps, and says hello when you are back |

A click goes to the agent it is pointing at (`agent.focus`); otherwise it pets it. Herdr
turns `done` into `idle` once you look at that agent, so looking is what ends the dance.

- **It lives in `main-pip`, a copy of Herdr's `main` layout, and copies never get Herdr's
  updates.** Shipped layouts are read-only and replaced on every start, so adding a block
  takes a copy (`herdr-app do layout.clone '{"name":"main","as":"main-pip"}'`). To pick up a
  newer `main`: clone it again, insert
  `{"id": "pip", "type": "block", "size": {"px": 112}, "content": {"mod": "pip"}}` before
  `sidebar-footer` in the sidebar column, and copy the result into the repo. The 112 is
  mirrored as `BLOCK_H` in `main.js`.
- **Herdr keeps which layout is shown in its own `shared.json`, and that gives two
  cases.**
  - **Herdr has never run.** There is no `shared.json` yet, so `deploy_configs` writes
    `{"layout":"main-pip"}` and the first start shows Pip. Verified on a fresh
    `HERDR_APP_HOME` built exactly as the deploy builds it: seeded, it started on
    `main-pip` with Pip's greeting and no errors; unseeded, on `main`. Herdr keeps the
    key, adds its own, and still shows its welcome.
  - **Herdr has run.** The file is Herdr's and is never written.
    `use_herdr_pip_layout()` switches a running Herdr still on stock `main` over to
    `main-pip`, leaves any other choice alone, and does nothing while Herdr is closed.
- **It is drawn from rectangles in the theme's ANSI colours** (`ansi5` body, `ansi1`
  cheeks, `ansi2` grass), so it follows the theme and needs no image files. Each sprite row
  is drawn as runs of one colour, not one element per pixel. The face is carved in as
  holes, so the eyes show the sidebar behind it.
- **It measures its block without Herdr's zoom.** `on_size_change` reports the size with
  the zoom in it, and everything Pip places is zoomed again, so `main.js` divides by
  `settings().zoom`. Without that, at 120% Pip stood below the block's bottom edge, cut
  off with the grass. It was found on Windows, where a fresh Herdr started at 120%. Here
  `settings.json` pins `zoom` at 1.0, which hid it; the zoom keys would have shown it
  until the next deploy reset the zoom. The fix is verified on Windows at 100% and 120%,
  not yet on this machine.
- **All motion is native; the timers only decide.** `.loop()` does the hops, the knock
  rattle and the pulsing paws, `.frames()` the "z Z", and `.transition()` the walking and
  every one-shot effect. A confetti burst is drawn at its start and given its landing spot
  40 ms later, and Herdr animates the fall and the fade. It cannot be a `.loop()`, which
  swings there *and back*, so confetti would float back up. The 500 ms tick (where to walk,
  when to blink, the next burst) redraws only when something changed. Herdr redraws the
  whole window on any mod redraw, so a timer that only animates costs real battery.
  For the same reason a spent particle (heart, confetti, spark) is dropped **without a
  redraw of its own**: each has faded to nothing by its expiry, so it leaves at the next
  one. Asking for a redraw to remove it was a third of all redraws while an agent worked.
- **At the desk.** The desk is tucked one column into Pip's 14-wide sprite (`DESK_TUCK`),
  whose right-hand column is empty while it faces the desk, so the keyboard starts against
  its body and the two typing paws (`WORK_PAWS`) are one-pixel nubs on the keys. The first
  version put the keyboard a gap away, and the arm that reached it was a long bar at cheek
  height that read as something sticking out of its face. Arriving sets `facing` to 1 for
  good, so a pet or a break does not turn it back the way it walked in. The screen
  shimmers between 0.8 and 1 opacity, not lower: yellow dimmed further on the dark sidebar
  is khaki, the trap the aquarium's far fish fell into. Breaks (a glance at you, or a
  stretch with its paws up) stop the sparks, since its paws are off the keys. The stretch
  arms are not used for the party dance: its wag puts the tail in the same column and the
  two make one long bar.
- **Working is five activities, and it moves between them** (`ACTIVITIES`,
  `startActivity`). Each lasts 40-75 s, never the same one twice running, and work always
  opens at the laptop. Each has a sprite constant, a case in `workTick` (decisions) and one
  in `renderActivity` (drawing), all placed from Pip's own `this.x`, so a resize cannot
  leave a prop behind. A prop is drawn see-through from the moment Pip sets off and faded in
  by the redraw that ends the walk.

  | | |
  |---|---|
  | `type` | the laptop above; breaks only happen here |
  | `read` | a book held up, cover out, as wide as Pip from its row 5 down, so only the top row of the eyes shows and they read as looking down. A page flicks over the top every 4-6 s and the eyes go back to the left |
  | `build` | a 3-2-1 pyramid beside it, a block dropped in every 2-3 s with a hop; a cheer (the stretch pose) at the top, then it fades and starts again. A block never takes the colour of one it touches, or the two read as one shape |
  | `bugs` | a ladybug comes in from the far side and wanders the grass; Pip creeps after it crouched (the sleep pose's shorter sprite, eyes open), always facing it, and pounces after 3-5 moves. Facing the way it walked looked like running away from a bug coming towards it |
  | `think` | eyes up at a cloud with three twinkling dots, then a lightbulb over its head and a hop |

  More agents working makes all of it faster (`pace()`). Two things were tried and
  dropped: a magnifying glass for the bug hunt, which cannot be drawn legibly at 4 px a
  pixel (it read as a tiny robot), and a bulb inside the thought cloud, which does not fit.
  Twinkles fade all the way to 0, since a yellow held at a fifth is khaki.
- **Idle is wandering plus five pastimes** (`PASTIMES`, `startPastime`, `pastimeTick`).
  `this.act` is `{ kind: "wander", until }` while it wanders, and every 20-45 s (10-25 s
  for the first) it does one pastime start to finish, never the same twice running, then
  goes back to wandering. Each is a few `step`s timed by `nextAt`, drawn by the same
  `renderActivity` as the work activities.

  | | |
  |---|---|
  | `ball` | rolls in from the far side and stops short of Pip; Pip kicks it away from itself, it bounces off the edge and back, again, and the last kick sends it out |
  | `butterfly` | flits about above its head; Pip follows underneath with its eyes up, jumping at it now and then, until it flies off the top |
  | `flower` | grows out of the grass beside it, opens, Pip smells it (hearts), it fades |
  | `dig` | crouched and bobbing, dirt flying out behind; a hole, and a gem or a star rises out of it to over its head, paws up |
  | `yawn` | eyes shut and mouth open, then a stretch |

  Five things came out of watching them, each worth keeping:
  - **The ball game is kick-away-and-rebound because the sidebar is too narrow for
    anything that gets Pip round the ball.** At 207 px wide Pip is a quarter of the
    width. Walking round to the far side went through the ball, and a leap over it
    landed on it whenever the ball was near the edge, which is where it usually stops.
  - **A `.loop()` cannot be a one-off arc.** It is not timed from when it starts: a
    leap written as one loop over the walk hopped twice. Two `.transition()`s with a
    timer between them (up, then down) did land in time, which is how to do one.
  - **The ball stops short of Pip**, on the side it came in from. Rolled to the middle
    of the grass, it stopped on top of Pip.
  - **The butterfly stays above Pip's head**, with lower wings as well as upper ones:
    lower, it sat on Pip's face, and two flat wings read as a propeller.
  - **The flower is `.p.p.` / `ppypp` / `.ppp.`.** A plus shape on a stem read as a
    grave marker, and its colour is never teal, beside a green stem.
- **Away is the screen locked, or no input for 5 minutes.**
  - Idle is hypridle's second 300 s listener, which keeps `$XDG_RUNTIME_DIR/pip.idle`.
    It needs a deploy, which restarts hypridle. On Wayland nothing else can see global
    input, and hypridle's view includes inhibitors: a video that holds off the lock also
    holds off the nap.
  - Locked is `lock.sh`'s guard: it holds an `flock` on
    `$XDG_RUNTIME_DIR/aquarium-lock-$WAYLAND_DISPLAY.guard` for the whole lock, its
    hyprlock fallback included, and the kernel drops it if the script dies. Pip `stat`s
    the guard once a minute for `major:minor:inode` and reads `/proc/locks` every 2 s
    (`readTextFile`, or `cat` if that comes back empty). A held lock shows there as
    `FLOCK ADVISORY WRITE <pid> 00:3e:<inode>` and is gone on release. **It must never
    test the lock by taking it**: a probe holding the flock at the instant `lock.sh`
    starts makes `lock.sh` think a lock is already up, and it exits without locking.
  - Typing your password clears the idle marker but the guard is still held, so the hello
    waits for the unlock. Nothing needs replaying: Herdr keeps `blocked` and `done` until
    you act, so whatever an agent did while you were gone is still on show.
  - **On Windows** (`window().platform` is `"windows"`) there is no hypridle or `lock.sh`.
    WarrenTool's tray app keeps `%LOCALAPPDATA%\WarrenTool\pip.away` while the PC is
    locked, the screensaver is running or nothing has been touched for 5 minutes, and
    clears it when it starts. `setupAway` watches that one file, with no guard. It is
    found from `home()`, since Folder Redirection never moves `AppData\Local`, so nothing
    is `exec`'d there. Verified with the marker made by hand: Pip napped within 2 s and
    said "welcome back!" when it went.
- **`herdr-app do pip.demo-knock`** (`demo-party`, `demo-work`, `demo-busy`, `demo-sleep`,
  `demo-off`) previews a mood; `demo-busy` is three agents working, for the pace, and
  `demo-idle` is none at all. `pip.work-type` (`work-read`, `work-build`, `work-bugs`,
  `work-think`) switches activity, or remembers it until work starts, so it can be sent
  before `demo-work`; `pip.idle-ball` (`idle-butterfly`, `idle-flower`, `idle-dig`,
  `idle-yawn`) does the same for idle, before `demo-idle`. Mod commands
  arrive through `nextCommand()`. The demo agents have no address, so a click pets.
- **Testing:**
  - `herdr-app check ~/.config/herdr-app/mods/pip` loads the mod and renders it once,
    with no timers and no async.
  - `herdr-app status` lists `errors`.
  - `herdr-app shot <png>` saves the app's own frame even when the window is covered;
    crop it to the sidebar.
  - **A whole fresh Herdr can be tried without touching yours.**
    `HERDR_APP_HOME=<dir> herdr-app` opens a second window on its own config folder.
    It talks to the same herdr-core, so it sees the same terminals: use only `status` and
    `shot` on it, never `space.close`/`tab.close`/`pane.close`, and close it by its PID.
    `window.close` quits on Linux, and sent without the variable it would quit yours.
  - **Keep that folder's path short.** The control socket is `<dir>/herdr-app.sock`, and a
    Unix socket path over 108 bytes fails with "path must be shorter than SUN_LEN". The
    session scratchpad was too deep; `$XDG_RUNTIME_DIR/<name>` works.
  - Verified that way: every demo mood, the real idle marker, and lock detection. Lock
    detection used a temporary copy of the mod pointed at a scratch guard flocked exactly
    as `lock.sh` does, never the real guard, because holding that would stop a real lock.
  - Verified with real agents (2026-11-20): an Antigravity terminal going `blocked` made
    Pip knock, and one finishing in a tab you were not looking at made it dance. Pip never
    checks which program an agent is. **An agent that exits leaves no `done`**: Herdr
    clears a terminal's status once its shell is back in front, so a run that ends with
    the program quitting goes from `working` straight to nothing, and Pip does not react.
  - Not verified: hypridle writing the marker after a real 5 minutes (needs the deploy),
    and a real lock.
- **It replaced a kitty-window version (`littlebuddy`)**, which needed its own Claude Code
  hooks to learn what Herdr already knows. That version was never committed or deployed,
  so nothing is in `ORPHANS` for it, and its hooks are gone from `~/.claude/settings.json`.
- **The same three files ship in [WarrenTool](https://github.com/moffatwarren/WarrenTool)**
  (`herdr-app/`), whose `install.bat` puts Pip into Herdr on Windows the way
  `deploy_configs` and `use_herdr_pip_layout` do here. Keep them identical in both repos:
  a change to `main.js` here goes there too, and the other way round.

`vulkan-icd-loader` is in `PACMAN_PKGS` because the app `dlopen()`s `libvulkan.so.1`
rather than linking it, so nothing depends on the loader for Herdr's sake (`ldd` lists
only libxcb/libxkbcommon, which kitty brings in). The GPU's Vulkan driver itself is
hardware-specific and is left to the distro's driver setup.

**Not yet verified:** a fresh install through `setup_herdr`. The installer's download was
read, not run. The installed path (the app present, and the step printing "installed; it
updates itself"), the deploy and the pull were tested in a scratch `$HOME`.

## btop (Catppuccin Mocha)

`btop/` is `btop.conf` plus `themes/catppuccin_mocha.theme`. btop is bound to
`SUPER+T` (`binds.lua`) and floats centred at 1200x800 (`rules.lua`,
`btop-float`), so it is one of the more visible windows in the session; it was
the last thing still wearing the retired **noctalia** palette.

btop ships 41 themes in `/usr/share/btop/themes` and **none of them is
Catppuccin**, so this is a user theme. btop also reads `~/.config/btop/themes`,
which is where `deploy_configs` puts it. `color_theme` in `btop.conf` names the
file without its `.theme` suffix — the two have to be edited together.

Three things to know:

- **btop rewrites `btop.conf` itself.** `save_config_on_exit = true`, so every
  quit regenerates the file from btop's own template — which means a comment
  added to the repo's copy does **not** survive a round trip through the live
  machine, and a `--pull` after using btop's options menu is the normal way
  settings land back here. Do not put load-bearing notes in `btop.conf`; they
  belong in the `.theme`, which btop only ever reads.
- **An unset colour key falls back to btop's built-in *default* theme**, not to
  anything else in the file — so a partially-themed file silently mixes a stock
  blue-on-white banner into a Mocha window. Six keys cover the process box's
  banners and its "following" row (`proc_pause_bg`, `proc_follow_bg`,
  `proc_banner_bg`/`_fg`, `followed_bg`/`_fg`) and only 4 of the 41 shipped
  themes set them, which is exactly why they are easy to leave out.
  **`log_level = "DEBUG"` makes btop name every key a theme omits** on startup,
  in `~/.local/state/btop.log` — that is how the six were found.
- The four box outlines are deliberately four different accents (mauve CPU,
  green memory, maroon network, blue processes) rather than one colour, which
  is what the noctalia theme did — it painted all four the same grey.

Banner foregrounds are `crust`, not a light colour: Mocha's accents are pale
pastels, so text on top of one has to be dark. It is the same pairing kitty
uses for its active tab (`#11111b` on mauve).

## GTK / thunar (Catppuccin Mocha)

`gtk-3.0/` and `gtk-4.0/` theme every GTK app — thunar above all, plus the file
chooser, gnome-text-editor and the portal dialogs — to the same Mocha palette as
`quickshell/Theme.qml`.

**There is no Catppuccin GTK theme installed.** The theme is stock
`adw-gtk3-dark` (`adw-gtk-theme`, in `extra`); it declares every colour it uses
as a named GTK colour, and a user `gtk.css` loads *after* the theme, so
`gtk-3.0/mocha.css` repaints it by redefining those names. Nothing is forked, so
an adw-gtk3 update cannot leave a half-updated theme behind. The upstream
`catppuccin/gtk` was considered and rejected: it is archived, it bakes the accent
into the package, and it puts the theme outside the repo.

`gtk.css` is the entry point (one `@import`) and `mocha.css` is the palette.
Widget rules go in `gtk.css`, below the import — never in `mocha.css`, which is
colour declarations only so the two GTK versions stay diffable against each other.

Surfaces follow the bar: content is `base` (as the bar slab and every hover panel
are), chrome — headerbar, sidebar — is the recessed `mantle`, popovers and cards
step up to `surface0`, and the accent is `blue`, the same one the clock menu's
today disc and swaync's normal-urgency stripe use.

Seven things to know before editing:

- **The GTK4 palette is declared twice, and both are load-bearing.**
  `@define-color` is what libadwaita ≤ 1.5 reads; the `:root { --window-bg-color:
  … }` custom properties are what GTK 4.16+ actually resolves. Set only one and
  you get a half-recoloured window whose broken half depends on the installed
  libadwaita. GTK3 has no `:root` form — don't add one there.
- **`.sidebar` alone does not colour thunar's shortcuts pane.** The pane *does*
  carry the class, but it is a `GtkTreeView`, and a treeview paints the `view`
  background (`@theme_base_color`) over it — so the sidebar came out the same flat
  base as the file list. `gtk-3.0/gtk.css` has a `.sidebar treeview.view` rule for
  exactly this. The false negative is worth remembering: probing with
  `.sidebar { background: magenta }` looked like "the class doesn't match",
  because the only magenta that showed through was where the translucent row
  selection composited against it.
- **`headerbar_bg_color` does nothing for thunar** — it has a menubar and toolbar
  in a plain window, not a `GtkHeaderBar`, so its top chrome is `window_bg_color`.
  The setting is not dead; it is what colours the apps that *do* use a headerbar.
- **The GTK3 legacy names are set explicitly even though adw-gtk3 derives them.**
  Thunar's `GtkTreeView`/`GtkIconView` read `theme_base_color` and friends
  directly. Redundant today, and a cheap hedge against adw-gtk3 rearranging its
  own derivations.
- **Folder icons are images; CSS cannot touch them.** They are the dominant
  colour in a file manager, so `papirus-folders -C cat-mocha-blue --theme
  Papirus-Dark` recolours them, from `apply_gtk_theme()` rather than from a
  first-install-only step — it is how a new machine gets the colour at all,
  and it is idempotent. It does *not* need to run to survive a
  `papirus-icon-theme` upgrade (which does reset the folder symlinks it
  owns): `papirus-folders-catppuccin-git` ships a `PostTransaction` pacman
  hook that re-applies the last used colour. Call it **without** `sudo` —
  it re-execs itself under sudo and forwards `USER_HOME`/`XDG_DATA_DIRS` in
  the process. Note it both *provides* and *conflicts with* plain
  `papirus-folders`, so listing both in `PARU_PKGS` fails the whole
  transaction.
- **The `papirus-folders` call is wrapped in an `if`, and must stay that way.**
  It calls `fatal` for a colour the installed theme lacks, and its sudo re-exec
  fails on a declined password prompt. Either one, under `set -e`, aborts the
  deploy *after* `deploy_configs` but *before* `get_wallpapers` and
  `normalize_hyprlock_wallpaper` — a half-finished install over folder colours.
  It warns and carries on instead. The `gsettings` calls beside it are
  deliberately **not** guarded: the schema comes from `gsettings-desktop-schemas`
  (pulled in by `gvfs`, in `PACMAN_PKGS`) and `dconf` is a hard dependency of
  gtk3/gtk4, so a failure there means something genuinely wrong.
- **`apply_gtk_theme()` ends with `thunar -q`.** GTK reads its stylesheet once at
  startup and thunar stays resident as a daemon after its last window closes, so
  on an *update* the new colours would not show until the next logout — which
  reads as the deploy having done nothing. It closes any open thunar windows.

`apply_gtk_theme()` also mirrors the theme into gsettings. `settings.ini` is only
read by GTK3 apps; `xdg-desktop-portal-gtk` and every GTK4/libadwaita app read
`org.gnome.desktop.interface` instead, so without it the portal file chooser
thunar opens is still stock Adwaita. Its values must be kept in step with
`gtk-3.0/settings.ini` by hand.

Two things `--pull` drags in, both in the repo `.gitignore`: `gtk-3.0/bookmarks`
(thunar's sidebar bookmarks — per-machine, and deliberately *not* shipped, so a
deploy's `cp -rf` leaves the live one alone) and `gtk-4.0/thumbnail.png`. The
`noctalia.css` these configs replaced is ignored for the same reason — deploying
`gtk.css` drops the `@import` that referenced it, but the orphan file stays on
disk until removed by hand.

## The rest of the palette

kitty, hyprlock and `voidsddm/configs/catppuccin.conf` (selected by
`ConfigFile=` in `voidsddm/metadata.desktop`) are Mocha in full. Three smaller
ones are worth a note:

**nvim.** `nvim/lua/plugins/colorscheme.lua` is the whole of it. Without a spec
naming one, LazyVim loads **its own default, tokyonight** — `example.lua` is
inert (`if true then return {} end` at the top) and nothing else sets a
colorscheme, which is how the editor stayed the one Tokyo Night window on a
Catppuccin desktop. `catppuccin/nvim` needs `name = "catppuccin"`, since the
repo is called `nvim` and the directory it lands in is what `colorscheme`
resolves against. It is pinned in `lazy-lock.json` already — LazyVim ships it as
an optional colorscheme — so nothing new is cloned. The name used is
`catppuccin-mocha`, not bare `catppuccin`: the plugin registers one colorscheme
per flavour, so naming the flavour means the editor cannot drift if `flavour` is
changed or the background is toggled. `install.colorscheme` in
`lua/config/lazy.lua` is separate — it dresses lazy.nvim's own install screen on
a first launch, before any of this is cloned, hence the `habamax` fallback
beside it.

**nvim's Mocha is one off from everything else's, on purpose.** Read the live
highlights and `Normal` is `#1e1e2f`, not the `#1e1e2e` in `Theme.qml` — every
palette entry is +1 on its blue channel. That is catppuccin.nvim, in
`palettes/init.lua`, working around
[kitty#2917](https://github.com/kovidgoyal/kitty/issues/2917): kitty punches the
background out of a program whose colour *exactly* matches its own, so an
un-offset nvim would come up transparent. It applies whenever
`KITTY_WINDOW_ID` is set, which it always is here — `config.terminal` is kitty
and `kitty/kitty.conf` sets `background #1e1e2e`, the very value that triggers
it. Do not "fix" the mismatch, and do not chase it by editing the palette.

**Hyprland's window borders are Mocha but `border_size = 0`.** They draw
nothing today. The colours are set anyway (mauve → lavender at 45°, `surface1`
inactive) so that raising the width is a one-line change rather than a change
plus a palette hunt — otherwise the first thing back on screen would be the only
off-palette element left in the session. `decoration.shadow.color` in
`look.lua` is still a generic `0xee1a1a1a` rather than `crust`; it is visible
(shadows are on), so it is the one deliberate leftover.

**The fish prompt is `fish/functions/fish_prompt.fish`**, a powerline strip drawn in
plain fish — no starship or oh-my-posh. A rounded `blue` segment holds the CachyOS glyph
and `user@host`, a `teal` one the directory, and a `mauve` one the git branch when there
is one, all with `crust` text. It works by shadowing `fish-pure-prompt`'s `fish_prompt`
in `vendor_functions.d`; pure is still installed, and its `fish_prompt` *event* handler
is what prints the blank line between prompts. The glyphs are `\uXXXX` escapes for the
same reason the QML's are.

**`haakonlife`** is a fish command that prints Haakon Life's play time and leaderboard
stats from the game's live Firebase database. It only reads. It is two files:
`fish/functions/haakonlife.fish` is one line, `node ~/.config/haakonlife/stats.mjs`, and
`haakonlife/stats.mjs` (in `CONFIGS`) does the work. Fish autoloads anything in
`functions/`, so the deploy's `cp -rf` is all either needs. `nodejs` is in `PACMAN_PKGS`
for it alone: nothing else in either list pulls node in.

**The leaderboards need the game's own repo checked out in `~`, as `haakonlife` with any
capitals.** The script reads the list of boards from its `js/game.js` and the card count
from `js/cardlist.js`, so a new game's board shows up without editing anything here.
`findRepo()` takes the folder in the home directory whose name lowercases to `haakonlife`
and has a `js/game.js`, because the checkout is `~/haakonlife` on some machines and
`~/HaakonLife` on others, and a fixed name broke the boards on whichever didn't match.
`HAAKONLIFE_REPO` points it elsewhere. Without the repo it still prints the play time and
says it could not read the boards. It starts from `homedir()`, not the `/home/warren` the
live copy was written with, for the same reason as **Nothing is machine-specific any
more**.

**`OFFICE CHAMPION` is the game's own standings, and must stay that way.** It is
`fameStandings` in `js/game.js` redone: every board's top ten earns 10 points for 1st
down to 1 for 10th, 1st is a crown, and points rank it, then crowns, then the name. Being
#1 there is what gives the in-game crown, so a number here that differs from the Hall of
Fame's is wrong. Two things keep them the same. A row reads as the game's `boardRows`
reads it, so one with no `t` still counts. And a holiday's boards are dropped from
everything until the date in the game's `SEASON_FROM`, with `FAME_GROUPS` saying which
boards belong to it. That is how the game keeps out scores from trying the games early.
Checked against the game's `fameStandings` source run on the same live data: same top
ten, same points.

**Its local times come from `date`, not from Node.** Node gets its timezone rules from
ICU's built-in tz database, not from `/usr/share/zoneinfo`, and that copy can be behind.
ICU 78.3 ships tz 2026a, which predates BC's move to permanent UTC-7 on 1 Nov 2026, so
after that date `toLocaleString()` printed every "last" time an hour behind the system
clock (tzdata 2026f), and "Today" began at 1 a.m. `localClock()` sends every timestamp,
plus `00:00 today`, through one `date -f -` and formats with the offsets that come back.
If `date` fails it falls back to Node's own answer.

**`tailscalereceive`** (`fish/functions/tailscalereceive.fish`) is the Tailscale menu's
"tailscale file get" footer as a command: it moves files sent to this PC into
`~/Downloads`. Unlike the footer's `tailscale.sh --getFile` it passes
`--conflict=rename`, so a file whose name is taken arrives with a number added instead of
staying in the inbox with an error. It is there for Plasma, whose Tailscale tray icon
cannot receive files (see **KDE Plasma beside Hyprland**).

**`export-clients`, `deploy-server` and `psfservercheck`** are the FPS game's commands.
Each is one line that runs the script of the same name in `~/FPS`, which is the game's
own repo, so on a machine without that clone they fail with fish's "Unknown command".
They are here so a fresh install has them. The packages the scripts call are in
`PACMAN_PKGS`: `rclone` (`export-clients` uploads the zips to Google Drive through the
`gdrive:` remote, which `rclone config` sets up once per machine), `zip`, and `rsync`
(`deploy-server` copies the server build to Unraid). Godot .NET and the .NET SDK are not:
the scripts find a downloaded Godot themselves and say what is missing.

**The screenshot editor's default pen is `red`** — `ScreenshotEditor.qml`'s first
swatch. Red rather than one of the accents because it is drawn *on top of*
screenshots of this desktop, which is already largely mauve and lavender. (It was
swappy's `custom_color` until the editor replaced swappy.)

## install.sh conventions

- Runs under `set -euo pipefail` — failures abort rather than half-deploying. `grep`
  calls that may legitimately match nothing need `|| true`; conditionally-set variables
  need `${var:-}`.
- **Never call `read -p` inside a `while read … < <(…)` loop** — the loop redirects
  stdin and the prompt silently consumes the loop's data instead of user input. This
  already caused a real bug; `prompt_preserve_groups` uses `mapfile` into an array for
  exactly this reason.
- Paths resolve from `$SCRIPT_DIR`/`$REPO_ROOT`, never a hardcoded `~/Linux-Setup`, so
  the repo works cloned anywhere.
- Packages install as one `pacman` transaction plus one `paru` transaction. One bad
  package name fails the whole transaction. `nvim` and `ttf-font-awesome` are not
  package names but resolve through `provides` (`neovim`, `woff2-font-awesome`) — they
  are fine, so don't "fix" them into a second entry for a package already listed.
- **A name an installed package of *another* name provides is dropped before `-S`**
  (`to_install()`), and `--needed` cannot do that job. `--needed` skips a name only when
  the package *of that name* is installed, so `nodejs` beside `nodejs-lts-iron` — which
  provides `nodejs` and conflicts with it, pulled in as a dependency of npm/yarn — made
  pacman offer to swap them, and `--noconfirm` answers that `[y/N]` with N: "unresolvable
  package conflicts detected", whole transaction failed, deploy aborted. The test is
  `pacman -T` (satisfied by anything) against the bare `pacman -Qq` list (installed by
  name). `pacman -Q <name>` cannot stand in for the second half, because it resolves
  provides too — `pacman -Q nodejs` answers `nodejs-lts-iron`. A name installed under
  its own name is kept, so `--needed` behaves as before for everything else.
- **A package install.sh itself depends on still has to be in `PACMAN_PKGS`.** `sddm`
  (which owns the theme directory `deploy_configs` copies into) and `avahi` (whose unit
  `apply_system_tweaks` enables) are there for that reason alone, not because anything
  deployed uses them. So are `libnotify` and `wl-clipboard`, which the deployed scripts
  call directly and which otherwise arrive only as dependencies of thunar and cliphist,
  and `curl`, which `weather-forecast.sh`, `pia-region.sh` and `public-ip.sh` all fetch
  with. `curl` cannot actually be missing — pacman itself hard-depends on it — but a
  script calling a binary directly should not rely on arriving as somebody else's
  dependency, which is the whole point of the rule. **`python` is the one where that
  rule bites**: `pia-region.sh` matches the exit IP against PIA's server list in a
  `python3` heredoc (jq over a 2 MB document on every poll is the alternative), and it
  is the only interpreter anything here calls. Without it that script prints nothing
  rather than guessing, so the PIA menu's Region row just reads `Automatic` for ever —
  a silent failure, which is exactly the shape this list exists to prevent.
- **A package the distro's own desktop profile happened to install is still missing.**
  The list was written on a machine CachyOS had already set up as a Hyprland desktop, so
  eight packages nothing here installs were present anyway and nothing looked wrong. On
  an install done *without* a desktop environment they are simply absent, and each one
  fails silently in the way this list exists to prevent: `upower` (`BatteryPill`,
  `BatteryWatcher`, `PowerProfileMenu` — nothing in either list depends on it),
  `pipewire-pulse` (`wireplumber` depends on `pipewire`, not on a pulse provider, so
  `audio-output-toggle.sh`'s `pactl` calls have no server and `SUPER+O` stops working),
  `fish` (`fish` is in `CONFIGS`; the shell was in neither package list), `git` and
  `base-devel` (paru builds `PARU_PKGS` with them, and LazyVim clones its plugins with
  git on first launch), `xdg-desktop-portal-hyprland` (hyprland lists it as an
  **optional** dep, so it never arrives on its own — no screencast),
  `xdg-desktop-portal-gtk` (the portal file chooser `gtk-3.0/mocha.css` themes) and
  `bluez-utils` (blueman pulls only `bluez` itself). The test for this list is not "does
  it work here", it is "what would a machine with nothing but `base` be missing".
- **`PACMAN_PKGS` is CachyOS-only, deliberately.** `paru`, `brave-origin-bin` and
  `localsend` are in the `cachyos` repo and in no Arch repo (`quickshell` and `awww`
  *are* in Arch `extra` — CachyOS only rebuilds them, which is easy to misread from
  `pacman -Si`). One unresolvable name fails the whole `--noconfirm` transaction, so on
  vanilla Arch the run aborts under `set -e` before `deploy_configs` — and `paru` is
  circular there besides, since line 142 calls the tool line 141 was meant to install.
  Supporting Arch means splitting those three out and bootstrapping paru from the AUR;
  it is not a matter of adding a package.
- **A package that only needs installing, not enabling, is worth saying so about.**
  `power-profiles-daemon` ships
  `/usr/share/dbus-1/system-services/net.hadess.PowerProfiles.service` with
  `SystemdService=power-profiles-daemon.service`, so the unit is D-Bus activated the
  moment the bar reads a profile — verified on this machine, which reports it `disabled`
  and `active` at the same time. Adding a `systemctl enable` to `apply_system_tweaks`
  would look like a fix for a fresh machine and would in fact change nothing, which is
  the kind of line that gets copied.
- **The nerd font is verified by codepoint, not by package version.** Several modules are
  nothing but a glyph, and those glyphs are Material Design Icons from Nerd Fonts **v3**,
  which lives at U+F0000 and above. v2 was entirely inside the BMP and has nothing at
  those codepoints at all, so on the old font those modules draw tofu — or vanish
  outright, since `Pill` hides a module whose label came out empty, which makes the
  symptom look like a broken module rather than a missing font. `check_nerd_font()` tails
  `install_packages` and probes two of them (`U+F0200` md-ethernet from `NetworkPill`,
  `U+F057E` md-volume-high from `AudioPill`) with `fc-list ':charset=…'`. The glyph is
  the thing that actually has to be there; a version string is only a proxy for it, and
  says nothing at all about a hand-installed font shadowing the packaged one. It warns
  and carries on, like the `papirus-folders` step — a wrong-looking bar is not a reason
  to leave a deploy half-done.
- **The committed `hyprlock.conf` background is an absolute path**, so it names the
  `$HOME` of whichever machine last committed it. A first install preserves nothing, so
  on another username that path does not resolve and the lock screen has no background.
  `normalize_hyprlock_wallpaper()` re-points it under this machine's `$HOME` — same
  filename if it is there, otherwise any wallpaper — and does nothing when the committed
  path already resolves. It runs after `get_wallpapers`, so the images exist to point at,
  and rewrites the line with `sed` rather than calling `wallpaper-set.sh`, which needs
  the `awww` daemon up. During an install it is not.
- `*.sh` under any deployed `<app>/scripts/` is made executable by a `find` sweep — new
  scripts need no per-file `chmod`. Every `.sh` is committed mode 755 today; the sweep
  stays because a new script easily lands as 644, as `screen-read.sh` did until
  `git ls-files -s -- '*.sh'` caught it.
- **A retired *daemon* needs more than a retired config.** `ORPHANS` deletes files;
  it does not stop a process or close a D-Bus activation path. `retire_swaync()` is the
  worked example — see **Notifications (quickshell)**.
- **A retired *written-out value* needs a migration too, not just a changed script.**
  The rule is the same one `ORPHANS` encodes, applied to file *contents* rather than
  whole files: a script that stops writing something does not unwrite what it already
  wrote. `prune_mime_sweep()` is the worked example — the editor's MIME list went from a
  265-type regex sweep to a curated list, and the 422 stale lines that sweep had already
  put in `~/.config/mimeapps.list` needed `default-apps.sh --prune` to come out. Note it
  asks the *deployed* script, after `fix_permissions`, because only the new script knows
  what the new list keeps. See **The default applications menu (SUPER+D)**.
- **A retired *machine-specific value* needs a migration, not just a deleted entry.**
  Deleting the entry stops defending the value; the very next `deploy_configs` then
  overwrites it, and on a machine that had a real answer there it is gone. If the new
  release keeps that answer somewhere else, something has to carry it across **before**
  the copy. `migrate_audio_icons()` is the worked example — see **Nothing is
  machine-specific any more**. `save_file_manager()` / `ensure_file_manager_default()`
  is the second, and shows the shape when the new home can only be written *after* the
  deploy: capture before `deploy_configs`, apply after `fix_permissions`. See **The
  default applications menu (SUPER+D)**.
- **`reload_session()` is what makes a deploy take effect.** Hyprland parses its config
  at startup and quickshell parses its QML once, so without it new keybinds and a new bar
  wait for the next logout — which reads as the deploy having done nothing, and is exactly
  how a changed `SUPER+SPACE` gets reported as broken. It runs `hyprctl reload`, then
  kills and re-`setsid`s quickshell — unconditionally, so exactly one bar is left however
  the reload treated `exec-once` — and then does the same to **hypridle**, which
  reads `hypridle.conf` once at startup for the same reason the bar reads its QML once.
  Without that a changed timeout or lock command sits there until the next
  logout, which reads as the deploy having skipped the file. Every call is `|| true`: a
  cosmetic reload must not abort a finished deploy under `set -e`.
  **wireplumber goes first, and the bar last, with two seconds between them.** The bar
  binds to the sink nodes wireplumber is publishing at the moment it starts, and
  restarting wireplumber underneath it destroys every one of them — after which the bar
  does *not* re-resolve `Pipewire.defaultAudioSink`. `AudioPill`'s label is then empty,
  and `Pill` hides a module with an empty label, so **the audio module simply vanishes
  from the bar** and stays gone until something restarts it. That is a deploy which
  silently takes a module off the bar, and it reads as whatever QML was edited that day
  having broken it. Measured on a real deploy with the old order (bar, then wireplumber
  1.5 s later): seven `Pipewire error on object N with code -116 no global M any more`
  lines in `qs log` and no audio module; restarting quickshell alone, with nothing else
  changed, brought it back with a clean log; and the new order has neither the errors nor
  the missing module. Starting the bar against a wireplumber that has already finished
  re-publishing is what makes it unreachable, rather than hoping the bar recovers.
  It is the **last**
  step in `main()`, so the bar
  comes up reading everything the earlier steps wrote — including the icon theme
  `apply_gtk_theme` puts in gsettings, which is how `AppLauncher` resolves app icons on a
  machine that has never had one set. With Hyprland not running (installing from a TTY) it
  says so and does nothing.
- **No prompts.** A run is unattended (`sudo` aside). Adding one should be a last
  resort: every prompt that used to be here turned out to be a
  value that could be discovered, deferred to the UI that displays it, or simply always
  applied.

## GPU drivers follow the hardware (`setup_gpu_drivers`)

`install.sh` detects the machine's GPUs and keeps their drivers matched to them, straight
after `install_packages`. `./install.sh --gpu-check` prints what a run would change. It
changes nothing and needs no sudo.

**`chwd` decides which driver a GPU needs.** `chwd` is CachyOS's hardware detection
tool, and it installed this machine's drivers in the first place, as profiles
(`nvidia-open-dkms`, `intel`, `intel-lpmd`). Its profiles in
`/var/lib/chwd/db/pci/graphic_drivers/profiles.toml` cover every NVIDIA generation (open,
580xx, 470xx, nouveau), their laptop `.prime` variants, AMD and Intel, along with the
kernel-module packages and initramfs settings each one needs. So this repo keeps no
driver list of its own. That is why `libva-nvidia-driver` left `PACMAN_PKGS`: the NVIDIA
profile brings it, and listed there it would come back on every run after a swap away
from NVIDIA. `chwd` itself is in `PACMAN_PKGS` because `install.sh` now depends on it.

**It acts only when the hardware has changed.**

- A display device (PCI class 0300, 0302 or 0380) that no installed profile covers gets
  `chwd`'s highest-priority profile for it.
- On a desktop, an installed graphics profile that no device asks for is removed.
- With the same hardware as last time it runs no `chwd` command at all. That matters
  because `chwd` installs with `pacman -S --needed`, which upgrades an out-of-date
  package, and under `--noconfirm` even one held in `IgnorePkg`. Running it on every
  deploy would push the NVIDIA driver past the 620 hold.
- Any installed profile `chwd` offers for a device counts as covering it, not only the
  best one. So a working driver is never swapped because CachyOS ships a new favourite.
  The cost is that a swap between two cards of the same vendor that need different
  drivers (an RTX card for a GTX 10-series, say) is not noticed, and has to be done by
  hand with `chwd -r` and `chwd -i`.

**Three traps in removal, all found on this machine:**

- **`chwd -r` removes with `pacman -Rdd`, which skips the dependency check**, and the
  NVIDIA profile lists packages that are not NVIDIA's. `vulkan-icd-loader` is required
  by gtk4, ffmpeg, mpv and steam, and `lib32-vulkan-icd-loader` by steam. So
  `gpu_remove` first asks pacman what it would refuse to remove, with a dry run
  (`pacman -Rp`, which needs no root), and reinstalls exactly those packages afterwards.
  It also reinstalls anything `chwd` took that `PACMAN_PKGS` or a still-installed
  profile lists. The dry run resolves provides, which is what keeps `nvidia-utils` out
  of that set: `opengl-driver`, which hyprland and aquamarine require, comes from mesa
  too. Of the 11 packages the NVIDIA profile would remove here, pacman refused only the
  two loaders.
- **`pacman -Dk` cannot be the safety check.** `/var/lib/pacman/local/CACHY_UPDATE_NOTICE`
  is a plain file, not a package entry. pacman reports it and never reaches the
  dependency check, so `-Dk` exits 1 and checks nothing. Verified in a scratch
  database: with that file present, a package with every dependency missing raised no
  error.
- **An older `chwd` left files the current profile does not know about.** This
  machine's NVIDIA install also wrote `/etc/mkinitcpio.conf.d/10-chwd.conf`, which
  forces the nvidia modules into every initramfs. The installed copy of a profile
  (`/var/lib/chwd/local/...`) still carries the hook that removes it, and that copy is
  what `chwd` removes by. As a backstop, `gpu_stale_files` deletes any file under
  `mkinitcpio.conf.d` or `modprobe.d` that carries `chwd`'s "automatically generated"
  line and that no installed profile mentions, then rebuilds the initramfs with
  `limine-mkinitcpio`. Removing the NVIDIA profile also puts back the `kms` initramfs
  hook it had taken out, which AMD's early KMS needs.

**A laptop never has a profile removed.** A switched-off dGPU (supergfxctl, envycontrol,
a firmware MUX) can drop off the PCI bus and look exactly like a card that was taken out.
A new driver is still installed there. The removal is printed as a command to run by
hand. **Nothing is removed if the new driver failed to install**, and nothing at all
happens when `chwd` lists no display device.

**The NVIDIA hold is released once NVIDIA is gone**, meaning no NVIDIA display device and
no NVIDIA profile installed. Its twelve names are taken out of every `IgnorePkg` line,
other held names stay, an emptied line goes back to the stock `#IgnorePkg   =`, and the
old file is kept as `/etc/pacman.conf.before-gpu-change`. The result is written only if
`pacman-conf` can read it. The hold is never added from here: on a fresh machine that
would pin the broken driver in place rather than keep it out.

**Nothing else in the config assumes NVIDIA.** `env.lua` sets the NVIDIA variables only
when the boot GPU is NVIDIA, `system-stats.sh` reads amdgpu, and the WirePlumber HDMI rule
matches any GPU's HDMI audio. Brave's `VaapiOnNvidiaGPUs` flag only concerns NVIDIA. On AMD,
Brave decodes in hardware with or without it (see **Brave: GPU video decoding**).

**Tested with stand-ins** for `chwd`, `sudo` and pacman's `-Qq`, with everything else
(including `pacman -Rp`) run against this machine's real database:

- **An AMD swap on a desktop:** installs `amd`, removes the NVIDIA profile, reinstalls
  the two loaders, deletes the leftover files, rebuilds the initramfs and releases the
  hold.
- **The same swap on a laptop:** installs `amd` and removes nothing.
- **Unchanged hardware:** makes no sudo call at all.
- **A failed install:** removes nothing.
- **An empty `chwd` listing:** does nothing.

The rewritten `pacman.conf` was read back with `pacman-conf`.

**Verified on a real swap** (2026-11-11: RTX 5070 Ti out, an AMD card in, the Intel iGPU
kept). pacman's log shows the order the tests predicted:

- `chwd -i amd` installed `vulkan-radeon`, `lib32-vulkan-radeon`, `xf86-video-amdgpu`,
  `cachyos-drm-awaiter` and `opencl-mesa`.
- One second later, `chwd -r nvidia-open-dkms` removed the same 11 packages the dry run
  had listed, the two loaders among them.
- 13 s after that, the two loaders were reinstalled.
- `chwd`'s own removal deleted `10-chwd.conf` and `10-chwd-kms.conf`, so the backstop had
  nothing to do. The initramfs rebuild the removal triggered ran the `kms` hook for both
  kernels, with no errors.
- Every installed package's dependencies are satisfied. Since `pacman -Dk` cannot check
  that here, the check was
  `pacman -Qi | sed -n 's/^Depends On *: //p' | tr -s ' ' '\n' | grep -vx None | sort -u | xargs pacman -T`,
  which printed nothing and exited 0 over 1,550 dependency strings.
- Hyprland 0.57.2 runs on the AMD card.

**The first boot from the rebuilt initramfs is clean too.** The boot that ran the swap
still logged `NVRM: No NVIDIA GPU found.`, from the old initramfs that forced the nvidia
modules in. The reboot after it:

- loaded no nvidia module and logged no `NVRM` line;
- had amdgpu bring the card up with no errors;
- brought up both monitors at their full modes, 2560x1440 at 240 Hz and at 170 Hz;
- set no NVIDIA variable in the session, because `env.lua` reads the AMD card as the boot
  GPU;
- had the bar's `system-stats.sh` read the AMD card, not the iGPU: `Navi 48 [Radeon RX
  9070/9070 XT/9070 GRE]`, with its load, VRAM, temperature and power.

**Verified the other way too** (2026-11-24: the AMD card out, the RTX 5070 Ti back in):

- `chwd -i nvidia-open-dkms` installed driver 620.73.04 and the module packages for both
  kernels (`linux-cachyos-nvidia-open`, `linux-cachyos-lts-nvidia-open`), with
  `libva-nvidia-driver` and `egl-wayland`. Nothing held it back: the AMD swap had released
  the hold. See **NVIDIA 620.70.06 broke every login** for why that was fine this time.
- `chwd -r amd` removed six packages, and `gpu_remove` put three back:
  `linux-firmware-amdgpu` (required by `linux-firmware`, found by the dry run),
  `gst-plugin-va` (listed by the Intel profile) and `cachyos-drm-awaiter` (listed by the
  NVIDIA profile).
- The NVIDIA profile wrote only `10-chwd-kms.conf`, which takes the `kms` hook out. It no
  longer writes the `10-chwd.conf` that forced the nvidia modules into the initramfs last
  time.
- Every installed package's dependencies are satisfied (the same `pacman -T` check), and
  `--gpu-check` afterwards printed "drivers match the hardware".

The first boot after it loaded nvidia 620.73.04, with `modeset` and `fbdev` both `Y`, and
loaded no nouveau. An SDDM login brought Hyprland 0.57.2 up on DP-3 at 3440x1440, 160 Hz.
`env.lua` set `LIBVA_DRIVER_NAME` and `__GLX_VENDOR_LIBRARY_NAME`. Look for them in a
child's environment, such as quickshell's. **Hyprland's own `/proc/<pid>/environ` never
shows them**, because it holds the environment Hyprland was started with, before
`hl.env` ran. Brave's GPU process loaded `nvidia_drv_video.so`.

One regression, fixed: `nvidia-smi` on 620 prints `temperature.gpu` with a fraction
(`31.79`). `system-stats.sh` accepted whole numbers only, so the power-profile menu
silently lost its GPU temperature row.

**Not yet verified:** suspend and resume on driver 620.73.04. `nvidia-suspend`,
`nvidia-resume` and `nvidia-hibernate` are all disabled, and `/proc/driver/nvidia/params`
reports `UseKernelSuspendNotifiers: 1`, which hands suspend to the kernel's own notifiers
instead of those units. Do not enable the units on the strength of "disabled" alone. A
real suspend through `lock.sh` settles it. Suspend on the AMD card was never verified
before it came out.

## The polkit agent (`hyprpolkitagent`)

A polkit authentication agent is the password dialog behind `pkexec` and every
"authentication required" D-Bus call. polkitd was always running here, but until
2026-12-08 nothing in the session registered an agent, so every such request failed
without asking. `hyprpolkitagent` is in `PACMAN_PKGS` and `autostart.lua` starts it.

**What forced it was Fortnite.** Easy Anti-Cheat Linux v2 installs a native service on
the host the first time a protected game starts (`/usr/local/bin/easyanticheat_eos`,
with systemd units), and its setup gets root by running `pkexec`. With no agent, the
game said only "Easy Anti-Cheat service installation failed with 2. See service log for
details." `eac-status` passed every check, because the boot side was fine.

**The log that names the cause is not the one in the Wine prefix.** The prefix's
`AppData/Roaming/EasyAntiCheat/service.log` holds the *Windows* half, which installed
fine and says `Operation 1 completed successfully`, so it reads as nothing wrong.
The native half logs to `~/.cache/com.epicgames.easyanticheat/service.log`:

```
Root privileges required. Running install with pkexec.
pkexec auth failed.
Operation failed with 2.
```

Expect the agent to be needed after the first install too. The setup runs as
`verify-and-install` on every launch, and its usage text (quoted in
[epic-games-launcher-snap#2](https://github.com/kenvandine/epic-games-launcher-snap/issues/2))
has an "outdated" result. So an EAC update most likely means `pkexec` again. That part
is read, not observed.

**It starts after the environment update, in the same `exec_cmd`.** The unit carries
`ConditionEnvironment=WAYLAND_DISPLAY`, checked against the systemd user manager's
environment, which `dbus-update-activation-environment --systemd` fills in. Started as a
separate `exec_cmd` beside it, the two race, and a start that wins is skipped with no
error. The unit is not `enable`d: `graphical-session.target` is reached here, so
enabling it would also work, but it would be the one thing the session starts that is
not in `autostart.lua`.

**`reload_session` starts it too**, because `autostart.lua` runs only at login: the
deploy that installs the package would otherwise leave `pkexec` with nothing to ask
until the next one. `systemctl --user start` on a running unit does nothing, so a
deploy never makes a second agent.

**Not yet verified:** the EAC service installing through the dialog, and a login
starting the agent from `autostart.lua`. On 2026-12-08 the agent was started by hand,
and Fortnite had not been launched since.

## Services (`enable_services`)

**This is the step that decides whether a fresh machine can log in at all.** `sddm` is
in `PACMAN_PKGS`, `deploy_configs` puts `voidsddm` in `/usr/share/sddm/themes` and names
it in `/etc/sddm.conf.d` — and until this function existed, nothing ever *enabled* the
unit. The only `systemctl enable` in the repo was `avahi-daemon`. So a CachyOS install
done without a desktop environment ran the whole script successfully, printed
`Hyprland is not running -- the new config applies at next login`, and then had no next
login: the first reboot landed on a TTY holding a fully configured session it had no way
to reach. Two other units had the same shape — NetworkManager, which `WifiMenu` and
`NetworkPill` read through, and `bluetoothd`, which `BluetoothPill` talks to — both
installed by `PACMAN_PKGS` and neither running.

`enable` is a no-op on an already-enabled unit, so like `apply_system_tweaks` these run
every deploy rather than behind a "first install?" question.

- **sddm is enabled without `--now`, and that matters.** It takes a VT, so starting it
  from inside the very session it is meant to launch pulls the display out from under
  Hyprland. It is a boot-time unit; the next boot is when it should first run.
- **`[ -L /etc/systemd/system/display-manager.service ]` is what decides whether a
  display manager is already installed — never `readlink`'s exit status.** `readlink -f`
  canonicalizes a path whose last component does not exist and **still exits 0**
  (verified: on a missing name it echoes the query path back). So the obvious
  `dm="$(basename "$(readlink -f …)")"` yields `display-manager.service` on exactly the
  machine this function exists for, which reads as "some other DM is in charge" and
  skips the one enable that matters. A machine that genuinely has gdm or ly is left
  alone, which is the branch that made the guard look necessary in the first place.
- **NetworkManager is skipped where `systemd-networkd` is active**, because enabling it
  alongside leaves two daemons fighting over the same interfaces.
- **bluetooth is *not* guarded on an adapter being present.** `bluetoothd` with no
  hardware just idles, and guarding would mean a dongle plugged in later found nothing
  listening. `BluetoothPill` hides itself when there is no adapter anyway.
- **Every branch is guarded rather than left to `set -e`.** A service that will not
  enable is worth a warning, not a deploy that stops *after* the configs are already
  copied — the same rule `papirus-folders` follows in `apply_gtk_theme`.

## System tweaks (`apply_system_tweaks`)

Four settings that `deploy_configs` cannot do: the `avahi-daemon` unit, the
`xdg-terminal-exec` → kitty symlink, gnome-text-editor's whitespace display (which lives in
gsettings), and thunar's date column. All four are idempotent, so they run on every deploy
rather than behind a "first install?" question.

**Thunar's dates are `THUNAR_DATE_STYLE_SHORT`**, which reads "Today at 14:05:12",
"Yesterday at …", the weekday for the last week, then the date with the time. Thunar's
default is `SIMPLE`, which says only "Today". The setting is one `xfconf-query` call on
`/misc-date-style`, not a shipped `xfce4/xfconf/xfce-perchannel-xml/thunar.xml`: thunar
writes that file itself (window size, column widths, the last view), the way btop rewrites
`btop.conf`, so shipping it would reset all of that on every deploy. `-n` creates the key on
a machine that has never set it, and a second run just sets it again. It is wrapped in an
`if`, because `xfconf-query` needs the session bus, and a failure there should give a
warning, not stop the deploy. An open Thunar window picks the change up at once.

They used to sit behind that question alongside optional Tailscale/PIA installers and a
global git identity prompt, all of which are gone — see **Nothing is machine-specific any
more**. The automatable halves of `tailscale_commands.md` and `pia_install.md` are
therefore *not* in `install.sh` any more; those files are back to being lookup notes like
the rest.

## KDE Plasma beside Hyprland (`KDEplasma_Setup/`)

`KDEplasma_Setup/install.sh` adds KDE Plasma to a machine this repo has already set up,
so either desktop can be chosen at the SDDM login screen. `KDEplasma_Setup/PLAN.md` is
the reasoning, and is the place to read before changing either. The short version:

- **A hand-picked package list, never `plasma-meta`**, which brings
  `plasma-login-manager` (a second display manager) and `kde-gtk-config` (which rewrites
  this repo's GTK files in both desktops).
- **Every shared setting has one owner.** Hyprland keeps the GTK files, gsettings and
  `mimeapps.list`. Plasma gets its own `*rc` files.
- **KDE Wallet is switched off, not removed**: kio and plasma-workspace require it.
- **Its only change to `Hyprland_Setup/` is `--password-store=basic` in
  `brave/brave-origin-flags.conf`.** Without it, Brave uses KWallet's key under Plasma,
  and cookies set there cannot be read back in Hyprland.
- **Tailscale's own tray icon (`tailscale systray`) starts in Plasma only**, from an
  autostart entry with `OnlyShowIn=KDE;`. It connects, disconnects and picks an exit node;
  receiving files is the `tailscalereceive` fish command, which works in both desktops.
- **RustDesk starts through XWayland in Plasma** (a wrapper behind copies of its launcher
  entries). KWin cannot refuse a Wayland app's request for every key, which Hyprland's
  `no_shortcuts_inhibit` rule does, and an X11 window cannot make that request.
- It writes a Plasma setting only if it is not set yet, so a re-run never undoes a
  change made in System Settings. `--check` reports whether a Plasma session has changed
  anything Hyprland uses.

## Not code

The top-level `*.md` notes (everything but `README.md` and this file) are personal command references. The automatable parts of
`tailscale_commands.md` and `pia_install.md` were kept manual; all of them
(`git_command.md`, `hyprctl_commands.md`, `nmcli.md`, `mount_instructions.md`, `systemctl_commands.md`,
`write_iso_commands.md`, and the troubleshooting half of `package_management.md`) are
lookup notes and deliberately stay manual. `README.md` is the human-facing half of this
file — install, `--pull`, the keybinds and the directory layout. Keep the two in step;
the internals (the architecture, the bar modules, the traps) live here, not there.
