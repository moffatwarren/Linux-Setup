# KDE Plasma beside Hyprland

KDE Plasma installed beside this repo's Hyprland setup, so either desktop can be chosen at
the login screen. `install.sh` in this directory does the install; this file is why each
step is there, and what has been confirmed since. Hyprland stays the main desktop, and
nothing about it changes apart from one line in Brave's flags file (see **Brave**).

**Status, 2026-12-16:** installed on this desktop (Plasma 6.8.4, NVIDIA 620.73.04) and in
use. Facts marked *measured* were checked on this machine. *Read in the source* means
KDE's source code says so, but nobody has tried it. **Check** marks what is still open
(see **Still to check**).

## Decisions

| | |
|---|---|
| File manager | **Thunar in both desktops.** Dolphin is not installed |
| KDE Wallet | **Switched off.** It cannot be uninstalled (see **KDE Wallet**) |
| Shortcuts | **Hyprland's keys for workspaces, closing a window, the browser and the terminal**, plus a few of Plasma's own (see **Shortcuts**) |
| RustDesk | **Starts through XWayland in Plasma**, so it cannot take Plasma's shortcuts (see **RustDesk**) |
| PSF fullscreen | **Hyprland only.** In Plasma the game follows its own window-mode setting |
| Superwhisper | **Not covered.** Its Right Ctrl key is a Hyprland bind |

## Using it

```
Hyprland_Setup/install.sh            first: packages, configs, the SDDM theme
KDEplasma_Setup/install.sh           then, from Hyprland: Plasma and its settings
log out -> SDDM -> choose a session -> log in
KDEplasma_Setup/install.sh --check   any time: has Plasma changed what Hyprland uses?
```

- **SDDM and the voidsddm theme stay.** At the login screen, press **Down** to reach the
  session row, **Left/Right** to choose, and **Up** to go back to the password. The help
  line in `voidsddm/configs/catppuccin.conf` already says this.
- **SDDM remembers the last session.** The picker starts on it (`sessionModel.lastIndex`
  in `SessionSelect.qml`), so a machine you left in Plasma boots back into Plasma.
- **Three sessions are listed**: Hyprland, Hyprland (uwsm-managed) and Plasma (Wayland).
  Pick plain **Hyprland**. That is what this machine uses (*measured*: `start-hyprland`,
  no `uwsm` process). The uwsm session runs XDG autostart, which the plain one does not
  (see **Autostart**), and nothing in this repo has been tested under it.
- **Run one desktop at a time.** Log out of one before logging into the other.
- **After the first Plasma login, by hand:** set each monitor's refresh rate and position
  in System Settings → Display Configuration (KScreen keeps its own layout in
  `~/.local/share/kscreen`, separate from Hyprland's `highrr` rule), untick "Launch at
  start" in CachyOS Hello if it opens, and pick the desktop wallpaper (right-click the
  desktop → Desktop and Wallpaper). The script cannot set that one: Plasma stores it under
  a containment number that `plasmashell` picks on its first start. All three are done on
  this machine.

## What `install.sh` does

It follows `Hyprland_Setup/install.sh`'s conventions: `set -euo pipefail`, lists at the
top, no prompts, safe to re-run, and it never uninstalls anything. In order, it:

1. **Checks** that it is not root, not inside Plasma (see the traps under **Shortcuts**),
   and that the Hyprland setup is deployed, because two of the keys call its scripts.
2. **Installs `PLASMA_PKGS`, then the Catppuccin `PARU_PKGS`**, with the same
   `to_install` filtering. A failed AUR build is only a warning.
3. **Warns if `kde-gtk-config`, `plasma-login-manager`, `sddm-kcm` or `kwallet-pam` is
   installed**, and prints the removal command.
4. **Deploys `brave-origin-flags.conf`**, the same copy Hyprland's deploy makes.
5. **Writes the blueman autostart override.** One it did not write is left alone.
6. **Starts Tailscale's tray icon with Plasma**, if Tailscale is installed (see
   **Autostart**).
7. **Makes RustDesk start through XWayland in Plasma** (see **RustDesk**).
8. **Writes the Plasma settings:** the wallet, the terminal, ten desktops, Baloo off, the
   power settings, the hot corner off, the icons, cursor and colour scheme, the lock
   screen picture, and the shortcuts with their five `.desktop` files (see **Settings
   for Plasma alone** and **Shortcuts**).
