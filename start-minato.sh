#!/usr/bin/env bash
# MINATO NEXUS — lanzador.
#
# Primer arranque (funciona aunque el archivo no tenga permiso +x):
#   bash start-minato.sh
#
# Opciones:
#   bash start-minato.sh [--replace|--no-replace]  arrancar (por defecto
#                                                  reemplaza la instancia
#                                                  anterior de este repo)
#   bash start-minato.sh --check    estructura + dependencias, sin escribir
#                                   nada; exit 0 si la estructura está bien
#                                   aunque falten dependencias
#   bash start-minato.sh --status   ¿está en ejecución?
#   bash start-minato.sh --stop     detener solo la instancia de este repo
#
# Portabilidad (Fase 4): el arranque NUNCA escribe en el repositorio ni
# hace chmod masivo; invoca los scripts con bash/python3 explícitos. La
# configuración personal vive fuera del repo (ver
# scripts/system/user-config.py):
#   ~/.config/minato-nexus/{config.json,apps.json}
#   ~/.cache/minato-nexus/apps-catalog.json
#   ~/.local/state/minato-nexus/minato-shell.log
# respetando XDG_CONFIG_HOME/XDG_CACHE_HOME/XDG_STATE_HOME y los
# overrides MINATO_CONFIG_HOME/MINATO_CACHE_HOME/MINATO_STATE_HOME.

set -euo pipefail

