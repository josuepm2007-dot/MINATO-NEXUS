#!/usr/bin/env bash
# Comprobación de dependencias de MINATO NEXUS (Fase 4: portabilidad).
#
# Solo comprueba e informa en español: NO instala nada ni modifica el
# sistema. Para cada comando dice si está (✓) o falta (✗), para qué lo
# usa MINATO y qué paquete de Kubuntu/Ubuntu lo suele traer.
#
# Uso:
#   bash scripts/system/check-dependencies.sh            informe completo
#   bash scripts/system/check-dependencies.sh --strict   exit != 0 si falta
#                                                        una crítica
#   bash scripts/system/check-dependencies.sh --quiet    solo faltantes
#                                                        (lo usa el lanzador)
#
# Sin --strict el código de salida es 0 aunque falten dependencias (salvo
# uso inválido, que sale con 2). Solo usa builtins de bash, así que el
# informe funciona incluso con un PATH muy recortado.

set -u

STRICT=false
QUIET=false

for arg in "$@"; do
  case "$arg" in
    --strict) STRICT=true ;;
    --quiet) QUIET=true ;;
    --help|-h)
      printf '%s\n' \
        "Uso: bash scripts/system/check-dependencies.sh [--strict] [--quiet]" \
        "" \
        "Comprueba las dependencias de MINATO sin instalar nada." \
        "  --strict  sale con código distinto de 0 si falta una crítica" \
        "  --quiet   imprime solo las dependencias que faltan"
      exit 0
      ;;
    *)
      printf 'Opción desconocida: %s\n' "$arg" >&2
      printf 'Uso: bash scripts/system/check-dependencies.sh [--strict] [--quiet]\n' >&2
      exit 2
      ;;
  esac
done

# Formato de cada entrada: comando|para qué sirve|paquete sugerido|nota
# Un comando con "+" significa alternativas: basta con que exista una.
# Paquete vacío = no hay un paquete apt claro (ver la nota).
CRITICAL=(
  "bash|ejecuta el lanzador y los scripts del sistema|bash|"
  "python3|configuración de usuario, Dock y utilidades (solo stdlib)|python3|"
  "quickshell|motor QML que dibuja la barra y el Dock; sin él MINATO no arranca||"
)

RECOMMENDED=(
  "qdbus6|hablar con KWin/Plasma por D-Bus (ventanas, sesión)|qdbus-qt6|"
  "gdbus|consultas D-Bus genéricas de los módulos|libglib2.0-bin|"
  "nmcli|Wi-Fi: redes, conexión y estado|network-manager|"
  "bluetoothctl|Bluetooth: dispositivos y emparejamiento|bluez|"
  "playerctl|música: reproducir, pausar y metadatos|playerctl|"
  "wpctl|volumen y salidas de audio (WirePlumber)|wireplumber|"
  "pactl|detalle de audio (PulseAudio/PipeWire)|pulseaudio-utils|"
  "kscreen-doctor|pantalla: resolución y tasa de refresco|kscreen|el paquete kscreen trae libkscreen-bin, que incluye kscreen-doctor"
  "powerprofilesctl|perfiles de energía (ahorro/equilibrado/rendimiento)|power-profiles-daemon|"
  "kreadconfig6|leer ajustes de KDE/Plasma|kde-cli-tools|"
  "kwriteconfig6|guardar ajustes de KDE/Plasma|kde-cli-tools|"
  "plasma-apply-wallpaperimage|aplicar el fondo de pantalla|plasma-workspace|"
  "plasma-apply-colorscheme|aplicar el esquema de colores|plasma-workspace|"
  "plasmawindowed|abrir el lanzador Kickoff de Plasma|plasma-workspace|"
  "kcmshell6|abrir módulos concretos de ajustes de KDE|kde-cli-tools|"
  "systemsettings|abrir la Configuración del sistema|systemsettings|"
  "systemctl|servicios de usuario y arranque automático|systemd|"
  "loginctl|sesión: cerrar, suspender, bloquear|systemd|"
  "rfkill|encender/apagar radios Wi-Fi y Bluetooth|rfkill|"
  "ping|comprobar conectividad de red|iputils-ping|"
  "curl|clima y consultas de red|curl|"
  "flock|evitar dos arranques de MINATO a la vez|util-linux|"
  "setsid|lanzar aplicaciones desacopladas del shell|util-linux|"
  "notify-send|notificaciones de escritorio|libnotify-bin|"
  "wl-copy+xclip|copiar al portapapeles (p. ej. la clave Wi-Fi de la bóveda)|wl-clipboard|en X11 el equivalente es el paquete xclip"
  "gammastep|temperatura de color / luz nocturna|gammastep|"
  "brightnessctl|brillo de la pantalla|brightnessctl|"
)

