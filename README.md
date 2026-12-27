# MINATO-NEXUS

Shell de escritorio personal para **KDE Plasma 6 (Wayland)**, construido con **Quickshell (Qt 6 / QML)**: barra superior, dock y un Centro de Control de seis pestañas (Inicio, Música, Wi-Fi, Bluetooth, Brillo y Ajustes) conectado a herramientas reales del sistema (`nmcli`, `bluetoothctl`, `playerctl`, `wpctl`, …), con cajas opacas de borde neón y trío neón morado / azul / azul eléctrico. Ningún script usa `sudo`: todo corre a nivel de usuario.

El producto real es el shell QML de `src/` + `scripts/`. La carpeta `web/` es la **demo web oficial** (React + Vite) del mismo diseño: sirve como vitrina y banco de pruebas visual, no se conecta al sistema y no sustituye al shell.

**Versión en preparación: `v0.1.0-alpha`** (preparada, aún no publicada: falta la validación en Plasma 6 real). Registro de cambios en [`CHANGELOG.md`](CHANGELOG.md) y borrador de notas de release en [`docs/RELEASE-v0.1.0-alpha.md`](docs/RELEASE-v0.1.0-alpha.md). La demo web se publicará en GitHub Pages (`https://josuepm2007-dot.github.io/MINATO-NEXUS/`) en cuanto se suba el workflow `pages.yml` y se active Pages; hasta entonces ese enlace puede no responder.

![Escritorio de MINATO-NEXUS: barra superior, dock inferior y fondo](docs/assets/escritorio.png)

> Las capturas de esta página son de la **demo web oficial**, que refleja el diseño aprobado del shell; no son capturas del shell QML corriendo en Plasma. Las capturas reales llegarán con la validación en un Kubuntu con Plasma 6 (Fase 1 del plan).

| Centro de Control — Inicio | Centro de Control — Música |
|---|---|
| ![Pestaña Inicio del Centro de Control](docs/assets/centro-control-inicio.png) | ![Pestaña Música del Centro de Control](docs/assets/centro-control-musica.png) |

![Pestaña Wi-Fi del Centro de Control](docs/assets/centro-control-wifi.png)

## Estado del proyecto

Desarrollo por fases, con plan y registro en [`docs/PLAN-MEJORAS.md`](docs/PLAN-MEJORAS.md):

- ✅ **Fase 0** — Arquitectura segura (secretos Wi-Fi fuera de argv, instalador con respaldo).
- ⏳ **Fase 1** — Validación en un Kubuntu real con Plasma 6 (**pendiente**: el shell consolidado aún no se ha probado de principio a fin en una sesión Plasma real).
- ✅ **Fase 2** — Pulido visual: trío neón, cristal semitransparente, fondo por módulo.
- ✅ **Fase 3** — Una sola fuente de verdad del diseño (`design/tokens.json` genera QML y CSS).
- ✅ **Fase 4** — Portabilidad: configuración de usuario fuera del repo, chequeo de dependencias, Bóveda Wi-Fi con confirmación.
- ✅ **Fase 5** — Capa de servicios QML: las vistas presentan, los servicios hablan con el sistema.
- ✅ **Fase 6** — Calidad y presentación: CI en GitHub, capturas, créditos y privacidad declarada.
- 🧪 **Fase 7** — Producto mostrable: preparación hecha en local (versión `v0.1.0-alpha`, changelog, demo lista para GitHub Pages); publicación pendiente de la Fase 1, de resolver el origen de los assets y de la subida manual de workflows/capturas.

---

## Arquitectura en cinco líneas

1. **Vistas que solo presentan**: barra, dock y las seis pestañas (`src/dashboard/`, `src/modules/`) no ejecutan comandos del sistema.
2. **Servicios que hablan con el sistema** (`src/services/`, Fase 5): un servicio por dominio (sistema, medios, red, Bluetooth, pantalla, ajustes, dock, barra, sesión) concentra procesos, parseo y estado.
3. **Scripts puente** (`scripts/`): Bash/Python por dominio, argumentos simples y secretos solo por stdin.
4. **Diseño con una sola fuente de verdad** (`design/tokens.json`, Fase 3): de ahí se generan el tema QML y el CSS de la demo; la validación falla si se desincronizan.
5. **Demo web oficial** (`web/`): vitrina sincronizada del mismo diseño, con datos de ejemplo; no es una segunda implementación libre (ver [`docs/SYNC.md`](docs/SYNC.md)).

