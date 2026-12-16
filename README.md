# Linux-Setup

Personal Hyprland desktop configuration for CachyOS/Arch — Hyprland (Lua config),
a quickshell bar with matching app launcher / clipboard / wallpaper overlays
and notifications, a pixel-art aquarium lock screen with hypridle, kitty, fish,
a Catppuccin Mocha GTK theme (thunar and the file chooser) and an SDDM theme.
Everything that draws is Catppuccin Mocha — the bar, the terminal, GTK apps,
btop, neovim, the login screen and the lock screen, whose water is pure black.

This repo is the source of truth. The live system is a deployed copy of it, so
**edit the configs here, in `Hyprland_Setup/<app>/`, not in `~/.config/<app>/`** —
a deploy overwrites the live copy.

## Install

Clone anywhere (paths resolve from the repo, not a hardcoded `~/Linux-Setup`) and
run the one entry point:

```sh
git clone <this repo>
./Linux-Setup/Hyprland_Setup/install.sh
```

It installs the packages and deploys the configs, and handles both a first-time
install and a routine update — there is no separate `update.sh`. It asks no
questions and runs unattended apart from `sudo`. The one starter wallpaper in
`wallpapers/` is copied into `~/Pictures/wallpapers` if it is not already there;
the full collection lives in its own repo.

Nothing in it is specific to the machine it runs on. There is no first-install
mode and no set-up to answer: audio outputs are configured in the bar's audio
menu and stored under `~/.cache`, and the laptop screen is identified from its
display connector at runtime rather than being named in a config file. The one
value a deploy still carries across is the chosen wallpaper, which `SUPER+W`
records in `hyprlock.conf`. Updating a machine that predates the
audio menu carries its old headphone and bluetooth sinks into it as icons, once.

GPU drivers follow the hardware. CachyOS's `chwd` decides which driver a card needs.
`install.sh` installs one for a card that has none, and on a desktop it removes a driver
whose card is gone, reinstalling anything other software still needs. With the same
hardware it changes nothing. After swapping a graphics card, run
`install.sh --gpu-check` to see what it will do without changing anything.

Two apps that are not packages are installed by their own installers, only where
they are missing, and then update themselves: Superwhisper (dictation) and Herdr
(terminals and coding agents, themed Catppuccin Mocha like everything else).

KDE Plasma can be installed beside Hyprland afterwards, to swap between the two at the
login screen: run `KDEplasma_Setup/install.sh` from Hyprland, log out, and pick
Plasma (Wayland). `KDEplasma_Setup/PLAN.md` explains what it changes and why.

Tailscale and PIA are not installed from here — see `tailscale_commands.md` and
`pia_install.md`. Their bar modules hide themselves when the tool is absent.

## Pulling live changes back

If changes were made directly in `~/.config`, bring them into the repo before a
deploy destroys them:

```sh
./Linux-Setup/Hyprland_Setup/install.sh --pull
```

This adds and overwrites, but never deletes, and it does drag machine-specific
values into the repo — review with `git diff` before committing.

```sh
./Linux-Setup/Hyprland_Setup/install.sh --help
```

## Keys

| Bind | Does |
|---|---|
| `SUPER+RETURN` / `SPACE` / `E` / `B` | terminal / launcher / default file explorer / default browser |
| `SUPER+SHIFT+E` | thunar, regardless of the default file explorer |
| `SUPER+W` / `SUPER+SHIFT+W` | wallpaper picker / random wallpaper |
| `SUPER+V` | clipboard history |
| `SUPER+K` | this keybind list, on screen |
| `SUPER+D` | default apps — which one opens links, code, video, images, folders |
| `SUPER+N` / `SUPER+SHIFT+N` | notification centre / mute notifications |
| `SUPER+S` / `SUPER+ALT+S` | screenshot a region into the annotation editor (the wheel zooms, right-drag pans) / copy a region's text (OCR), or its QR code's link |
| `SUPER+CTRL+S` | record a region — press again to stop |
| `SUPER+L` / `SUPER+SHIFT+L` | lock / lock and suspend |
| `SUPER+O` | next audio output |
| `RIGHT CTRL` (hold) | dictate with Superwhisper — the key is set in Superwhisper's own settings |
| `SUPER+SHIFT+Z` | laptop screen off / on (needs an external monitor) |
| `SUPER+CTRL+Z` | swap the two monitors left / right (needs exactly two) |
| `SUPER+M` | send this workspace's windows to an empty workspace on the other monitor |
| `SUPER+CTRL+1`–`0` | send this workspace's windows to workspace 1-10, and follow them |

`Hyprland_Setup/hypr/modules/binds.lua` is the full list, and `SUPER+K` puts a
readable copy of it on screen.

The middle of the bar is the time, with the date to its right. Clicking it
opens one menu with the rest: where you are, the date and the time zone at the top, with a line across
the day showing sunrise, sunset and where the sun is now; the month below that;
and at the bottom the weather now, in large type, with the next 24 hours as a
temperature line under it (the condition and time every three hours), then
the week's forecast and a `Refresh` button.

The bar is also the notification daemon — there is no separate one. The bell
module, right of the network one, shows whether notifications are muted and how
many are unread; clicking it opens the list, and right-clicking it mutes.