OPTIONAL=(
  "ddcutil|brillo de monitores externos por DDC/CI|ddcutil|"
  "easyeffects|ecualizador y efectos de audio|easyeffects|"
  "sensors|temperaturas y ventiladores del equipo|lm-sensors|"
  "nvidia-smi|estado de la GPU NVIDIA||lo trae el controlador propietario de NVIDIA de tu equipo; no hay un único paquete apt"
  "iw|detalle fino de la interfaz Wi-Fi|iw|"
)

missing_critical=()
missing_recommended=()
missing_optional=()
declare -A apt_suggested=()
apt_order=()

# check_entry ENTRADA CATEGORIA  -> 0 si está, 1 si falta
# Imprime la línea del informe salvo en modo --quiet.
check_entry() {
  local entry="$1" category="$2"
  local cmd purpose pkg note
  IFS='|' read -r cmd purpose pkg note <<< "$entry"
  pkg="${pkg// /}"

  local display="$cmd" found=""
  if [[ "$cmd" == *"+"* ]]; then
    local -a alternatives=()
    IFS='+' read -r -a alternatives <<< "$cmd"
    display="${alternatives[0]} o ${alternatives[1]}"
    local alt
    for alt in "${alternatives[@]}"; do
      if command -v "$alt" >/dev/null 2>&1; then
        found="$alt"
        break
      fi
    done
  elif command -v "$cmd" >/dev/null 2>&1; then
    found="$cmd"
  fi

  if [ -n "$found" ]; then
    if [ "$QUIET" = false ]; then
      printf '  ✓ %-28s %s\n' "$display" "$purpose"
    fi
    return 0
  fi

  case "$category" in
    critical) missing_critical+=("$display") ;;
    recommended) missing_recommended+=("$display") ;;
    optional) missing_optional+=("$display") ;;
  esac

  # La línea apt sugerida cubre críticas y recomendadas; las opcionales
  # se quedan en el detalle para no instalar cosas que quizá no quieras.
  if [ "$category" != "optional" ] && [ -n "$pkg" ] && [ -z "${apt_suggested[$pkg]:-}" ]; then
    apt_suggested["$pkg"]=1
    apt_order+=("$pkg")
  fi

  if [ "$QUIET" = false ]; then
    printf '  ✗ %-28s %s\n' "$display" "$purpose"
    if [ -n "$pkg" ]; then
      printf '      Paquete sugerido en Kubuntu/Ubuntu: %s\n' "$pkg"
    fi
    if [ -n "$note" ]; then
      printf '      Nota: %s\n' "$note"
    fi
    if [ "$cmd" = "quickshell" ]; then
      printf '%s\n' \
        "      Nota: quickshell no siempre está en los repositorios apt de" \
        "      Kubuntu. Comprueba si tu versión lo ofrece (apt search quickshell)" \
        "      o instálalo siguiendo la documentación oficial del proyecto" \
        "      Quickshell (paquete de tu distribución o compilación). Sin" \
        "      quickshell, MINATO no puede arrancar."
    fi
  fi
  return 1
}

