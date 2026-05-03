#!/bin/bash
# Void Linux (runit) — Headphones en Intel HDA/SOF con pro-audio
set -e

CARD="alsa_card.pci-0000_00_1f.3-platform-skl_hda_dsp_generic"
SINK="alsa_output.pci-0000_00_1f.3-platform-skl_hda_dsp_generic.pro-output-0"
BIN_DIR="$HOME/.local/bin"
AUTOSTART_DIR="$HOME/.config/autostart"

echo "[1/6] Instalando paquetes..."
sudo xbps-install -Sy alsa-utils

echo "[2/6] Configurando ALSA..."
amixer -c 0 sset 'Auto-Mute Mode' Enabled
amixer -c 0 sset Headphone unmute
amixer -c 0 sset Headphone 75%
amixer -c 0 sset Speaker mute

echo "[3/6] Persistiendo ALSA..."
sudo alsactl store

echo "[4/6] WirePlumber (perfil pro-audio)..."
mkdir -p "$HOME/.config/wireplumber/wireplumber.conf.d"
cat > "$HOME/.config/wireplumber/wireplumber.conf.d/50-pro-audio-default.conf" << 'CONFEOF'
monitor.alsa.rules = [
  {
    matches = [
      {
        device.name = "~alsa_card.pci-0000_00_1f.3*"
      }
    ]
    actions = {
      update-props = {
        device.profile = "pro-audio"
      }
    }
  }
]
CONFEOF

echo "[5/6] Autostart (XDG)..."
mkdir -p "$BIN_DIR" "$AUTOSTART_DIR"

cat > "$BIN_DIR/fix-headphone-audio.sh" << 'SCRIPTEOF'
#!/bin/bash
for i in $(seq 1 10); do
  if pactl info &>/dev/null; then break; fi
  sleep 1
done
CARD="alsa_card.pci-0000_00_1f.3-platform-skl_hda_dsp_generic"
SINK="alsa_output.pci-0000_00_1f.3-platform-skl_hda_dsp_generic.pro-output-0"
pactl set-card-profile "$CARD" "pro-audio" 2>/dev/null
pactl set-default-sink "$SINK" 2>/dev/null
amixer -c 0 sset 'Auto-Mute Mode' Enabled 2>/dev/null
STATE="$HOME/.cache/audio-state"
if [ -f "$STATE" ] && [ "$(cat "$STATE")" = "speaker" ]; then
  amixer -c 0 sset Headphone mute >/dev/null 2>&1
  amixer -c 0 sset Speaker unmute >/dev/null 2>&1
  amixer -c 0 sset Speaker 66% >/dev/null 2>&1
else
  amixer -c 0 sset Speaker mute >/dev/null 2>&1
  amixer -c 0 sset Headphone unmute >/dev/null 2>&1
  amixer -c 0 sset Headphone 75% >/dev/null 2>&1
  echo "headphone" > "$STATE"
fi
SCRIPTEOF
chmod +x "$BIN_DIR/fix-headphone-audio.sh"

cat > "$AUTOSTART_DIR/fix-headphone-audio.desktop" << 'DESKTOPEOF'
[Desktop Entry]
Type=Application
Name=Fix Headphone Audio
Exec=/home/tu_usuario/.local/bin/fix-headphone-audio.sh
X-GNOME-Autostart-enabled=true
DESKTOPEOF
sed -i "s|/home/tu_usuario|$HOME|g" "$AUTOSTART_DIR/fix-headphone-audio.desktop"

echo "[6/6] Toggle manual..."
cat > "$BIN_DIR/audio-toggle.sh" << 'TOGGLEEOF'
#!/bin/bash
STATE_FILE="$HOME/.cache/audio-state"
if amixer -c 0 sget Headphone 2>/dev/null | grep -q '\[on\]'; then
  amixer -c 0 sset Headphone mute >/dev/null 2>&1
  amixer -c 0 sset Speaker unmute >/dev/null 2>&1
  amixer -c 0 sset Speaker 66% >/dev/null 2>&1
  echo "speaker" > "$STATE_FILE"
else
  amixer -c 0 sset Speaker mute >/dev/null 2>&1
  amixer -c 0 sset Headphone unmute >/dev/null 2>&1
  amixer -c 0 sset Headphone 75% >/dev/null 2>&1
  echo "headphone" > "$STATE_FILE"
fi
DISPLAY=${DISPLAY:-:0} notify-send -t 1200 -h int:transient:1 \
  "Audio: $(cat "$STATE_FILE")" \
  "$(amixer -c 0 sget Headphone | grep -q '\[on\]' && echo 'Headphones ON | Speaker OFF' || echo 'Headphones OFF | Speaker ON')" \
  2>/dev/null || true
TOGGLEEOF
chmod +x "$BIN_DIR/audio-toggle.sh"

# Aplicar perfil y reiniciar servicios
pactl set-card-profile "$CARD" "pro-audio" 2>/dev/null || true
pactl set-default-sink "$SINK" 2>/dev/null || true

if command -v sv &>/dev/null; then
  sudo sv restart pipewire wireplumber 2>/dev/null || true
fi

echo ""
echo "☑️  Listo."
echo "   Toggle: /home/$USER/.local/bin/audio-toggle.sh (ruta absoluta)"
