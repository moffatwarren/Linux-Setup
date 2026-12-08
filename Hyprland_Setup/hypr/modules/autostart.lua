local config = require("modules.config")
local bar = config.bar or "quickshell"

 hl.on("hyprland.start", function ()
    -- No notification daemon here: quickshell is the notification server
    -- itself now (quickshell/NotificationService.qml), so starting swaync
    -- as well would leave the two fighting over
    -- org.freedesktop.Notifications.
    hl.exec_cmd(bar .. " & awww-daemon & hypridle")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    -- The polkit agent (the password prompt behind pkexec) starts AFTER the
    -- environment update, in the same command: its unit has
    -- ConditionEnvironment=WAYLAND_DISPLAY, checked against systemd's
    -- environment, so a start that won the race would be skipped silently.
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP; systemctl --user start hyprpolkitagent")
 end)
