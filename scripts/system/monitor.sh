#!/usr/bin/env bash
set -u

export LC_ALL=C
MODE="bar"
if [ "${1:-}" = "--extended" ]; then
    MODE="extended"
fi

# 1. CPU real por delta en /proc/stat
cpu_usage="N/D"
if [ -r /proc/stat ]; then
    read -r _ u1 n1 s1 i1 w1 irq1 sirq1 st1 _ < /proc/stat || true
    total1=$(( ${u1:-0} + ${n1:-0} + ${s1:-0} + ${i1:-0} + ${w1:-0} + ${irq1:-0} + ${sirq1:-0} + ${st1:-0} ))
    idle1=$(( ${i1:-0} + ${w1:-0} ))
    sleep 0.35
    read -r _ u2 n2 s2 i2 w2 irq2 sirq2 st2 _ < /proc/stat || true
    total2=$(( ${u2:-0} + ${n2:-0} + ${s2:-0} + ${i2:-0} + ${w2:-0} + ${irq2:-0} + ${sirq2:-0} + ${st2:-0} ))
    idle2=$(( ${i2:-0} + ${w2:-0} ))
    dt=$((total2 - total1))
    di=$((idle2 - idle1))
    if [ "$dt" -gt 0 ]; then
        cpu_usage=$(( (dt - di) * 100 / dt ))
        [ "$cpu_usage" -lt 0 ] && cpu_usage=0
        [ "$cpu_usage" -gt 100 ] && cpu_usage=100
    fi
fi