9. **Prints what to do next.**

**A setting is written only if it is not set yet.** Plasma owns these files once it has
run, so a second run never undoes something changed in System Settings, the same lesson
as Superwhisper's keys in `CLAUDE.md`. It reads the user's own file to decide, not
`kreadconfig6`, which would also answer from `/etc/xdg`. The `.desktop` files, the
RustDesk wrapper, the blueman override and the Tailscale autostart entry belong to the
script, so it rewrites those.
**A new key added to the script reaches this machine only if Plasma has not stored that
action yet**; after a Plasma session KWin writes every one of its actions to the file, so
a key changed later is changed by hand, as the ones under **Shortcuts** were.

**`--check`** changes nothing. It reports the excluded packages, the GTK files against
the repo, gsettings against `settings.ini`, the folder default as each desktop sees it,
the wallet and `org.freedesktop.secrets`, blueman, Brave's flag, and which key Brave's
cookies are under. *Measured* on 2026-12-16, after Plasma sessions and from inside one:
every line ok, and all 1,141 of Brave's cookies `v10`.

**Nothing goes into Hyprland's `CONFIGS`**, and it does not touch `Hyprland_Setup/`,
except for the Brave line, which lives there because Hyprland's deploy owns that file.

## The one rule: every shared file has one owner

Both desktops run as the same user, with the same `~/.config`, the same dconf database
and the same D-Bus session. If both desktops write a setting, whichever session ran last
decides it, and the other session gets that value. `Hyprland_Setup/install.sh` only
restores its own copy when it runs, so changes build up between deploys. Worse,
`--pull` would copy Plasma's version into the repo.

| Shared setting | What in Plasma writes it | Decision |
|---|---|---|
| `~/.config/gtk-3.0`, `gtk-4.0`, gsettings `org.gnome.desktop.interface` | `kde-gtk-config` | **Not installed.** GTK apps use Mocha in both desktops |
| `/etc/sddm.conf.d` | `sddm-kcm` | **Not installed** |
| `display-manager.service` | `plasma-login-manager` | **Not installed** |
| Brave's cookie encryption key | Brave itself, which picks KWallet when it sees KDE | **Pinned** with `--password-store=basic` |
| The password store (`org.freedesktop.secrets`) | `kwalletd6` and `ksecretd` | **Switched off.** Hyprland has none either |
| The login keyring (PAM) | `kwallet-pam` | **Not installed** |
| XDG autostart | Plasma runs these entries; plain Hyprland does not | **blueman hidden in Plasma** |
| `~/.config/mimeapps.list` | System Settings, Default Applications page | **Shared.** Thunar is the folder default there |
| `~/.config/kdeglobals` | every Plasma appearance page | **Plasma owns it.** The script sets the terminal, icons and colours once. KDE apps in Hyprland follow it (**Check**) |
| `~/.config/fontconfig/fonts.conf` | the Fonts page, when anti-aliasing changes | **Leave those options alone in Plasma** |
| the default cursor | the Cursors page | **Set in `kcminputrc`**, which only Plasma reads. *Measured*: nothing has written `~/.local/share/icons/default`, and gsettings' cursor is still `default` |

`--check` watches the rows that matter most to Hyprland.

## Packages: a short list, not `plasma-meta`

