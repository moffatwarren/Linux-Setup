# KDE Plasma beside Hyprland

The plan for adding KDE Plasma to a machine that already runs this repo's Hyprland setup,
so either desktop can be chosen at the login screen. Hyprland stays the main desktop and
nothing about it changes, apart from one line in Brave's flags file (below).

Written 2026-12-16, against Plasma 6.8.4 in the CachyOS and Arch repos, and updated the
same day with the choices in **Decided**. **Nothing here has been installed or tried
yet.** Facts marked *measured* were checked on this machine. *Read in the source* means
KDE's source code says so, but nobody has tried it. **Check** marks anything that can
only be confirmed by logging into Plasma.

## Decided

| | |
|---|---|
| File manager | **Thunar in both desktops.** Dolphin is not installed |
| KDE Wallet | **Switched off.** It cannot be uninstalled (see **KDE Wallet**) |
| Shortcuts | **Hyprland's keys for workspaces, the browser and the terminal**, plus `Meta+E` (see **Shortcuts**) |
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
| `~/.config/kdeglobals` | every Plasma appearance page | **Plasma owns it.** The script sets only the terminal. KDE apps in Hyprland follow it (**Check**) |
| `~/.config/fontconfig/fonts.conf` | the Fonts page, when anti-aliasing changes | **Leave those options alone in Plasma** |
| the default cursor | the Cursors page | **Check** whether it writes `~/.local/share/icons/default` |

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
| `Meta+Return` | kitty (`config.terminal`) | `kitty.desktop` |
| `Meta+B` | `launch-browser.sh` | the same script |
| `Meta+E` | `launch-file-manager.sh` | the same script, which finds Thunar |

`Meta+E` is there because Plasma's own `Meta+E` opens Dolphin, which is not installed,
so the key would otherwise do nothing. Everything else in Plasma keeps KDE's defaults.

Four things make the table work:

- **Ten desktops.** Plasma starts with one desktop, while Hyprland makes workspaces as you
  go. The script sets `kwinrc` `[Desktops]` `Number=10` and `Rows=2`, so the panel's
  pager shows them as a 5×2 grid. KWin makes up each desktop's ID itself when the
  `Id_N` keys are missing (*read in the source*, `VirtualDesktopManager::load()`).
  Fewer desktops works too, and a key past the last desktop does nothing.
- **`Meta+1`–`0` have to be freed first.** Plasma's task manager uses them for "Activate
  Task Manager Entry 1–10", and two actions cannot share a key, so the script sets those
  ten to none. **Check** which component they are registered under, in System Settings →
  Shortcuts, before scripting it.
- **The browser and file-manager keys need a small `.desktop` file each.** Plasma's
  global shortcuts start applications, not commands. Its own "Add New → Command" button
  works by writing a `.desktop` file. The script writes
  `~/.local/share/applications/kdeplasma-setup-browser.desktop` and
  `kdeplasma-setup-file-manager.desktop` with `NoDisplay=true`. Because of that flag, the
  Hyprland launcher (`SUPER+SPACE`) skips them, and so does Plasma's menu. Neither file
  declares a `MimeType`, so `SUPER+D` never lists them. Calling the scripts, rather than
  naming Brave, keeps the repo's rule that nothing names a browser.
- **Plasma needs to know the terminal is kitty.** Konsole is not installed, and Plasma
  uses this setting whenever it opens an app that runs in a terminal, such as nvim or btop
  from its menu. The script sets `kdeglobals` `[General]` `TerminalApplication=kitty`
  and `TerminalService=kitty.desktop` (**Check** the key names on the Default
  Applications page).

One difference to expect: Hyprland's `SUPER+SHIFT+N` takes you to the workspace along
with the window. KWin's "Window to Desktop N" does not switch desktops itself
(*read in the source*, `slotWindowToDesktop`), so you probably stay where you are and
press `Meta+N` to follow (**Check**).

Two traps to check before scripting the keys:

- **`Shift` with a digit may be stored as the symbol.** Plasma may record
  `Meta+Shift+1` as `Meta+!`, which only matches on a US layout. Set one of these keys
  by hand, read what `~/.config/kglobalshortcutsrc` says, and copy that spelling into
  the script.
