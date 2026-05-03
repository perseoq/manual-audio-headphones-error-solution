#!/bin/bash
# Slackware (rc.d) — Headphones en Intel HDA/SOF (ALSA-only)
set -e

BIN_DIR="$HOME/.local/bin"

echo "[1/4] Verificando alsa-utils..."
if ! command -v amixer &>/dev/null; then
  echo "  alsa-utils no encontrado. Instala desde slackpkg o http://www.alsa-project.org"
  exit 1
fi

echo "[2/4] Configurando ALSA..."
amixer -c 0 sset 'Auto-Mute Mode' Enabled
amixer -c 0 sset Headphone unmute
amixer -c 0 sset Headphone 75%
amixer -c 0 sset Speaker mute

echo "[3/4] Persistiendo ALSA..."
sudo alsactl store

if [ -f /etc/rc.d/rc.alsa ]; then
  [ ! -x /etc/rc.d/rc.alsa ] && sudo chmod +x /etc/rc.d/rc.alsa
  echo "  rc.alsa configurado para restaurar ALSA al inicio."
fi

echo "[4/4] Toggle manual..."
mkdir -p "$BIN_DIR"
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
TOGGLEEOF
chmod +x "$BIN_DIR/audio-toggle.sh"

echo ""
echo "☑️  Listo."
echo "   Toggle: /home/$USER/.local/bin/audio-toggle.sh"
echo ""
echo "Nota: Slackware usa ALSA puro. No se necesita PipeWire/PulseAudio."
echo "Agrega el toggle a ~/.xinitrc para autostart."
