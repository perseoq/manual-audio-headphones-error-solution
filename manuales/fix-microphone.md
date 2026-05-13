# Fedora — Micrófono no funciona con perfil pro-audio

## Problema

Tras aplicar el perfil `pro-audio` con WirePlumber (para solucionar la
detección de headphones), el micrófono interno dejó de funcionar.

**Causa raíz:**
El perfil `pro-audio` expone los canales PCM de captura (DMIC) en PipeWire,
pero el control simple **`Capture` de ALSA** queda muteado (`[off]`) a nivel
hardware, y el `Mic Boost` está en 0. El comando `amixer sset 'Capture'
unmute` no funciona (da `Invalid command!`) — hay que usar el `,0` y la
palabra clave `cap`.

## Síntomas

- Las fuentes de entrada aparecen en PipeWire (`pro-input-0`, `pro-input-6`,
  `pro-input-7`)
- El volumen en `pavucontrol` está al 100% y no está muteado
- Pero no se captura audio (el medidor de nivel no se mueve)
- `amixer -c 0 sget 'Capture',0` muestra `[off]`

## Solución

Agregar comandos de activación del micrófono dentro de los scripts existentes
(`fix-headphone-audio.sh` y `audio-toggle.sh`).

### 1. Verificar el estado

```bash
amixer -c 0 sget 'Capture',0
```

Debe mostrar `[off]`:
```
Front Left: Capture 38 [60%] [11.25dB] [off]
Front Right: Capture 38 [60%] [11.25dB] [off]
```

### 2. Activar el micrófono manualmente

```bash
amixer -c 0 sset 'Capture',0 cap
amixer -c 0 sset 'Capture',0 60%
amixer -c 0 sset 'Mic Boost' 2
```

Verificar que ahora capture:

```bash
arecord -d 3 -f S16_LE -r 48000 /tmp/test-mic.wav && aplay /tmp/test-mic.wav
```

### 3. Modificar `~/.local/bin/fix-headphone-audio.sh`

Agregar **después de** `pactl set-default-sink`:

```bash
pactl set-default-source "alsa_input.pci-0000_00_1f.3-platform-skl_hda_dsp_generic.pro-input-6"
amixer -c 0 sset 'Capture',0 cap
amixer -c 0 sset 'Capture',0 60%
amixer -c 0 sset 'Mic Boost' 2
```

### 4. Modificar `~/.local/bin/audio-toggle.sh`

Agregar **después de** `STATE_FILE=...` (antes del `if`):

```bash
amixer -c 0 sset 'Capture',0 cap
amixer -c 0 sset 'Capture',0 60%
amixer -c 0 sset 'Mic Boost' 2
```

### 5. Reiniciar el servicio systemd

```bash
systemctl --user daemon-reload
systemctl --user restart fix-headphone-audio.service
```

### 6. (Opcional) Guardar estado ALSA

```bash
sudo alsactl store
```

## Verificación completa

```bash
# Capture debe mostrar [on]
amixer -c 0 sget 'Capture',0 | grep '\[on\]'

# Dmic0 debe mostrar [on]
amixer -c 0 sget 'Dmic0',0 | grep '\[on\]'

# Mic Boost debe mostrar 2
amixer -c 0 sget 'Mic Boost',0 | grep '2'

# Fuente por defecto en PipeWire
pactl get-default-source

# Probar grabación
arecord -d 3 -f S16_LE -r 48000 /tmp/test-final.wav && aplay /tmp/test-final.wav

# Perfil activo debe ser pro-audio
pactl list cards | grep "Perfil Activo"
```

## Toggle rápido del micrófono (Super+M)

Script para silenciar/activar el micrófono con una tecla.

### Crear `~/.local/bin/mic-toggle.sh`

```bash
cat > ~/.local/bin/mic-toggle.sh << 'SCRIPT'
#!/bin/bash
if amixer -c 0 sget 'Capture',0 2>/dev/null | grep -q '\[on\]'; then
  amixer -c 0 sset 'Capture',0 nocap 2>/dev/null
  echo "off" > "$HOME/.cache/mic-state"
  STATUS="OFF"
  ICON="microphone-sensitivity-muted"
else
  amixer -c 0 sset 'Capture',0 cap 2>/dev/null
  amixer -c 0 sset 'Capture',0 60% 2>/dev/null
  amixer -c 0 sset 'Mic Boost' 2 2>/dev/null
  echo "on" > "$HOME/.cache/mic-state"
  STATUS="ON"
  ICON="microphone-sensitivity-high"
fi
DISPLAY=${DISPLAY:-:0} notify-send -t 1200 -h int:transient:1 \
  "Micr\u00f3fono: $STATUS" \
  "$(amixer -c 0 sget 'Capture',0 | grep -q '\[on\]' && echo 'Mic activado' || echo 'Mic silenciado')" \
  2>/dev/null || true
SCRIPT
chmod +x ~/.local/bin/mic-toggle.sh
```

### Atajo de teclado Super+M

```bash
gsettings set org.gnome.settings-daemon.plugins.media-keys custom-keybindings "['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/']"
gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/ name 'Toggle Mic'
gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/ command '/home/roy/.local/bin/mic-toggle.sh'
gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/ binding '<Super>m'
```

O desde la interfaz:

| Campo | Valor |
|-------|-------|
| Nombre | Toggle Mic |
| Comando | `/home/roy/.local/bin/mic-toggle.sh` |
| Tecla | `Super+M` |

## Notas

- Se usa `amixer -c 0 sset 'Capture',0 cap` en lugar de `unmute` porque
  bajo el perfil `pro-audio` el simple control `Capture` solo responde a
  la palabra clave `cap` (capture switch).
- Los comandos de micrófono se ejecutan **siempre**, tanto en modo headphone
  como en modo speaker. No afectan la lógica de salida existente.
- La fuente por defecto se fija a `pro-input-6` (DMIC del hardware, device 6).
  Si se usa un micrófono externo por jack combinado, cambiar a `pro-input-0`.
- `Mic Boost` admite valores 0-3; 2 (67%) es un nivel balanceado.
