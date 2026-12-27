# Arquitectura Técnica — MINATO Desktop

## 1. Principios de diseño

1. **Punto de entrada único**: `shell.qml` en la raíz carga únicamente `src/dashboard` e instancia `Bar {}` y `Dock {}`.
2. **Separación por responsabilidad**:
   - `src/components/`: primitivas visuales sin estado de ventana (`GlassPanel`, `BtDeviceIcon`).
   - `src/dashboard/`: ventanas `PanelWindow` / contenedores de nivel superior (`Bar`, `Dock`, `MainDashboard`, más paneles auxiliares `CalendarPanel`, `SessionBar`, `IndependentPanel`).
   - `src/modules/`: vistas de pestaña del Centro de Control (`OverviewTab`, `MusicTab`, `BrightnessTab`, `WifiTab`, `BluetoothTab`, `SettingsTab`, más `HomeTab`).
   - `src/widgets/`: widgets autónomos reutilizables (`CalendarWidget`, `MediaPlayerWidget`, `NetworkWidget`, `SystemMonitorWidget`, `VolumeWidget`).
   - `resources/`: activos estáticos separados en `images/`, `wallpapers/` y el singleton `themes/Theme.qml`.
   - `scripts/`: agrupados por dominio (`system/`, `network/`, `audio/`, `applications/`). Son la capa puente con el sistema: reciben argumentos simples (y secretos solo por stdin) y devuelven texto/JSON parseable.
   - `config/`: solo plantillas versionadas (`config.example.json`, `apps.json` genérico). La configuración real del usuario vive fuera del repo: `~/.config/minato-nexus/{config.json,apps.json}`, catálogo generado en `~/.cache/minato-nexus/apps-catalog.json` y estado/log en `~/.local/state/minato-nexus/` (respetando XDG; Fase 4). `scripts/system/user-config.py` crea/valida esa configuración y exporta las variables `MINATO_*` que lee QML; `scripts/system/check-dependencies.sh` informa dependencias sin instalar nada.
   - `web/`: **demo web oficial** en React + Vite del mismo diseño, con datos de ejemplo en `web/data/`. Es vitrina/laboratorio sincronizado, no una segunda implementación libre (ver `docs/SYNC.md`). No se conecta al sistema; su soporte vive en la raíz (`index.html`, `package.json`, `package-lock.json`, `vite.config.ts`, `tsconfig.json`).
   - `design/tokens.json`: **fuente única de verdad del diseño** (Fase 3). De ahí se generan `resources/themes/Theme.qml`, el bloque de variables de `web/index.css` y `TAB_BACKGROUNDS` en `web/data/minatoData.ts` con `scripts/dev/generate-tokens.py`. Los archivos generados no se editan a mano; la validación falla si se desincronizan.
   - `tests/`: validación estática y funcional sin GUI (`validate.sh` + `validate_project.py`).

> **Nota de organización**: No se crearon directorios vacíos artificiales (`src/models/`, `resources/icons/`) porque los componentes actuales encapsulan su estado e invocaciones `Process` directamente en cada módulo QML y los iconos provienen del tema del sistema vía `Quickshell.iconPath(...)`. La capa `src/services/` está planificada por fases (sección 7), no creada vacía.

---

## 2. Flujo de carga e imports QML

```text
shell.qml
 └── import "src/dashboard"
      ├── Bar.qml
      │    ├── ejecuta scripts/system/monitor.sh
      │    ├── ejecuta scripts/applications/minato-action.sh
      │    └── instancia MainDashboard.qml
      │         └── import "../modules"
      │              ├── OverviewTab.qml   ──► import "../../resources/themes" + "../components"
      │              ├── MusicTab.qml      ──► import "../../resources/themes" + "../components"
      │              ├── BrightnessTab.qml ──► import "../../resources/themes" + "../components"
      │              ├── WifiTab.qml       ──► import "../../resources/themes" + "../components"
      │              ├── BluetoothTab.qml  ──► import "../../resources/themes" + "../components"
      │              └── SettingsTab.qml   ──► import "../../resources/themes" + "../components"
      └── Dock.qml
           ├── FileView: ~/.cache/minato-nexus/apps-catalog.json
           ├── FileView: ~/.config/minato-nexus/apps.json
           ├── ejecuta scripts/applications/minato-action.sh
           └── ejecuta scripts/applications/minato-kickoff-toggle.sh
```

