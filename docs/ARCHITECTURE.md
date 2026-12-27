# Arquitectura Técnica — MINATO Desktop

## 1. Principios de diseño

1. **Punto de entrada único**: `shell.qml` en la raíz carga únicamente `src/dashboard` e instancia `Bar {}` y `Dock {}`.
2. **Separación por responsabilidad**:
   - `src/components/`: primitivas visuales sin estado de ventana (`GlassPanel`, `BtDeviceIcon`).
   - `src/dashboard/`: ventanas `PanelWindow` / contenedores de nivel superior (`Bar`, `Dock`, `MainDashboard`, más paneles auxiliares `CalendarPanel`, `SessionBar`, `IndependentPanel`).
   - `src/modules/`: vistas de pestaña del Centro de Control (`OverviewTab`, `MusicTab`, `BrightnessTab`, `WifiTab`, `BluetoothTab`, `SettingsTab`, más `HomeTab`).
   - `src/widgets/`: widgets autónomos reutilizables (`CalendarWidget`, `MediaPlayerWidget`, `NetworkWidget`, `SystemMonitorWidget`, `VolumeWidget`). Inactivos hoy (inventario Fase 3).
   - `src/services/`: **capa de servicios** (Fase 5): estado, procesos, comandos y parseo por dominio, sin UI. Las vistas activas solo presentan y piden acciones (sección 7).
   - `resources/`: activos estáticos separados en `images/`, `wallpapers/` y el singleton `themes/Theme.qml`.
   - `scripts/`: agrupados por dominio (`system/`, `network/`, `audio/`, `applications/`). Son la capa puente con el sistema: reciben argumentos simples (y secretos solo por stdin) y devuelven texto/JSON parseable.
   - `config/`: solo plantillas versionadas (`config.example.json`, `apps.json` genérico). La configuración real del usuario vive fuera del repo: `~/.config/minato-nexus/{config.json,apps.json}`, catálogo generado en `~/.cache/minato-nexus/apps-catalog.json` y estado/log en `~/.local/state/minato-nexus/` (respetando XDG; Fase 4). `scripts/system/user-config.py` crea/valida esa configuración y exporta las variables `MINATO_*` que lee QML; `scripts/system/check-dependencies.sh` informa dependencias sin instalar nada.
   - `web/`: **demo web oficial** en React + Vite del mismo diseño, con datos de ejemplo en `web/data/`. Es vitrina/laboratorio sincronizado, no una segunda implementación libre (ver `docs/SYNC.md`). No se conecta al sistema; su soporte vive en la raíz (`index.html`, `package.json`, `package-lock.json`, `vite.config.ts`, `tsconfig.json`).
   - `design/tokens.json`: **fuente única de verdad del diseño** (Fase 3). De ahí se generan `resources/themes/Theme.qml`, el bloque de variables de `web/index.css` y `TAB_BACKGROUNDS` en `web/data/minatoData.ts` con `scripts/dev/generate-tokens.py`. Los archivos generados no se editan a mano; la validación falla si se desincronizan.
   - `tests/`: validación estática y funcional sin GUI (`validate.sh` + `validate_project.py`).

> **Nota de organización**: No se crearon directorios vacíos artificiales (`src/models/`, `resources/icons/`); los iconos provienen del tema del sistema vía `Quickshell.iconPath(...)`. Desde la Fase 5 los `Process` viven en `src/services/`, no en las vistas activas.

---

## 2. Flujo de carga e imports QML

