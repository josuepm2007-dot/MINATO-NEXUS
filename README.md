# MINATO Desktop / MINATO Shell

Entorno de escritorio modular construido con **Quickshell (Qt 6 / QML)** para **KDE Plasma 6 (Wayland)**, unificado en una sola arquitectura limpia tras consolidar las implementaciones previas (`Minato.2.0` como base principal + utilidades de autoarranque de `Minato.1.0`).

El producto real es el shell QML de `src/` + `scripts/`. La carpeta `web/` es la **demo web oficial** (React + Vite) del mismo diseño: sirve como vitrina y banco de pruebas visual, no se conecta al sistema y no sustituye al shell.

---

## Arquitectura del proyecto

```text
MINATO/
├── shell.qml                 # Punto de entrada principal (ShellRoot: Bar + Dock)
├── start-minato.sh           # Lanzador seguro con espera Wayland/D-Bus y limpieza de duplicados
├── README.md
├── LICENSE
├── src/
│   ├── components/           # Componentes UI reutilizables (GlassPanel, BtDeviceIcon)
│   ├── dashboard/            # Ventanas principales (Bar, Dock, MainDashboard, CalendarPanel, SessionBar, IndependentPanel)
│   ├── modules/              # Pestañas del Control Center (OverviewTab, MusicTab, BrightnessTab, WifiTab, BluetoothTab, SettingsTab, HomeTab)
│   └── widgets/              # Widgets modulares independientes (Calendar, MediaPlayer, Network, SystemMonitor, Volume)
├── scripts/
│   ├── system/               # monitor.sh, stop-minato.sh, install/uninstall-autostart.sh, plantilla .service
│   ├── network/              # wifi-list.sh, wifi-info.sh, wifi-connect.sh, wifi-speed.sh
│   ├── audio/                # get-lyrics.sh
│   └── applications/         # dock-manager.py, minato-action.sh, minato-kickoff-toggle.sh
├── resources/
│   ├── images/               # Fondos visuales de pestañas y paneles
│   ├── wallpapers/           # Colección de 11 fondos de escritorio (wp_*.jpg)
│   └── themes/               # Singleton QML Theme.qml + qmldir
├── config/
│   ├── apps.json             # Aplicaciones fijadas en el Dock (versionado)
│   └── apps-catalog.json     # GENERADO por equipo desde .desktop; no se versiona
├── web/                      # Demo web oficial (React): App, componentes, pestañas y datos de ejemplo
├── index.html / package.json / package-lock.json / vite.config.ts / tsconfig.json
│                             # Soporte de la demo web (npm ci reproduce el entorno)
├── metadata.json             # Metadatos heredados de AI Studio
├── public/assets/aistudio/   # 3 imágenes huérfanas de AI Studio, sin uso actual (pendiente decidir)
├── tests/
│   ├── validate.sh           # Suite de validación estática (Bash, Python, JSON, QML)
│   └── validate_project.py   # Imports, rutas Qt.resolvedUrl, reglas M-02/M-03 y de arquitectura
└── docs/
    ├── ARCHITECTURE.md       # Documentación técnica de módulos, flujo de datos y dependencias
    ├── AUDIT_REPORT.md       # Auditoría completa, clasificación A/B/C/D y registro de cambios
    └── RECOVERY.md           # Guía de recuperación segura del escritorio Plasma 6
```

---

## Funcionalidades conservadas

- **Barra superior (`src/dashboard/Bar.qml`)**: selector de escritorios virtuales vía KWin (`gdbus`), accesos rápidos con toggle de ventana (`minato-action.sh`), botón central de apertura al Control Center y lectura de telemetría (`monitor.sh`).
- **Dock inferior interactivo (`src/dashboard/Dock.qml`)**: efecto de lupa/zoom al pasar el cursor, reordenamiento arrastrando iconos con persistencia en `config/apps.json`, lanzador Kickoff (`minato-kickoff-toggle.sh`) y gestor visual de catálogo (`config/apps-catalog.json`).
- **Centro de Control (`src/dashboard/MainDashboard.qml`)** con 6 pestañas activas:
  - **Inicio (`OverviewTab.qml`)**: reloj, calendario mensual navegable, métricas reales CPU/RAM/Temperatura/GPU/Batería/Almacenamiento (`monitor.sh --extended`), clima, controles de audio/brillo y reproductor MPRIS con descarga de carátula.
  - **Música (`MusicTab.qml`)**: selector de reproductores MPRIS (`playerctl`), visualizador de audio, temporizador de apagado de música, shuffle/loop, persistencia de favoritos/historial y letras sincronizadas/planas (LRCLIB / lyrics.ovh).
  - **Brillo (`BrightnessTab.qml`)**: control de brillo por hardware (`qdbus6` / `brightnessctl`), presets de uso, atenuación extra y filtro de luz nocturna (`gammastep`).
  - **Wi-Fi (`WifiTab.qml`)**: escaneo/conexión con `nmcli`, filtros de banda (2.4 GHz / 5 GHz / guardadas), bóveda de contraseña guardada bajo demanda con generador QR integrado, test de velocidad/ping y redes ocultas.
  - **Bluetooth (`BluetoothTab.qml`)**: activación de radio, escaneo y emparejamiento (`bluetoothctl`), iconos vectoriales por tipo de dispositivo (`BtDeviceIcon.qml`) y gestión de perfiles/confianza.
  - **Ajustes (`SettingsTab.qml`)**: modo no molestar, touchpad tap-to-click, esquema claro/oscuro de Plasma, selector de 11 wallpapers (`resources/wallpapers/`), auto-ocultar Dock, fijar panel y limpieza de caché/papelera.
