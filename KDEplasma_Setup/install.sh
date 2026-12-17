#!/bin/bash
# Install KDE Plasma beside this repo's Hyprland setup, so either desktop can be
# chosen at the login screen. Run it from Hyprland (or a TTY), after
# Hyprland_Setup/install.sh. PLAN.md in this directory gives the reason for
# every step. Like Hyprland_Setup/install.sh, it asks no questions (sudo aside),
# never uninstalls anything, and is safe to run again.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
HYPR_DIR="$REPO_ROOT/Hyprland_Setup"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APPS="$DATA/applications"

# Not plasma-meta: it brings plasma-login-manager and kde-gtk-config (PLAN.md,
# Packages). plasma-workspace, kwin, powerdevil and the rest come as dependencies.
PLASMA_PKGS=(
    plasma-desktop kscreen plasma-nm plasma-pa bluedevil xdg-desktop-portal-kde
    breeze aurorae kdeplasma-addons kinfocenter spectacle
    zenity  # audio-outputs.sh's checklist; here only as steam's dependency otherwise
    rsync rclone zip  # the FPS game's fish commands; also in Hyprland_Setup/install.sh's list
)
PARU_PKGS=(catppuccin-plasma-colorscheme-mocha catppuccin-cursors-mocha)

# Installed, each of these changes Hyprland too: GTK files, the display manager,
# /etc/sddm.conf.d, or a wallet started at every login. Warned about, never removed.
EXCLUDED_PKGS=(kde-gtk-config plasma-login-manager sddm-kcm kwallet-pam)

COLOR_SCHEME=CatppuccinMochaBlue
CURSOR_THEME=catppuccin-mocha-dark-cursors
ICON_THEME=Papirus-Dark

MARK="# Written by Linux-Setup/KDEplasma_Setup/install.sh"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
info() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
warn() { printf '    \033[33mwarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[31merror:\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<EOF
Usage: install.sh [OPTION]

  (no option)   Install KDE Plasma and write its settings. Run it from
                Hyprland, then log out and choose "Plasma (Wayland)".
  --check       Report whether anything Plasma touched has changed what
                Hyprland uses: the GTK files, gsettings, the folder default,
                the wallet, blueman, Brave's cookies. Changes nothing.
  --help        Show this message.
EOF
}

# Same as Hyprland_Setup/install.sh: drop a name that an installed package of a
# different name already provides, which --needed cannot do.
to_install() {
    local -A installed=() unsatisfied=()
    local p
    while read -r p; do installed[$p]=1; done < <(pacman -Qq)
    while read -r p; do unsatisfied[$p]=1; done < <(pacman -T "$@" || true)
    for p in "$@"; do
        if [ -n "${installed[$p]:-}" ] || [ -n "${unsatisfied[$p]:-}" ]; then
            printf '%s\n' "$p"
        else
            printf '%s is provided by %s -- skipping\n' "$p" \
                "$(pacman -Qq "$p" 2>/dev/null)" >&2
        fi
    done
}