- **Write `kglobalshortcutsrc` only while Plasma is not running.** Plasma's shortcut
  daemon keeps its own copy in memory and writes it back, so an edit made during a
  Plasma session can be lost. Run the script from Hyprland, and the keys apply at the next
  Plasma login.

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
lock, the screenshot editor and the Hyprland keybinds other than the five in
**Shortcuts**. In Plasma their jobs belong to the panel, KRunner, Klipper,
kscreenlocker, Spectacle and PowerDevil. Porting any of them is the larger "replace
Hyprland" project, and this plan does not need it. Pip in Herdr never naps under Plasma
either: it reads hypridle's idle marker and `lock.sh`'s guard, and neither exists there.

## First Plasma login, by hand

1. **Power settings, before leaving the machine idle.** Hyprland has never turned the
   screens off or suspended this machine on idle: `hypridle` only locks. An idle screen
   blank under Hyprland once did not come back (**There is no DPMS in this file** in
   `CLAUDE.md`), and suspend and resume on NVIDIA 620.73.04 has not been verified.
   Plasma's defaults turn the screens off when idle, and may also suspend. In System
   Settings → Power Management, set "Turn off screen" and "Sleep" to **Never** on AC.
   Turn each one back on only after testing it once with a way back available (SSH, or
   Ctrl+Alt+F3).
2. **Displays.** KScreen keeps its own layout in `~/.local/share/kscreen`, separate from
   Hyprland's `highrr` rule. Set each monitor's refresh rate and position once.
3. **Appearance:** the Catppuccin Mocha colour scheme, Papirus-Dark icons, Catppuccin
   cursors and a blue accent. Leave the Fonts page's anti-aliasing and hinting alone (see
   the table).
4. **CachyOS Hello:** untick "Launch at start".
5. **File indexing.** Baloo runs only in Plasma, and indexes your home folder.
   Either limit it to a few folders in System Settings → Search, or turn it off with
   `balooctl6 disable`.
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

## `KDEplasma_Setup/install.sh`, still to be written

It follows `Hyprland_Setup/install.sh`'s conventions: `set -euo pipefail`, lists at the
top, no prompts, and safe to re-run.

- **Install `PLASMA_PKGS` and the Catppuccin `PARU_PKGS`**, with the same `to_install`
  filtering (dropping names another installed package already provides).
- **Warn if `kde-gtk-config`, `sddm-kcm`, `plasma-login-manager` or `kwallet-pam` is
  installed**, for example because a later `pacman -S plasma` pulled them in. Print the
  removal command, but don't remove anything itself: like `install.sh`, it never
  uninstalls.
- **Write the blueman autostart override** (see **Autostart**).
- **Write the Plasma keys with `kwriteconfig6`, from a list**, one key at a time:
  - `kwalletrc`: the three keys in **KDE Wallet**.
  - `kdeglobals`: the terminal (see **Shortcuts**).
  - `kwinrc`: the ten desktops.
  - `kglobalshortcutsrc`: the five keys in **Shortcuts**, and the ten task manager keys
    set to none.
  - Later, the power settings from step 1 of the first login, once they are proven.

  Never copy whole `kwinrc`, `kglobalshortcutsrc` or `powerdevilrc` files: Plasma
  rewrites them, the same lesson as `btop.conf`. Before scripting a key for the first
  time, change the setting by hand in Plasma and read back what Plasma wrote.
- **Write the two launcher `.desktop` files** for `Meta+B` and `Meta+E`.
- **No `kde-mimeapps.list`.** Thunar already comes from the shared `mimeapps.list`. If a
  Plasma-only default is ever wanted, it goes in `kde-mimeapps.list`, which Plasma reads
  first and Hyprland never reads. The script would then write single keys there, as
  `default-apps.sh` does, and never overwrite the whole file.
- **`--check`**: report changes to the shared settings, meaning the GTK files, the
  gsettings values, `inode/directory` in `mimeapps.list`, `kwalletrc`'s `Enabled` and
  blueman's override. Then a swap that changed one of them shows up as a printed line
  instead of something you stumble on.
- **Nothing goes into Hyprland's `CONFIGS`**, and it does not touch `Hyprland_Setup/`,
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
  `~/.config/autostart/blueman.desktop` and
  `~/.local/share/applications/kdeplasma-setup-*.desktop`.

## Rough time

| Step | Time |
|---|---|
| Brave flag, write `KDEplasma_Setup/install.sh` | 1–2 hours |
| Install (download 157 MiB) | 10 minutes |
| First login and checks | under an hour |
| Shortcut keys: set by hand once, read back, script them | about an hour |