```text
shell.qml
 └── import "src/dashboard"
      ├── Bar.qml ──► BarService (telemetría, escritorios KWin)
      │    └── instancia MainDashboard.qml ──► SessionService (sesión, banderas)
      │         └── import "../modules" + "../services"
      │              ├── OverviewTab.qml   ──► SystemService
      │              ├── MusicTab.qml      ──► MediaService
      │              ├── BrightnessTab.qml ──► DisplayService
      │              ├── WifiTab.qml       ──► NetworkService
      │              ├── BluetoothTab.qml  ──► BluetoothService
      │              └── SettingsTab.qml   ──► SettingsService
      └── Dock.qml ──► DockService (apps/catálogo, lanzar apps, Kickoff)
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

## 4. Dependencias externas por servicio (Fase 5; antes por pestaña)

| Componente / Script | Herramienta externa | Propósito |
|---|---|---|
| `BarService.qml` | `gdbus`, `qdbus6`, `monitor.sh`, `minato-action.sh` | Escritorios virtuales KWin, brillo OSD, telemetría y toggle de apps |
| `DockService.qml` | `minato-action.sh`, `minato-kickoff-toggle.sh`, `plasmawindowed` | Toggle de apps y menú Kickoff de KDE |
| `SessionService.qml` | `qdbus6`, `systemctl`, `loginctl` | Acciones de sesión (logout, reinicio, bloqueo) |
| `SystemService.qml` | `nmcli`, `wpctl`, `brightnessctl`/`qdbus6`, `playerctl`, `curl`, `python3` | Estado integral del sistema, clima y carátulas |
| `MediaService.qml` | `playerctl`, `python3` (`lrclib.net`, `lyrics.ovh`, `itunes.apple.com`) | Control MPRIS, letras y búsqueda de carátulas |
| `DisplayService.qml` | `qdbus6`, `brightnessctl`, `gammastep` | Brillo de panel y luz nocturna |
| `NetworkService.qml` | `nmcli`, `ip`, `ping`, `curl`, `python3` | Gestión completa de redes Wi-Fi y QR |
| `BluetoothService.qml` | `bluetoothctl`, `pactl`/`wpctl` | Gestión de radio, emparejamiento y audio BT |
| `SettingsService.qml` | `qdbus6`, `plasma-apply-wallpaperimage`, `plasma-apply-colorscheme`, `systemctl` | Configuración Plasma, fondos y mantenimiento |
| `scripts/applications/dock-manager.py` | `python3` stdlib + archivos `.desktop` locales | Generación de `~/.cache/minato-nexus/apps-catalog.json` |
| `start-minato.sh` | `bash`, `python3`, `quickshell` (críticas) | Chequeo de dependencias, config de usuario y arranque sin escribir en el repo |
| `scripts/system/check-dependencies.sh` | solo builtins de bash | Informe de dependencias en español con paquete sugerido; no instala nada |
| `scripts/system/user-config.py` | `python3` stdlib | Crea/valida `~/.config/minato-nexus/` y exporta variables `MINATO_*` |

---

## 5. Capas y flujo de datos

```text
Presentación QML (src/dashboard, src/modules, src/components)
        │  propiedades y acciones del servicio; cero Process en la vista
        ▼
Servicios QML (src/services): estado, Process/execDetached, parseo
        │  argv simples; secretos SOLO por stdin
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

1. La UI QML no habla con el sistema: instancia un servicio de `src/services/`, pinta sus propiedades y llama sus acciones. El servicio delega en scripts puente por dominio y parsea su salida. La validación lo comprueba (vistas activas sin `Process`/`execDetached`/comandos directos; servicios sin UI).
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
| Una llamada nueva al sistema | Script en `scripts/<dominio>/` si hace falta + acción en el servicio de `src/services/` que corresponda; nunca `Process` en la vista |
| Un dominio de sistema nuevo | Servicio en `src/services/<Dominio>Service.qml` (sección 7) |
| Un color/medida compartido | `design/tokens.json` + regenerar (`scripts/dev/generate-tokens.py`); nunca literal suelto en un componente |
| Una imagen de UI / fondo | `resources/images/` / `resources/wallpapers/` (con crédito si es de terceros) |
| Configuración editable por el usuario | Plantilla en `config/*.example.json`; valor real en `~/.config/minato-nexus/` vía `user-config.py` |
| Algo solo de la demo web | `web/` (nunca mezclar con el shell QML) |
| Una regla que no debe romperse | `tests/validate_project.py` |

Instalación: `scripts/system/minato-shell.service` es una **plantilla** con marcador de ruta; `install-autostart.sh` la renderiza con la ruta real (escape systemd, rutas con espacios incluidas), respalda la unidad previa y soporta `--dry-run`. `uninstall-autostart.sh` retira el autoarranque dejando respaldo. Ninguno toca `plasmashell`.

## 7. Capa de servicios QML (Fase 5, hecha en local; validación real con la Fase 1)

Las pestañas eran monolitos (800–2.000 líneas) que mezclaban UI, estado e
invocaciones `Process`. La extracción fue mecánica y conservadora (mismos
comandos, intervalos y textos; comparación literal contra el estado
anterior), porque aquí no hay runtime Quickshell/Plasma para validar en vivo.

**Elección de patrón: instancia por consumidor, no singleton.** Cada vista
instancia su servicio (`NetworkService { id: net; active: root.visible }`),
así el sondeo corre exactamente cuando corría antes (ligado a la
visibilidad de la pestaña; Bar/Dock con `active: true` porque siempre están
presentes). Un singleton compartiría estado entre barra y pestañas, pero
cambiaría el ciclo de sondeo y no se puede validar sin runtime: queda como
posible paso posterior a la Fase 1, servicio a servicio. La raíz de cada
servicio es un `Item` invisible (contiene `Process`/`Timer`/`FileView`);
cero UI dentro (sin `Rectangle`/`Text`/`Canvas`/`Theme`, comprobado por la
validación). El estado puramente visual (búsqueda, selección, animación,
barrera de la Bóveda) se queda en la vista; lo que el servicio necesita de
él entra por binding de solo lectura y las escrituras salen por señales.

