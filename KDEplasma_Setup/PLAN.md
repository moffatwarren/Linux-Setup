# KDE Plasma beside Hyprland

The plan for adding KDE Plasma to a machine that already runs this repo's Hyprland setup,
so either desktop can be chosen at the login screen. Hyprland stays the main desktop and
nothing about it changes, apart from one line in Brave's flags file (below).

Written 2026-12-16, against Plasma 6.8.4 in the CachyOS and Arch repos, and updated the
same day with the choices in **Decided**. `install.sh` in this directory does the part that
can be scripted. **Nothing has been run for real yet:** the script was tested in a scratch
home folder, and Plasma has not been installed. Facts marked *measured* were checked on this machine. *Read in the source* means
KDE's source code says so, but nobody has tried it. **Check** marks anything that can
only be confirmed by logging into Plasma.

## Decided

| | |
|---|---|
| File manager | **Thunar in both desktops.** Dolphin is not installed |
| KDE Wallet | **Switched off.** It cannot be uninstalled (see **KDE Wallet**) |
| Shortcuts | **Hyprland's keys for workspaces, closing a window, the browser and the terminal**, plus `Meta+E` and a fullscreen key (see **Shortcuts**) |
| Superwhisper | **Later.** This plan does not cover it |

## How the swap works

```
Hyprland_Setup/install.sh        as today: packages, configs, the SDDM theme
KDEplasma_Setup/install.sh       afterwards: Plasma packages and the few settings below
log out -> SDDM -> choose a session -> log in
```

- **SDDM and the voidsddm theme stay.** voidsddm already has a session picker. At the
  login screen, press **Down** to reach the session row, **Left/Right** to choose, and
  **Up** to go back to the password. The help line in `voidsddm/configs/catppuccin.conf`
  already says this.
- **SDDM remembers the last session.** The picker starts on it (`sessionModel.lastIndex`
  in `SessionSelect.qml`), so a machine you left in Plasma boots back into Plasma.
- **Three sessions will be listed**: Hyprland, Hyprland (uwsm-managed) and Plasma. Pick
  plain **Hyprland**. That is what this machine uses today (*measured*:
  `start-hyprland`, no `uwsm` process). The uwsm session runs XDG autostart, which the plain
  one does not (see **Autostart**), and nothing in this repo has been tested under it.
- **Run one desktop at a time.** Log out of one before logging into the other.

## The one rule: every shared file needs one owner

Both desktops run as the same user, with the same `~/.config`, the same dconf database
and the same D-Bus session. If both desktops write a setting, whichever session ran last
decides it, and the other session gets that value. `Hyprland_Setup/install.sh` only
restores its own copy when it runs, so changes build up between deploys. Worse,
`--pull` would copy Plasma's version into the repo.

So most of this plan is about shared settings, and who is allowed to write each one:

| Shared setting | What in Plasma writes it | Decision |
|---|---|---|
| `~/.config/gtk-3.0`, `gtk-4.0`, gsettings `org.gnome.desktop.interface` | `kde-gtk-config` | **Don't install it.** GTK apps then use Mocha in both desktops |
| `/etc/sddm.conf.d` | `sddm-kcm` | **Don't install it** |
| `display-manager.service` | `plasma-login-manager` | **Don't install it** |
| Brave's cookie encryption key | Brave itself, which picks KWallet when it sees KDE | **Pin it** with `--password-store=basic` |
| The password store (`org.freedesktop.secrets`) | `kwalletd6` and `ksecretd` | **Switch it off.** Hyprland has none either |
| The login keyring (PAM) | `kwallet-pam` | **Don't install it** |
| XDG autostart | Plasma runs these entries; plain Hyprland does not | **Hide blueman in Plasma**, and stop CachyOS Hello |
| `~/.config/mimeapps.list` | System Settings, Default Applications page | **Share it.** Thunar is already the folder default there |
| `~/.config/kdeglobals` | every Plasma appearance page | **Plasma owns it.** The script sets the terminal, icons and colours once. KDE apps in Hyprland follow it (**Check**) |
| `~/.config/fontconfig/fonts.conf` | the Fonts page, when anti-aliasing changes | **Leave those options alone in Plasma** |
| the default cursor | the Cursors page | **The script sets it in `kcminputrc`**, which only Plasma reads. **Check** whether the Cursors page also writes `~/.local/share/icons/default` before using it |

