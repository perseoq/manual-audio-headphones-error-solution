#!/bin/bash
set -euo pipefail

# Fix "Dummy Output" en Fedora 43 - Intel Tiger Lake + ES8336
# Agrega snd-intel-dspcfg.dsp_driver=1 al kernel cmdline

GRUB_FILE="/etc/default/grub"
PARAM="snd-intel-dspcfg.dsp_driver=1"

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: Este script debe ejecutarse como root." >&2
  echo "Uso: sudo $0" >&2
  exit 1
fi

if [ ! -f "$GRUB_FILE" ]; then
  echo "ERROR: No se encuentra $GRUB_FILE" >&2
  exit 1
fi

if grep -q "$PARAM" "$GRUB_FILE"; then
  echo "El parámetro $PARAM ya está presente en $GRUB_FILE."
  echo "Nada que hacer."
  exit 0
fi

echo "Modificando $GRUB_FILE..."
sed -i "s/^GRUB_CMDLINE_LINUX=\"\(.*\)\"/GRUB_CMDLINE_LINUX=\"\1 $PARAM\"/" "$GRUB_FILE"

echo "Actualizando configuración de GRUB..."
if command -v grub2-mkconfig &>/dev/null; then
  if [ -f /boot/grub2/grub.cfg ]; then
    grub2-mkconfig -o /boot/grub2/grub.cfg
  elif [ -f /boot/efi/EFI/fedora/grub.cfg ]; then
    grub2-mkconfig -o /boot/efi/EFI/fedora/grub.cfg
  else
    echo "AVISO: No se encontró grub.cfg conocido. Actualizando todos los configs..."
    grub2-mkconfig -o /boot/grub2/grub.cfg 2>/dev/null ||
      grub2-mkconfig -o /boot/efi/EFI/fedora/grub.cfg 2>/dev/null ||
      echo "ADVERTENCIA: No se pudo determinar el destino de grub-mkconfig."
  fi
elif command -v grub-mkconfig &>/dev/null; then
  grub-mkconfig -o /boot/grub/grub.cfg
else
  echo "ERROR: No se encontró grub-mkconfig ni grub2-mkconfig." >&2
  exit 1
fi

echo ""
echo "Hecho. El parámetro $PARAM se agregó a la línea de comandos del kernel."
echo "Reinicia el sistema para aplicar los cambios:"
echo "  sudo reboot"