| Servicio | Posee | Consumidor |
|---|---|---|
| `SystemService` | Telemetría (`monitor.sh --extended`), clima, mini-MPRIS, toggles wifi/bt/avión/DND, volumen/brillo rápidos | `OverviewTab` |
| `NetworkService` | Wi-Fi completo: escaneo, conexión (secreto por stdin), hotspot, DNS, ping, lectura/copia de la Bóveda | `WifiTab` |
| `BluetoothService` | Radio, escaneo, emparejados/disponibles, conectar/olvidar/trust, perfil de audio | `BluetoothTab` |
| `MediaService` | MPRIS/playerctl, volumen y sinks, ecualizador, letras, carátulas, historial/likes, temporizador de sueño | `MusicTab` |
| `DisplayService` | Brillo interno/externo, contraste, luz nocturna/Kelvin, modos/Hz, presets | `BrightnessTab` |
| `SettingsService` | Energía, Hz, teclado, touchpad, cafeína, tema, wallpaper, banderas dock/panel, caché | `SettingsTab` |
| `SessionService` | Acciones de sesión (logout/reinicio/bloqueo/suspender/apagar/cambiar usuario) y lectura de banderas al arrancar | `MainDashboard`, `SessionBar` |
| `BarService` | Telemetría de barra (`monitor.sh` sin argumentos) y escritorios virtuales KWin | `Bar` |
| `DockService` | Apps/catálogo (FileView Fase 4), procesos `dock-manager.py`, lanzar/toggle apps y Kickoff, bandera auto-ocultar | `Dock`, `Essentials` (lanzador) |
| `LauncherService` | Usuario/avatar, lugares XDG, ventanas KWin (listar/enfocar), abrir lugar y módulo de Preferencias | `Essentials` (lanzador) |
| `ClipboardService` | Historial del portapapeles con `wl-paste --watch` (solo con opt-in `clipboard-history-enabled`), copia por stdin | `Essentials` |
| `OsdService` | Sondeo volumen/brillo y aviso de cambio (solo con opt-in `osd-enabled`) | `Essentials` |

Duplicaciones conocidas que **no** se unificaron a ciegas (los comandos o
guardas difieren entre consumidores; documentadas en la cabecera de cada
servicio): toggles de Inicio vs Network/Bluetooth, brillo/volumen rápidos de
Inicio vs Display/Media, mini-MPRIS vs MediaService, telemetría de Bar vs
SystemService, acciones de sesión en dos formas literales y banderas
dock/panel leídas desde dos servicios. Unificarlas es trabajo posterior a la
validación real (Fase 1), con la red de seguridad del arranque en Plasma.

**Excepciones documentadas:** `HomeTab`, `IndependentPanel` y
`src/widgets/` están inactivos (nadie los instancia; inventario Fase 3,
decisión de Josué pendiente) y conservan sus `Process`. Si alguno vuelve a
usarse, primero pasa por un servicio. La validación
(`check_service_layer_rules`) exige la regla solo a las vistas activas y
falla si un servicio importa UI.

**Cómo añadir un servicio:** crear `src/services/<Dominio>Service.qml` con
cabecera (qué posee, consumidor, ciclo de sondeo), raíz `Item` invisible,
propiedad `active` si sondea, estado + acciones sin UI; instanciarlo en la
vista con `active` ligado a su visibilidad; añadirlo a
`expected_services` en `tests/validate_project.py` y a esta tabla.

Pendiente de la Fase 1 (Kubuntu real): arranque sin errores de consola,
cada servicio contra el sistema real (sondeo al mostrar/ocultar, Bóveda,
cafeína, auto-ocultar del Dock, primera pintura de Bar) y `qmllint`.

## 8. Validación

```bash
bash tests/validate.sh   # Bash, Python, JSON, QML, reglas M-02/M-03, arquitectura y sincronía de tokens
python3 scripts/dev/generate-tokens.py          # regenera Theme.qml/CSS/TAB_BACKGROUNDS desde design/tokens.json
python3 scripts/dev/generate-tokens.py --check  # solo verifica sincronía (lo corre la validación)
npm ci && npm run lint && npm run build   # demo web: typecheck + build
```

La carga QML en vivo (`quickshell -p .`, `qmllint`) requiere el equipo con Plasma 6; hasta entonces, los cambios QML deben ser pequeños, conservadores y cubiertos por la validación estática.
