#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}"
MINATO_RUN_DIR="$RUNTIME_DIR/minato-shell-$(id -u)"
PID_FILE="$MINATO_RUN_DIR/minato.pid"
QUIET=false

for arg in "$@"; do
  case "$arg" in
    --quiet|-q) QUIET=true ;;
    --help|-h)
      echo "Uso: bash scripts/system/stop-minato.sh [--quiet]"
      echo "Detiene únicamente las instancias de Quickshell asociadas a: $REPO_ROOT"
      exit 0
      ;;
    *)
      echo "Opción desconocida: $arg" >&2
      exit 1
      ;;
  esac
done

log() {
  if [ "$QUIET" = false ]; then
    echo "$*"
  fi
}

is_minato_pid() {
  local pid="$1"
  local uid_now
  uid_now="$(id -u)"
  [ -d "/proc/$pid" ] || return 1
  local proc_uid
  proc_uid="$(awk '/^Uid:/{print $2; exit}' "/proc/$pid/status" 2>/dev/null || true)"
  [ "$proc_uid" = "$uid_now" ] || return 1

  local cmdline
  cmdline="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)"
  case "$cmdline" in
    *quickshell*"$REPO_ROOT"*) return 0 ;;
  esac

  if [[ "$cmdline" == *quickshell* ]]; then
    local cwd
    cwd="$(readlink -f "/proc/$pid/cwd" 2>/dev/null || true)"
    if [ "$cwd" = "$REPO_ROOT" ] && [[ "$cmdline" == *"-p ."* || "$cmdline" == *"-p $REPO_ROOT"* ]]; then
      return 0
    fi
  fi
  return 1
}

collect_minato_pids() {
  local pids=()
  local pid
  if [ -r "$PID_FILE" ]; then
    pid="$(tr -d '[:space:]' < "$PID_FILE" 2>/dev/null || true)"
    if [[ "$pid" =~ ^[0-9]+$ ]] && is_minato_pid "$pid"; then
      pids+=("$pid")
    fi
  fi

  for pdir in /proc/[0-9]*; do
    pid="${pdir##*/}"
    [ "$pid" = "$$" ] && continue
    if is_minato_pid "$pid"; then
      local seen=false
      for existing in "${pids[@]:-}"; do
        [ "$existing" = "$pid" ] && seen=true && break
      done
      [ "$seen" = false ] && pids+=("$pid")
    fi
  done

  printf '%s\n' "${pids[@]:-}"
}

mapfile -t TARGET_PIDS < <(collect_minato_pids | sed '/^$/d')

if [ "${#TARGET_PIDS[@]}" -eq 0 ]; then
  rm -f "$PID_FILE"
  log "No hay instancias activas de MINATO ($REPO_ROOT)."
  exit 0
fi

for pid in "${TARGET_PIDS[@]}"; do
  log "Deteniendo instancia de MINATO (PID $pid)..."
  kill -TERM "$pid" 2>/dev/null || true
done

for _ in $(seq 1 25); do
  still_alive=false
  for pid in "${TARGET_PIDS[@]}"; do
    if kill -0 "$pid" 2>/dev/null; then
      still_alive=true
      break
    fi
  done
  [ "$still_alive" = false ] && break
  sleep 0.2
done

for pid in "${TARGET_PIDS[@]}"; do
  if kill -0 "$pid" 2>/dev/null; then
    log "Forzando cierre de MINATO (PID $pid)..."
    kill -KILL "$pid" 2>/dev/null || true
  fi
done

rm -f "$PID_FILE"
log "MINATO detenido de forma segura sin afectar Plasma ni otras instancias."
