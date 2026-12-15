#!/usr/bin/env bash
# Run a command in a headless GNOME Shell (Wayland, virtual monitor, no GPU):
#   scripts/gnome-session.sh node scripts/screenshots.mjs --desktop
# With GNOME_DEVKIT=1 the session is shown in a window (mutter's development
# kit, over PipeWire) to try things with the mouse: `make demo-nested`.
# The session mode in tests/gnome-shell enables a test extension that allows
# org.gnome.Shell.Screenshot and org.gnome.Shell.Eval over D-Bus, so the command
# can take screenshots with the real compositor (shadows, rounded corners,
# focus) and place windows. `make gnome-screenshots` and `make demo-nested` in
# `nix develop` provide everything.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
XDG_RUNTIME_DIR=$(mktemp -d)
# isolated from the user's session: own home, so nothing reads the user's
# accounts, keyring or settings
HOME="$XDG_RUNTIME_DIR/home"
mkdir "$HOME"
export XDG_RUNTIME_DIR HOME WAYLAND_DISPLAY=wayland-0 GSETTINGS_BACKEND=memory
trap 'kill $(jobs -p) 2>/dev/null; wait; rm -rf "$XDG_RUNTIME_DIR"' EXIT

# a session bus, and an empty "system bus" (GNOME Shell needs one to start).
# No service activation: the user's desktop services (keyring, online
# accounts, portals) would start on these buses otherwise.
for bus in bus system_bus; do
  cat >"$XDG_RUNTIME_DIR/$bus.conf" <<CONF
<busconfig>
  <type>session</type>
  <listen>unix:path=$XDG_RUNTIME_DIR/$bus</listen>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
CONF
  dbus-daemon --config-file="$XDG_RUNTIME_DIR/$bus.conf" --nofork &
done
export DBUS_SESSION_BUS_ADDRESS=unix:path=$XDG_RUNTIME_DIR/bus
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$XDG_RUNTIME_DIR/system_bus

if [ -n "${GNOME_DEVKIT:-}" ]; then
  pipewire 2>/dev/null &
  wireplumber 2>/dev/null &
  display=(--devkit)
else
  display=(--headless --virtual-monitor "${GNOME_MONITOR:-1920x1080}")
fi

mkdir "$XDG_RUNTIME_DIR/share"
ln -s "$repo/tests/gnome-shell" "$XDG_RUNTIME_DIR/share/gnome-shell"
XDG_DATA_DIRS="$XDG_RUNTIME_DIR/share${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}" \
  gnome-shell --wayland --no-x11 "${display[@]}" \
  --mode=obsidian-adwaita-test >"$XDG_RUNTIME_DIR/gnome-shell.log" 2>&1 &

for _ in $(seq 120); do
  if gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
    --method org.gnome.Shell.Eval '!Main.layoutManager._startingUp && !Main.overview.visible' 2>/dev/null |
    grep -q "'true'"; then
    "$@"
    exit
  fi
  sleep 0.5
done
cat "$XDG_RUNTIME_DIR/gnome-shell.log" >&2
echo "GNOME Shell did not start" >&2
exit 1
