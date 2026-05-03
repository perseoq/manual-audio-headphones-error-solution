# Gentoo — Headphones no detectados (Intel HDA/SOF)

## Problema
Audio Intel Tiger Lake con SOF + Realtek ALC236.
El jack físico no se detecta. `Auto-Mute Mode` deshabilitado.

## Solución: perfil pro-audio + ALSA manual

### 1. Paquetes

```bash
echo "media-libs/alsa-lib alsa" >> /etc/portage/package.use/alsa
emerge --ask media-sound/alsa-utils
echo "media-video/pipewire wireplumber" >> /etc/portage/package.use/pipewire
emerge --ask media-video/pipewire media-video/wireplumber
```

### 2. Activar Auto-Mute Mode y Headphone

```bash
amixer -c 0 sset 'Auto-Mute Mode' Enabled
amixer -c 0 sset Headphone unmute
amixer -c 0 sset Headphone 75%
amixer -c 0 sset Speaker mute
```

### 3. Persistir estado ALSA

```bash
sudo alsactl store
```

ALSA al inicio:

```bash
# systemd
sudo systemctl enable alsa-restore

# OpenRC
rc-update add alsasound default
sudo rc-service alsasound save
```

### 4. WirePlumber — perfil pro-audio

Crear `~/.config/wireplumber/wireplumber.conf.d/50-pro-audio-default.conf`:

```ini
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
```

Reiniciar:

```bash
# systemd
systemctl --user restart wireplumber pipewire

# OpenRC
rc-service pipewire restart
```

### 5. Auto-inicio

#### systemd

Crear `~/.config/systemd/user/fix-headphone-audio.service`:

```ini
[Unit]
Description=Fijar audio Headphones
After=pipewire.service wireplumber.service
BindsTo=pipewire.service

[Service]
Type=oneshot
ExecStart=%h/.local/bin/fix-headphone-audio.sh
RemainAfterExit=yes

[Install]
WantedBy=pipewire.service
```

```bash
systemctl --user enable --now fix-headphone-audio.service
```

#### OpenRC

Crear `~/.local/bin/fix-headphone-audio.sh` (ejecutable):

```bash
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
```

Crear `~/.config/autostart/fix-headphone-audio.desktop`:

```ini
[Desktop Entry]
Type=Application
Name=Fix Headphone Audio
Exec=/home/tu_usuario/.local/bin/fix-headphone-audio.sh
X-GNOME-Autostart-enabled=true
```

### 6. Toggle manual

Crear `~/.local/bin/audio-toggle.sh` (ejecutable):

```bash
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
```

Atajo de teclado: `Super+H` → `/home/tu_usuario/.local/bin/audio-toggle.sh`

## Verificación

```bash
pactl list cards | grep "Perfil Activo"   # → pro-audio
amixer -c 0 sget Headphone                 # → [on]
amixer -c 0 sget Speaker                   # → [off]
```

## Notas
- Gentoo: systemd o OpenRC; elegí el que uses
- Usar ruta absoluta en atajos de teclado (`/home/...`)
- OpenRC: `~/.config/autostart/` para scripts de inicio de sesión
