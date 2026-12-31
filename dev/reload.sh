#!/usr/bin/env bash
# Przeładowuje widget Tuya Plug po zmianach w kodzie.
# (analogicznie do OpenRouterPlasmoid/dev/reload.sh)
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_ID="org.pjoter.tuyaplug"
DEST="$HOME/.local/share/plasma/plasmoids/$APP_ID"

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
export DISPLAY="${DISPLAY:-:0}"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}"

if [ ! -L "$DEST" ]; then
    mkdir -p "$DEST"
    rm -rf "$DEST/contents"
    cp -r "$REPO/contents" "$DEST/"
    cp "$REPO/metadata.json" "$DEST/"
    echo "· pliki zsynchronizowane: $REPO -> $DEST"
fi

if systemctl --user is-active --quiet tuyaplugd.service 2>/dev/null; then
    systemctl --user restart tuyaplugd.service
    echo "· tuyaplugd zrestartowany"
fi

if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
    systemctl --user restart plasma-plasmashell.service
else
    pkill -x plasmashell 2>/dev/null || true
    setsid nohup plasmashell --replace > /dev/null 2>&1 < /dev/null &
fi

sleep 8
if qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
       'var d = desktops(); var found = false;
        for (var i = 0; i < d.length && !found; ++i) {
            var ws = d[i].widgets();
            for (var j = 0; j < ws.length; ++j) {
                if (ws[j].type === "org.pjoter.tuyaplug") { found = true; break; }
            }
        }
        print(found ? "OK" : "MISSING");' 2>/dev/null | grep -q "OK"; then
    echo "STATUS: OK — plasmashell uruchomiony, widget na pulpicie"
else
    echo "STATUS: UWAGA — plasmashell jeszcze wraca albo widget nie jest dodany do pulpitu"
fi
