#!/usr/bin/env bash
set -u
export LC_ALL=C

ssid="${1:-}"
pass="${2:-}"

if [ -z "$ssid" ]; then
  echo "ERR:empty_ssid"
  exit 2
fi

if ! command -v nmcli >/dev/null 2>&1; then
  echo "ERR:no_nmcli"
  exit 127
fi

if [ -n "$pass" ]; then
  # Intenta conectar primero sin destruir perfiles previos funcionales
  out=$(nmcli --wait 25 dev wifi connect "$ssid" password "$pass" 2>&1); rc=$?
  if [ $rc -ne 0 ] && printf '%s' "$out" | grep -qiE "already exists|key-mgmt|802-11-wireless-security"; then
    # Si existe un perfil previo incompatible pero el usuario ingresó clave nueva, intenta actualizarlo
    if nmcli connection show id "$ssid" >/dev/null 2>&1; then
      if nmcli connection modify id "$ssid" wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$pass" >/dev/null 2>&1; then
        out=$(nmcli --wait 25 connection up id "$ssid" 2>&1); rc=$?
      fi
    fi
  fi
else
  if nmcli connection show id "$ssid" >/dev/null 2>&1; then
    out=$(nmcli --wait 25 connection up id "$ssid" 2>&1); rc=$?
  else
    out=$(nmcli --wait 25 dev wifi connect "$ssid" 2>&1); rc=$?
  fi
fi

if [ $rc -eq 0 ]; then
  echo "OK"
  exit 0
elif printf '%s' "$out" | grep -qiE "secrets|password|802-1x|psk"; then
  echo "ERR:password"
  exit 1
elif printf '%s' "$out" | grep -qiE "timeout|timed out"; then
  echo "ERR:timeout"
  exit 1
else
  echo "ERR:other"
  exit 1
fi
