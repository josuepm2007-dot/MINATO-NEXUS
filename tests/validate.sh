#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

export PYTHONDONTWRITEBYTECODE=1
echo "=== MINATO: Suite de validación estática ==="
python3 -B "$ROOT/tests/validate_project.py"

if command -v qmllint >/dev/null 2>&1; then
  echo "Ejecutando qmllint..."
  find "$ROOT" -type f -name "*.qml" -not -path "$ROOT/node_modules/*" -not -path "$ROOT/dist/*" -not -path "$ROOT/.git/*" -not -path "$ROOT/.aistudio/*" -print0 | xargs -0 qmllint
else
  echo "AVISO: 'qmllint' no está instalado en este entorno; comprobación QML completa pendiente en Linux con Qt6/Quickshell."
fi

if command -v quickshell >/dev/null 2>&1; then
  echo "Quickshell detectado: $(command -v quickshell)"
else
  echo "AVISO: 'quickshell' no está instalado en este entorno; ejecución gráfica pendiente en sesión Plasma 6 Wayland."
fi