# has_key FILE KEY GROUP... -- is KEY set in the user's own copy of FILE, under
# the nested group [GROUP1][GROUP2]...? Reads the file itself: kreadconfig6 would
# also answer from /etc/xdg, which is not a choice anybody made here.
has_key() {
    local f="$CONF/$1" key=$2 hdr="" g
    shift 2
    for g in "$@"; do hdr+="[$g]"; done
    [ -f "$f" ] || return 1
    awk -v h="$hdr" -v k="$key" '
        /^\[/ { ing = ($0 == h); next }
        ing && index($0, k "=") == 1 { found = 1; exit }
        END { exit !found }' "$f"
}

# kseed FILE KEY VALUE GROUP... -- write KEY only if it is not set yet. Plasma
# owns these files once it has run, so a second run must not undo a setting
# changed in System Settings (the Superwhisper lesson in CLAUDE.md).
SEEDED=0
KEPT=0
kseed() {
    local file=$1 key=$2 value=$3 g
    shift 3
    if has_key "$file" "$key" "$@"; then
        KEPT=$((KEPT + 1))
        return 0
    fi
    local args=()
    for g in "$@"; do args+=(--group "$g"); done
    kwriteconfig6 --file "$file" "${args[@]}" --key "$key" -- "$value"
    SEEDED=$((SEEDED + 1))
}

# hypr_wallpaper -- Hyprland's wallpaper, from the one path= line in hyprlock.conf,
# which SUPER+W keeps (wallpaper-set.sh). Prints nothing unless it names a file.
hypr_wallpaper() {
    local wp
    wp=$(sed -nE '/^[[:space:]]*path[[:space:]]*=/{s/^[^=]*=[[:space:]]*//;s/[[:space:]]+$//;p;q}' \
        "$CONF/hypr/hyprlock.conf" 2>/dev/null) || return 0
    wp=${wp/#\~/$HOME}
    if [ -f "$wp" ]; then printf '%s\n' "$wp"; fi
}

# ---------------------------------------------------------------------------
# Steps
# ---------------------------------------------------------------------------
preflight() {
    [ "$EUID" -ne 0 ] || die "run this as your own user; it asks for sudo when it needs it"
    case "${XDG_CURRENT_DESKTOP:-}" in
        *KDE*) die "run this from Hyprland or a TTY, not from Plasma: KWin keeps the shortcut file in memory and would write over it" ;;
    esac
    if [ ! -x "$CONF/hypr/scripts/launch-browser.sh" ] || [ ! -x "$CONF/hypr/scripts/launch-file-manager.sh" ]; then
        die "the Hyprland setup is not deployed yet; run Hyprland_Setup/install.sh first"
    fi
    command -v paru >/dev/null 2>&1 || die "paru is missing; Hyprland_Setup/install.sh installs it"
}

install_packages() {
    info "Installing Plasma"
    local pkgs
    mapfile -t pkgs < <(to_install "${PLASMA_PKGS[@]}")
    if [ "${#pkgs[@]}" -gt 0 ]; then
        sudo pacman -S --noconfirm --needed "${pkgs[@]}" ||
            die "pacman failed. If it could not download a package, update first with 'paru -Syu', then run this again"
    fi
    mapfile -t pkgs < <(to_install "${PARU_PKGS[@]}")
    if [ "${#pkgs[@]}" -gt 0 ]; then
        paru -S --noconfirm --skipreview --needed "${pkgs[@]}" ||
            warn "the Catppuccin theme did not install; Plasma works without it"
    fi
}

warn_excluded() {
    local p found=()
    for p in "${EXCLUDED_PKGS[@]}"; do
        if pacman -Qq "$p" >/dev/null 2>&1; then found+=("$p"); fi
    done
    if [ "${#found[@]}" -gt 0 ]; then
        warn "installed, and each changes Hyprland too: ${found[*]} (see PLAN.md)"
        warn "remove with: sudo pacman -Rns ${found[*]}"
    fi
}

# Brave picks a keyring by desktop: none under Hyprland, KWallet under Plasma.
# Cookies set in Plasma would then be unreadable back in Hyprland. The flag pins
# it to the one Hyprland already uses. Hyprland's deploy owns this file, so this
# is the same copy it makes.
deploy_brave_flags() {
    info "Brave"
    local src="$HYPR_DIR/brave/brave-origin-flags.conf" dst="$HOME/.config/brave-origin-flags.conf"
    grep -qx -- '--password-store=basic' "$src" || die "$src has no --password-store=basic line"
    if cmp -s "$src" "$dst"; then
        echo "    brave-origin-flags.conf already has --password-store=basic"
    else
        \cp -f "$src" "$dst"
        echo "    brave-origin-flags.conf: --password-store=basic deployed"
    fi
    if pgrep -x brave >/dev/null 2>&1; then
        echo "    Brave is running. It reads the flag when it next starts with no window open;"
        echo "    logging out does that."
    fi
}

# Plasma runs /etc/xdg/autostart, plain Hyprland does not. blueman-applet beside
# bluedevil would mean two bluetooth icons and two pairing agents. A user entry
# with the same name replaces the system one; NotShowIn keeps it in a uwsm
# Hyprland session. Built from the installed entry so its Exec line stays current.
hide_blueman() {
    local src=/etc/xdg/autostart/blueman.desktop dst="$CONF/autostart/blueman.desktop"
    [ -f "$src" ] || return 0
    if [ -f "$dst" ] && ! grep -qxF "$MARK" "$dst"; then
        warn "$dst exists and was not written by this script; left alone (add NotShowIn=KDE; to it by hand)"
        return 0
    fi
    mkdir -p "$CONF/autostart"
    {
        echo "$MARK"
        sed -e '/^NotShowIn=/d' -e '/^\[Desktop Entry\]$/a NotShowIn=KDE;' "$src"
    } > "$dst.tmp"
    if cmp -s "$dst.tmp" "$dst"; then rm -f "$dst.tmp"; else mv -f "$dst.tmp" "$dst"; fi
    echo "    blueman's tray applet: hidden in Plasma"
}

# Tailscale's own tray icon, in Plasma only: its menu connects, disconnects and
# picks an exit node, as the bar's Tailscale menu does in Hyprland. Hyprland's bar
# has no tray, so OnlyShowIn keeps it out of a Hyprland session that runs XDG
# autostart (uwsm). The name is the one `tailscale configure systray` uses, so there
# is only ever one entry. The menu needs this user to be Tailscale's operator
# (tailscale_commands.md). Receiving files is the tailscalereceive fish command.
tailscale_tray() {
    local dst="$CONF/autostart/tailscale-systray.desktop"
    command -v tailscale >/dev/null 2>&1 || return 0
    if ! tailscale systray --help >/dev/null 2>&1; then
        warn "this Tailscale has no tray icon (tailscale systray); update it to get one"
        return 0
    fi
    if [ -f "$dst" ] && ! grep -qxF "$MARK" "$dst"; then
        warn "$dst exists and was not written by this script; left alone"
        return 0
    fi
    mkdir -p "$CONF/autostart"
    cat > "$dst.tmp" <<EOF
$MARK
[Desktop Entry]
Type=Application
Name=Tailscale System Tray
Comment=Tailscale's tray icon, in Plasma only
Exec=tailscale systray
TryExec=tailscale
Icon=tailscale
Terminal=false
NoDisplay=true
StartupNotify=false
OnlyShowIn=KDE;
X-GNOME-Autostart-enabled=true
EOF
    if cmp -s "$dst.tmp" "$dst"; then rm -f "$dst.tmp"; else mv -f "$dst.tmp" "$dst"; fi
    echo "    Tailscale: its tray icon starts with Plasma"
}

# RustDesk asks Plasma for every key while its window is focused, Meta+1 included,
# and KWin always agrees: no setting or window rule refuses it. Through XWayland
# (GDK_BACKEND=x11, as RustDesk's own AppImage starts) it cannot ask, so Plasma's
# shortcuts keep working; the cost is that Super and Alt+Tab combinations no longer
# reach the remote PC. Hyprland refuses the request with a window rule instead
# (rules.lua), so the wrapper leaves RustDesk a native Wayland app there. The two
# launcher entries are copies of the installed ones with Exec pointed at the wrapper,
# under the same names, so there is still one RustDesk in every menu.
rustdesk_x11() {
    local wrapper="$DATA/kdeplasma-setup/rustdesk.sh" id src dst made=0
    for id in rustdesk rustdesk-link; do
        src="/usr/share/applications/$id.desktop"
        [ -f "$src" ] || continue
        dst="$APPS/$id.desktop"
        if [ -f "$dst" ] && ! grep -qxF "$MARK" "$dst"; then
            warn "$dst exists and was not written by this script; left alone"
            continue
        fi
        if [ "$made" -eq 0 ]; then
            mkdir -p "${wrapper%/*}" "$APPS"
            {
                echo '#!/bin/sh'
                echo "$MARK"
                cat <<'EOF'
# Starts RustDesk through XWayland in KDE Plasma, where it would otherwise take
# Plasma's shortcuts while focused. Anywhere else it starts as usual.
case "${XDG_CURRENT_DESKTOP:-}" in
    *KDE*) export GDK_BACKEND=x11 ;;
esac
exec rustdesk "$@"
EOF
            } > "$wrapper.tmp"
            chmod 755 "$wrapper.tmp"
            if cmp -s "$wrapper.tmp" "$wrapper"; then rm -f "$wrapper.tmp"; else mv -f "$wrapper.tmp" "$wrapper"; fi
            made=1
        fi
        {
            echo "$MARK"
            sed -e "s|^Exec=rustdesk\b|Exec=\"$wrapper\"|" \
                -e '/^TryExec=/d' \
                -e '/^\[Desktop Entry\]$/a TryExec=rustdesk' "$src"
        } > "$dst.tmp"
        if cmp -s "$dst.tmp" "$dst"; then rm -f "$dst.tmp"; else mv -f "$dst.tmp" "$dst"; fi
    done
    if [ "$made" -eq 1 ]; then echo "    RustDesk: starts through XWayland in Plasma"; fi
}