- **Widgets y paneles reutilizables (`src/widgets/`, `src/dashboard/{CalendarPanel,SessionBar,IndependentPanel}.qml`, `src/modules/HomeTab.qml`)**: conservados y con rutas/imports actualizados para uso modular futuro o composición personalizada.

---

## Dependencias del sistema (runtime en Linux)

- **Entorno base**: `quickshell` (Qt 6 / Wayland), KDE Plasma 6 (`kwin_wayland`, `qdbus6`, `plasmawindowed`, `plasma-apply-wallpaperimage`, `plasma-apply-colorscheme`).
- **Red y Bluetooth**: `nmcli` (NetworkManager), `bluetoothctl` (BlueZ), `ip` / `ping`, `curl`.
- **Audio, Multimedia y Pantalla**: `wpctl` (WirePlumber/PipeWire), `playerctl`, `gammastep` (luz nocturna), `brightnessctl` (opcional/respaldo), `python3`.
- **Utilidades estándar**: `bash`, `gdbus`, `systemctl`, `loginctl`, `flock`, `setsid`.

---

## Ejecución e instalación en KDE Plasma 6

### 1. Probar manualmente en sesión gráfica Wayland

```bash
bash start-minato.sh
```

Para detener únicamente la instancia de MINATO sin afectar Plasma ni otras configuraciones de Quickshell:

```bash
bash scripts/system/stop-minato.sh
```

### 2. Actualizar el catálogo de aplicaciones del Dock

```bash
python3 scripts/applications/dock-manager.py
```

### 3. Instalar autoarranque opcional con `systemd --user`

Primero puedes ver la unidad que se instalaría, sin escribir nada:

```bash
bash scripts/system/install-autostart.sh --dry-run
bash scripts/system/install-autostart.sh
```

El instalador renderiza la plantilla `scripts/system/minato-shell.service` con la ruta real del proyecto (funciona aunque la carpeta tenga espacios) y respalda con marca de tiempo cualquier unidad previa antes de reemplazarla. Nunca toca `plasmashell`.

Para quitar el autoarranque (también deja respaldo de la unidad):

```bash
bash scripts/system/uninstall-autostart.sh
```

Para restaurar el panel estándar de KDE Plasma si fuera necesario:
- `bash scripts/system/install-autostart.sh --restore-plasma` (ver también `docs/RECOVERY.md`).

### 4. Demo web (opcional)

```bash
npm ci
npm run dev     # demo en http://localhost:3000
npm run lint    # typecheck TypeScript
npm run build   # build de producción en dist/ (no se versiona)
```

### Seguridad de contraseñas Wi-Fi

La contraseña nunca viaja como argumento de proceso (visible en `ps`/`/proc`): `WifiTab.qml` la envía por stdin a `scripts/network/wifi-connect.sh`, y este la entrega a `nmcli --ask` también por stdin. La suite de validación comprueba que ningún script ni QML pase secretos por argv.

---

## Validación ejecutada

Ejecutar la suite estática local:

```bash
bash tests/validate.sh
```

**Alcance verificado**: sintaxis Bash (`bash -n`), compilación Python (`py_compile`), validez JSON, balance sintáctico básico de QML, resolución existente de todos los `import` relativos, `qmldir` y `Qt.resolvedUrl(...)`, permisos de ejecución, pruebas funcionales de scripts de telemetría/red/arranque y reglas de seguridad M-02.

**Pruebas pendientes en equipo con sesión gráfica**: en el entorno contenedorizado donde se ejecutó esta estabilización no están instalados `quickshell`, `qmllint`, `qml6` ni sesión Wayland/KDE Plasma; por tanto, la carga QML en tiempo real con `quickshell -p .` y la interacción visual deben validarse directamente en tu Kubuntu Plasma 6.
