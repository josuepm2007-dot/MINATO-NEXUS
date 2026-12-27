#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
MINATO_RUN_DIR="$RUNTIME/minato-shell-$(id -u)"
PID_FILE="$MINATO_RUN_DIR/minato.pid"
LOCK_FILE="$MINATO_RUN_DIR/minato.lock"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/minato"
LOG_FILE="$STATE_DIR/minato-shell.log"
STOP_SCRIPT="$DIR/scripts/system/stop-minato.sh"

MODE="start"
REPLACE_EXISTING=true

for arg in "$@"; do
  case "$arg" in
    --check) MODE="check" ;;
    --status) MODE="status" ;;
    --stop) MODE="stop" ;;
    --replace) REPLACE_EXISTING=true ;;
    --no-replace) REPLACE_EXISTING=false ;;
    --help|-h)
      echo "Uso: bash start-minato.sh [--replace|--no-replace|--stop|--status|--check]"
      exit 0
      ;;
    *)
      echo "Opción desconocida: $arg" >&2
      exit 1
      ;;
  esac
done

mkdir -p "$MINATO_RUN_DIR" "$STATE_DIR"
chmod 700 "$MINATO_RUN_DIR" "$STATE_DIR" 2>/dev/null || true

log_msg() {
  local ts
  ts="$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo 'now')"
  printf '[%s] %s\n' "$ts" "$*" >> "$LOG_FILE"
}

is_minato_running() {
  if [ ! -r "$PID_FILE" ]; then
    return 1
  fi
  local pid
  pid="$(tr -d '[:space:]' < "$PID_FILE" 2>/dev/null || true)"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  local cmdline
  cmdline="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)"
  [[ "$cmdline" == *quickshell*"$DIR"* ]]
}

if [ "$MODE" = "stop" ]; then
  exec bash "$STOP_SCRIPT"
fi

if [ "$MODE" = "status" ]; then
  if is_minato_running; then
    echo "MINATO activo (PID $(cat "$PID_FILE")) en $DIR"
    exit 0
  else
    echo "MINATO no está en ejecución para $DIR"
    exit 1
  fi
fi

if [ "$MODE" = "check" ]; then
  [ -f "$DIR/shell.qml" ] || { echo "Falta shell.qml en $DIR" >&2; exit 1; }
  [ -x "$STOP_SCRIPT" ] || chmod +x "$STOP_SCRIPT" 2>/dev/null || true
  echo "OK: estructura de arranque verificada en $DIR"
  echo "Log configurado: $LOG_FILE"
  if command -v quickshell >/dev/null 2>&1; then
    echo "quickshell: $(command -v quickshell)"
  else
    echo "AVISO: quickshell no instalado en este entorno"
  fi
  exit 0
fi

# Asegura permisos de ejecución en scripts Bash y Python del proyecto
chmod +x "$DIR"/start-minato.sh "$DIR"/scripts/*/*.sh "$DIR"/scripts/*/*.py 2>/dev/null || true

if command -v python3 >/dev/null 2>&1 && [ -f "$DIR/scripts/applications/dock-manager.py" ]; then
  PYTHONDONTWRITEBYTECODE=1 python3 -B "$DIR/scripts/applications/dock-manager.py" --ensure --quiet >/dev/null 2>&1 || true
fi

# Bloqueo para evitar condiciones de carrera al iniciar
exec 9>"$LOCK_FILE"
if command -v flock >/dev/null 2>&1; then
  flock -n 9 || {
    echo "Error: ya hay otro arranque de MINATO en progreso." >&2
    exit 1
  }
fi

if is_minato_running; then
  if [ "$REPLACE_EXISTING" = true ]; then
    log_msg "Reemplazando instancia previa de MINATO (PID $(cat "$PID_FILE"))"
    bash "$STOP_SCRIPT" --quiet
  else
    echo "MINATO ya se encuentra en ejecución (PID $(cat "$PID_FILE")). Usa --replace o --stop." >&2
    exit 1
  fi
else
  # Limpia únicamente cualquier instancia huérfana de ESTE proyecto
  bash "$STOP_SCRIPT" --quiet || true
fi

# Espera hasta 15s a que Wayland esté listo tras el login en Plasma
for _ in $(seq 1 30); do
  if [ -n "${WAYLAND_DISPLAY:-}" ] || ls "$RUNTIME"/wayland-* >/dev/null 2>&1; then
    break
  fi
  sleep 0.5
done

if [ -z "${WAYLAND_DISPLAY:-}" ] && ! ls "$RUNTIME"/wayland-* >/dev/null 2>&1; then
  log_msg "ERROR: No se detectó sesión Wayland activa en $RUNTIME."
  echo "Error: no se detectó una sesión Wayland activa." >&2
  exit 1
fi

QS_BIN="$(command -v quickshell || true)"
if [ -z "$QS_BIN" ]; then
  log_msg "ERROR: quickshell no encontrado en PATH."
  echo "Error: 'quickshell' no está instalado o no se encuentra en PATH." >&2
  exit 1
fi

log_msg "Iniciando MINATO desde $DIR con $QS_BIN"

CHILD_PID=""
cleanup_child() {
  if [ -n "$CHILD_PID" ] && kill -0 "$CHILD_PID" 2>/dev/null; then
    kill -TERM "$CHILD_PID" 2>/dev/null || true
    wait "$CHILD_PID" 2>/dev/null || true
  fi
  rm -f "$PID_FILE"
}
trap cleanup_child INT TERM EXIT

"$QS_BIN" -p "$DIR" >>"$LOG_FILE" 2>&1 &
CHILD_PID=$!
printf '%s\n' "$CHILD_PID" > "$PID_FILE"

set +e
wait "$CHILD_PID"
RC=$?
set -e

log_msg "Instancia de MINATO finalizada (código $RC)"
if [ "$RC" -ne 0 ]; then
  echo "MINATO finalizó con código $RC. Revisa: $LOG_FILE" >&2
fi
exit "$RC"