Clicking the audio module opens the output and input picker; right-clicking it
mutes. Each output has a switch beside it, and `SUPER+O` steps through the ones
switched on — so a monitor's HDMI audio can be left out of the rotation without
being hidden. Inputs take a radio button, since only one can be the default.

Clicking an output's icon opens a small palette — volume, speakers, headphones,
earbuds, bluetooth, display, TV — and that becomes its icon in the bar and in the popup
`SUPER+O` raises. Worth setting once: nothing can tell headphones from speakers
by the sink name, so a wired headset otherwise just gets the generic volume icon.

The menu lists only the outputs that are plugged in, but the settings for one
that is not are remembered — unplug a headset and plug it back in and it
returns with its switch and its icon as you left them.

Clicking the battery module opens its detail panel — charge, whether it is
charging, and how long is left. Click it again, press Escape, or click anywhere
else to close it.

A small box just left of the power button says whether there are
packages to update: dim and closed when there is nothing, yellow and open with
a count when there is. Clicking it opens the list of what is waiting, split
into repository and AUR packages, with `Update` and `Check` buttons and the
age of the reading. Escape or a click outside closes it.

`Update` opens a small floating terminal running `paru -Syu`, where you can
type the password and answer paru's questions. When it finishes, the bar
re-checks, and the window stays open until you press a key so you can read the
output. `Check` re-checks without updating, and so does right-clicking the
pill. That is how the count catches up after a `paru -Syu` you ran in your own
terminal. The bar also re-checks every ten minutes while anything is pending,
and syncs properly every six hours.

`SUPER+CTRL+S` selects a region and starts recording it, along with whatever
audio is playing on the current output. A red pill with the
elapsed time appears in the bar while it runs, and stops the recording when
clicked — as does pressing `SUPER+CTRL+S` again. Recordings land in
`~/Videos/recordings`, and the path of a finished one is put on the clipboard.

The launcher, the clipboard history and the wallpaper picker are one interface
in three guises — the same quickshell overlay, living in the bar process. Type
to filter, arrows to move, Enter to pick, Escape to cancel. In the clipboard,
`Delete` drops an entry. A right-click on an image opens it in the `SUPER+S`
screenshot editor to mark it up; copying from there adds the marked-up version
to the history. A right-click on text drops it, as `Delete` does.

Herdr's sidebar has a little pixel critter, Pip, under the Agents list. It
keeps an eye on your agents: when one needs you (a permission prompt, a
question) it comes up to the glass and knocks, with a sign saying who; when one
is done it dances under confetti until you look at that agent; while they work
it gets to work, and every minute or so walks off to do something else: typing
at a tiny laptop, reading a book, stacking a pyramid of blocks, hunting a bug
across the grass, or thinking until a lightbulb goes on. It goes faster the more
agents are working. When nothing is going on it wanders about, and now and then
kicks a ball around, chases a butterfly, smells a flower, digs up a gem, or
yawns and stretches. Click it to jump to the agent that wants you, or just to pet it. It
naps while you are away (screen locked, or no keyboard or mouse for 5 minutes)
and says hello when you are back. `herdr-app do pip.demo-knock` (or
`demo-party`, `demo-work`, `demo-busy`, `demo-sleep`, `demo-off`) shows a mood
without waiting for an agent (`demo-idle` for none at all); `pip.work-read` (or
`work-type`, `work-build`, `work-bugs`, `work-think`) picks what it does while
working, and `pip.idle-ball` (or `idle-butterfly`, `idle-flower`, `idle-dig`,
`idle-yawn`) what it does idle.

## Layout

```
Hyprland_Setup/
  install.sh          the only entry point (deploy + --pull)
  hypr/               hyprland, hypridle, hyprlock (the lock's fallback) + the shell scripts
  quickshell/         the bar, the overlays and notifications, one file per module
  aquarium/           the lock screen: one pastel fish tank across every monitor, with visitors
  gtk-3.0/ gtk-4.0/   Catppuccin Mocha over adw-gtk3-dark (thunar, dialogs)
  btop/ fastfetch/ fish/ kitty/ nvim/ weathr/
  voidsddm/ sddm.conf.d/   SDDM theme (deployed to /usr, needs sudo)
  applications/       desktop entries for apps that ship none (superfile), to ~/.local/share
  udev/               udev rules (CPU power for the bar), to /etc/udev/rules.d (sudo)
  superfile/          spf settings: nvim as the editor, zoxide on
  brave/              Brave flags (GPU video decoding, one cookie key for both desktops), to ~/.config
  herdr-app/          the Herdr app's settings + Catppuccin themes, and Pip (a mod) with its layout
  haakonlife/         the script behind the `haakonlife` fish command
KDEplasma_Setup/
  install.sh          KDE Plasma beside Hyprland (run after Hyprland_Setup/install.sh)
  PLAN.md             why each step is there
wallpapers/           one starter wallpaper, seeded into ~/Pictures/wallpapers
*.md                  personal command reference notes (everything but README.md and CLAUDE.md)
```

`CLAUDE.md` documents the internals — the architecture, the bar modules and
the traps found while building them.