### Componentes modulares independientes (disponibles para composición)
- `src/dashboard/CalendarPanel.qml` (`import "../widgets"` → `CalendarWidget`)
- `src/dashboard/SessionBar.qml`
- `src/dashboard/IndependentPanel.qml` (usa `Qt.resolvedUrl("../../resources/images/fondo.jpg")`)
- `src/modules/HomeTab.qml` (usa `Qt.resolvedUrl("../../resources/images/fondo.jpg")`)
- `src/widgets/{CalendarWidget,MediaPlayerWidget,NetworkWidget,SystemMonitorWidget,VolumeWidget}.qml`

---

## 3. Correcciones estructurales aplicadas respecto a `Minato.2.0`

1. **`MainDashboard.qml`**: faltaba `import "../modules"`, por lo que `OverviewTab`..`SettingsTab` fallaban si no se copiaban planos en la raíz.
2. **`CalendarPanel.qml`**: faltaba `import "../widgets"` para resolver `CalendarWidget`.
3. **Módulos (`src/modules/*.qml`)**: corregidos `import "config"` → `import "../../resources/themes"` y `import "components"` → `import "../components"`; corregidas las rutas relativas de imágenes (`"wifi.png"`, etc.) mediante `Qt.resolvedUrl("../../resources/images/...")`.
4. **`SettingsTab.qml`**: las miniaturas de wallpapers y `applyWallpaperFile()` apuntaban al directorio de la pestaña en vez de `resources/wallpapers/`.
5. **`Bar.qml`**: eliminadas rutas absolutas a `/home/jos_prrls/.config/quickshell/MINATO-Shell/...` y `/home/jos_prrls/.local/share/...`, reemplazadas por `Qt.resolvedUrl("../../scripts/...")` y `Quickshell.env("HOME")`.
6. **`Dock.qml` y `scripts/applications/dock-manager.py`**: enlazados a las apps/catálogo del usuario fuera del repo (Fase 4; antes `config/apps.json`/`config/apps-catalog.json`) y a `scripts/applications/*.sh`.
7. **`start-minato.sh` y `scripts/system/install-autostart.sh`**: adaptados a la estructura modular sin copiar archivos planos encima de la raíz.

---

## 4. Dependencias externas por componente

| Componente / Script | Herramienta externa | Propósito |
|---|---|---|
| `Bar.qml` | `gdbus`, `qdbus6`, `monitor.sh`, `minato-action.sh` | Escritorios virtuales KWin, brillo OSD, telemetría y toggle de apps |
| `Dock.qml` | `minato-action.sh`, `minato-kickoff-toggle.sh`, `plasmawindowed` | Toggle de apps y menú Kickoff de KDE |
| `MainDashboard.qml` | `qdbus6`, `systemctl`, `loginctl` | Acciones de sesión (logout, reinicio, bloqueo) |
| `OverviewTab.qml` | `nmcli`, `wpctl`, `brightnessctl`/`qdbus6`, `playerctl`, `curl`, `python3` | Estado integral del sistema, clima y carátulas |
| `MusicTab.qml` | `playerctl`, `python3` (`lrclib.net`, `lyrics.ovh`, `itunes.apple.com`) | Control MPRIS, letras y búsqueda de carátulas |
| `BrightnessTab.qml` | `qdbus6`, `brightnessctl`, `gammastep` | Brillo de panel y luz nocturna |
| `WifiTab.qml` | `nmcli`, `ip`, `ping`, `curl`, `python3` | Gestión completa de redes Wi-Fi y QR |
| `BluetoothTab.qml` | `bluetoothctl`, `pactl`/`wpctl` | Gestión de radio, emparejamiento y audio BT |
| `SettingsTab.qml` | `qdbus6`, `plasma-apply-wallpaperimage`, `plasma-apply-colorscheme`, `systemctl` | Configuración Plasma, fondos y mantenimiento |
| `scripts/applications/dock-manager.py` | `python3` stdlib + archivos `.desktop` locales | Generación de `~/.cache/minato-nexus/apps-catalog.json` |
| `start-minato.sh` | `bash`, `python3`, `quickshell` (críticas) | Chequeo de dependencias, config de usuario y arranque sin escribir en el repo |
| `scripts/system/check-dependencies.sh` | solo builtins de bash | Informe de dependencias en español con paquete sugerido; no instala nada |
| `scripts/system/user-config.py` | `python3` stdlib | Crea/valida `~/.config/minato-nexus/` y exporta variables `MINATO_*` |

---

## 5. Capas y flujo de datos