```text
MINATO-NEXUS/
├── shell.qml                 # Punto de entrada principal (ShellRoot: Bar + Dock)
├── start-minato.sh           # Lanzador seguro con espera Wayland/D-Bus y limpieza de duplicados
├── README.md / LICENSE / CONTRIBUTING.md / CHANGELOG.md
├── .github/workflows/        # ci.yml (validación + demo) y pages.yml (demo en GitHub Pages)
├── design/
│   └── tokens.json           # Fuente única del diseño (trío neón, cristal, tipografía, fondos)
├── src/
│   ├── components/           # Componentes UI reutilizables (GlassPanel, BtDeviceIcon)
│   ├── dashboard/            # Ventanas principales (Bar, Dock, MainDashboard, CalendarPanel, SessionBar, IndependentPanel)
│   ├── modules/              # Pestañas del Centro de Control (OverviewTab, MusicTab, BrightnessTab, WifiTab, BluetoothTab, SettingsTab, HomeTab)
│   ├── services/             # Capa de servicios (Fase 5): 11 servicios sin UI que hablan con el sistema
│   └── widgets/              # Widgets modulares independientes (inactivos hoy, inventario Fase 3)
├── scripts/
│   ├── system/               # monitor.sh, user-config.py, check-dependencies.sh, install/uninstall-autostart.sh, plantilla .service
│   ├── network/              # wifi-list.sh, wifi-info.sh, wifi-connect.sh, wifi-speed.sh
│   ├── audio/                # get-lyrics.sh
│   ├── applications/         # dock-manager.py, minato-action.sh, minato-kickoff-toggle.sh
│   └── dev/                  # generate-tokens.py (tokens.json → Theme.qml + CSS)
├── resources/
│   ├── images/               # Fondos visuales de pestañas y paneles
│   ├── wallpapers/           # Colección de 11 fondos de escritorio (wp_*.jpg)
│   └── themes/               # Theme.qml generado desde design/tokens.json + qmldir
├── config/
│   ├── config.example.json   # Plantilla de configuración de usuario (clima, pantalla, Bóveda)
│   └── apps.json             # Plantilla genérica de apps fijadas del Dock
│                             # (la tuya vive en ~/.config/minato-nexus/apps.json)
├── web/                      # Demo web oficial (React): App, componentes, pestañas y datos de ejemplo
├── index.html / package.json / package-lock.json / vite.config.ts / tsconfig.json
│                             # Soporte de la demo web (npm ci reproduce el entorno)
├── tests/
│   ├── validate.sh           # Suite de validación estática (Bash, Python, JSON, QML)
│   └── validate_project.py   # Imports, rutas, tokens, servicios y reglas de arquitectura/seguridad
└── docs/
    ├── ARCHITECTURE.md       # Documentación técnica de módulos, flujo de datos y dependencias
    ├── PLAN-MEJORAS.md       # Plan de mejoras por fases y su estado
    ├── SYNC.md               # Sincronización shell QML ↔ demo web
    ├── PRIVACY.md            # Qué sale a internet y cómo desactivarlo
    ├── CREDITS.md            # Origen de wallpapers e imágenes
    ├── RELEASE-v0.1.0-alpha.md # Borrador de notas de la primera release
    ├── DECISION-PRODUCTO.md  # Shell personal / producto / ambos: decisión pendiente
    ├── assets/               # Capturas del README (de la demo web oficial)
    ├── AUDIT_REPORT.md       # Auditoría completa, clasificación A/B/C/D y registro de cambios
    └── RECOVERY.md           # Guía de recuperación segura del escritorio Plasma 6
```

---

## Funcionalidades conservadas

