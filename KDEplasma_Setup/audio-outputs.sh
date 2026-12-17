#!/bin/bash
# Meta+Shift+O in KDE Plasma: choose which audio outputs Meta+O steps through.
#
# In Hyprland that choice is the switches in the bar's audio menu, which
# AudioService.qml saves to ~/.cache/quickshell-audio.json, and SUPER+O
# (audio-output-toggle.sh) reads the same file. Plasma has no bar, so this is a
# checklist over that file, kept to the bar's rules:
#   - "enabled" is the switch, and an output with no record counts as on;
#   - records of outputs not plugged in now are left exactly as they are, icon
#     choices included, so they come back as they were.
# The bar saves from memory and only one writer may run, so this refuses while
# the bar is up; the bar reads the file again when it next starts.
#
# Copied to ~/.local/share/kdeplasma-setup by KDEplasma_Setup/install.sh.
set -euo pipefail

# STATE, the file's path, comes from the same place SUPER+O gets it.
source "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/scripts/audio-lib.sh"

say() { notify-send -a volume "Audio outputs" "$1"; }

if pgrep -x quickshell >/dev/null; then
    say "The bar is running: use its audio menu instead."
    exit 1
fi

# Present outputs in pactl's index order, which is the order SUPER+O cycles them.
# A replugged monitor can leave a second node with the same name; keep the first.
present=$(pactl -f json list sinks | jq -c '
    sort_by(.index)
    | reduce .[] as $s ([]; if any(.[]; .name == $s.name) then .
                            else . + [{name: $s.name, description: $s.description}] end)')
if [ "$(jq length <<<"$present")" -eq 0 ]; then
    say "No audio outputs found."
    exit 1
fi

if [ -e "$STATE" ]; then
    state=$(cat "$STATE")
    if ! jq -e 'type == "object"' >/dev/null 2>&1 <<<"$state"; then
        say "$STATE is not readable JSON; left alone."
        exit 1
    fi
else
    state='{}'
fi

# One row per present output: ticked unless its record says it is off, labelled
# with the bar's description where there is one (it names the monitor), and the
# sink name in a hidden column, which is what comes back.
mapfile -t rows < <(jq -nr --argjson present "$present" --argjson st "$state" '
    ($st.outputs // []) as $recs
    | $present[] | .name as $n
    | ([$recs[] | select(.name == $n)] | first) as $r
    | (if $r != null and $r.enabled == false then "FALSE" else "TRUE" end),
      ($r.description // .description),
      $n')

chosen=$(zenity --list --checklist --title="Audio outputs" \
    --text="Meta+O switches between the ticked outputs." \
    --width=600 --height=340 \
    --column=On --column=Output --column=Name --hide-column=3 --print-column=3 \
    --separator=$'\n' "${rows[@]}") || exit 0

sel=$(printf '%s\n' "$chosen" | jq -Rsc 'split("\n") | map(select(length > 0))')

tmp=$(mktemp "$STATE.XXXXXX")
jq --argjson present "$present" --argjson sel "$sel" '
    (.outputs // []) as $recs
    | ($present | map(.name)) as $pn
    | ($recs | map(.name)) as $rn
    | .outputs = (
        [ $recs[] | .name as $n
          | if ($pn | index($n)) != null then .enabled = (($sel | index($n)) != null) else . end ]
        + [ $present[] | .name as $n | select(($rn | index($n)) == null)
            | {name: $n, description: .description, enabled: (($sel | index($n)) != null)} ])
' <<<"$state" > "$tmp"
mv -f "$tmp" "$STATE"

if [ "$(jq length <<<"$sel")" -eq 0 ]; then
    say "None ticked, so Meta+O steps through all of them."
else
    names=$(jq -r --argjson sel "$sel" '
        [ .outputs[] | select(.name as $n | $sel | index($n) != null) | .description ] | join(", ")' "$STATE")
    say "Meta+O switches between: $names"
fi