check_section() {
  local title="$1" category="$2"
  shift 2
  if [ "$QUIET" = false ]; then
    printf '\n%s\n' "$title"
  fi
  local entry
  for entry in "$@"; do
    check_entry "$entry" "$category" || true
  done
}

join_by_comma() {
  local out="" item
  for item in "$@"; do
    [ -n "$out" ] && out+=", "
    out+="$item"
  done
  printf '%s' "$out"
}

if [ "$QUIET" = false ]; then
  printf '%s\n' \
    "MINATO NEXUS — comprobación de dependencias" \
    "(solo informa; no instala ni modifica nada)"

  # La sesión no es un paquete: aviso, no dependencia.
  session_type="${XDG_SESSION_TYPE:-}"
  desktop="${XDG_CURRENT_DESKTOP:-} ${DESKTOP_SESSION:-}"
  if [ -n "${WAYLAND_DISPLAY:-}" ] || [ "${session_type,,}" = "wayland" ]; then
    printf '\nSesión Wayland: detectada ✓\n'
  else
    printf '\nAVISO: no se detecta una sesión Wayland; MINATO está pensado para Plasma en Wayland.\n'
  fi
  if [[ "${desktop,,}" == *kde* || "${desktop,,}" == *plasma* ]]; then
    printf 'Sesión Plasma/KDE: detectada ✓\n'
  else
    printf 'AVISO: no se detecta una sesión Plasma/KDE; varias funciones usan herramientas de KDE.\n'
  fi
fi

check_section "Críticas (imprescindibles para arrancar):" critical "${CRITICAL[@]}"
check_section "Recomendadas (cada una habilita una función; sin ella, esa función se degrada):" recommended "${RECOMMENDED[@]}"
check_section "Opcionales (extras según tu equipo):" optional "${OPTIONAL[@]}"

if [ "$QUIET" = true ]; then
  if [ "${#missing_critical[@]}" -gt 0 ]; then
    printf 'Faltan dependencias críticas: %s\n' "$(join_by_comma "${missing_critical[@]}")"
  fi
  if [ "${#missing_recommended[@]}" -gt 0 ]; then
    printf 'Faltan dependencias recomendadas: %s\n' "$(join_by_comma "${missing_recommended[@]}")"
  fi
  if [ "${#missing_critical[@]}" -eq 0 ] && [ "${#missing_recommended[@]}" -eq 0 ]; then
    printf 'Dependencias críticas y recomendadas: completas.\n'
  fi
else
  printf '\nResumen: críticas %s/%s · recomendadas %s/%s · opcionales %s/%s\n' \
    "$(( ${#CRITICAL[@]} - ${#missing_critical[@]} ))" "${#CRITICAL[@]}" \
    "$(( ${#RECOMMENDED[@]} - ${#missing_recommended[@]} ))" "${#RECOMMENDED[@]}" \
    "$(( ${#OPTIONAL[@]} - ${#missing_optional[@]} ))" "${#OPTIONAL[@]}"

  if [ "${#missing_critical[@]}" -gt 0 ]; then
    printf 'Faltan dependencias críticas (%s): MINATO no puede arrancar todavía.\n' \
      "$(join_by_comma "${missing_critical[@]}")"
  else
    printf 'Dependencias críticas completas: MINATO puede arrancar.\n'
  fi
  if [ "${#missing_recommended[@]}" -gt 0 ]; then
    printf 'Sin las recomendadas que faltan, esas funciones concretas no estarán disponibles.\n'
  fi
  if [ "${#apt_order[@]}" -gt 0 ]; then
    printf '\nSi quieres instalar lo que falta (críticas y recomendadas) en Kubuntu/Ubuntu:\n'
    printf '  sudo apt install %s\n' "${apt_order[*]}"
    printf '(revisa la lista antes de ejecutarla; este script no instala nada)\n'
  fi
fi

if [ "$STRICT" = true ] && [ "${#missing_critical[@]}" -gt 0 ]; then
  exit 1
fi
exit 0