# Directorio del proyecto sin depender de dirname(1).
_src="${BASH_SOURCE[0]}"
case "$_src" in
  */*) _src_dir="${_src%/*}" ;;
  *) _src_dir="." ;;
esac
DIR="$(cd -- "$_src_dir" && pwd)"
unset _src _src_dir
cd "$DIR"

BASH_BIN="${BASH:-bash}"
STOP_SCRIPT="$DIR/scripts/system/stop-minato.sh"
CHECK_DEPS_SCRIPT="$DIR/scripts/system/check-dependencies.sh"
USER_CONFIG_SCRIPT="$DIR/scripts/system/user-config.py"
DOCK_MANAGER_SCRIPT="$DIR/scripts/applications/dock-manager.py"

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
MINATO_RUN_DIR="$RUNTIME/minato-shell-${UID:-0}"
PID_FILE="$MINATO_RUN_DIR/minato.pid"
LOCK_FILE="$MINATO_RUN_DIR/minato.lock"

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
      printf '%s\n' \
        "Uso: bash start-minato.sh [--replace|--no-replace|--stop|--status|--check]" \
        "" \
        "Primer arranque: bash start-minato.sh" \
        "La configuración de usuario se crea fuera del repo en" \
        "~/.config/minato-nexus (ver scripts/system/user-config.py)."
      exit 0
      ;;
    *)
      echo "Opción desconocida: $arg" >&2
      echo "Uso: bash start-minato.sh [--replace|--no-replace|--stop|--status|--check]" >&2
      exit 2
      ;;
  esac
done

# Estado/log en minato-nexus. Antes de exportar la configuración de
# usuario se calcula igual que en user-config.py; tras el eval manda
# MINATO_STATE_HOME exportado.
fallback_state_home() {
  if [ -n "${MINATO_STATE_HOME:-}" ]; then
    printf '%s' "$MINATO_STATE_HOME"
  elif [ -n "${XDG_STATE_HOME:-}" ]; then
    printf '%s/minato-nexus' "$XDG_STATE_HOME"
  elif [ -n "${HOME:-}" ]; then
    printf '%s/.local/state/minato-nexus' "$HOME"
  else
    printf '/tmp/minato-nexus-%s' "${UID:-0}"
  fi
}
STATE_DIR="$(fallback_state_home)"
LOG_FILE="$STATE_DIR/minato-shell.log"

log_msg() {
  local ts
  ts="$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo 'now')"
  printf '[%s] %s\n' "$ts" "$*" >> "$LOG_FILE" 2>/dev/null || true
}

is_minato_running() {
  [ -r "$PID_FILE" ] || return 1
  local pid cmdline
  pid="$(<"$PID_FILE")"
  pid="${pid//[[:space:]]/}"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  [ -r "/proc/$pid/cmdline" ] || return 1
  cmdline="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)"
  [[ "$cmdline" == *quickshell*"$DIR"* ]]
}

wayland_ready() {
  [ -n "${WAYLAND_DISPLAY:-}" ] && return 0
  local candidate
  for candidate in "$RUNTIME"/wayland-*; do
    [ -e "$candidate" ] && return 0
  done
  return 1
}

# ---------------------------------------------------------------------------
# --stop / --status: sin crear directorios ni tocar el repo.
# ---------------------------------------------------------------------------
if [ "$MODE" = "stop" ]; then
  exec "$BASH_BIN" "$STOP_SCRIPT"
fi

if [ "$MODE" = "status" ]; then
  if is_minato_running; then
    echo "MINATO activo (PID $(<"$PID_FILE")) en $DIR"
    exit 0
  else
    echo "MINATO no está en ejecución para $DIR"
    exit 1
  fi
fi

# ---------------------------------------------------------------------------
# --check: estructura + dependencias. No escribe en el repo (ni chmod, ni
# catálogo, ni configuración de usuario). Exit 0 si la estructura está
# bien aunque falten dependencias, para que sirva en validación/CI sin
# quickshell; el gate estricto es check-dependencies.sh --strict.
# ---------------------------------------------------------------------------
if [ "$MODE" = "check" ]; then
  structure_ok=true
  for required in \
    "$DIR/shell.qml" \
    "$DIR/src/dashboard/Dock.qml" \
    "$DIR/config/config.example.json" \
    "$DIR/config/apps.json" \
    "$USER_CONFIG_SCRIPT" \
    "$CHECK_DEPS_SCRIPT" \
    "$DOCK_MANAGER_SCRIPT" \
    "$STOP_SCRIPT"
  do
    if [ ! -f "$required" ]; then
      echo "Falta un archivo del proyecto: $required" >&2
      structure_ok=false
    fi
  done

  if [ -f "$CHECK_DEPS_SCRIPT" ]; then
    "$BASH_BIN" "$CHECK_DEPS_SCRIPT" || true
    echo ""
  fi

  if command -v python3 >/dev/null 2>&1 && [ -f "$USER_CONFIG_SCRIPT" ]; then
    # Solo lee/valida la configuración efectiva; no crea nada.
    if exports="$(PYTHONDONTWRITEBYTECODE=1 python3 -B "$USER_CONFIG_SCRIPT" --export-shell)"; then
      eval "$exports"
      echo "Configuración de usuario: $MINATO_CONFIG_HOME"
      echo "Caché de usuario: $MINATO_CACHE_HOME"
      echo "Estado/log: $MINATO_STATE_HOME/minato-shell.log"
      echo "(se crean al arrancar, no con --check)"
    else
      echo "AVISO: no se pudo leer la configuración de usuario." >&2
    fi
  fi

  if [ "$structure_ok" = true ]; then
    echo "OK: estructura de arranque verificada en $DIR"
    exit 0
  fi
  echo "ERROR: la estructura del proyecto está incompleta en $DIR" >&2
  exit 1
fi

# ---------------------------------------------------------------------------
# Arranque normal.
# ---------------------------------------------------------------------------

# 1) Dependencias: si falta una crítica, mensaje amable y salida limpia.
deps_summary=""
if ! deps_summary="$("$BASH_BIN" "$CHECK_DEPS_SCRIPT" --quiet --strict 2>&1)"; then
  echo "MINATO todavía no puede arrancar en este equipo." >&2
  [ -n "$deps_summary" ] && printf '%s\n' "$deps_summary" >&2
  echo "Para ver el detalle y cómo instalar lo que falta:" >&2
  echo "  bash scripts/system/check-dependencies.sh" >&2
  echo "  (o, desde cualquier carpeta: bash \"$CHECK_DEPS_SCRIPT\")" >&2
  exit 1
fi
case "$deps_summary" in
  *"Faltan dependencias recomendadas"*)
    printf 'AVISO: %s\n' "$deps_summary"
    echo "MINATO arranca igualmente; detalle: bash scripts/system/check-dependencies.sh"
    ;;
esac

# 2) Configuración de usuario fuera del repo: crear si falta y exportar.
if ! PYTHONDONTWRITEBYTECODE=1 python3 -B "$USER_CONFIG_SCRIPT" --init --quiet; then
  echo "Error: no se pudo preparar la configuración de usuario." >&2
  echo "Detalle: python3 scripts/system/user-config.py --init" >&2
  exit 1
fi
exports=""
if ! exports="$(PYTHONDONTWRITEBYTECODE=1 python3 -B "$USER_CONFIG_SCRIPT" --export-shell)"; then
  echo "Error: no se pudo leer la configuración de usuario." >&2
  exit 1
fi
eval "$exports"
STATE_DIR="$MINATO_STATE_HOME"
LOG_FILE="$STATE_DIR/minato-shell.log"

mkdir -p "$MINATO_RUN_DIR" "$STATE_DIR"
chmod 700 "$MINATO_RUN_DIR" "$STATE_DIR" 2>/dev/null || true

# 3) Catálogo/fijadas del Dock en config/caché del usuario (nunca el repo).
if ! PYTHONDONTWRITEBYTECODE=1 python3 -B "$DOCK_MANAGER_SCRIPT" --ensure --quiet >/dev/null 2>&1; then
  echo "AVISO: no se pudo preparar el catálogo del Dock; MINATO sigue arrancando." >&2
  log_msg "AVISO: dock-manager.py --ensure falló"
fi

# 4) Bloqueo para evitar condiciones de carrera al iniciar.
exec 9>"$LOCK_FILE"
if command -v flock >/dev/null 2>&1; then
  flock -n 9 || {
    echo "Error: ya hay otro arranque de MINATO en progreso." >&2
    exit 1
  }
fi

if is_minato_running; then
  if [ "$REPLACE_EXISTING" = true ]; then
    log_msg "Reemplazando instancia previa de MINATO (PID $(<"$PID_FILE"))"
    "$BASH_BIN" "$STOP_SCRIPT" --quiet
  else
    echo "MINATO ya se encuentra en ejecución (PID $(<"$PID_FILE")). Usa --replace o --stop." >&2
    exit 1
  fi
else
  # Limpia únicamente cualquier instancia huérfana de ESTE proyecto.
  "$BASH_BIN" "$STOP_SCRIPT" --quiet || true
fi

# Espera hasta 15s a que Wayland esté listo tras el login en Plasma.
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30; do
  wayland_ready && break
  sleep 0.5
done

if ! wayland_ready; then
  log_msg "ERROR: No se detectó sesión Wayland activa en $RUNTIME."
  echo "Error: no se detectó una sesión Wayland activa." >&2
  echo "MINATO está pensado para KDE Plasma en Wayland; inicia sesión en Plasma (Wayland) y vuelve a intentarlo." >&2
  exit 1
fi

QS_BIN="$(command -v quickshell || true)"
if [ -z "$QS_BIN" ]; then
  # Ya lo cubre el chequeo de críticas; esto es solo una red de seguridad.
  log_msg "ERROR: quickshell no encontrado en PATH."
  echo "Error: 'quickshell' no está instalado o no se encuentra en PATH." >&2
  echo "Detalle: bash scripts/system/check-dependencies.sh" >&2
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
