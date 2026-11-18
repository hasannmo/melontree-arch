#!/usr/bin/env bash
# move-all-workspace-windows.sh <target_workspace>
# Moves all windows on the current active workspace to <target_workspace>

TARGET_WS="$1"
[ -z "$TARGET_WS" ] && exit 0

CURRENT_WS=$(hyprctl activeworkspace -j | jq -r '.id')
[ -z "$CURRENT_WS" ] && exit 0

# If target is same as current workspace, do nothing
[ "$CURRENT_WS" -eq "$TARGET_WS" ] && exit 0

# Fetch addresses of all windows on current workspace and move them via hyprctl eval hl.dsp.exec_raw
hyprctl clients -j | jq -r --argjson ws "$CURRENT_WS" '.[] | select(.workspace.id == $ws) | .address' | while read -r addr; do
    if [ -n "$addr" ]; then
        hyprctl eval "hl.dispatch(hl.dsp.exec_raw('movetoworkspacesilent', '${TARGET_WS},address:${addr}'))" >/dev/null 2>&1
    fi
done
