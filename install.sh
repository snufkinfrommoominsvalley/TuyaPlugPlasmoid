#!/usr/bin/env bash
# Instalator plasmoida Tuya Plug + backendu tuyaplugd.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_ID="org.pjoter.tuyaplug"
PLASMOID_DIR="$HOME/.local/share/plasma/plasmoids/$APP_ID"
BIN_DIR="$HOME/.local/bin"
CONFIG_DIR="$HOME/.config/tuyaplug-plasmoid"
UNIT_DIR="$HOME/.config/systemd/user"

if ! python3 -c "import tinytuya" >/dev/null 2>&1; then
    echo "· brak tinytuya — instaluję: pip install --user tinytuya"
    python3 -m pip install --user --break-system-packages tinytuya
fi

# 1. Plasmoid
mkdir -p "$PLASMOID_DIR"
rm -rf "$PLASMOID_DIR/contents"
cp -r "$REPO/contents" "$PLASMOID_DIR/"
cp "$REPO/metadata.json" "$PLASMOID_DIR/"
echo "· plasmoid: $PLASMOID_DIR"

# 2. Backend
mkdir -p "$BIN_DIR"
install -m 755 "$REPO/helper/tuyaplugd.py" "$BIN_DIR/tuyaplugd.py"
echo "· backend: $BIN_DIR/tuyaplugd.py"

# 3. Konfiguracja backendu (jeśli brak — z pustymi polami)
mkdir -p "$CONFIG_DIR"
if [ ! -f "$CONFIG_DIR/config.json" ]; then
    cat > "$CONFIG_DIR/config.json" <<'EOF'
{
    "device_id": "",
    "local_key": "",
    "address": "",
    "version": 3.4,
    "poll_seconds": 2,
    "http_port": 8787,
    "price_per_kwh": 0.0,
    "history_hours": 24
}
EOF
    chmod 600 "$CONFIG_DIR/config.json"
    echo "! uzupełnij $CONFIG_DIR/config.json (device_id, local_key, address)"
fi

# 4. Systemd (user)
mkdir -p "$UNIT_DIR"
cat > "$UNIT_DIR/tuyaplugd.service" <<EOF
[Unit]
Description=Tuya Plug plasmoid backend (tuyaplugd)
After=network-online.target

[Service]
ExecStart=/usr/bin/python3 $BIN_DIR/tuyaplugd.py
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
EOF

systemctl --user daemon-reload || true
systemctl --user enable --now tuyaplugd.service || true
echo "· usługa: tuyaplugd.service (systemctl --user status tuyaplugd)"

echo
echo "Gotowe. Dodaj widget: prawy klik na pulpicie → Dodaj widgety → Tuya Plug"
