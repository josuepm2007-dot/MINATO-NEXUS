#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET_DIR="$REPO_ROOT"
RESTORE_PLASMA=false

for arg in "$@"; do
  case "$arg" in
    --only-minato)
      echo "Error: la opción --only-minato fue deshabilitada en M-02 para proteger el panel estándar de KDE Plasma (plasmashell)." >&2
      echo "Si necesitas restaurar Plasma, ejecuta: bash scripts/system/install-autostart.sh --restore-plasma" >&2
      exit 1
      ;;
    --restore-plasma) RESTORE_PLASMA=true ;;
    --help|-h)
      echo "Uso: bash scripts/system/install-autostart.sh [/ruta/a/MINATO] [--restore-plasma]"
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

if ! command -v quickshell >/dev/null 2>&1; then
  echo "Error: quickshell no está instalado en este equipo." >&2
  exit 1
fi

chmod +x "$TARGET_DIR/start-minato.sh" "$TARGET_DIR"/scripts/*/*.sh "$TARGET_DIR"/scripts/*/*.py 2>/dev/null || true

mkdir -p "$HOME/.config/systemd/user"
cat << EOF > "$HOME/.config/systemd/user/minato-shell.service"
[Unit]
Description=MINATO Desktop Shell (Quickshell)
After=plasma-workspace.target
PartOf=plasma-workspace.target

[Service]
Type=simple
WorkingDirectory=$TARGET_DIR
ExecStart=$TARGET_DIR/start-minato.sh --replace
ExecStop=$TARGET_DIR/scripts/system/stop-minato.sh --quiet
Restart=on-failure
RestartSec=2

[Install]
WantedBy=plasma-workspace.target
EOF

systemctl --user daemon-reload
systemctl --user enable --now minato-shell.service
systemctl --user restart minato-shell.service

echo "Listo: MINATO configurado y ejecutándose sin modificar plasmashell."
echo "Carpeta activa: $TARGET_DIR"
echo "Ver logs en vivo: journalctl --user -u minato-shell.service -f"