**plasma-meta 6.8 is the wrong package for this, and so is the CachyOS KDE profile.** It
depends on `plasma-login-manager` (KDE's new display manager, forked from SDDM) and on
`kde-gtk-config`. *Measured* with `pactree -r -s`: nothing else requires
`kde-gtk-config`, and only `plasma-meta` and `cachyos-handheld` require
`plasma-login-manager`. So a hand-picked list leaves both out:

```
PLASMA_PKGS=(
    plasma-desktop kscreen plasma-nm plasma-pa bluedevil xdg-desktop-portal-kde
    breeze aurorae kdeplasma-addons kinfocenter spectacle
    zenity
    rsync rclone zip
)
```

`zenity` came later, for `Meta+Shift+O`'s checklist (see **Shortcuts**). This machine
had it only as a dependency of steam, so a fresh one could be without it. `rsync`,
`rclone` and `zip` are for the FPS game's fish commands (see **What works in both**). They
are in Hyprland's `PACMAN_PKGS` too, so either script installs them.

*Measured* with `pacman -Sp --needed` before the install: 99 new packages and a 157 MiB
download, none of them conflicting with or replacing an installed package, and none of
the excluded packages below among them. `plasma-workspace` (and with it `kwin`,
`kscreenlocker`, `powerdevil`, `polkit-kde-agent`, `plasma-integration`, `milou`,
`systemsettings` and `baloo`) arrives as a dependency. None of the 99 installs a systemd
user unit that starts on its own, or an `environment.d` or `profile.d` file, so nothing
new runs or changes in a Hyprland session (*measured* in the package files).

**Left out on purpose:**

| Package | Why |
|---|---|
| `kde-gtk-config`, `breeze-gtk` | GTK settings sync. It rewrites `settings.ini` in `gtk-3.0` and `gtk-4.0`, and gsettings' `gtk-theme`. When it applies Plasma's colours to GTK, it also writes a `colors.css` and its own `gtk.css`, which would replace `mocha.css` in **both** desktops until the next deploy |
| `plasma-login-manager` | a second display manager. SDDM and voidsddm stay |
| `sddm-kcm` | it writes `/etc/sddm.conf.d/kde_settings.conf`. SDDM reads that directory in alphabetical order and later files win (`sddm.conf(5)`), so the repo's `sddm.conf` would still set the theme, but any other key it wrote would apply too |
| `dolphin` | Thunar is the file manager in both desktops |
| `discover` | a second package manager. With the `packagekit-qt6` backend it updates the system outside `paru` and the bar's update menu |
| `kwallet-pam`, `kwalletmanager` | see **KDE Wallet** |
| `plasma-welcome`, `konsole` | a first-run tour, and a second terminal beside kitty |
| `plasma-systemmonitor`, `plasma-browser-integration`, `kdeconnect`, `print-manager`, `plasma-vault`, `plasma-firewall`, `krdp`, `kup`, `flatpak-kcm`, `drkonqi` | optional. Add any of them later; none touches shared state |

**The theme**, from the AUR (`PARU_PKGS`): `catppuccin-plasma-colorscheme-mocha` and
`catppuccin-cursors-mocha`. Icons are Papirus-Dark with `cat-mocha-blue` folders, since
`papirus-folders` recolours the shared icon theme.

## Brave and the keyring

Brave under Hyprland uses its **basic** store, a fixed built-in key, because Chromium
chooses a keyring by desktop and does not recognise Hyprland (*measured*: every cookie
starts with `v10`). Under Plasma (`XDG_CURRENT_DESKTOP=KDE`) it would choose **KWallet**.
It could still read the old `v10` cookies there, but every cookie set during a Plasma
session would be written as `v11` under the wallet's key, which the next Hyprland session
cannot read. **Swapping desktops would quietly sign you out of whatever you signed into
in Plasma.**

**The fix is one line in `Hyprland_Setup/brave/brave-origin-flags.conf`:**
`--password-store=basic`. It changes nothing in Hyprland, because Brave already uses
`basic` there. Both desktops read the file through `/usr/bin/brave-origin`, and
`fix_brave_webapp_launchers` makes the web apps use it. As **Brave: GPU video decoding**
in `CLAUDE.md` says, the first Brave process owns the flags, so a new flag needs every
Brave window closed once. The flag is needed even with KDE Wallet switched off: it is
what tells Brave which key to use, rather than leaving it to whatever Brave does when it
finds no wallet.

*Measured* after Plasma sessions on 2026-12-16: all 1,141 cookies are still `v10`.
`--check` counts them, from a copy, since Brave holds a lock on the file.

**Electron apps pick their keyring by desktop too** (VSCodium, teams-for-linux). If one
signs you out after a swap, add `"password-store": "basic"` to
`~/.vscode-oss/argv.json` (**Check**).

## KDE Wallet: switched off, not removed

**It cannot be uninstalled.** *Measured*: `kwallet` 6.33 was on this machine before any
of Plasma, because `kio` requires it, and kio is here for kdenlive. `plasma-workspace`
requires it too. `pacman -R kwallet` refuses, and forcing it with `-Rdd` would break kio
and Plasma. Swapping in another password store (gnome-keyring, KeePassXC, oo7) would not
help either, because kio and plasma-workspace ask for kwallet by name.

**Switched off, it does nothing.** The script writes three keys to `~/.config/kwalletrc`:

```
[Wallet]
Enabled=false
First Use=false

[org.freedesktop.secrets]
apiEnabled=false
```

- `Enabled=false` is the wallet's own off switch. An app that asks for a wallet is told
  there is none, and nothing asks you to create one.
- `First Use=false` skips the first-run wizard.
- `apiEnabled=false` stops it from standing in as the session's password store, the
  Secret Service (`org.freedesktop.secrets`). kwallet 6.33's library contains both of
  those names (*measured*, with `strings`).

*Measured* inside Plasma: nothing owns `org.freedesktop.secrets`, neither `kwalletd6` nor
`ksecretd` is running, and no wallet window has appeared. That is where Hyprland already
was. Apps that save passwords through it, such as git's libsecret helper, find nothing in
either desktop.

- **Wi-Fi passwords should end up in NetworkManager, which suits both desktops.** plasma-nm
  saves passwords through QtKeychain. *Read in the source* (plasma-nm's
  `kded/secretagent.cpp`): when no password store is available, it hands the password to
  NetworkManager instead, which keeps it in its own connection file, as `nmcli` does. So a
  network joined in either desktop should connect in both. **Check** on the laptop; this
  desktop is wired.
- **No other keyring comes in.** plasma-nm needs `qtkeychain-qt6`, which needs some
  package that provides `org.freedesktop.secrets`. `kwallet` provides it, so the install
  pulled in no gnome-keyring, KeePassXC or oo7.
- **`kwallet-pam` and `kwalletmanager` stay out.** `/etc/pam.d/sddm` already has
  `-session optional pam_kwallet5.so auto_start` (*measured*). It does nothing only
  because the module is missing. Installed, it would start the wallet on every SDDM
  login, Hyprland logins included. `kwalletmanager` is the wallet's settings window, and
  with it absent there is no button in System Settings to turn the wallet back on.

## Shortcuts

| Key | Hyprland (`binds.lua`) | Plasma |
|---|---|---|
| `Meta+1`–`Meta+0` | go to workspace 1–10 | KWin's "Switch to Desktop 1–10" |
| `Meta+Shift+1`–`0` | move the window to workspace 1–10, and follow it | KWin's "Window to Desktop 1–10" |
| `Meta+Q` | close the active window | KWin's "Close Window". `Alt+F4` keeps working |
| `Meta+F` | fill the screen, keeping the bar (`SUPER+SHIFT+F` is true fullscreen) | KWin's "Make Window Fullscreen", which has no key by default |
| `Meta+Up` | move focus up | KWin's "Maximize Window". `Meta+PgUp` keeps working |
| `Meta+Down` | move focus down | KWin's "Minimize Window". `Meta+PgDown` keeps working |
| `Meta+S` | the screenshot editor | Spectacle, opened without taking a screenshot |
| `Meta+Space` | the app launcher | KRunner. `Alt+Space` and `Alt+F2` keep working |
| `Meta+Tab` | (nothing) | KWin's "Toggle Overview", in place of the top-left hot corner. `Meta+W` keeps working |
| `Meta+O` | `audio-output-toggle.sh` | the same script |
| `Meta+Shift+O` | (the bar's audio menu) | a checklist of the outputs `Meta+O` steps through, `audio-outputs.sh` |
| `Meta+Return` | kitty (`config.terminal`) | kitty |
| `Meta+B` | `launch-browser.sh` | the same script |
| `Meta+E` | `launch-file-manager.sh` | the same script, which finds Thunar |

`Meta+E` is there because Plasma's own `Meta+E` opens Dolphin, which is not installed.
`Meta+O` cycles the outputs switched on in the bar's audio menu, which it reads from
`~/.cache/quickshell-audio.json`. Plasma has no bar, so `Meta+Shift+O` opens a checklist
over the same file (`audio-outputs.sh` in this directory, copied to
`~/.local/share/kdeplasma-setup`). It keeps the bar's rules: an output with no record
counts as on, and records of outputs not plugged in, icon choices included, are left as
they are. It is a zenity window, which is already installed and themed by `mocha.css`.
It refuses while the bar is running, because the bar saves from memory and would write
its own copy back; the bar reads the file again when it next starts. Tested with
stand-ins for `pactl`, `zenity` and `notify-send`: an existing file, no file, Cancel,
nothing ticked, a duplicate sink, and the bar running.
`Meta+F`, `Meta+Up`, `Meta+Down` and `Meta+S` were set by hand in Plasma on 2026-12-16 and
copied into the script exactly as Plasma stored them. `Meta+Tab` was set over D-Bus on
2026-12-17 and copied the same way. It belongs to "Walk Through Windows" by default, so
the script takes it off there; `Alt+Tab` still switches windows, and `Meta+Shift+Tab`
still walks back through them. `Meta+Up` and `Meta+Down` belong to
quick tiling by default, so the script takes them off "Quick Tile Window to the Top" and
"to the Bottom". Everything else in Plasma keeps KDE's defaults. `Meta+1`–`0` switch
desktops in use, apart from the RustDesk case below.

How it is done, and what Plasma did with it:

- **No hot corner.** The top-left corner opened the Overview. `kwinrc`
  `[Effect-overview]` `BorderActivate=9` turns it off (9 is KWin's `ElectricNone`; the
  group and key are the ones KWin 6.8.4's overview settings module reads), and
  `Meta+Tab` opens the Overview instead.
- **Ten desktops.** Plasma starts with one, while Hyprland makes workspaces as you go. The
  script sets `kwinrc` `[Desktops]` `Number=10` and `Rows=2`, so the panel's pager shows
  a 5×2 grid. KWin makes up each desktop's ID itself when the `Id_N` keys are missing
  (*read in the source*, `VirtualDesktopManager::load()`; *measured*: `Id_1`–`Id_10` are
  in `kwinrc` now).
- **Keys Plasma already uses are freed first**, because two actions cannot share a key.
  The task manager has `Meta+1`–`0` (`activate task manager entry N` under `plasmashell`)
  and the activity switcher has `Meta+Q` (`manage activities`), so the script sets those
  to none (action names *measured* in the 6.8.4 packages).
- **The line format is `current,default,friendly name`, with a tab between two keys for
  one action.** *Measured* after the first login: Plasma kept every line the script
  wrote, rewritten in its own order (`Window Close=Alt+F4\tMeta+Q,Alt+F4,Close Window`,
  `Window to Desktop 1=Meta+!\tMeta+Shift+1,none,Window to Desktop 1`). A `[services]`
  entry, for an application's key, holds the key alone, as Plasma wrote Spectacle's
  (`OpenWithoutScreenshot=Meta+S`).
- **The terminal, browser, file-manager and two audio keys each start a small `.desktop` file**,
  because Plasma's global shortcuts start applications, not commands. The script writes
  `net.local.kdeplasma-terminal.desktop`, `-browser`, `-file-manager`, `-audio-output` and
  `-audio-outputs` in
  `~/.local/share/applications`, named and marked (`X-KDE-GlobalAccel-CommandShortcut`)
  the way Plasma's own "Add New → Command" button does. Each declares its key as
  `X-KDE-Shortcuts`, the way Dolphin and Konsole declare theirs, and as a `[services]`
  entry. *Measured* after the first login: Plasma registered the first three, and dropped the
  `[services]` entries because they equal the files' own keys, so `X-KDE-Shortcuts` is
  what carries them. `NoDisplay=true` keeps them out of the Hyprland launcher
  (`SUPER+SPACE`) and Plasma's menu, and with no `MimeType` `SUPER+D` never lists them.
  Calling the scripts, rather than naming Brave, keeps the repo's rule that nothing names
  a browser.

Two traps, and what the script does about them:

- **`Shift` with a digit is stored as the symbol it types.** Plasma records
  `Meta+Shift+1` as `Meta+!`. The script gives each "Window to Desktop" action both
  spellings, as two keys for one action. The symbols are a US layout's, which this
  machine uses (*measured*).
- **KWin holds `kglobalshortcutsrc`.** kglobalacceld 6.8.4 is a library that KWin loads
  (*measured*: the package ships no program of its own). During a Plasma session it keeps
  the file in memory and writes it back, so an edit made then can be lost. Nothing holds
  it under Hyprland, and the script refuses to run inside Plasma.

One difference to expect: Hyprland's `SUPER+SHIFT+N` takes you to the workspace along
with the window. KWin's "Window to Desktop N" does not switch desktops itself
(*read in the source*, `slotWindowToDesktop`), so you probably stay where you are and
press `Meta+N` to follow (**Check**).

## RustDesk

**RustDesk took every key while its window was focused, `Meta+1` included.** A Wayland
app may ask the desktop to pass all keys to it, so a remote session can send Super and
Alt+Tab to the other PC. Hyprland refuses RustDesk that request with a window rule
(`no_shortcuts_inhibit` in `rules.lua`). KWin always grants it. *Measured* in KWin 6.8.4:
nothing in its settings or window rules refuses the request. The one related rule,
"Ignore global shortcuts", does the opposite. RustDesk has no switch for it on Wayland
either: in its source, the keyboard-grab choice exists only in an X11 session.

**Started through XWayland (`GDK_BACKEND=x11`), it cannot ask**, and Plasma's shortcuts
keep working. Tried by hand on 2026-12-16: `Meta+1` switched desktops with a remote
session focused. RustDesk's own AppImage starts this way. The cost is the request's
purpose: Super and Alt+Tab combinations no longer reach the remote PC, which is also
what Hyprland's rule means there.

The script writes a wrapper, `~/.local/share/kdeplasma-setup/rustdesk.sh`, that sets
`GDK_BACKEND=x11` only when `XDG_CURRENT_DESKTOP` is KDE, and copies of RustDesk's two
launcher entries (`rustdesk.desktop` and `rustdesk-link.desktop`) into
`~/.local/share/applications` with `Exec` pointed at it. They keep the package's names,
so there is still one RustDesk in every menu and Hyprland still starts it as a Wayland
app. The copies are made from the installed entries, so a re-run picks up a changed
package. `TryExec=rustdesk` hides them if RustDesk is uninstalled. Typing `rustdesk` in a
terminal skips the wrapper.

## Settings for Plasma alone

Written once each (see the rule under **What `install.sh` does**), and all *measured* in
place on 2026-12-16:

- **Power: on mains power, never dim, never turn off the screen, never sleep**
  (`powerdevilrc` `[AC][Display]` and `[AC][SuspendAndShutdown]`). Hyprland has never
  turned the screens off or suspended this machine on idle: `hypridle` only locks. An idle
  screen blank under Hyprland once did not come back (**There is no DPMS in this file** in
  `CLAUDE.md`), and suspend and resume on NVIDIA 620.73.04 has not been verified. Turn
  each one on in System Settings → Power Management only after testing it once with a way
  back available (SSH, or Ctrl+Alt+F3).
- **File indexing off** (`baloofilerc` `Indexing-Enabled=false`, the key from baloo's own
  settings file; CachyOS's KDE settings ship the same default). Baloo would index the
  whole home folder, and Thunar does not use it. `baloo_file` is not running. Turn it back
  on in System Settings → Search for Plasma's file search.
- **Appearance:** the Catppuccin Mocha Blue colour scheme, Papirus-Dark icons and the
  Catppuccin Mocha cursor (`kdeglobals`, `kcminputrc`). The colours go through
  `plasma-apply-colorscheme`, which the script runs from Hyprland. Leave the Fonts page's
  anti-aliasing and hinting alone (see the table).
- **The lock screen picture is Hyprland's wallpaper**: the file named by the one
  `path =` line in `hyprlock.conf`, which `SUPER+W` keeps. It goes in `kscreenlockerrc`
  under `[Greeter][Wallpaper][org.kde.image][General]`, as `Image` and `PreviewImage`,
  the two keys of the image wallpaper's `main.xml` (the groups are the ones
  `kscreenlocker_greet` 6.8.4 reads). Like everything here it is written once, so a
  wallpaper changed later in either desktop is not carried across. Change it in System
  Settings → Screen Locking → Appearance. If `hyprlock.conf` names no file that exists,
  the script warns and writes nothing. Not yet seen on a real lock (see **Still to check**).
- **kitty as Plasma's terminal** (`kdeglobals` `TerminalApplication` and
  `TerminalService`, both read by kio 6.33). Konsole is not installed, and Plasma uses
  this whenever it opens an app that runs in a terminal, such as nvim or btop from its
  menu.

Two Plasma-facing settings live in `Hyprland_Setup/` instead, because the file is
Hyprland's:

- **kitty's window size** (`initial_window_width` / `_height` in `kitty/kitty.conf`,
  1645×1060, measured from a window sized by hand in Plasma). Hyprland tiles kitty, and
  every floating kitty class in `rules.lua` sets its own size, so only Plasma's kitty uses
  it.
- **The mouse** needs nothing. Hyprland's `sensitivity = 0` and `accel_profile = "flat"`
  are libinput's own settings, and Plasma's pointer speed 0.00 with acceleration off is
  the same pair (*measured*: `PointerAccelerationProfile=1`, flat, in `kcminputrc`).

## Autostart

*Measured*: the plain Hyprland session runs none of `/etc/xdg/autostart`. Plasma runs
every entry that does not exclude KDE:

| Entry | In Plasma | Done |
|---|---|---|
| `blueman.desktop` (`blueman-applet`) | would start: no `OnlyShowIn`/`NotShowIn` | **hidden.** Next to bluedevil it would add a second bluetooth icon and a second pairing agent. *Measured*: not running in Plasma |
| `~/.config/autostart/cachyos-hello.desktop` | started on the first Plasma login | **"Launch at start" unticked by hand**, which removed the entry. The script leaves it alone, because this repo did not create it |
| `limine-snapper-notify`, `limine-restore-notify` | start | kept: snapshot notices |
| `intel_lpmd_focus_helper` | starts (`OnlyShowIn=KDE`) | harmless |
| `print-applet`, `at-spi-dbus-bus` | excluded by the entry itself | nothing to do |
| `~/.config/autostart/tailscale-systray.desktop` (`tailscale systray`) | written by the script | **added**, Plasma only. See below |

To hide blueman, the script writes `~/.config/autostart/blueman.desktop`: the system
entry plus `NotShowIn=KDE;`. A user entry with the same name replaces the system one.
`NotShowIn` rather than `Hidden=true`, so a uwsm Hyprland session would still get the
applet. It is built from the installed entry instead of a shipped copy, so it keeps
blueman's current `Exec` line.

**Tailscale's tray icon** stands in for the bar's Tailscale menu, which Plasma does not
have. It is Tailscale's own (`tailscale systray`, 1.106 here), so nothing is installed
for it. *Measured* from its menu over D-Bus: Connected/Disconnect, this device's name and
Tailscale IP, and an **Exit Nodes** submenu (None, or a node such as `tower`). It does
not list the other devices, and it cannot receive files: the `tailscalereceive` fish
command does that (see **What works in both**). Connecting and choosing an exit node
need this user to be Tailscale's operator (`tailscale set --operator=$USER`, in
`tailscale_commands.md`). The entry has the name and contents
`tailscale configure systray --enable-startup=freedesktop` writes, plus `OnlyShowIn=KDE;`:
Hyprland's bar has no tray, so the icon would have nowhere to go there. One with that name
the script did not write is left alone. Nothing is written when Tailscale is not
installed, and a Tailscale too old to have `systray` gets a warning.

