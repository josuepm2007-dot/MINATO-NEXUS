#!/usr/bin/env bash
# Quita el autoarranque de MINATO (servicio systemd --user) sin tocar Plasma.
#
# La unidad instalada no se borra de golpe: se mueve a un respaldo con marca
# de tiempo junto a ella, por si quieres restaurarla a mano.
# Con --dry-run solo describe lo que haría, sin llamar a systemctl.
set -euo pipefail

DRY_RUN=false
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --help|-h)
      echo "Uso: bash scripts/system/uninstall-autostart.sh [--dry-run]"
      echo "  --dry-run  Describe lo que se haría, sin cambiar nada."
      exit 0
      ;;
    *) echo "Opción desconocida: $arg" >&2; exit 1 ;;
  esac
done

UNIT_FILE="$HOME/.config/systemd/user/minato-shell.service"

if [ "$DRY_RUN" = true ]; then
  echo "# Dry-run: se ejecutaría 'systemctl --user disable --now minato-shell.service'"
  if [ -f "$UNIT_FILE" ]; then
    echo "# Dry-run: $UNIT_FILE se movería a un respaldo .bak-<fecha>"
  else
    echo "# Dry-run: no existe $UNIT_FILE; nada que mover."
  fi
  echo "# Dry-run: después, 'systemctl --user daemon-reload'."
  exit 0
fi

systemctl --user disable --now minato-shell.service 2>/dev/null || true

if [ -f "$UNIT_FILE" ]; then
  BACKUP_FILE="$UNIT_FILE.bak-$(date '+%Y%m%d-%H%M%S')"
  mv "$UNIT_FILE" "$BACKUP_FILE"
  echo "Unidad retirada y respaldada en: $BACKUP_FILE"
else
  echo "No había unidad instalada en $UNIT_FILE."
fi

systemctl --user daemon-reload 2>/dev/null || true
systemctl --user reset-failed minato-shell.service 2>/dev/null || true

echo "Autoarranque de MINATO desactivado. Plasma no fue modificado."
