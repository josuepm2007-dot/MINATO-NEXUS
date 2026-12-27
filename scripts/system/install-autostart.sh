#!/usr/bin/env bash
# Instala el autoarranque de MINATO como servicio systemd --user.
#
# Seguridad:
#   - Nunca toca plasmashell (la opción --only-minato está deshabilitada).
#   - Si ya existe una unidad previa, la respalda con marca de tiempo antes
#     de reemplazarla.
#   - Las rutas con espacios u otros caracteres especiales se escapan según
#     la sintaxis de systemd.
#   - Con --dry-run solo muestra la unidad que se instalaría, sin escribir
#     nada ni llamar a systemctl.
# Para quitarlo: scripts/system/uninstall-autostart.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET_DIR="$REPO_ROOT"
RESTORE_PLASMA=false
DRY_RUN=false

for arg in "$@"; do
  case "$arg" in
    --only-minato)
      echo "Error: la opción --only-minato fue deshabilitada en M-02 para proteger el panel estándar de KDE Plasma (plasmashell)." >&2
      echo "Si necesitas restaurar Plasma, ejecuta: bash scripts/system/install-autostart.sh --restore-plasma" >&2
      exit 1
      ;;
    --restore-plasma) RESTORE_PLASMA=true ;;
    --dry-run) DRY_RUN=true ;;
    --help|-h)
      echo "Uso: bash scripts/system/install-autostart.sh [/ruta/a/MINATO] [--dry-run] [--restore-plasma]"
      echo "  --dry-run         Muestra la unidad systemd que se instalaría, sin escribir nada."
      echo "  --restore-plasma  Restaura el panel estándar de KDE Plasma."
      exit 0
      ;;
    --*) echo "Opción desconocida: $arg" >&2; exit 1 ;;
    *) TARGET_DIR="$arg" ;;
  esac
done

if [ "$RESTORE_PLASMA" = true ]; then
  rm -f "$HOME/.config/minato-only-shell"
  systemctl --user unmask plasma-plasmashell.service 2>/dev/null || true
  systemctl --user start plasma-plasmashell.service 2>/dev/null || true
  echo "Panel estándar de KDE Plasma restaurado."
  exit 0
fi

if [ ! -f "$TARGET_DIR/shell.qml" ] || [ ! -f "$TARGET_DIR/start-minato.sh" ]; then
  echo "No se encontró shell.qml/start-minato.sh en: $TARGET_DIR" >&2
  echo "Uso: bash scripts/system/install-autostart.sh [/ruta/a/MINATO]" >&2
  exit 1
fi

TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"
TEMPLATE="$SCRIPT_DIR/minato-shell.service"
if [ ! -f "$TEMPLATE" ]; then
  echo "No se encontró la plantilla de unidad: $TEMPLATE" >&2
  exit 1
fi

# Renderiza la plantilla sustituyendo los marcadores por la ruta real con
# el escape de systemd. Ojo: cada directiva escapa distinto.
#   - ExecStart/ExecStop: la ruta va entre comillas; se escapan barra
#     invertida, comilla y % (especificador).
#   - WorkingDirectory: systemd toma todo el valor como ruta, SIN comillas
#     (con comillas rechaza la unidad: "path is not absolute" / "bad unit
#     file setting"). Los espacios y controles van como escapes \xXX y el
#     % como %%.
render_unit() {
  python3 - "$TEMPLATE" "$TARGET_DIR" <<'PYEOF'
import sys

template_path, target_dir = sys.argv[1], sys.argv[2]
exec_escaped = (
    target_dir.replace("\\", "\\\\")
    .replace('"', '\\"')
    .replace("%", "%%")
)
wd_escaped = "".join(
    "%%" if ch == "%"
    else "\\x%02x" % ord(ch) if ch in "\\ \t\n\r"
    else ch
    for ch in target_dir
)
with open(template_path, encoding="utf-8") as fh:
    rendered = fh.read().replace("__MINATO_DIR_WD__", wd_escaped)
sys.stdout.write(rendered.replace("__MINATO_DIR__", exec_escaped))
PYEOF
}

if [ "$DRY_RUN" = true ]; then
  echo "# Dry-run: se instalaría en $HOME/.config/systemd/user/minato-shell.service"
  echo "# Carpeta del proyecto: $TARGET_DIR"
  render_unit
  exit 0
fi

if ! command -v quickshell >/dev/null 2>&1; then
  echo "Error: quickshell no está instalado en este equipo." >&2
  exit 1
fi

UNIT_DIR="$HOME/.config/systemd/user"
UNIT_FILE="$UNIT_DIR/minato-shell.service"
mkdir -p "$UNIT_DIR"

# Respaldo de la unidad previa, si existe, antes de reemplazarla.
BACKUP_FILE=""
if [ -f "$UNIT_FILE" ]; then
  BACKUP_FILE="$UNIT_FILE.bak-$(date '+%Y%m%d-%H%M%S')"
  cp -p "$UNIT_FILE" "$BACKUP_FILE"
  echo "Respaldo de la unidad anterior: $BACKUP_FILE"
fi

# Escritura atómica: temporal en el mismo directorio + mv.
TMP_UNIT="$(mktemp "$UNIT_DIR/.minato-shell.service.XXXXXX")"
trap 'rm -f "$TMP_UNIT"' EXIT
render_unit > "$TMP_UNIT"
chmod 644 "$TMP_UNIT"
mv "$TMP_UNIT" "$UNIT_FILE"
trap - EXIT

systemctl --user daemon-reload
systemctl --user enable --now minato-shell.service

echo "Listo: MINATO configurado y ejecutándose sin modificar plasmashell."
echo "Carpeta activa: $TARGET_DIR"
echo "Ver logs en vivo: journalctl --user -u minato-shell.service -f"
echo "Para desinstalar el autoarranque: bash scripts/system/uninstall-autostart.sh"