## What works in both

- **kitty, the fish prompt, nvim, btop, superfile, Herdr, `haakonlife`,
  `tailscalereceive`.** Plain `~/.config` files with no desktop in them.
  `tailscalereceive` is the bar's "tailscale file get" footer as a fish command: it moves
  files sent to this PC into `~/Downloads`, numbering one whose name is taken.
- **The FPS game's commands: `export-clients`, `deploy-server`, `psfservercheck`.** Each
  runs the script of the same name in `~/FPS`, so they need that repo cloned there.
  `export-clients` uploads with rclone and zips with `zip`; `deploy-server` copies to
  Unraid with rsync.
- **GTK apps** (Thunar, the file chooser, gnome-text-editor) keep `adw-gtk3-dark` with
  `mocha.css`, because nothing in Plasma writes those files with `kde-gtk-config` gone
  (*measured* by `--check` after Plasma sessions). libadwaita apps get dark mode from
  `xdg-desktop-portal-kde`, which reports Plasma's colour scheme.
- **Thunar opens folders in Plasma too.** `~/.config/mimeapps.list` sets
  `inode/directory` to `thunar.desktop`, and no `kde-mimeapps.list` overrides it
  (*measured*: `gio` answers Thunar for both desktops).
- **`launch-browser.sh`, `launch-file-manager.sh` and `default-apps.sh`** resolve
  everything through `xdg-settings`, `gio` and `mimeapps.list`, which is why Plasma's
  shortcuts call them unchanged.