- **Barra superior (`src/dashboard/Bar.qml`)**: selector de escritorios virtuales vía KWin (`gdbus`), accesos rápidos con toggle de ventana (`minato-action.sh`), botón central de apertura al Control Center y lectura de telemetría (`monitor.sh`).
- **Dock inferior interactivo (`src/dashboard/Dock.qml`)**: efecto de lupa/zoom al pasar el cursor, reordenamiento arrastrando iconos con persistencia en `~/.config/minato-nexus/apps.json`, lanzador Kickoff (`minato-kickoff-toggle.sh`) y gestor visual de catálogo (`~/.cache/minato-nexus/apps-catalog.json`, generado por equipo).
- **Centro de Control (`src/dashboard/MainDashboard.qml`)** con 6 pestañas activas:
  - **Inicio (`OverviewTab.qml`)**: reloj, calendario mensual navegable, métricas reales CPU/RAM/Temperatura/GPU/Batería/Almacenamiento (`monitor.sh --extended`), clima, controles de audio/brillo y reproductor MPRIS con descarga de carátula.
  - **Música (`MusicTab.qml`)**: selector de reproductores MPRIS (`playerctl`), visualizador de audio, temporizador de apagado de música, shuffle/loop, persistencia de favoritos/historial y letras sincronizadas/planas (LRCLIB / lyrics.ovh).
  - **Brillo (`BrightnessTab.qml`)**: control de brillo por hardware (`qdbus6` / `brightnessctl`), presets de uso, atenuación extra y filtro de luz nocturna (`gammastep`).
  - **Wi-Fi (`WifiTab.qml`)**: escaneo/conexión con `nmcli`, filtros de banda (2.4 GHz / 5 GHz / guardadas), bóveda de contraseña guardada bajo demanda con generador QR integrado, test de velocidad/ping y redes ocultas.
  - **Bluetooth (`BluetoothTab.qml`)**: activación de radio, escaneo y emparejamiento (`bluetoothctl`), iconos vectoriales por tipo de dispositivo (`BtDeviceIcon.qml`) y gestión de perfiles/confianza.
  - **Ajustes (`SettingsTab.qml`)**: modo no molestar, touchpad tap-to-click, esquema claro/oscuro de Plasma, selector de 11 wallpapers (`resources/wallpapers/`), auto-ocultar Dock/barra superior, fijar panel, OSD e historial del portapapeles de MINATO (opt-in, ver abajo) y limpieza de caché/papelera.
- **Widgets y paneles reutilizables (`src/widgets/`, `src/dashboard/{CalendarPanel,SessionBar,IndependentPanel}.qml`, `src/modules/HomeTab.qml`)**: conservados y con rutas/imports actualizados para uso modular futuro o composición personalizada.

---

## Dependencias del sistema (runtime en Linux)

No hace falta memorizarlas: el chequeo integrado dice qué tienes, qué falta,
para qué sirve cada cosa y qué paquete de Kubuntu/Ubuntu la trae. **No
instala nada por su cuenta.**

```bash
bash scripts/system/check-dependencies.sh
```

- **Críticas** (sin ellas no arranca): `bash`, `python3` y `quickshell`
  (Qt 6 / Wayland). Ojo: `quickshell` no siempre está en los repositorios
  apt de Kubuntu; comprueba `apt search quickshell` o sigue la documentación
  oficial del proyecto Quickshell.
- **Recomendadas** (cada una habilita una función; sin ella esa función se
  degrada, el shell arranca igual): herramientas de Plasma 6 (`qdbus6`,
  `gdbus`, `kscreen-doctor`, `plasmawindowed`, `plasma-apply-*`,
  `kreadconfig6`/`kwriteconfig6`, `kcmshell6`, `systemsettings`), red y
  Bluetooth (`nmcli`, `bluetoothctl`, `rfkill`, `ping`, `curl`), audio y
  pantalla (`wpctl`, `pactl`, `playerctl`, `gammastep`, `brightnessctl`,
  `powerprofilesctl`), sesión y utilidades (`systemctl`, `loginctl`,
  `flock`, `setsid`, `notify-send`, `wl-copy` o `xclip`).
- **Opcionales** según tu equipo: `ddcutil`, `easyeffects`, `sensors`,
  `nvidia-smi`, `iw`.

---

## Instalación y primer arranque (KDE Plasma 6, Wayland)

Pensado para que un clon limpio en otro Kubuntu arranque siguiendo solo
esta guía, o falle diciendo exactamente qué dependencia falta. Nada de
`sudo` salvo que tú decidas instalar paquetes del sistema.

### 1. Clonar y comprobar dependencias

```bash
git clone https://github.com/josuepm2007-dot/MINATO-NEXUS.git
cd MINATO-NEXUS
bash scripts/system/check-dependencies.sh   # informa, no instala nada
bash start-minato.sh --check                # estructura + dependencias
```

Si falta algo, el chequeo sugiere el paquete de Kubuntu/Ubuntu; instalarlo
es decisión tuya, p. ej. `sudo apt install network-manager bluez playerctl`
(solo los que te falten). `quickshell` puede no estar en apt según tu
versión de Kubuntu: mira la nota que imprime el chequeo.

### 2. Primer arranque

```bash
bash start-minato.sh
```

Funciona aunque los scripts no tengan permiso de ejecución (todo se invoca
con `bash`/`python3` explícitos) y **no escribe nada dentro del
repositorio**: tu configuración se crea fuera, en

