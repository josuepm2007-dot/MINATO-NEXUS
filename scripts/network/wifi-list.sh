#!/usr/bin/env bash
set -u
export LC_ALL=C

if [ "${1:-}" = "rescan" ]; then
  nmcli dev wifi rescan >/dev/null 2>&1 || true
  sleep 2
fi

nmcli -t -f NAME,TYPE connection show 2>/dev/null | awk -F: '
$NF=="802-11-wireless" {
  name=""
  for (i=1; i<NF; i++) name = (i==1 ? $i : name ":" $i)
  gsub(/\\:/, ":", name)
  gsub(/\\\\/, "\\", name)
  print "SAVED:" name
}'
nmcli -t -f IN-USE,SIGNAL,FREQ,SECURITY,SSID dev wifi list --rescan no 2>/dev/null | sed 's/^/NET:/'
