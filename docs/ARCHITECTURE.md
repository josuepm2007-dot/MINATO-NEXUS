# Arquitectura Técnica — MINATO Desktop

## 1. Principios de diseño

1. **Punto de entrada único**: `shell.qml` en la raíz carga únicamente `src/dashboard` e instancia `Bar {}` y `Dock {}`.
2. **Separación por responsabilidad**:
   - `src/components/`: primitivas visuales sin estado de ventana (`GlassPanel`, `BtDeviceIcon`).
   - `src/dashboard/`: ventanas `PanelWindow` / contenedores de nivel superior (`Bar`, `Dock`, `MainDashboard`, más paneles auxiliares `CalendarPanel`, `SessionBar`, `IndependentPanel`).
   - `src/modules/`: vistas de pestaña del Centro de Control (`OverviewTab`, `MusicTab`, `BrightnessTab`, `WifiTab`, `BluetoothTab`, `SettingsTab`, más `HomeTab`).
   - `src/widgets/`: widgets autónomos reutilizables (`CalendarWidget`, `MediaPlayerWidget`, `NetworkWidget`, `SystemMonitorWidget`, `VolumeWidget`).
   - `resources/`: activos estáticos separados en `images/`, `wallpapers/` y el singleton `themes/Theme.qml`.
   - `scripts/`: agrupados por dominio (`system/`, `network/`, `audio/`, `applications/`).
   - `config/`: archivos JSON editables/generados por el usuario (`apps.json`, `apps-catalog.json`).

> **Nota de organización**: No se crearon directorios vacíos artificiales (`src/services/`, `src/models/`, `resources/icons/`) porque los componentes actuales encapsulan su estado e invocaciones `Process` directamente en cada módulo QML y los iconos provienen del tema del sistema vía `Quickshell.iconPath(...)`.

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
           ├── FileView: config/apps-catalog.json
           ├── FileView: config/apps.json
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
6. **`Dock.qml` y `scripts/applications/dock-manager.py`**: enlazados a `config/apps.json`, `config/apps-catalog.json` y `scripts/applications/*.sh`.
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
| `scripts/applications/dock-manager.py` | `python3` stdlib + archivos `.desktop` locales | Generación de `config/apps-catalog.json` |
