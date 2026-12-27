#!/usr/bin/env bash
# Conecta a una red Wi-Fi sin exponer la contraseña en la lista de procesos.
#
# Uso:
#   printf '%s\n' "$clave" | wifi-connect.sh [--hidden] "SSID"
#   wifi-connect.sh [--hidden] "SSID"        # terminal interactiva: nmcli pregunta
#
# La contraseña NUNCA se acepta como argumento: argv es legible por cualquier
# usuario local vía /proc/<pid>/cmdline. Viaja por stdin hasta este script y
# de aquí a `nmcli --ask`, que la lee de su propio stdin.
set -u
export LC_ALL=C

hidden=false
ssid=""

for arg in "$@"; do
  case "$arg" in
    --hidden) hidden=true ;;
    --help|-h)
      echo "Uso: printf '%s\\n' \"\$clave\" | wifi-connect.sh [--hidden] \"SSID\""
      echo "La contraseña se lee de stdin (una línea); nunca como argumento."
      exit 0
      ;;
    *)
      if [ -n "$ssid" ]; then
        echo "ERR:usage"
        exit 2
      fi
      ssid="$arg"
      ;;
  esac
done

if [ -z "$ssid" ]; then
  echo "ERR:empty_ssid"
  exit 2
fi

if ! command -v nmcli >/dev/null 2>&1; then
  echo "ERR:no_nmcli"
  exit 127
fi

# Lee la contraseña de stdin (una línea). En terminal interactiva no se lee:
# nmcli --ask preguntará directamente al usuario.
pass=""
interactive=false
if [ -t 0 ]; then
  interactive=true
else
  IFS= read -r pass || true
fi

hidden_args=()
if [ "$hidden" = true ]; then
  hidden_args=(hidden yes)
fi

# nmcli --ask lee la contraseña de stdin; jamás aparece en argv.
ask_connect() {
  if [ "$interactive" = true ]; then
    nmcli --ask --wait 25 dev wifi connect "$ssid" "${hidden_args[@]}" 2>&1
  else
    printf '%s\n' "$pass" | nmcli --ask --wait 25 dev wifi connect "$ssid" "${hidden_args[@]}" 2>&1
  fi
}

ask_up() {
  if [ "$interactive" = true ]; then
    nmcli --ask --wait 25 connection up id "$ssid" 2>&1
  else
    printf '%s\n' "$pass" | nmcli --ask --wait 25 connection up id "$ssid" 2>&1
  fi
}

if [ -n "$pass" ] || [ "$interactive" = true ]; then
  # Intenta conectar primero sin destruir perfiles previos funcionales
  out=$(ask_connect); rc=$?
  if [ $rc -ne 0 ] && printf '%s' "$out" | grep -qiE "already exists|key-mgmt|802-11-wireless-security"; then
    # Si existe un perfil previo incompatible y el usuario ingresó clave nueva,
    # ajusta solo el tipo de seguridad (sin tocar el secreto) y reintenta.
    if nmcli connection show id "$ssid" >/dev/null 2>&1; then
      if nmcli connection modify id "$ssid" wifi-sec.key-mgmt wpa-psk >/dev/null 2>&1; then
        out=$(ask_up); rc=$?
      fi
    fi
  fi
else
  if nmcli connection show id "$ssid" >/dev/null 2>&1; then
    out=$(nmcli --wait 25 connection up id "$ssid" 2>&1); rc=$?
  else
    out=$(nmcli --wait 25 dev wifi connect "$ssid" "${hidden_args[@]}" 2>&1); rc=$?
  fi
fi

pass=""

if [ $rc -eq 0 ]; then
  echo "OK"
  exit 0
elif printf '%s' "$out" | grep -qiE "timeout|timed out"; then
  echo "ERR:timeout"
  exit 1
elif printf '%s' "$out" | grep -qiE "secrets|password|802-1x|psk"; then
  echo "ERR:password"
  exit 1
else
  echo "ERR:other"
  exit 1
fi
