#!/bin/bash
# Arch Linux (OpenRC) — Headphones en Intel HDA/SOF con pro-audio
# Ejecutar con: bash arch-openrc-headphones.sh
set -e

CARD="alsa_card.pci-0000_00_1f.3-platform-skl_hda_dsp_generic"
SINK="alsa_output.pci-0000_00_1f.3-platform-skl_hda_dsp_generic.pro-output-0"
CONF_DIR="$HOME/.config/wireplumber/wireplumber.conf.d"
BIN_DIR="$HOME/.local/bin"
AUTOSTART_DIR="$HOME/.config/autostart"
USER=$(whoami)

echo "[1/6] Instalando paquetes..."
sudo pacman -S --noconfirm alsa-utils pipewire wireplumber evtest 2>/dev/null || true

echo "[2/6] Configurando ALSA..."
amixer -c 0 sset 'Auto-Mute Mode' Enabled
amixer -c 0 sset Headphone unmute
amixer -c 0 sset Headphone 75%
amixer -c 0 sset Speaker mute
sudo alsactl store
echo "  -> ALSA persistido via alsactl store"

echo "[3/6] WirePlumber (perfil pro-audio)..."
mkdir -p "$CONF_DIR"
cat > "$CONF_DIR/50-pro-audio-default.conf" << 'CONFEOF'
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

# Aplicar ahora
pactl set-card-profile "$CARD" "pro-audio" 2>/dev/null || true
pactl set-default-sink "$SINK" 2>/dev/null || true

echo "[4/6] Script de inicio (autostart)..."
mkdir -p "$BIN_DIR" "$AUTOSTART_DIR"

cat > "$BIN_DIR/fix-headphone-audio.sh" << SCRIPTEOF
#!/bin/bash
for i in \$(seq 1 10); do
  if pactl info &>/dev/null; then break; fi
  sleep 1
done
pactl set-card-profile "$CARD" "pro-audio" 2>/dev/null
pactl set-default-sink "$SINK" 2>/dev/null
amixer -c 0 sset 'Auto-Mute Mode' Enabled 2>/dev/null
STATE="\$HOME/.cache/audio-state"
if [ -f "\$STATE" ] && [ "\$(cat "\$STATE")" = "speaker" ]; then
  amixer -c 0 sset Headphone mute >/dev/null 2>&1
  amixer -c 0 sset Speaker unmute >/dev/null 2>&1
  amixer -c 0 sset Speaker 66% >/dev/null 2>&1
else
  amixer -c 0 sset Speaker mute >/dev/null 2>&1
  amixer -c 0 sset Headphone unmute >/dev/null 2>&1
  amixer -c 0 sset Headphone 75% >/dev/null 2>&1
  echo "headphone" > "\$STATE"
fi
SCRIPTEOF
chmod +x "$BIN_DIR/fix-headphone-audio.sh"

cat > "$AUTOSTART_DIR/fix-headphone-audio.desktop" << DESKTOPeof
[Desktop Entry]
Type=Application
Name=Fix Headphone Audio
Exec=$BIN_DIR/fix-headphone-audio.sh
X-GNOME-Autostart-enabled=true
X-KDE-autostart-after=pipewire
DESKTOPeof

echo "[5/6] Script toggle manual..."
cat > "$BIN_DIR/audio-toggle.sh" << TOGGLEEOF
#!/bin/bash
STATE_FILE="\$HOME/.cache/audio-state"
if amixer -c 0 sget Headphone 2>/dev/null | grep -q "\[on\]"; then
  echo "→ Altavoces"
  amixer -c 0 sset Headphone mute >/dev/null 2>&1
  amixer -c 0 sset Speaker unmute >/dev/null 2>&1
  amixer -c 0 sset Speaker 66% >/dev/null 2>&1
  echo "speaker" > "\$STATE_FILE"
  notify-send -t 1500 "Altavoces" "Headphones OFF | Speaker ON" 2>/dev/null || true
else
  echo "→ Headphones"
  amixer -c 0 sset Speaker mute >/dev/null 2>&1
  amixer -c 0 sset Headphone unmute >/dev/null 2>&1
  amixer -c 0 sset Headphone 75% >/dev/null 2>&1
  echo "headphone" > "\$STATE_FILE"
  notify-send -t 1500 "Headphones" "Headphones ON | Speaker OFF" 2>/dev/null || true
fi
TOGGLEEOF
chmod +x "$BIN_DIR/audio-toggle.sh"

echo "[6/6] ALSA en OpenRC..."
if command -v rc-update &>/dev/null; then
  sudo rc-update add alsasound default 2>/dev/null || true
  echo "  -> alsasound agregado a default runlevel"
fi

echo ""
echo "=== VERIFICACIÓN ==="
echo "Perfil: $(pactl list cards 2>/dev/null | grep 'Perfil Activo' | awk '{print $3}')"
echo ""
echo "☑️  Listo."
echo ""
echo "📌 Arch con OpenRC — Para cambiar entre headphones/altavoces:"
echo ""
echo "   ~/.local/bin/audio-toggle.sh"
echo ""
echo "   Atajo de teclado (GNOME/KDE/Xfce):"
echo "   Comando: $BIN_DIR/audio-toggle.sh  |  Tecla: Super+H"
echo ""
echo "   El script fix-headphone-audio.sh se ejecuta al iniciar sesión"
echo "   via XDG autostart (~/.config/autostart/)."