# 2. RAM real desde /proc/meminfo
mem_usage="N/D"
if [ -r /proc/meminfo ]; then
    mem_usage=$(awk '
    /^MemTotal:/ {total=$2}
    /^MemAvailable:/ {avail=$2}
    /^MemFree:/ {free=$2}
    END {
        if (total > 0) {
            a = (avail > 0) ? avail : free
            printf "%d", (total - a) * 100 / total
        } else {
            print "N/D"
        }
    }' /proc/meminfo)
fi

# 3. Temperatura real (thermal_zone, hwmon o sensors)
temp="N/D"
for preferred in x86_pkg_temp TCPU k10temp cpu-thermal acpitz; do
    for f in /sys/class/thermal/thermal_zone*/type; do
        [ -r "$f" ] || continue
        ztype="$(tr -d '[:space:]' < "$f" 2>/dev/null || true)"
        if [ "$ztype" = "$preferred" ]; then
            tfile="${f%type}temp"
            if [ -r "$tfile" ]; then
                val="$(tr -d '[:space:]' < "$tfile" 2>/dev/null || true)"
                if [[ "$val" =~ ^-?[0-9]+$ ]] && [ "$val" -gt 0 ]; then
                    temp=$(( val >= 1000 ? val / 1000 : val ))
                    break 2
                fi
            fi
        fi
    done
done

if [ "$temp" = "N/D" ]; then
    for tfile in /sys/class/thermal/thermal_zone*/temp /sys/class/hwmon/hwmon*/temp*_input; do
        [ -r "$tfile" ] || continue
        val="$(tr -d '[:space:]' < "$tfile" 2>/dev/null || true)"
        if [[ "$val" =~ ^[0-9]+$ ]] && [ "$val" -gt 1000 ]; then
            temp=$((val / 1000))
            break
        fi
    done
fi

if [ "$temp" = "N/D" ] && command -v sensors >/dev/null 2>&1; then
    sval=$(sensors 2>/dev/null | awk '/Package id 0:|Tctl:|CPU:|temp1:/ {for(i=1;i<=NF;i++) if($i ~ /^\+?[0-9]+(\.[0-9]+)?°?C/) {gsub(/[+°C]/,"",$i); printf "%d", $i; exit}}')
    if [[ "${sval:-}" =~ ^[0-9]+$ ]]; then
        temp="$sval"
    fi
fi

# 4. Batería y alimentación AC reales
battery="N/D"
charging="N/D"
on_ac="N/D"

for ps in /sys/class/power_supply/*; do
    [ -d "$ps" ] || continue
    pstype="$(tr -d '[:space:]' < "$ps/type" 2>/dev/null || true)"
    if [ "$pstype" = "Battery" ] && [ "$battery" = "N/D" ] && [ -r "$ps/capacity" ]; then
        bcap="$(tr -d '[:space:]' < "$ps/capacity" 2>/dev/null || true)"
        if [[ "$bcap" =~ ^[0-9]+$ ]]; then
            battery="$bcap"
            charging="$(tr -d '\r\n' < "$ps/status" 2>/dev/null || echo "N/D")"
        fi
    elif [ "$pstype" = "Mains" ] && [ "$on_ac" = "N/D" ] && [ -r "$ps/online" ]; then
        acval="$(tr -d '[:space:]' < "$ps/online" 2>/dev/null || true)"
        if [ "$acval" = "0" ] || [ "$acval" = "1" ]; then
            on_ac="$acval"
        fi
    fi
done

# 5. Almacenamiento real en /
storage_pct="N/D"
storage_used="N/D"
storage_avail="N/D"
if command -v df >/dev/null 2>&1; then
    disk_line=$(df -BG -P / 2>/dev/null | awk 'NR==2 {gsub("%","",$5); gsub("G","",$3); gsub("G","",$4); print $5 "|" $3 "|" $4}')
    if [ -n "$disk_line" ]; then
        IFS='|' read -r s_p s_u s_a <<< "$disk_line"
        if [[ "${s_p:-}" =~ ^[0-9]+$ ]]; then
            storage_pct="$s_p"
            storage_used="${s_u} GB"
            storage_avail="${s_a} GB"
        fi
    fi
fi

# 6. Volumen real y mute
volume="N/D"
muted="N/D"
if command -v wpctl >/dev/null 2>&1; then
    wout="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || true)"
    if [ -n "$wout" ]; then
        vval=$(printf '%s' "$wout" | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+(\.[0-9]+)?$/){printf "%d", $i*100; exit}}')
        if [[ "${vval:-}" =~ ^[0-9]+$ ]]; then
            volume="$vval"
            if printf '%s' "$wout" | grep -q 'MUTED'; then
                muted="1"
            else
                muted="0"
            fi
        fi
    fi
fi
if [ "$volume" = "N/D" ] && command -v pactl >/dev/null 2>&1; then
    pval=$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null | grep -oE '[0-9]+%' | head -n1 | tr -d '%')
    if [[ "${pval:-}" =~ ^[0-9]+$ ]]; then
        volume="$pval"
        pmute=$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null | awk '{print $2}')
        muted=$([ "$pmute" = "yes" ] && echo "1" || echo "0")
    fi
fi

# 7. Brillo real (qdbus6, brightnessctl o sysfs)
brightness="N/D"
if command -v qdbus6 >/dev/null 2>&1; then
    bc=$(qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightness 2>/dev/null | tr -d '[:space:]' || true)
    bm=$(qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightnessMax 2>/dev/null | tr -d '[:space:]' || true)
    if [[ "${bc:-}" =~ ^[0-9]+$ ]] && [[ "${bm:-}" =~ ^[0-9]+$ ]] && [ "$bm" -gt 0 ]; then
        brightness=$(( bc * 100 / bm ))
    fi
fi
if [ "$brightness" = "N/D" ] && command -v brightnessctl >/dev/null 2>&1; then
    bval=$(brightnessctl -c backlight -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%' || true)
    [ -z "$bval" ] && bval=$(brightnessctl -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%' || true)
    if [[ "${bval:-}" =~ ^[0-9]+$ ]]; then
        brightness="$bval"
    fi
fi
if [ "$brightness" = "N/D" ]; then
    for bl in /sys/class/backlight/*; do
        [ -d "$bl" ] || continue
        if [ -r "$bl/brightness" ] && [ -r "$bl/max_brightness" ]; then
            bc="$(tr -d '[:space:]' < "$bl/brightness" 2>/dev/null || true)"
            bm="$(tr -d '[:space:]' < "$bl/max_brightness" 2>/dev/null || true)"
            if [[ "$bc" =~ ^[0-9]+$ ]] && [[ "$bm" =~ ^[0-9]+$ ]] && [ "$bm" -gt 0 ]; then
                brightness=$(( bc * 100 / bm ))
                break
            fi
        fi
    done
fi

# 8. Wi-Fi, Bluetooth y Modo Avión reales
wifi_radio="N/D"
wifi="Desconectado"
signal="0"
if command -v nmcli >/dev/null 2>&1; then
    wifi_radio=$(nmcli radio wifi 2>/dev/null | tr -d '\r\n' || echo "N/D")
    wifi_line=$(nmcli -t -f IN-USE,SIGNAL,SSID dev wifi list --rescan no 2>/dev/null | awk -F: '$1=="*"{sub(/^[^:]*:[^:]*:/,""); print $0; exit}')
    sig_line=$(nmcli -t -f IN-USE,SIGNAL dev wifi list --rescan no 2>/dev/null | awk -F: '$1=="*"{print $2; exit}')
    if [ -n "${wifi_line:-}" ]; then
        wifi=$(printf '%s' "$wifi_line" | sed 's/\\:/:/g; s/\\\\/\\/g' | tr '|' '/')
        [[ "${sig_line:-}" =~ ^[0-9]+$ ]] && signal="$sig_line"
    fi
fi

bt_powered="N/D"
bt_device=""
if command -v bluetoothctl >/dev/null 2>&1; then
    bt_powered=$(bluetoothctl show 2>/dev/null | awk '/Powered:/{print $2; exit}' || echo "N/D")
    bt_device=$(bluetoothctl devices Connected 2>/dev/null | head -n1 | cut -d' ' -f3- || true)
fi

airplane="0"
if [ "$wifi_radio" = "disabled" ] && [ "$bt_powered" != "yes" ] && command -v rfkill >/dev/null 2>&1; then
    if rfkill list wifi 2>/dev/null | grep -qi 'Soft blocked: yes'; then
        airplane="1"
    fi
fi

# 9. GPU real (si está disponible)
gpu_usage="N/D"
for gfile in /sys/class/drm/card*/device/gpu_busy_percent; do
    [ -r "$gfile" ] || continue
    gval="$(tr -d '[:space:]' < "$gfile" 2>/dev/null || true)"
    if [[ "$gval" =~ ^[0-9]+$ ]]; then
        gpu_usage="$gval"
        break
    fi
done
if [ "$gpu_usage" = "N/D" ] && command -v nvidia-smi >/dev/null 2>&1; then
    nval=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -d '[:space:]' || true)
    if [[ "${nval:-}" =~ ^[0-9]+$ ]]; then
        gpu_usage="$nval"
    fi