```text
~/.config/minato-nexus/config.json   # clima, pantalla, Bóveda (editable)
~/.config/minato-nexus/apps.json     # apps fijadas de tu Dock
~/.cache/minato-nexus/apps-catalog.json  # catálogo generado de tu equipo
~/.local/state/minato-nexus/minato-shell.log
```

(respetando `XDG_CONFIG_HOME`/`XDG_CACHE_HOME`/`XDG_STATE_HOME`). Si falta
una dependencia crítica, el lanzador lo dice en español y sale limpio, sin
stack trace; si faltan recomendadas, avisa y arranca igual.

Para detener solo MINATO sin afectar Plasma:

```bash
bash start-minato.sh --stop     # o: bash scripts/system/stop-minato.sh
bash start-minato.sh --status
```

### 3. Configuración personal (opcional)

Edita `~/.config/minato-nexus/config.json` (plantilla comentada por campos
en `config/config.example.json`):

- `weather.query` / `weather.locationLabel`: tu ciudad para el clima.
  Vacío = la tarjeta de clima pide configurarla y no consulta nada.
- `display.preferredRefreshRates` / `display.resolution`: tasas de refresco
  ofrecidas en Ajustes (por defecto se detectan de tu pantalla).
- `vault.autoHideSeconds`: segundos antes de que la Bóveda Wi-Fi vuelva a
  ocultar contraseña/QR tras revelarlas (5–120, por defecto 15).

Las apps fijadas del Dock se editan desde el propio Dock y se guardan en
`~/.config/minato-nexus/apps.json`; `config/apps.json` del repo es solo la
plantilla inicial genérica. Para regenerar el catálogo de aplicaciones:

```bash
python3 scripts/applications/dock-manager.py --scan
```

### 4. Autoarranque opcional con `systemd --user`

Primero puedes ver la unidad que se instalaría, sin escribir nada:

```bash
bash scripts/system/install-autostart.sh --dry-run
bash scripts/system/install-autostart.sh
```

El instalador renderiza la plantilla `scripts/system/minato-shell.service`
con la ruta real del proyecto (funciona aunque la carpeta tenga espacios y
aunque los scripts no tengan `+x`) y respalda con marca de tiempo cualquier
unidad previa antes de reemplazarla. Nunca toca `plasmashell`.

Para quitar el autoarranque (también deja respaldo de la unidad):

```bash
bash scripts/system/uninstall-autostart.sh
```

### 5. Desinstalación y recuperación

1. Quita el autoarranque: `bash scripts/system/uninstall-autostart.sh`.
2. Detén MINATO: `bash start-minato.sh --stop`.
3. Borra la carpeta del proyecto si ya no lo quieres.
4. Opcional: borra tu configuración/caché/estado
   (`~/.config/minato-nexus`, `~/.cache/minato-nexus`,
   `~/.local/state/minato-nexus`).

Para restaurar el panel estándar de KDE Plasma si fuera necesario:
`bash scripts/system/install-autostart.sh --restore-plasma` (ver también
`docs/RECOVERY.md`).

### 6. Demo web (opcional, sin Plasma)

```bash
npm ci
npm run dev     # demo en http://localhost:3000
npm run lint    # typecheck TypeScript
npm run build   # build de producción en dist/ (no se versiona)
```

La demo usa datos de ejemplo genéricos y no necesita el catálogo de tu
equipo ni ninguna configuración personal.

### Lanzador estilo Kickoff y OSD

- **Lanzador**: botón Inicio del dock, botón ⌕ en la barra superior o
  atajo global recomendado **Meta+Espacio** (en *Preferencias del
  sistema → Atajos → Atajos personalizados* crea un atajo de comando
  con `qs ipc call launcher toggle`; si tu Quickshell se llama
  `quickshell`, usa ese binario, con MINATO en marcha). Como el menú
  de KDE: tu avatar y nombre arriba con «Buscar...», columna de
  **Favoritos**, **Todas las aplicaciones** y las categorías reales de
  tus `.desktop` (Desarrollo, Gráficos, Internet, Juegos, Multimedia,
  Oficina, Sistema, Utilidades…), rejilla de aplicaciones a la
  derecha (clic abre; **clic derecho fija/quita del Dock**), pestaña
  **Lugares** (Inicio, Descargas, Documentos, Imágenes, Música,
  Vídeos) y acciones de sesión (Reposo, Reiniciar, Apagar, Sesión,
  Bloquear; las destructivas piden confirmación con un segundo clic).
