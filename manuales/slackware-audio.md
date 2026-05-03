# Slackware — Headphones no detectados (Intel HDA/SOF)

## Problema
Audio Intel Tiger Lake con SOF + Realtek ALC236.
El jack físico no se detecta. `Auto-Mute Mode` deshabilitado.

## Solución (ALSA-only, sin PulseAudio/PipeWire)

### 1. Verificar alsa-utils

```bash
slackpkg install alsa-utils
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

### 4. Cargar ALSA al inicio

```bash
chmod +x /etc/rc.d/rc.alsa
sh /etc/rc.d/rc.alsa start
```

### 5. Toggle manual (PipeWire opcional)

Si instalaste PipeWire desde SlackBuilds, crear `~/.local/bin/audio-toggle.sh` (ejecutable):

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
```

Atajo de teclado: `Super+H` → `/home/tu_usuario/.local/bin/audio-toggle.sh`

## Verificación

```bash
amixer -c 0 sget 'Auto-Mute Mode'  # → Enabled
amixer -c 0 sget Headphone          # → [on]
amixer -c 0 sget Speaker            # → [off]
```

## Notas
- Slackware usa ALSA puro — el `Auto-Mute Mode` es la solución completa
- Con ALSA puro el toggle se puede ejecutar desde cualquier terminal, sin PipeWire
- Para autostart, agregar `audio-toggle.sh` a `~/.xinitrc` o al WM
- El estado ALSA se restaura automáticamente por `/etc/rc.d/rc.alsa`