- **The WirePlumber HDMI rule** applies to both: one HDMI sink per display.
- **Notifications.** *Measured*: plasmashell owns `org.freedesktop.Notifications` in
  Plasma. swaync cannot take the name, because `retire_swaync` masked its D-Bus
  activation. Plasma's own D-Bus file for the name runs `plasma_waitforname`, which only
  waits for the name to appear, so in Hyprland a notification sent while the bar restarts
  waits for the bar instead of failing; it never takes the name from it.
- **Polkit.** *Measured*: Plasma runs `polkit-kde-authentication-agent-1` and no
  `hyprpolkitagent`, which only `autostart.lua` starts.
- **Portals.** `hyprland-portals.conf` and the `kde-portals.conf` that
  `xdg-desktop-portal-kde` adds are chosen by `XDG_CURRENT_DESKTOP`. No
  `~/.config/xdg-desktop-portal` override exists (*measured*).
- **NVIDIA.** `env.lua` sets its variables inside Hyprland only, and Brave found the
  VA-API driver with `LIBVA_DRIVER_NAME` unset (see `CLAUDE.md`). If Plasma ever needs a
  variable of its own, `~/.config/plasma-workspace/env/*.sh` is Plasma's equivalent of
  `hl.env`. This boot's kernel log, Plasma sessions included, has no flip-timeout lines
  (*measured*).
