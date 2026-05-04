# Ubuntu — Headphones no detectados (Intel HDA/SOF)

## Problema
Audio Intel Tiger Lake/Alder Lake con SOF + Realtek ALC236.
El jack físico no se detecta por limitación del hardware.
`Auto-Mute Mode` deshabilitado, perfil UCM Headphones no disponible.
El toggle entre headphones y altavoces no funciona porque `Auto-Mute Mode`
queda siempre `Enabled` y silencia los altavoces a nivel hardware.

## Solución: perfil pro-audio + ALSA manual + toggle con Auto-Mute

### 1. Instalar dependencias

```bash
sudo apt install pipewire-pulse wireplumber pulseaudio-utils alsa-utils
```

> En Ubuntu 22.04 LTS (PipeWire no viene por defecto):
> ```bash
> sudo apt install pipewire pipewire-pulse wireplumber pulseaudio-utils alsa-utils
> systemctl --user --now enable pipewire pipewire-pulse wireplumber
> ```

### 2. WirePlumber — perfil pro-audio por defecto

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

Reiniciar WirePlumber:

```bash
systemctl --user restart wireplumber
```

### 3. Crear scripts

#### `~/.local/bin/fix-headphone-audio.sh`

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
STATE="$HOME/.cache/audio-state"
if [ -f "$STATE" ] && [ "$(cat "$STATE")" = "speaker" ]; then
  amixer -c 0 sset Headphone mute >/dev/null 2>&1
  amixer -c 0 sset Speaker unmute >/dev/null 2>&1
  amixer -c 0 sset Speaker 66% >/dev/null 2>&1
  amixer -c 0 sset 'Auto-Mute Mode' Disabled >/dev/null 2>&1
else
  amixer -c 0 sset Speaker mute >/dev/null 2>&1
  amixer -c 0 sset Headphone unmute >/dev/null 2>&1
  amixer -c 0 sset Headphone 75% >/dev/null 2>&1
  amixer -c 0 sset 'Auto-Mute Mode' Enabled >/dev/null 2>&1
  echo "headphone" > "$STATE"
fi
```

#### `~/.local/bin/audio-toggle.sh`

```bash
#!/bin/bash
STATE_FILE="$HOME/.cache/audio-state"
if amixer -c 0 sget Headphone 2>/dev/null | grep -q '\[on\]'; then
  amixer -c 0 sset Headphone mute >/dev/null 2>&1
  amixer -c 0 sset Speaker unmute >/dev/null 2>&1
  amixer -c 0 sset Speaker 66% >/dev/null 2>&1
  amixer -c 0 sset 'Auto-Mute Mode' Disabled >/dev/null 2>&1
  echo "speaker" > "$STATE_FILE"
else
  amixer -c 0 sset Speaker mute >/dev/null 2>&1
  amixer -c 0 sset Headphone unmute >/dev/null 2>&1
  amixer -c 0 sset Headphone 75% >/dev/null 2>&1
  amixer -c 0 sset 'Auto-Mute Mode' Enabled >/dev/null 2>&1
  echo "headphone" > "$STATE_FILE"
fi
DISPLAY=${DISPLAY:-:0} notify-send -t 1200 -h int:transient:1 \
  "Audio: $(cat "$STATE_FILE")" \
  "$(amixer -c 0 sget Headphone | grep -q '\[on\]' && echo 'Headphones ON | Speaker OFF' || echo 'Headphones OFF | Speaker ON')" \
  2>/dev/null || true
```

Hacer ejecutables:

```bash
chmod +x ~/.local/bin/fix-headphone-audio.sh ~/.local/bin/audio-toggle.sh
```

### 4. Servicio systemd user (inicio automático)

Crear `~/.config/systemd/user/fix-headphone-audio.service`:

```ini
[Unit]
Description=Fijar audio Headphones/Speakers al iniciar sesión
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
systemctl --user daemon-reload
systemctl --user enable --now fix-headphone-audio.service
```

### 5. Atajo de teclado Super+H

GNOME → Teclado → Atajos → + (o por terminal):

```bash
gsettings set org.gnome.settings-daemon.plugins.media-keys custom-keybindings "['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/']"
gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/ name 'Toggle Audio'
gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/ command '/home/tu_usuario/.local/bin/audio-toggle.sh'
gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/ binding '<Super>h'
```

O desde la interfaz:

| Campo | Valor |
|-------|-------|
| Nombre | Toggle Audio |
| Comando | `/home/tu_usuario/.local/bin/audio-toggle.sh` |
| Tecla | `Super+H` |

### 6. Persistir estado ALSA (opcional)

```bash
sudo alsactl store
```

## Verificación

```bash
# Perfil activo debe ser pro-audio
pactl list cards | grep "Perfil Activo"

# Estado actual
cat ~/.cache/audio-state

# Probar toggle
bash ~/.local/bin/audio-toggle.sh
```

## Estados esperados

| Modo | Headphone | Speaker | Auto-Mute Mode |
|------|-----------|---------|----------------|
| Headphones | ON (75%) | OFF | Enabled |
| Speakers | OFF | ON (66%) | Disabled |

## Diagnóstico y corrección

### ¿Por qué no funcionaba el toggle anterior?

El manual original tenía dos problemas:

1. **`audio-toggle.sh` sin permisos de ejecución**
   - El archivo se creaba pero faltaba `chmod +x`, por lo que Super+H
     ejecutaba un script que no tenía bit de ejecutable → no pasaba nada.

2. **`Auto-Mute Mode` no se manejaba en el toggle**
   - El script de inicio (`fix-headphone-audio.sh`) siempre ejecutaba
     `amixer sset 'Auto-Mute Mode' Enabled` **antes** de leer el estado
     guardado. Cuando el estado era "speaker", seteaba Auto-Mute a Enabled
     y después intentaba unmutear los altavoces — pero Auto-Mute Enabled
     los mantenía silenciados a nivel hardware (codec), sin importar lo
     que dijera el control `Speaker` de amixer.
   - El toggle (`audio-toggle.sh`) solo mutearía Headphone y unmutearía
     Speaker, pero nunca tocaba `Auto-Mute Mode`. Al cambiarlo a `Disabled`,
     el codec deja de forzar el silencio en los altavoces.

### ¿Qué se cambió?

- Se agregó `chmod +x` a ambos scripts
- En `fix-headphone-audio.sh`: se movió `Auto-Mute Mode` **dentro** del
  if/else, para que coincida con el estado guardado
- En `audio-toggle.sh`: se agregó `Auto-Mute Mode Disabled` al cambiar
  a speakers, y `Auto-Mute Mode Enabled` al cambiar a headphones

## Notas
- Se usa perfil `pro-audio` porque el perfil UCM Headphones nunca está disponible (no detecta jack)
- `Auto-Mute Mode` debe estar `Enabled` para headphones y `Disabled` para speakers,
  de lo contrario el hardware silencia los altavoces aunque amixer diga "unmute"
- El estado se guarda en `~/.cache/audio-state` y se restaura al iniciar sesión
- Usar SIEMPRE la ruta absoluta en los atajos de teclado (`/home/tu_usuario/...` no `~/`)
- Verificar que los scripts tengan permisos `+x`
- Si los altavoces siguen sin sonido incluso con Auto-Mute Disabled, el sink de PipeWire
  (`pro-output-0`) podría estar enrutado solo a headphones; en ese caso cambiar el sink
  a `pro-output-31` para el modo speakers
- Ubuntu 22.04 LTS usa PulseAudio por defecto; instalar PipeWire manualmente (ver paso 1)
- Ubuntu 22.10+ ya incluye PipeWire/WirePlumber por defecto
