import Quickshell
import Quickshell.Io
import QtQuick

// A padlock, closed and green when the tunnel is up, open and in the bar's
// normal text colour when it is not, and outlined in yellow while it is moving
// between the two.
//
// **PIA's own artwork is one file and it is not usable here.** The package ships
// /usr/share/pixmaps/piavpn.png and nothing else: a 256px full-colour raster of
// their padlock mascot, face and all. The connected/disconnected variants the
// client shows in a tray live inside its Qt resource bundle, not on disk. That
// one file is the wrong thing twice over -- it is a single image where two
// states are wanted, and it is multicolour, which is the trap the audio module
// already hit with emoji: it would ignore labelColor and sit on the bar as the
// only coloured thing on it. So the mark is Material Design's padlock pair from
// the nerd font, which is the shape PIA's logo is, in the family every other
// module here draws from.
//
// **Left-click opens the menu, and nothing else is bound.** Starting the daemon
// was the right-click and connecting was the double-click; both are buttons in
// the menu now, next to the region shortlist a mouse gesture had nowhere to put.
// So none of ScriptPill's three command properties are set and its handlers all
// run `run("")`, which is a no-op.
//
// pia.sh drives the state, whether its daemon is even up, starting that daemon,
// connecting, and the region list. This file runs it and holds the answers; the
// menu only draws them.
//
// `piactl get region` reports the *selected* region, which is usually "auto",
// so the public IP is what actually says where you are exiting.
ScriptPill {
    id: root

    readonly property bool connected: rawAlt === "connected"
    readonly property string script: PiaService.script

    // Not polled at all on a machine with no PIA. ScriptPill's timer runs
    // while `command` is non-empty, so without the gate every Bar would start
    // a login shell running pia.sh --status every 3 s, all to feed a module that
    // serviceAbsent has already hidden. refreshService() keeps asking every two
    // minutes, so installing PIA mid-session brings the poll back.
    command: serviceAbsent ? "" : script + " --status"

    // connecting / disconnecting, which pia.sh reports itself. The pill used to
    // be two colours because a hover panel named the transitional state in
    // words; that panel is a menu now, and a menu you have not opened says
    // nothing, so the third colour is back.
    readonly property bool busy: rawAlt === "connecting" || rawAlt === "disconnecting"

    // Hidden until the first poll lands, and on a machine with no PIA at all:
    // Pill drops a module with no label.
    label: rawAlt.length > 0 && !serviceAbsent ? icon : ""
    labelColor: connected ? Theme.green : busy ? Theme.yellow : Theme.text

    // md-lock / md-lock-open / md-lock-outline. Nerd Fonts v3 codepoints, which
    // live above U+F0000 and so must be written as surrogate pairs -- pasting
    // the glyph itself yields an empty string and Pill then hides the module,
    // which reads as a broken module rather than a broken label.
    readonly property string icon: connected ? "\udb80\udf3e"
                                 : busy ? "\udb80\udf41"
                                 : "\udb80\udf3f"

    // `systemctl is-active piavpn.service`, via pia.sh so the unit name lives
    // with the rest of PIA's plumbing rather than in the QML. "absent" is
    // pia.sh's own word for "the unit does not exist" -- PIA is an optional
    // extra in install.sh, and a machine that declined it should carry no PIA
    // module at all rather than one offering to start what is not installed.
    property string serviceState: ""
    readonly property bool serviceRunning: serviceState === "active"
    readonly property bool serviceAbsent: serviceState === "absent"

    property string region: ""
    property string vpnIp: ""
    property string pubIp: ""
    property string protocol: ""
    // Resolved exit region when `region` is the useless "auto".
    property string actualRegion: ""

    // What to show on the Region row: the resolved region when PIA picked one
    // for us, the configured region otherwise. Named through PiaService so the
    // row and the shortlist below it call the same place the same thing --
    // except when pia-region.sh resolved an `auto`, which gives PIA's own name
    // for it and is better than anything derived from an id.
    readonly property string regionLabel: {
        if (region === "auto")
            return actualRegion.length > 0 ? actualRegion + "  (auto)" : "Automatic";
        return region.length > 0 ? PiaService.regionName(region) : "";
    }

    Process {
        id: serviceProc
        command: ["bash", "-lc", root.script + " --service"]
        stdout: StdioCollector {
            onStreamFinished: root.serviceState = text.trim()
        }
    }

    // Starting a system unit needs a password, asked in a terminal. That dates
    // from when this session had no polkit agent; hyprpolkitagent now runs
    // (autostart.lua), so pkexec could ask instead -- not switched yet. It was
    // the pill's right-click; PiaMenu offers it as a button, and only once a
    // poll has actually reported the daemon down.
    function startService() {
        Quickshell.execDetached(["bash", "-lc",
            "kitty --class pia-start -e " + root.script + " --start-service"]);
        startPoll.restart();
    }

    // The daemon takes a few seconds to come up and the password prompt is
    // untimed, so watch for a while rather than waiting on the 20 s tick.
    Timer {
        id: startPoll
        interval: 2000
        repeat: true
        running: false
        triggeredOnStart: true
        property int ticks: 0
        onRunningChanged: if (running) ticks = 0
        onTriggered: {
            root.refreshDetails();
            if (root.serviceRunning || ++ticks >= 45) running = false;
        }
    }

    Process {
        id: regionProc
        command: ["bash", "-lc", "~/.config/hypr/scripts/pia-region.sh"]
        stdout: StdioCollector {
            onStreamFinished: root.actualRegion = text.trim()
        }
    }

    Process {
        id: details
        command: ["bash", "-lc",
                  "piactl get region 2>/dev/null; piactl get vpnip 2>/dev/null; " +
                  "piactl get pubip 2>/dev/null; piactl get protocol 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n").map(x => x.trim());
                root.region   = l[0] !== undefined ? l[0] : "";
                root.vpnIp    = l[1] !== undefined ? l[1] : "";
                root.pubIp    = l[2] !== undefined ? l[2] : "";
                root.protocol = l[3] !== undefined ? l[3] : "";
            }
        }
    }

    // The one poll the PILL needs. serviceAbsent blanks the label, and Pill
    // hides a module with no label -- so this is what decides whether the
    // module is in the bar at all, and it cannot be gated on the menu.
    //
    // It is cheap to run rarely because of what it actually asks: pia.sh
    // --service is `systemctl cat` (does the unit exist?) then `is-active`,
    // and the first of those is the answer that matters here. Whether PIA is
    // *installed* does not change under a running session, and the two moments
    // the daemon's own state can change -- startService() and act() -- both
    // drive their own burst below.
    function refreshService() {
        if (!serviceProc.running) serviceProc.running = true;
    }

    // Everything the MENU draws. The region, both IPs and the protocol appear
    // nowhere on the pill, and regionProc is pia-region.sh -- a curl against
    // PIA's server list plus a python match. Polling all of that while the
    // menu is shut was five processes every 20 s to update rows nobody could
    // see; measured over 25 s of an idle bar it was the single largest source
    // of process churn in the session.
    //
    // Gated on the menu the way PowerProfilePill gates system-stats.sh, with
    // the same immediate read in openMenu() below so the menu opens on fresh
    // numbers rather than on a tick that could be 20 s away.
    function refreshDetails() {
        if (!details.running) details.running = true;
        if (!regionProc.running) regionProc.running = true;
        refreshService();
    }

    Timer {
        interval: 20000
        running: piaMenu.open
        repeat: true
        onTriggered: root.refreshDetails()
    }

    // Slow, and unconditional. Two minutes rather than twenty seconds because
    // the question is "is PIA installed", not "is it connected" -- the pill's
    // own padlock comes from ScriptPill's --status poll, which is unchanged.
    Timer {
        interval: 120000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshService()
    }

    // An event, not a poll: this is exactly when the region and the IPs change,
    // so it is worth the processes whether or not the menu happens to be up.
    onConnectedChanged: { if (!connected) actualRegion = ""; refreshDetails(); }

    menu: piaMenu
    openMenu: () => {
        // The 20 s tick is far too slow for a menu you just asked for, and
        // the region list is a process nothing else runs.
        root.refreshDetails();
        PiaService.refreshRegions();
        piaMenu.open = true;
    }
    onClicked: root.menuOpen ? piaMenu.requestClose() : root.openMenu()

    PiaMenu {
        id: piaMenu
        anchorItem: root

        serviceState: root.serviceState
        connectionState: root.rawAlt
        region: root.region
        regionLabel: root.regionLabel
        vpnIp: root.vpnIp
        pubIp: root.pubIp
        protocol: root.protocol

        onStartServiceRequested: root.startService()

        onConnectRequested: root.act("--connect")
        onDisconnectRequested: root.act("--disconnect")

        onRegionRequested: id => {
            PiaService.remember(id);
            // Quoted, and quotes stripped: region ids are piactl's own and
            // contain nothing exotic, but this string is assembled into a
            // shell command.
            root.act("--set-region '" + String(id).replace(/'/g, "") + "'");
        }

        // No poll burst: opening the GUI changes nothing to report.
        onOpenClientRequested: Quickshell.execDetached(["bash", "-lc",
                                                        root.script + " --open-client"])
    }

    // Every menu action that changes something is pia.sh plus two polls. PIA
    // reports `connecting`/`disconnecting` itself, so the button has a real
    // transitional state to show -- but only once a poll has seen it, and the
    // 3 s status tick plus the 20 s detail tick are both long enough that the
    // click reads as dead.
    function act(args) {
        Quickshell.execDetached(["bash", "-lc", root.script + " " + args]);
        pollFast();
        detailPoll.restart();
    }

    // ScriptPill's pollFast only re-runs --status. The region and the two IPs
    // come from separate processes, and those are the rows that change when a
    // region is picked, so they need their own burst.
    Timer {
        id: detailPoll
        interval: 2000
        repeat: true
        running: false
        property int ticks: 0
        onRunningChanged: if (running) ticks = 0
        onTriggered: {
            root.refreshDetails();
            if (++ticks >= 10) running = false;
        }
    }
}