plasma_settings() {
    info "Plasma settings"

    # KDE Wallet cannot be uninstalled (kio and plasma-workspace need it), so it
    # is switched off, along with its Secret Service. Hyprland has none either.
    kseed kwalletrc Enabled false Wallet
    kseed kwalletrc "First Use" false Wallet
    kseed kwalletrc apiEnabled false org.freedesktop.secrets

    # Konsole is not installed; Plasma runs apps like nvim and btop in this.
    kseed kdeglobals TerminalApplication kitty General
    kseed kdeglobals TerminalService kitty.desktop General

    # Ten desktops, one per number key. KWin makes up their IDs itself.
    kseed kwinrc Number 10 Desktops
    kseed kwinrc Rows 2 Desktops

    # No hot corner. The top-left one opens the Overview, which Meta+Tab does
    # instead (shortcuts). 9 is KWin's ElectricNone, "no corner".
    kseed kwinrc BorderActivate 9 Effect-overview

    # Baloo indexes the whole home folder on first login. Thunar does not use it.
    kseed baloofilerc Indexing-Enabled false "Basic Settings"

    # On mains power: never dim, blank or sleep. Hyprland does none of these, an
    # idle blank once did not come back, and suspend is unproven on this NVIDIA
    # driver. Turn each on in System Settings once it has been tested.
    kseed powerdevilrc DimDisplayWhenIdle false AC Display
    kseed powerdevilrc TurnOffDisplayWhenIdle false AC Display
    kseed powerdevilrc AutoSuspendAction 0 AC SuspendAndShutdown

    # Appearance. Only Plasma reads these; GTK keeps Hyprland's settings.
    kseed kdeglobals Theme "$ICON_THEME" Icons
    if [ -d "/usr/share/icons/$CURSOR_THEME" ]; then
        kseed kcminputrc cursorTheme "$CURSOR_THEME" Mouse
        kseed kcminputrc cursorSize 24 Mouse
    fi
    if has_key kdeglobals ColorScheme General; then
        KEPT=$((KEPT + 1))
    elif [ -f "/usr/share/color-schemes/$COLOR_SCHEME.colors" ] && command -v plasma-apply-colorscheme >/dev/null 2>&1; then
        if plasma-apply-colorscheme "$COLOR_SCHEME" >/dev/null 2>&1; then
            echo "    colours: $COLOR_SCHEME"
        else
            warn "could not apply $COLOR_SCHEME; pick it in System Settings > Colors & Themes > Colors"
        fi
    else
        warn "$COLOR_SCHEME is not installed; pick a colour scheme in System Settings"
    fi

    # The lock screen starts with Hyprland's wallpaper. Written once like the rest,
    # so a wallpaper changed later in either desktop is not carried across.
    local lock=(Greeter Wallpaper org.kde.image General) wp
    if has_key kscreenlockerrc Image "${lock[@]}"; then
        KEPT=$((KEPT + 1))
    else
        wp=$(hypr_wallpaper)
        if [ -n "$wp" ]; then
            kseed kscreenlockerrc Image "file://$wp" "${lock[@]}"
            kseed kscreenlockerrc PreviewImage "file://$wp" "${lock[@]}"
            echo "    lock screen: ${wp##*/}"
        else
            warn "hyprlock.conf names no wallpaper that exists; pick a lock screen picture in System Settings > Screen Locking"
        fi
    fi
}

