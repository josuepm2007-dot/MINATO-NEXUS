#!/usr/bin/env bash
# Alterna el lanzador Kickoff de Plasma (abrir si está cerrado, cerrar si
# está abierto). plasmawindowed se busca en PATH, sin ruta fija, para que
# funcione igual en Kubuntu, NixOS, contenedores, etc.

set -u

PLASMAWINDOWED="$(command -v plasmawindowed || true)"
if [ -z "$PLASMAWINDOWED" ]; then
  echo "AVISO: plasmawindowed no está en PATH; no se puede abrir el menú Kickoff." >&2
  echo "Detalle de dependencias: bash scripts/system/check-dependencies.sh" >&2
  exit 1
fi

PID=""
if command -v pgrep >/dev/null 2>&1; then
  # Coincide tanto con "plasmawindowed org.kde..." como con la ruta completa.
  PID="$(pgrep -f '(^|/)plasmawindowed org\.kde\.plasma\.kickoff$' | head -n 1)"
fi

if [ -n "$PID" ]; then
  kill -TERM "$PID"
else
  "$PLASMAWINDOWED" org.kde.plasma.kickoff >/dev/null 2>&1 &
fi