The sections below give the reasons.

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
)
```

*Measured* with `pacman -Sp --needed` on 2026-12-16: 99 new packages and a 157 MiB
download, and none of the excluded packages below gets pulled in. `plasma-workspace`
(and with it `kwin`, `kscreenlocker`, `powerdevil`, `polkit-kde-agent`,
`plasma-integration`, `milou`, `systemsettings` and `baloo`) arrives as a dependency.
`kdenlive` is already installed, so many KDE Frameworks packages are already here.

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
`catppuccin-cursors-mocha`. Icons are already Papirus-Dark with `cat-mocha-blue` folders,
since `papirus-folders` recolours the shared icon theme. Use **blue** as the accent, as
`Theme.qml` does. `kvantum-theme-catppuccin-git` is optional. It needs `kvantum`, and
the colour scheme on its own already themes Breeze.

## Brave and the keyring

*Measured*: all 1,260 cookies in Brave Origin's `Default` profile start with `v10`. That
means Brave under Hyprland uses its **basic** store, a fixed built-in key, because
Chromium chooses a keyring by desktop and does not recognise Hyprland. Under Plasma
(`XDG_CURRENT_DESKTOP=KDE`) it would choose **KWallet**. It can still read the old `v10`
cookies there. But every cookie set during a Plasma session would be written as `v11`
under the wallet's key, which the next Hyprland session cannot read. **Swapping desktops
would quietly sign you out of whatever you signed into in Plasma.**

**The fix is one line in `Hyprland_Setup/brave/brave-origin-flags.conf`:**

```
--password-store=basic
```

That is the only change to the Hyprland side, and it changes nothing there, because Brave
already uses `basic` under Hyprland. Both desktops read the file through
`/usr/bin/brave-origin`, and `fix_brave_webapp_launchers` already makes the web apps use
it. As **Brave: GPU video decoding** in `CLAUDE.md` says, the first Brave process owns the
flags, so close every Brave window once after deploying. The flag is needed even with
KDE Wallet switched off: it is what tells Brave which key to use, rather than leaving it
to whatever Brave does when it finds no wallet.

**Check** after the first Plasma session that new cookies are still `v10`. Copy the
`Cookies` file out first, because Brave holds a lock on it, then count the prefixes with
`substr(encrypted_value,1,3)`.

**Electron apps work the same way.** VSCodium and teams-for-linux pick their keyring by
desktop too. If one signs you out after a swap, add `"password-store": "basic"` to
`~/.vscode-oss/argv.json` (**Check**).

## KDE Wallet: switched off, not removed

**It cannot be uninstalled.** *Measured*: `kwallet` 6.33 is on this machine already,
before any of Plasma, because `kio` requires it, and kio is here for kdenlive.
`plasma-workspace` requires it too, so every package in `PLASMA_PKGS` depends on it.
`pacman -R kwallet` refuses, and forcing it with `-Rdd` would break kio and Plasma.
Swapping in another password store (gnome-keyring, KeePassXC, oo7) would not help either,
because kio and plasma-workspace ask for kwallet by name.

**Switched off, it does nothing.** The script writes three keys to `~/.config/kwalletrc`,
a file that does not exist yet (*measured*):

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

That puts Plasma where Hyprland already is: *measured*, nothing owns
`org.freedesktop.secrets` in a Hyprland session. Apps that save passwords through it,
such as git's libsecret helper, find nothing in either desktop. **Check** after the first
Plasma login: `busctl --user status org.freedesktop.secrets` should report no owner, and
no wallet window should have appeared.

What else follows:

- **Wi-Fi passwords end up in NetworkManager, which suits both desktops.** plasma-nm
  saves passwords through QtKeychain. *Read in the source* (plasma-nm's
  `kded/secretagent.cpp`): when no password store is available, it hands the password to
  NetworkManager instead, which keeps it in its own connection file, as `nmcli` does. So a
  network joined in either desktop connects in both. The earlier worry, a Wi-Fi password
  locked inside the wallet where Hyprland cannot read it, goes away. **Check** on the
  laptop. This desktop is wired.
- **No other keyring comes in.** plasma-nm needs `qtkeychain-qt6`, which needs some
  package that provides `org.freedesktop.secrets`. `kwallet` provides it, so the install
  pulls in no gnome-keyring, KeePassXC or oo7 (*measured* with `pacman -Sp`).
- **`kwallet-pam` and `kwalletmanager` stay out.** `/etc/pam.d/sddm` already has
  `-session optional pam_kwallet5.so auto_start` (*measured*). It does nothing only
  because the module is missing. Installed, it would start the wallet on every SDDM
  login, Hyprland logins included. `kwalletmanager` is the wallet's settings window, and
  with it absent there is no button in System Settings to turn the wallet back on.

## Shortcuts: the Hyprland keys that matter

| Key | Hyprland (`binds.lua`) | Plasma |
|---|---|---|
| `Meta+1`–`Meta+0` | go to workspace 1–10 | KWin's "Switch to Desktop 1–10" |
| `Meta+Shift+1`–`0` | move the window to workspace 1–10, and follow it | KWin's "Window to Desktop 1–10" |
| `Meta+Q` | close the active window | KWin's "Close Window". `Alt+F4` keeps working |
| `Meta+F` | fill the screen, keeping the bar (`SUPER+SHIFT+F` is true fullscreen) | KWin's "Make Window Fullscreen", which has no key by default |
| `Meta+Up` | move focus up | KWin's "Maximize Window". `Meta+PgUp` keeps working |
| `Meta+Down` | move focus down | KWin's "Minimize Window". `Meta+PgDown` keeps working |
| `Meta+S` | the screenshot editor | Spectacle, opened without taking a screenshot |
| `Meta+Return` | kitty (`config.terminal`) | kitty |
| `Meta+B` | `launch-browser.sh` | the same script |
| `Meta+E` | `launch-file-manager.sh` | the same script, which finds Thunar |

`Meta+E` is there because Plasma's own `Meta+E` opens Dolphin, which is not installed,
so the key would otherwise do nothing. `Meta+Up`, `Meta+Down` and `Meta+S` are Plasma's own
choices, set by hand on 2026-12-16 and copied into the script as Plasma stored them.
`Meta+Up` and `Meta+Down` belong to quick tiling by default, so the script takes them off
"Quick Tile Window to the Top" and "to the Bottom". Everything else in Plasma keeps KDE's
defaults.

Four things make the table work:

- **Ten desktops.** Plasma starts with one desktop, while Hyprland makes workspaces as you
  go. The script sets `kwinrc` `[Desktops]` `Number=10` and `Rows=2`, so the panel's
  pager shows them as a 5×2 grid. KWin makes up each desktop's ID itself when the
  `Id_N` keys are missing (*read in the source*, `VirtualDesktopManager::load()`).
  Fewer desktops works too, and a key past the last desktop does nothing.
- **`Meta+1`–`0` have to be freed first.** Plasma's task manager uses them for "Activate
  Task Manager Entry 1–10", and two actions cannot share a key, so the script sets those
  ten to none. *Measured* in the 6.8.4 packages: the action is
  `activate task manager entry N`, in the task manager applet, under the `plasmashell`
  component. `Meta+Q` is freed the same way: Plasma gives it to the activity switcher,
  which is the `manage activities` action in `plasmashell` (*measured* in the 6.8.4
  package; that `Meta+Q` is its default is *read in the source*, `shellcorona.cpp`).
- **Each of the three keys starts a small `.desktop` file.** Plasma's global shortcuts
  start applications, not commands. The script writes
  `net.local.kdeplasma-terminal.desktop`, `net.local.kdeplasma-browser.desktop` and
  `net.local.kdeplasma-file-manager.desktop` in `~/.local/share/applications`. The
  `net.local.` name and the `X-KDE-GlobalAccel-CommandShortcut=true` line are what
  Plasma's own "Add New → Command" button uses (*measured*: both strings are in
  plasma-desktop's shortcut module). Each file declares its key twice: as
  `X-KDE-Shortcuts`, the way Dolphin and Konsole declare theirs (*measured* in their
  packages), and as a `[services]` entry in `kglobalshortcutsrc`. `NoDisplay=true` keeps
  them out of the Hyprland launcher (`SUPER+SPACE`) and Plasma's menu, and with no
  `MimeType` `SUPER+D` never lists them. Calling the scripts, rather than naming Brave,
  keeps the repo's rule that nothing names a browser.
- **Plasma needs to know the terminal is kitty.** Konsole is not installed, and Plasma
  uses this setting whenever it opens an app that runs in a terminal, such as nvim or btop
  from its menu. The script sets `kdeglobals` `[General]` `TerminalApplication=kitty`
  and `TerminalService=kitty.desktop` (*measured*: kio 6.33's library reads both
  names).

One difference to expect: Hyprland's `SUPER+SHIFT+N` takes you to the workspace along
with the window. KWin's "Window to Desktop N" does not switch desktops itself
(*read in the source*, `slotWindowToDesktop`), so you probably stay where you are and
press `Meta+N` to follow (**Check**).

Two traps, and what the script does about them:

- **`Shift` with a digit may be stored as the symbol it types.** Plasma may record
  `Meta+Shift+1` as `Meta+!`. The script gives each "Window to Desktop" action both
  spellings, as two keys for one action. The symbols are a US layout's, which this
  machine uses (*measured*).
- **KWin holds `kglobalshortcutsrc`.** kglobalacceld 6.8.4 is a library that KWin loads
  (*measured*: the package ships no program of its own). During a Plasma session it keeps
  the file in memory and writes it back, so an edit made then can be lost. Nothing holds
  it under Hyprland, and the script refuses to run inside Plasma.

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

## Autostart

*Measured*: the plain Hyprland session runs none of `/etc/xdg/autostart`. Plasma runs
every entry that does not exclude KDE:

| Entry | In Plasma | Plan |
|---|---|---|
| `blueman.desktop` (`blueman-applet`) | starts: no `OnlyShowIn`/`NotShowIn` | **hide it.** Next to bluedevil it adds a second bluetooth icon and a second pairing agent |
| `~/.config/autostart/cachyos-hello.desktop` | starts, on every Plasma login | untick "Launch at start" in CachyOS Hello. The script leaves it alone, because this repo did not create it |
| `limine-snapper-notify`, `limine-restore-notify` | start | keep them: snapshot notices |
| `intel_lpmd_focus_helper` | starts (`OnlyShowIn=KDE`) | harmless |
| `print-applet`, `at-spi-dbus-bus` | excluded by the entry itself | nothing to do |

To hide blueman, the script writes `~/.config/autostart/blueman.desktop`: the system
entry plus `NotShowIn=KDE;`. A user entry with the same name replaces the system one.
`NotShowIn` rather than `Hidden=true`, so a uwsm Hyprland session would still get the
applet. The script builds this file from the installed entry instead of shipping a copy,
so it keeps blueman's current `Exec` line.

## What already works in both

Read from the configs, not yet run under Plasma:

- **kitty, the fish prompt, nvim, btop, superfile, Herdr, `haakonlife`.** Plain
  `~/.config` files with no desktop in them.
- **GTK apps** (Thunar, the file chooser, gnome-text-editor) keep `adw-gtk3-dark` with
  `mocha.css`, because nothing in Plasma writes those files once `kde-gtk-config` is gone.
  So Thunar looks the same in both desktops. libadwaita apps get dark mode from
  `xdg-desktop-portal-kde`, which reports Plasma's colour scheme.
- **Thunar opens folders in Plasma too.** *Measured*: `~/.config/mimeapps.list` already
  sets `inode/directory` and `x-directory/normal` to `thunar.desktop`. Plasma reads that
  file, and nothing overrides it: there is no `kde-mimeapps.list` (*measured*), and a
  user's `mimeapps.list` outranks any system-wide one. With Dolphin not installed, Thunar
  is the only file manager Plasma can find.
- **`launch-browser.sh`, `launch-file-manager.sh` and `default-apps.sh`** resolve
  everything through `xdg-settings`, `gio` and `mimeapps.list`, which is why the
  shortcuts above can call them unchanged.
- **The WirePlumber HDMI rule** applies to both: one HDMI sink per display.
- **Notifications.** plasmashell takes `org.freedesktop.Notifications`. swaync cannot
  take the name first, because `retire_swaync` masked its D-Bus activation. **Check** with
  `busctl --user status org.freedesktop.Notifications`.
- **Polkit.** Plasma runs `polkit-kde-agent`. `hyprpolkitagent` is not enabled (*measured*:
  not in `systemctl --user list-unit-files --state=enabled`). Only `autostart.lua` starts
  it, so Plasma never gets a second agent.
- **Portals.** `hyprland-portals.conf` and the `kde-portals.conf` that
  `xdg-desktop-portal-kde` adds are chosen by `XDG_CURRENT_DESKTOP`. No
  `~/.config/xdg-desktop-portal` override exists (*measured*).
- **NVIDIA variables.** `env.lua` sets them inside Hyprland only. Brave already found the
  VA-API driver with `LIBVA_DRIVER_NAME` unset (see `CLAUDE.md`). If Plasma ever needs a
  variable of its own, `~/.config/plasma-workspace/env/*.sh` is Plasma's equivalent of
  `hl.env`. **Check** with the `nvidia_drv_video` maps test from that section.
- **Running `Hyprland_Setup/install.sh` from inside Plasma is safe.** `reload_session`
  stops at `hyprctl version` and prints "Not reloading" (`install.sh` line 1124). So it
  does not restart wireplumber, start a bar, or start hypridle in a Plasma session.
  Everything else it does is file copies and package installs.

**What does not come across, and does not need to:** the bar, the overlays, the aquarium
lock, the screenshot editor and the Hyprland keybinds other than those in
**Shortcuts**. In Plasma their jobs belong to the panel, KRunner, Klipper,
kscreenlocker, Spectacle and PowerDevil. Porting any of them is the larger "replace
Hyprland" project, and this plan does not need it. Pip in Herdr never naps under Plasma
either: it reads hypridle's idle marker and `lock.sh`'s guard, and neither exists there.

## First Plasma login, by hand

1. **Power settings, before leaving the machine idle.** Hyprland has never turned the
   screens off or suspended this machine on idle: `hypridle` only locks. An idle screen
   blank under Hyprland once did not come back (**There is no DPMS in this file** in
   `CLAUDE.md`), and suspend and resume on NVIDIA 620.73.04 has not been verified.
   Plasma's defaults turn the screens off when idle, and may also suspend. The script
   writes "never dim, never turn off the screen, never sleep" on AC into `powerdevilrc`
   (the key names are *measured* in powerdevil 6.8.4). Confirm it took, in System
   Settings → Power Management, before leaving the machine.
   Turn each one back on only after testing it once with a way back available (SSH, or
   Ctrl+Alt+F3).
2. **Displays.** KScreen keeps its own layout in `~/.local/share/kscreen`, separate from
   Hyprland's `highrr` rule. Set each monitor's refresh rate and position once.
3. **Appearance.** The script sets Papirus-Dark icons, the Catppuccin Mocha cursors and
   the Catppuccin Mocha Blue colour scheme. The colours go through
   `plasma-apply-colorscheme`, which may not work outside Plasma; the script says so if it
   fails, and then it is one click in System Settings → Colors. Leave the Fonts page's
   anti-aliasing and hinting alone (see the table).
4. **CachyOS Hello:** untick "Launch at start".
5. **File indexing is off.** Baloo runs only in Plasma, and would index the whole home
   folder. The script turns it off in `baloofilerc`, with the key from baloo's own
   settings file (CachyOS's KDE settings ship the same default). Turn it back on in
   System Settings → Search if you want Plasma's file search.
6. **Default applications.** File Manager should already say Thunar, and Terminal kitty.
   Leave both. The browser and editor defaults are shared, which is what you want.

Then the checks:

- `diff -r Hyprland_Setup/gtk-3.0 ~/.config/gtk-3.0`, and the same for `gtk-4.0`: no
  differences.
- `gsettings get org.gnome.desktop.interface gtk-theme` still says `adw-gtk3-dark`.
- One bluetooth icon.
- Brave's cookies are still `v10`.
- `busctl --user status org.freedesktop.secrets` reports no owner, and no wallet window
  appeared.
- `Meta+1`–`0` switch desktops instead of activating task manager entries, and
  `Meta+Return`, `Meta+B` and `Meta+E` open kitty, the browser and Thunar.

## `KDEplasma_Setup/install.sh`

Run it from Hyprland, after `Hyprland_Setup/install.sh`, then log out and choose
Plasma (Wayland). It follows `Hyprland_Setup/install.sh`'s conventions: `set -euo
pipefail`, lists at the top, no prompts, safe to re-run, and it never uninstalls
anything. In order, it:

1. **Checks** that it is not root, not inside Plasma (see the traps under **Shortcuts**),
   and that the Hyprland setup is deployed, because two of the keys call its scripts.
2. **Installs `PLASMA_PKGS`, then the Catppuccin `PARU_PKGS`**, with the same
   `to_install` filtering. A failed AUR build is only a warning.
3. **Warns if `kde-gtk-config`, `plasma-login-manager`, `sddm-kcm` or `kwallet-pam` is
   installed**, and prints the removal command.
4. **Deploys `brave-origin-flags.conf`**, the same copy Hyprland's deploy makes.
5. **Writes the blueman autostart override.** One it did not write is left alone.
6. **Makes RustDesk start through XWayland in Plasma** (see **RustDesk**).
7. **Writes the Plasma settings:** the wallet, the terminal, ten desktops, Baloo off, the
   power settings, the icons, cursor and colour scheme, and the shortcuts with their
   three `.desktop` files.
8. **Prints what to do next.**

**A setting is written only if it is not set yet.** Plasma owns these files once it has
run, so a second run never undoes something changed in System Settings, the same lesson
as Superwhisper's keys in `CLAUDE.md`. It reads the user's own file to decide, not
`kreadconfig6`, which would also answer from `/etc/xdg`. The `.desktop` files and the
blueman override belong to the script, so it rewrites those.

**`--check`** changes nothing. It reports the excluded packages, the GTK files against
the repo, gsettings against `settings.ini`, the folder default as each desktop sees it,
the wallet and `org.freedesktop.secrets`, blueman, Brave's flag, and which key Brave's
cookies are under. *Measured* on 2026-12-16, before Plasma: everything ok apart from the
three things the install itself does (the wallet keys, blueman and the Brave flag), and
all 1,260 cookies `v10`.

**Tested** in a scratch home folder: every setting, the three launchers, the blueman
override, and a second run (every key written the first time, then none written and all
of them left alone). Not
yet run for real: the package install and a Plasma login.

**Nothing goes into Hyprland's `CONFIGS`**, and it does not touch `Hyprland_Setup/`,
except for the Brave line, which lives there because Hyprland's deploy owns that file.

## Undo

- **`snap-pac` is installed** (*measured*), so the pacman transaction takes a snapshot
  before and after, and `limine-snapper-sync` puts both in the boot menu. **Booting a
  snapshot is not a rollback** (see **Recovering from a bad update** in `CLAUDE.md`):
  `sudo limine-snapper-restore` makes it permanent.
- **`/home` is its own subvolume and is not rolled back.** The files Plasma created in
  `~/.config` (`kwinrc`, `plasma*rc`, `kdeglobals` and others) stay. They do nothing
  without Plasma, except `kdeglobals`, which KDE apps read. `kwalletrc` can stay too:
  kwallet itself remains installed for kio, and off is what Hyprland already has.
- Or remove the packages with `pacman -Rns`, and delete
  `~/.config/autostart/blueman.desktop`,
  `~/.local/share/applications/net.local.kdeplasma-*.desktop`, the two `rustdesk*.desktop`
  copies there and `~/.local/share/kdeplasma-setup`.

## Rough time

| Step | Time |
|---|---|
| Run `install.sh` (download 157 MiB) | 10 minutes |
| First login and checks | under an hour |