```text
Presentación QML (src/dashboard, src/modules, src/widgets, src/components)
        │  Process / execDetached con argv simples; secretos SOLO por stdin
        ▼
Puente de scripts (scripts/system|network|audio|applications)
        │  nmcli, bluetoothctl, playerctl, wpctl, qdbus6, /proc, .desktop…
        ▼
Sistema (KDE Plasma 6 / NetworkManager / PipeWire / systemd --user)

Configuración: plantillas en config/ · usuario en ~/.config/minato-nexus · catálogo en ~/.cache/minato-nexus
Recursos:      resources/themes (Theme.qml) · resources/images · resources/wallpapers
Demo web:      web/ + index.html/package.json — independiente, sin acceso al sistema
```

Reglas de capa:

1. La UI QML no incrusta lógica de sistema compleja: delega en un script puente por dominio y parsea su salida.
2. **Ningún secreto viaja en argv** (es legible en `/proc/<pid>/cmdline`): contraseñas y claves van por stdin (`Process.write` → script → `nmcli --ask`). La validación lo comprueba.
3. Los scripts puente no conocen la UI: entrada por argumentos/stdin, salida por stdout con códigos `OK`/`ERR:<motivo>` o JSON.
4. Todo archivo generado por equipo vive fuera del repo (catálogo en `~/.cache/minato-nexus`) o en `.gitignore` (`dist/`, `node_modules/`) y debe poder regenerarse con un comando documentado. El lanzador nunca escribe en el repositorio ni hace `chmod` masivo: un clon sin permisos `+x` arranca con `bash start-minato.sh`.

## 6. Dónde va cada cosa nueva

| Si añades… | Va en… |
|---|---|
| Una pestaña del Centro de Control | `src/modules/<Nombre>Tab.qml` + registro en `MainDashboard.qml` |
| Una ventana/panel de nivel superior | `src/dashboard/` |
| Una pieza visual reutilizable sin estado de ventana | `src/components/` |
| Un widget autónomo componible | `src/widgets/` |
| Una llamada nueva al sistema | Script en `scripts/<dominio>/`, invocado desde QML |
| Un color/medida compartido | `design/tokens.json` + regenerar (`scripts/dev/generate-tokens.py`); nunca literal suelto en un componente |
| Una imagen de UI / fondo | `resources/images/` / `resources/wallpapers/` (con crédito si es de terceros) |
| Configuración editable por el usuario | Plantilla en `config/*.example.json`; valor real en `~/.config/minato-nexus/` vía `user-config.py` |
| Algo solo de la demo web | `web/` (nunca mezclar con el shell QML) |
| Una regla que no debe romperse | `tests/validate_project.py` |

Instalación: `scripts/system/minato-shell.service` es una **plantilla** con marcador de ruta; `install-autostart.sh` la renderiza con la ruta real (escape systemd, rutas con espacios incluidas), respalda la unidad previa y soporta `--dry-run`. `uninstall-autostart.sh` retira el autoarranque dejando respaldo. Ninguno toca `plasmashell`.

## 7. Plan por fases: capa de servicios QML (pendiente, con runtime real)

Hoy cada pestaña es un monolito (800–2.000 líneas) que mezcla UI, estado e invocaciones `Process`. Extraer servicios sin poder ejecutar Quickshell en este entorno sería reescribir a ciegas, así que se hará en el Kubuntu real, en este orden y validando tras cada paso:

1. **Fase 1 — `src/services/SystemService.qml`** (singleton): telemetría de `monitor.sh` compartida por Bar/Overview/widgets, eliminando pollers duplicados.
2. **Fase 2 — `src/services/NetworkService.qml`**: estado Wi-Fi/Bluetooth y conexión vía `wifi-connect.sh` (stdin), dejando `WifiTab`/`BluetoothTab` como vista.
3. **Fase 3 — `src/services/MediaService.qml`**: MPRIS/playerctl y letras, compartido por MusicTab/Overview/MediaPlayerWidget.
4. **Fase 4**: adelgazar cada pestaña a presentación pura y añadir `qmllint` a la validación/CI.

Criterio de aceptación de cada fase: `tests/validate.sh` en verde, arranque gráfico en Plasma 6 Wayland sin errores de consola QML y misma UI/comportamiento visible.

## 8. Validación

```bash
bash tests/validate.sh   # Bash, Python, JSON, QML, reglas M-02/M-03, arquitectura y sincronía de tokens
python3 scripts/dev/generate-tokens.py          # regenera Theme.qml/CSS/TAB_BACKGROUNDS desde design/tokens.json
python3 scripts/dev/generate-tokens.py --check  # solo verifica sincronía (lo corre la validación)
npm ci && npm run lint && npm run build   # demo web: typecheck + build
```

La carga QML en vivo (`quickshell -p .`, `qmllint`) requiere el equipo con Plasma 6; hasta entonces, los cambios QML deben ser pequeños, conservadores y cubiertos por la validación estática.
