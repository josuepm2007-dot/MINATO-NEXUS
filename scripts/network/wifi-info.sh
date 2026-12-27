#!/usr/bin/env bash
set -u
export LC_ALL=C

radio=$(nmcli radio wifi 2>/dev/null || echo "N/D")
dev=$(nmcli -t -f DEVICE,TYPE device 2>/dev/null | awk -F: '$2=="wifi"{print $1; exit}')
state=$([ -n "$dev" ] && nmcli -t -f DEVICE,STATE device 2>/dev/null | awk -F: -v d="$dev" '$1==d{print $2; exit}' || echo "unavailable")

echo "radio=$radio"
echo "dev=$dev"
echo "state=$state"

case "$state" in
  connected*)
    line=$(nmcli -t -f IN-USE,SIGNAL,FREQ,SSID dev wifi list ifname "$dev" --rescan no 2>/dev/null | grep '^\*:' | head -n1 || true)
    sig=""
    freq=""
    ssid=""
    if [ -n "$line" ]; then
      sig=$(printf '%s' "$line" | cut -d: -f2)
      freq=$(printf '%s' "$line" | cut -d: -f3)
      ssid=$(printf '%s' "$line" | cut -d: -f4- | sed 's/\\:/:/g; s/\\\\/\\/g')
    fi
    conn=$(nmcli -t -f GENERAL.CONNECTION dev show "$dev" 2>/dev/null | cut -d: -f2- | sed 's/\\:/:/g; s/\\\\/\\/g')
    echo "ssid=$ssid"
    echo "signal=$sig"
    echo "freq=${freq%% *}"
    echo "conn=$conn"
    if [ -n "$conn" ]; then
      echo "auto=$(nmcli -g connection.autoconnect connection show "$conn" 2>/dev/null || echo "N/D")"
    else
      echo "auto=N/D"
    fi
    ;;
esac
