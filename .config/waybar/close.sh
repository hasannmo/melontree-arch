#!/bin/sh
# Play the pill-close animation, then stop waybar.
STATE="$HOME/.config/waybar/state.css"
cat > "$STATE" <<'CSS'
window#waybar #workspaces button, window#waybar #clock, window#waybar #cpu, window#waybar #memory,
window#waybar #temperature, window#waybar #pulseaudio, window#waybar #bluetooth, window#waybar #network, window#waybar #battery {
    animation: pill-close 600ms cubic-bezier(0.16, 1, 0.3, 1) 1 forwards;
}
window#waybar #workspaces button.active {
    animation: pill-close-active 600ms cubic-bezier(0.16, 1, 0.3, 1) 1 forwards;
}
window#waybar #pulseaudio.muted, window#waybar #battery.warning, window#waybar #battery.critical {
    animation: pill-close-alert 600ms cubic-bezier(0.16, 1, 0.3, 1) 1 forwards;
}
CSS
sleep 0.35
killall waybar
: > "$STATE"