- **Godot, Blender, Steam and the .NET SDKs** are ordinary packages the install did not
  touch. None of the Plasma packages conflicts with or replaces anything installed.
- **Running `Hyprland_Setup/install.sh` from inside Plasma is safe.** `reload_session`
  stops at `hyprctl version` and prints "Not reloading", so it does not restart
  wireplumber, start a bar, or start hypridle in a Plasma session.

## What stays Hyprland's

The bar, the overlays, the aquarium lock, the screenshot editor and the Hyprland keybinds
other than those in **Shortcuts** do not come across, and do not need to. In Plasma their
jobs belong to the panel, KRunner, Klipper, kscreenlocker, Spectacle and PowerDevil. None
of them starts in Plasma: they are all started by `autostart.lua`, not by systemd or XDG
autostart (*measured*: no `quickshell` or `hypridle` process in Plasma).

- **PSF opens fullscreen only in Hyprland.** That is a Hyprland window rule
  (`psf-fullscreen` in `rules.lua`). In Plasma the game follows its own window-mode
  setting, by choice.
- **Pip in Herdr never naps under Plasma.** It reads hypridle's idle marker and
  `lock.sh`'s guard, and neither exists there.
- **Superwhisper's Right Ctrl key is a Hyprland bind** (`shortcuts.lua`), so dictation has
  no key in Plasma until one is set there.

