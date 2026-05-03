# Manual de solución: Headphones no detectados en Intel HDA/SOF

## Problema
Audio Intel Tiger Lake/Alder Lake con controladora SOF (Sound Open Firmware)
y códec Realtek ALC236. El jack físico de headphones no se detecta
(`Headphone Jack = off` siempre). Causas posibles:
- GPIO de detección no configurado en BIOS/firmware
- SOF DSP no reporta correctamente el pin sense
- Problema de hardware en el conector

## Síntomas
- Al conectar headphones, el audio sigue saliendo por altavoces
- El perfil `HiFi (Headphones)` aparece como "no disponible"
- WirePlumber bloquea conexiones a sinks con ruta no disponible
- `Auto-Mute Mode` del códec está deshabilitado

## Solución general (independiente de distro)
En vez de confiar en la detección del jack, se fuerza:

1. **Perfil `pro-audio`** — expone PCMs directamente sin verificación de disponibilidad
2. **ALSA mixer manual** — Headphone ON, Speaker OFF, Auto-Mute Enabled
3. **Persistencia** — alsactl store + WirePlumber config + autostart

## Archivos generados (propios del sistema)

| Archivo | Propósito |
|---------|-----------|
| `~/.config/wireplumber/wireplumber.conf.d/50-pro-audio-default.conf` | Forzar perfil pro-audio en WirePlumber |
| `~/.local/bin/fix-headphone-audio.sh` | Script de inicio (aplica ALSA + perfil) |
| `~/.local/bin/audio-toggle.sh` | Script toggle manual Headphones ↔ Altavoces |
| `~/.cache/audio-state` | Último estado conocido (headphone/speaker) |
| `/var/lib/alsa/asound.state` | Estado ALSA persistido (via alsactl) |

### systemd
| Archivo | Propósito |
|---------|-----------|
| `~/.config/systemd/user/fix-headphone-audio.service` | Servicio systemd user (inicia con pipewire) |

### OpenRC
| Archivo | Propósito |
|---------|-----------|
| `~/.config/autostart/fix-headphone-audio.desktop` | XDG autostart (inicia al iniciar sesión) |
| `/etc/init.d/alsasound` (default runlevel) | Restaura ALSA al arrancar |

## Manuales
| Archivo | Init | Audio |
|---------|------|-------|
| `manuales/fedora-audio.md` | systemd | PipeWire/WirePlumber |
| `manuales/rockylinux-audio.md` | systemd | PipeWire/PulseAudio |
| `manuales/ubuntu-audio.md` | systemd | PipeWire/PulseAudio |
| `manuales/debian-audio.md` | systemd | PipeWire/PulseAudio |
| `manuales/archlinux-audio.md` | systemd/OpenRC | PipeWire |
| `manuales/gentoo-audio.md` | systemd/OpenRC | PipeWire |
| `manuales/slackware-audio.md` | rc.d | ALSA-only |
| `manuales/void-audio.md` | runit | PipeWire |

## Scripts
| Script | Init | Uso |
|--------|------|-----|
| `scripts/fedora-audio.sh` | systemd | `bash fedora-audio.sh` |
| `scripts/rockylinux-audio.sh` | systemd | `bash rockylinux-audio.sh` |
| `scripts/ubuntu-audio.sh` | systemd | `bash ubuntu-audio.sh` |
| `scripts/debian-audio.sh` | systemd | `bash debian-audio.sh` |
| `scripts/archlinux-audio.sh` | systemd | `bash archlinux-audio.sh` |
| `scripts/arch-openrc-headphones.sh` | OpenRC | `bash arch-openrc-headphones.sh` |
| `scripts/gentoo-audio.sh` | systemd/OpenRC | `bash gentoo-audio.sh` |
| `scripts/gentoo-openrc-headphones.sh` | OpenRC | `bash gentoo-openrc-headphones.sh` |
| `scripts/slackware-audio.sh` | rc.d | `bash slackware-audio.sh` |
| `scripts/void-audio.sh` | runit | `bash void-audio.sh` |

## Uso del toggle manual
Este hardware **no detecta el jack automáticamente**. Usa:

```bash
/home/tu_usuario/.local/bin/audio-toggle.sh
```

Configura un atajo de teclado (Super+H):

| Campo | Valor |
|-------|-------|
| Comando | `/home/tu_usuario/.local/bin/audio-toggle.sh` |

⚠️ **Usar SIEMPRE la ruta absoluta** (`/home/...`). GNOME/KDE/Xfce no expanden `~` ni `$HOME` en atajos de teclado.
