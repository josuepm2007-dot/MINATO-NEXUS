#!/usr/bin/env bash
set -u
export LC_ALL=C

d="${1:-}"
if [ -z "$d" ] || [ ! -d "/sys/class/net/$d" ]; then
  echo "N/D"
  exit 0
fi

sed 's/:/ /' /proc/net/dev 2>/dev/null | awk -v d="$d" '$1==d {print $2, $10}'
if [ -r /proc/net/wireless ]; then
  sed 's/:/ /' /proc/net/wireless 2>/dev/null | awk -v d="$d" '$1==d {v=$4; gsub(/\./,"",v); print v}'
fi