## Still to check

- **Wi-Fi on the laptop**: that a network joined in Plasma is stored by NetworkManager
  and connects in Hyprland (see **KDE Wallet**). Not tried yet.
- **Electron apps after a swap** (VSCodium, teams-for-linux): signed in on both sides?
- **Suspend and screen-off under Plasma on NVIDIA 620.73.04**, before turning either on
  (see **Settings for Plasma alone**).
- **`Meta+Shift+N`**: whether the view follows the window.
- **KDE apps in Hyprland** (kdenlive) taking Plasma's colours from `kdeglobals`.
- **Brave's video decoding in Plasma**: the `nvidia_drv_video` maps test in `CLAUDE.md`.
- **The lock screen picture on a real lock** (`Meta+L`). The value is written on this
  machine, but `kscreenlocker_greet --testing` drew nothing when tried under Wayland, so
  it has not been seen.

## Undo

- **`snap-pac` is installed** (*measured*), so the pacman transaction took a snapshot
  before and after, and `limine-snapper-sync` puts both in the boot menu. **Booting a
  snapshot is not a rollback** (see **Recovering from a bad update** in `CLAUDE.md`):
  `sudo limine-snapper-restore` makes it permanent.
- **`/home` is its own subvolume and is not rolled back.** The files Plasma created in
  `~/.config` (`kwinrc`, `plasma*rc`, `kdeglobals` and others) stay. They do nothing
  without Plasma, except `kdeglobals`, which KDE apps read. `kwalletrc` can stay too:
  kwallet itself remains installed for kio, and off is what Hyprland already has.
- Or remove the packages with `pacman -Rns`, and delete
  `~/.config/autostart/blueman.desktop`,
  `~/.config/autostart/tailscale-systray.desktop`,
  `~/.local/share/applications/net.local.kdeplasma-*.desktop`, the two `rustdesk*.desktop`
  copies there and `~/.local/share/kdeplasma-setup`.