fi

if [ "$MODE" = "extended" ]; then
    printf 'cpu=%s\n' "$cpu_usage"
    printf 'ram=%s\n' "$mem_usage"
    printf 'temp=%s\n' "$temp"
    printf 'battery=%s\n' "$battery"
    printf 'charging=%s\n' "$charging"
    printf 'on_ac=%s\n' "$on_ac"
    printf 'storage_pct=%s\n' "$storage_pct"
    printf 'storage_used=%s\n' "$storage_used"
    printf 'storage_avail=%s\n' "$storage_avail"
    printf 'volume=%s\n' "$volume"
    printf 'muted=%s\n' "$muted"
    printf 'brightness=%s\n' "$brightness"
    printf 'wifi_radio=%s\n' "$wifi_radio"
    printf 'wifi_ssid=%s\n' "$([ "$wifi" = "Desconectado" ] && echo "" || echo "$wifi")"
    printf 'wifi_signal=%s\n' "$signal"
    printf 'bt_powered=%s\n' "$bt_powered"
    printf 'bt_device=%s\n' "$bt_device"
    printf 'airplane=%s\n' "$airplane"
    printf 'gpu=%s\n' "$gpu_usage"
else
    printf '%s|%s|%s|%s|%s|%s|%s|%s\n' \
        "$cpu_usage" "$mem_usage" "$temp" "$battery" \
        "$wifi" "$signal" "$charging" "$volume"
fi