- **Buscador universal**: al escribir, resultados por categorías:
  **aplicaciones**, **Preferencias del sistema** (abre el módulo
  correcto), **ventanas abiertas** (Enter las enfoca), **lugares**,
  **portapapeles** (historial opt-in, ver abajo), **acciones y ayuda
  de MINATO** (abrir pestañas, auto-ocultar barras/dock, OSD, detener
  MINATO con confirmación, ayuda y README) y **calculadora** (escribe
  `15*3` y Enter copia el resultado). ↑↓←→ para elegir, Enter para
  abrir/copiar/ejecutar, Esc para cerrar. Prueba: `wifi`,
  `portapapeles`, `ayuda`, `ventanas`, `15*3`.
- **Notificaciones**: las muestra **Plasma**, como siempre; MINATO no
  tiene servidor de notificaciones propio. Si quedara la bandera
  antigua `~/.config/minato-nexus/notifications-enabled`, ya no hace
  nada.
- **Historial del portapapeles** (toggle en Ajustes, **apagado por
  defecto** por privacidad): al activarlo, los textos que copies se
  guardan (máx. 30) solo en `~/.cache/minato-nexus/clipboard-history.json`
  para buscarlos y recopiarlos desde el lanzador; nada se sincroniza ni
  sale del equipo. Ojo: si copias una contraseña con el historial
  activo quedará guardada hasta que lo limpies (busca «limpiar
  portapapeles» en el lanzador) o lo apagues. Ver `docs/PRIVACY.md`.
- **OSD de MINATO** (toggle en Ajustes, **apagado por defecto**): aviso
  flotante al cambiar volumen/brillo. Plasma ya muestra el suyo, así que
  al activarlo conviene apagar el OSD de Plasma (*Preferencias del
  sistema → Notificaciones*, desactiva el aviso en pantalla de
  volumen/brillo) para no ver doble aviso.

### Seguridad de contraseñas Wi-Fi

La contraseña nunca viaja como argumento de proceso (visible en `ps`/`/proc`): `NetworkService.qml` la envía por stdin a `scripts/network/wifi-connect.sh`, y este la entrega a `nmcli --ask` también por stdin. La suite de validación comprueba que ningún script ni QML pase secretos por argv. Además, la Bóveda (contraseña guardada y QR) está bloqueada por defecto: revelarla o copiarla exige confirmación explícita y se auto-oculta a los pocos segundos (`vault.autoHideSeconds`).

---

## Validación ejecutada

Ejecutar la suite estática local:

```bash
bash tests/validate.sh
```

**Alcance verificado**: sintaxis Bash (`bash -n`), compilación Python (`py_compile`), validez JSON, balance sintáctico básico de QML, resolución existente de todos los `import` relativos, `qmldir` y `Qt.resolvedUrl(...)`, permisos de ejecución, pruebas funcionales de scripts de telemetría/red/arranque y reglas de seguridad M-02.

**Pruebas pendientes en equipo con sesión gráfica**: en el entorno contenedorizado donde se ejecutó esta estabilización no están instalados `quickshell`, `qmllint`, `qml6` ni sesión Wayland/KDE Plasma; por tanto, la carga QML en tiempo real con `quickshell -p .` y la interacción visual deben validarse directamente en tu Kubuntu Plasma 6.

El **CI de GitHub** (`.github/workflows/ci.yml`) corre esta misma suite más el typecheck y build de la demo web en cada push y PR a `main`; `qmllint` corre como paso informativo no bloqueante hasta que exista la validación en Plasma real.

---

## Privacidad

Sin cuentas, sin telemetría y sin analítica. Las únicas consultas que salen a internet son puntuales y desactivables (clima solo si configuras tu ciudad, letras/carátulas solo con música en reproducción, un ping de latencia en la pestaña Wi-Fi), todas con timeout. Las contraseñas Wi-Fi nunca salen de tu equipo. Detalle completo en [`docs/PRIVACY.md`](docs/PRIVACY.md).

## Contribuir

Reglas del proyecto, validación previa y convención de commits legibles en [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Licencia y créditos

El código está bajo licencia **MIT** (ver [`LICENSE`](LICENSE)). Esa licencia no cubre las imágenes de `resources/`: el origen de cada wallpaper y fondo de módulo está documentado en [`docs/CREDITS.md`](docs/CREDITS.md) (varios quedan como «origen por confirmar» hasta verificarlos o reemplazarlos).
