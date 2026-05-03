# Arreglo de audio "Dummy Output" en Fedora 43 (Intel Tiger Lake + ES8336)

## Síntoma

Al iniciar sesión en GNOME (u otros escritorios), el sistema no reconoce la tarjeta de sonido integrada. En la configuración de sonido aparece **"Dummy Output"** y no hay dispositivos de audio reales.

## Causa

El kernel usa el driver **SOF** (Sound Open Firmware) para el controlador de audio Intel Tiger Lake (`8086:a0c8`). En algunas laptops HP con códec ES8336, el firmware SOF no logra inicializar correctamente el DSP. La tarjeta nunca se registra en ALSA, por lo que PipeWire solo crea un sink "Dummy Output" como fallback.

**Indicios del problema:**
- `cat /proc/asound/cards` → `--- no soundcards ---`
- `aplay -l` → `no soundcards found...`
- `wpctl status` → sin dispositivos de audio (solo `Dummy Output`)
- `journalctl -b 0 | grep sof` → el driver SOF se detiene después de `use msi interrupt mode`, sin mensajes de carga de firmware

## Solución

Forzar el uso del driver **HDA legacy** en lugar de SOF mediante un parámetro del kernel.

### Paso 1: Editar `/etc/default/grub`

```bash
sudo nano /etc/default/grub
```

### Paso 2: Agregar el parámetro `snd-intel-dspcfg.dsp_driver=1`

Busca la línea que comienza con `GRUB_CMDLINE_LINUX="...` y agrega el parámetro **al final, antes de la comilla de cierre**:

```
GRUB_CMDLINE_LINUX="... rhgb quiet snd-intel-dspcfg.dsp_driver=1"
```

El parámetro `snd-intel-dspcfg.dsp_driver` acepta estos valores:
| Valor | Comportamiento |
|-------|---------------|
| `0`   | Auto-detección (default, falla en este hardware) |
| `1`   | **Forzar HDA legacy** (solución recomendada) |
| `2`   | Forzar SOF |
| `3`   | Intentar SOF; si falla, usar HDA legacy |

### Paso 3: Actualizar GRUB

```bash
sudo grub2-mkconfig -o /boot/grub2/grub.cfg
```

### Paso 4: Reiniciar

```bash
sudo reboot
```

## Diagnóstico (para verificar si funciona)

Después del reinicio, ejecuta:

```bash
# Verificar tarjetas ALSA detectadas
cat /proc/asound/cards

# Verificar dispositivos de reproducción
aplay -l

# Verificar sinks disponibles en PipeWire
wpctl status
```

Deberías ver tu tarjeta de sonido listada (ej: `HDA Intel PCH` o similar).

## Si la solución anterior no funciona

### Alternativa 1: Probar `dsp_driver=3`

```bash
sudo nano /etc/default/grub
```

Cambia `snd-intel-dspcfg.dsp_driver=1` por `snd-intel-dspcfg.dsp_driver=3`, actualiza GRUB y reinicia.

### Alternativa 2: Bootear con kernel anterior

Si el problema comenzó después de una actualización del kernel:

1. Mantén presionada la tecla **Shift** (o **Esc**) durante el arranque para abrir el menú de GRUB.
2. Selecciona **"Advanced options for Fedora"**.
3. Elige un kernel anterior (ej: `6.19.11-200.fc43.x86_64`) y arranca con él.

Si funciona con el kernel anterior, puedes excluir el kernel nuevo temporalmente:

```bash
sudo dnf remove kernel-6.19.14-200.fc43.x86_64
```

O reportar el bug en la lista de correo de Fedora / kernel.org.

### Alternativa 3: Verificar BIOS

1. Reinicia y presiona **F10** (o la tecla que corresponda a tu HP) para entrar a la BIOS.
2. Ve a **Advanced** → **Built-in Device Options**.
3. Asegúrate de que **Audio** esté **Enabled**.

## Archivos relevantes

- Firmware SOF: `/usr/lib/firmware/intel/sof/`
- Topologías SOF: `/usr/lib/firmware/intel/sof-tplg/`
- Parámetros del módulo: `/sys/module/snd_intel_dspcfg/parameters/dsp_driver`
- Configuración del kernel: `/etc/default/grub`
- Configuración de GRUB generada: `/boot/grub2/grub.cfg`