# launcher ID NAME KEY ICON EXEC -- a .desktop file for a key to start, since
# Plasma's global shortcuts start applications, not commands. Named and marked
# the way Plasma's own "Add New > Command" button names its files. NoDisplay keeps
# it out of SUPER+SPACE and Plasma's menu; no MimeType keeps it out of SUPER+D.
launcher() {
    local id=$1 name=$2 key=$3 icon=$4 exec=$5 f="$APPS/$1.desktop"
    mkdir -p "$APPS"
    cat > "$f.tmp" <<EOF
$MARK
[Desktop Entry]
Type=Application
Name=$name
Comment=$key in Plasma
Exec=$exec
Icon=$icon
NoDisplay=true
OnlyShowIn=KDE;
X-KDE-GlobalAccel-CommandShortcut=true
X-KDE-Shortcuts=$key
EOF
    if cmp -s "$f.tmp" "$f"; then rm -f "$f.tmp"; else mv -f "$f.tmp" "$f"; fi
    kseed kglobalshortcutsrc _launch "$key" services "$id.desktop"
}

shortcuts() {
    info "Shortcuts"
    local scripts="$CONF/hypr/scripts"
    launcher net.local.kdeplasma-terminal "Terminal" Meta+Return kitty kitty
    launcher net.local.kdeplasma-browser "Web browser" Meta+B internet-web-browser "\"$scripts/launch-browser.sh\""
    launcher net.local.kdeplasma-file-manager "File manager" Meta+E system-file-manager "\"$scripts/launch-file-manager.sh\""
    # The bar's SUPER+O script works unchanged here: it needs only PipeWire's tools
    # and the outputs switched on in the bar's audio menu (~/.cache/quickshell-audio.json).
    launcher net.local.kdeplasma-audio-output "Switch audio output" Meta+O audio-volume-high "\"$scripts/audio-output-toggle.sh\""
    # Meta+Shift+O picks which outputs Meta+O steps through: a checklist over the
    # same file, since Plasma has no bar menu to do it (audio-outputs.sh says why).
    local picker="$DATA/kdeplasma-setup/audio-outputs.sh"
    if ! cmp -s "$SCRIPT_DIR/audio-outputs.sh" "$picker"; then
        install -Dm755 "$SCRIPT_DIR/audio-outputs.sh" "$picker"
    fi
    launcher net.local.kdeplasma-audio-outputs "Choose audio outputs" Meta+Shift+O audio-card "\"$picker\""

    # Shift with a digit may be stored as the symbol it types (Meta+! for
    # Meta+Shift+1), so both spellings go in. The symbols are a US layout's.
    local shifted=(')' '!' '@' '#' '$' '%' '^' '&' '*' '(')
    local i k def cur
    for i in 1 2 3 4 5 6 7 8 9 10; do
        k=$((i % 10))
        def=none
        cur="Meta+$k"
        if [ "$i" -le 4 ]; then   # KDE's own Ctrl+F1..F4 keep working
            def="Ctrl+F$i"
            cur+=$'\t'"$def"
        fi
        kseed kglobalshortcutsrc "Switch to Desktop $i" "$cur,$def,Switch to Desktop $i" kwin
        kseed kglobalshortcutsrc "Window to Desktop $i" \
            "Meta+Shift+$k"$'\t'"Meta+${shifted[k]},none,Window to Desktop $i" kwin
        # The task manager uses Meta+1..0 for its entries; free them.
        kseed kglobalshortcutsrc "activate task manager entry $i" \
            "none,Meta+$k,Activate Task Manager Entry $i" plasmashell
    done

    # Meta+Q closes the active window, as in Hyprland, and Alt+F4 still does.
    # Plasma gives Meta+Q to the activity switcher; free it there.
    kseed kglobalshortcutsrc "Window Close" "Meta+Q"$'\t'"Alt+F4,Alt+F4,Close Window" kwin
    kseed kglobalshortcutsrc "manage activities" "none,Meta+Q,Show Activity Switcher" plasmashell

    # Meta+F makes the active window fullscreen. KWin gives the action no key.
    kseed kglobalshortcutsrc "Window Fullscreen" "Meta+F,none,Make Window Fullscreen" kwin

    # Meta+Up maximizes and Meta+Down minimizes, beside KWin's own Meta+PgUp and
    # Meta+PgDown. Both keys belong to quick tiling by default; free them there.
    # The spellings are the ones Plasma stored when these were set by hand.
    kseed kglobalshortcutsrc "Window Maximize" "Meta+Up"$'\t'"Meta+PgUp,Meta+PgUp,Maximize Window" kwin
    kseed kglobalshortcutsrc "Window Minimize" "Meta+Down"$'\t'"Meta+PgDown,Meta+PgDown,Minimize Window" kwin
    kseed kglobalshortcutsrc "Window Quick Tile Top" "none,Meta+Up,Quick Tile Window to the Top" kwin
    kseed kglobalshortcutsrc "Window Quick Tile Bottom" "none,Meta+Down,Quick Tile Window to the Bottom" kwin

    # Meta+S opens Spectacle without taking a screenshot. A [services] entry holds
    # only the key, no default or name, as Plasma wrote this one.
    kseed kglobalshortcutsrc OpenWithoutScreenshot Meta+S services org.kde.spectacle.desktop

    # Meta+Space opens KRunner, Plasma's launcher, as SUPER+SPACE opens Hyprland's.
    # KRunner's own three keys stay; a [services] entry is the whole list.
    kseed kglobalshortcutsrc _launch "Alt+Space"$'\t'"Alt+F2"$'\t'"Search"$'\t'"Meta+Space" services org.kde.krunner.desktop

    # Meta+Tab opens the Overview, beside KWin's own Meta+W, in place of the hot
    # corner. The window switcher has it by default and keeps Alt+Tab.
    kseed kglobalshortcutsrc Overview "Meta+W"$'\t'"Meta+Tab,Meta+W,Toggle Overview" kwin
    kseed kglobalshortcutsrc "Walk Through Windows" "Alt+Tab,Alt+Tab"$'\t'"Meta+Tab,Walk Through Windows" kwin

    echo "    Meta+1..0 desktops, Meta+Shift+1..0 move a window, Meta+Q close it,"
    echo "    Meta+F fullscreen, Meta+Up maximize, Meta+Down minimize, Meta+S Spectacle,"
    echo "    Meta+Space KRunner, Meta+Tab Overview, Meta+O audio output (Meta+Shift+O picks"
    echo "    which), Meta+Return kitty, Meta+B browser, Meta+E Thunar"
}

