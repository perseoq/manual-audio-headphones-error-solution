# Fedora — Headphones no detectados (Intel HDA/SOF)

## Problema
Audio Intel Tiger Lake/Alder Lake con SOF + Realtek ALC236.
El jack físico no se detecta por limitación del hardware.
`Auto-Mute Mode` deshabilitado, perfil UCM Headphones no disponible.

## Solución: perfil pro-audio + ALSA manual

### 1. Activar Auto-Mute Mode y Headphone

```bash
amixer -c 0 sset 'Auto-Mute Mode' Enabled
amixer -c 0 sset Headphone unmute
amixer -c 0 sset Headphone 75%
amixer -c 0 sset Speaker mute
```

### 2. Persistir estado ALSA

```bash
sudo alsactl store
```

### 3. WirePlumber — perfil pro-audio por defecto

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

### 4. Servicio systemd user

Crear `~/.local/bin/fix-headphone-audio.sh`:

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

Activar:

```bash
chmod +x ~/.local/bin/fix-headphone-audio.sh
systemctl --user daemon-reload
systemctl --user enable --now fix-headphone-audio.service
```

### 5. Toggle manual

Este hardware no detecta el jack. Crear `~/.local/bin/audio-toggle.sh`:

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

```bash
chmod +x ~/.local/bin/audio-toggle.sh
```

Atajo de teclado (GNOME → Teclado → Atajos → +):

| Campo | Valor |
|-------|-------|
| Nombre | Toggle Audio |
| Comando | `/home/tu_usuario/.local/bin/audio-toggle.sh` |
| Tecla | `Super+H` |

## Verificación

```bash
pactl list cards | grep "Perfil Activo"   # → pro-audio
amixer -c 0 sget Headphone                 # → [on]
amixer -c 0 sget Speaker                   # → [off]
```

## Notas
- Se usa perfil `pro-audio` porque el perfil UCM Headphones nunca está disponible (no detecta jack)
- `Auto-Mute Mode` ayuda a silenciar altavoces a nivel hardware
- El estado se guarda en `~/.cache/audio-state` y se restaura al iniciar sesión
- Usar SIEMPRE la ruta absoluta en los atajos de teclado (`/home/...` no `~/`)