next_steps() {
    info "Done"
    echo "    $SEEDED Plasma settings written, $KEPT already set and left alone."
    cat <<'EOF'

    To switch to Plasma:
      1. Log out: the power button at the right of the bar, then Log out.
      2. At the login screen press Down to reach the session row, Left or Right
         until it says Plasma (Wayland), then Up, and log in.
      3. In Plasma, first open System Settings > Power Management and check that
         on AC power the screen never dims or turns off and the PC never sleeps.
      4. System Settings > Display Configuration: set each monitor's refresh
         rate and position. Plasma keeps its own layout.
      5. If CachyOS Hello opens, untick "Launch at start".
      6. Right-click the desktop > Desktop and Wallpaper to pick a wallpaper. The
         lock screen already has Hyprland's.

    To come back, log out and choose Hyprland. Afterwards, run
    KDEplasma_Setup/install.sh --check to see that Hyprland's settings are intact.
EOF
}

# ---------------------------------------------------------------------------
# --check
# ---------------------------------------------------------------------------
check() {
    local bad=0
    good() { printf '    ok  %s\n' "$*"; }
    flag() { printf '    !!  %s\n' "$*"; bad=1; }

    info "Packages that change Hyprland too"
    local p found=()
    for p in "${EXCLUDED_PKGS[@]}"; do
        if pacman -Qq "$p" >/dev/null 2>&1; then found+=("$p"); fi
    done
    if [ "${#found[@]}" -eq 0 ]; then good "none installed"; else flag "installed: ${found[*]}"; fi

    info "GTK files (Hyprland_Setup/gtk-3.0 and gtk-4.0 against ~/.config)"
    local f rel diffs=()
    while read -r f; do
        rel=${f#Hyprland_Setup/}
        cmp -s "$REPO_ROOT/$f" "$CONF/$rel" || diffs+=("$rel")
    done < <(git -C "$REPO_ROOT" ls-files Hyprland_Setup/gtk-3.0 Hyprland_Setup/gtk-4.0)
    if [ "${#diffs[@]}" -eq 0 ]; then good "identical to the repo"; else flag "differ from the repo: ${diffs[*]} (Hyprland_Setup/install.sh puts them back)"; fi
    if [ -e "$CONF/gtk-3.0/colors.css" ] || [ -e "$CONF/gtk-4.0/colors.css" ]; then
        flag "a colors.css exists, which kde-gtk-config writes"
    fi

    info "gsettings (against Hyprland_Setup/gtk-3.0/settings.ini)"
    local ini="$HYPR_DIR/gtk-3.0/settings.ini" pair want have
    for pair in gtk-theme:gtk-theme-name icon-theme:gtk-icon-theme-name font-name:gtk-font-name; do
        want=$(sed -n "s/^${pair#*:}=//p" "$ini")
        have=$(gsettings get org.gnome.desktop.interface "${pair%%:*}" 2>/dev/null | tr -d "'")
        if [ "$want" = "$have" ]; then good "${pair%%:*} $have"; else flag "${pair%%:*} is '$have', settings.ini says '$want'"; fi
    done

    info "Folder default"
    local d
    for d in Hyprland KDE; do
        have=$(XDG_CURRENT_DESKTOP=$d gio mime inode/directory 2>/dev/null | sed -n 's/^Default application.*: //p')
        if [ "$have" = thunar.desktop ]; then good "$d: thunar.desktop"; else flag "$d: '${have:-none}'"; fi
    done

    info "KDE Wallet"
    if has_key kwalletrc Enabled Wallet && grep -qx 'Enabled=false' "$CONF/kwalletrc"; then
        good "switched off in kwalletrc"
    else
        flag "not switched off in kwalletrc (install.sh does it)"
    fi
    if busctl --user status org.freedesktop.secrets >/dev/null 2>&1; then
        flag "something owns org.freedesktop.secrets: $(busctl --user status org.freedesktop.secrets 2>/dev/null | sed -n 's/^Comm=//p' | head -1)"
    else
        good "nothing owns org.freedesktop.secrets"
    fi

    info "Autostart"
    if [ -f "$CONF/autostart/blueman.desktop" ] && grep -qx 'NotShowIn=KDE;' "$CONF/autostart/blueman.desktop"; then
        good "blueman hidden in Plasma"
    elif [ -f /etc/xdg/autostart/blueman.desktop ]; then
        flag "blueman's applet would start in Plasma"
    fi

    info "Brave"
    if grep -qx -- '--password-store=basic' "$HOME/.config/brave-origin-flags.conf" 2>/dev/null; then
        good "--password-store=basic deployed"
    else
        flag "--password-store=basic is not in ~/.config/brave-origin-flags.conf"
    fi
    local cookies="" tmp
    for f in "$CONF/BraveSoftware/Brave-Origin/Default/Network/Cookies" "$CONF/BraveSoftware/Brave-Origin/Default/Cookies"; do
        if [ -f "$f" ]; then cookies=$f; break; fi
    done
    if [ -n "$cookies" ] && command -v python3 >/dev/null 2>&1; then
        tmp=$(mktemp -d)
        \cp -f "$cookies" "$tmp/Cookies"   # Brave holds a lock on the original
        have=$(python3 -I - "$tmp/Cookies" 2>/dev/null <<'PY' || true
import sqlite3, sys
rows = sqlite3.connect(sys.argv[1]).execute(
    "select substr(encrypted_value, 1, 3), count(*) from cookies group by 1").fetchall()
print(" ".join(f"{bytes(p).decode('latin-1') or 'empty'}={n}" for p, n in rows))
PY
)
        rm -rf "$tmp"
        case "$have" in
            "") flag "could not read Brave's cookies" ;;
            *v11*) flag "cookies by key: $have -- v11 ones are under KWallet's key, which Hyprland cannot read" ;;
            *) good "cookies by key: $have" ;;
        esac
    fi

    echo
    return "$bad"
}

main() {
    case "${1:-}" in
        --help | -h) usage; return 0 ;;
        --check) check; return $? ;;
        "") ;;
        *) usage >&2; return 2 ;;
    esac
    preflight
    install_packages
    warn_excluded
    deploy_brave_flags
    hide_blueman
    tailscale_tray
    rustdesk_x11
    plasma_settings
    shortcuts
    next_steps
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    main "$@"
fi
