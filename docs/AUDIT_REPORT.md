# Auditoría Integral y Registro de Reestructuración — MINATO

## 1. Respaldo previo verificado

Antes de modificar o eliminar archivos dentro del proyecto, se generó una copia completa del estado inicial fuera del repositorio:

- Archivo comprimido: `/tmp/MINATO_respaldo_20261226/MINATO_estado_inicial.tar.gz` (50 MB, excluyendo `node_modules` y `.git`)
- Listado del archivo tar: `/tmp/MINATO_respaldo_20261226/ARCHIVE_LIST.txt` (362 entradas)
- Manifiesto SHA-256: `/tmp/MINATO_respaldo_20261226/MANIFEST_INICIAL.sha256` (294 archivos verificados con `sha256sum -c`, código de salida `0`)

---

## 2. Estado inicial auditado

El directorio inicial contenía **294 archivos** (sin contar `node_modules/` ni `.git/`) distribuidos en versiones solapadas y copias de respaldo internas:

| Ubicación inicial | Archivos | Naturaleza real |
|---|---:|---|
| `Minato.2.0/linux-setup/MINATO-Shell/` | 54 | Implementación QML/Quickshell más completa, reciente y estructurada (6 pestañas ricas, `Theme.qml`, `GlassPanel.qml`, `BtDeviceIcon.qml`, 11 wallpapers, 7 imágenes, 9 scripts) |
| `MINATO-Shell/` (sin `backups/`) | 29 | Copia previa más antigua (pestañas con menos funciones y estructura plana mezclada) |
| `MINATO-Shell/backups/` | 116 | 99 respaldos históricos (`.bak*`, `.old`), archivos basura/vacíos (`=`, `0`, `ystemsettings --help`), `herramientas-auxiliares/` y `pruebas-historicas/` |
| `Minato.1.0/` | 50 | Prototipo web React+Vite (`src/`) + `linux-setup/` (QML antiguo + `install-autostart.sh` y `minato-shell.service`) |
| Raíz inicial | 13 | `shell.qml` monolítico antiguo (446 líneas), 8 copias `shell.qml*.bak`, `package.json` de `Minato.1.0`, `metadata.json`, `.gitignore` |
| `public/assets/aistudio/` | 10 | Imágenes `imagen_*.png` huérfanas sin referencias en el código |
| `.aistudio/` | 3 | Artefactos internos del entorno AI Studio (no pertenecen al código fuente; preservados intactos) |

---

## 3. Clasificación A / B / C / D

### A. CONSERVAR (desde `Minato.2.0/linux-setup/MINATO-Shell/`)
- **Núcleo y Dashboard**: `shell.qml`, `start-minato.sh`, `Bar.qml`, `Dock.qml`, `MainDashboard.qml`, `CalendarPanel.qml`, `SessionBar.qml`, `IndependentPanel.qml`.
- **Componentes y Tema**: `components/GlassPanel.qml`, `components/BtDeviceIcon.qml`, `config/Theme.qml`, `config/qmldir`.
- **Módulos funcionales**: `modules/OverviewTab.qml`, `modules/MusicTab.qml`, `modules/BrightnessTab.qml`, `modules/WifiTab.qml`, `modules/BluetoothTab.qml`, `modules/SettingsTab.qml`, `modules/HomeTab.qml`.
- **Widgets**: `widgets/CalendarWidget.qml`, `widgets/MediaPlayerWidget.qml`, `widgets/NetworkWidget.qml`, `widgets/SystemMonitorWidget.qml`, `widgets/VolumeWidget.qml`.
- **Scripts operativos**: `monitor.sh`, `wifi-connect.sh`, `wifi-info.sh`, `wifi-list.sh`, `wifi-speed.sh`, `get-lyrics.sh`, `dock-manager.py`, `minato-action.sh`, `minato-kickoff-toggle.sh`.
- **Recursos y Configuración**: 7 imágenes de interfaz (`ajustes.png`, `blutu.png`, `brillo.png`, `brillo_fondo.jpg`, `fondo.jpg`, `musica.png`, `wifi.png`), 11 wallpapers (`wp_*.jpg`), `apps.json` y `apps-catalog.json`.

### B. INTEGRAR
- `Minato.1.0/linux-setup/install-autostart.sh` → integrado y actualizado en `scripts/system/install-autostart.sh` para trabajar sobre la nueva jerarquía modular sin sobreescribir la raíz con copias planas.
- `Minato.1.0/linux-setup/minato-shell.service` → integrado y actualizado en `scripts/system/minato-shell.service`.
- Correcciones de enlace entre `MainDashboard.qml` ↔ `src/modules/`, `CalendarPanel.qml` ↔ `src/widgets/`, `SettingsTab.qml` ↔ `resources/wallpapers/`, `Bar.qml`/`Dock.qml` ↔ `scripts/` y `config/`.

### C. ELIMINAR (tras respaldo verificado)
- `Minato.2.0/` (directorio contenedor redundante una vez migrado su contenido a la raíz oficial).
- `MINATO-Shell/` completo (copia anterior más desactualizada + `MINATO-Shell/backups/` con 116 archivos históricos/basura/duplicados).
- `Minato.1.0/` completo (simulación web React/Vite desvinculada del shell Linux y versión QML 1.0 obsoleta).
- `ControlCenter.qml` (archivo vacío con el comentario `// Este componente ya no se usa, ahora todo está en MainDashboard/OverviewTab`).
- `shell.qml` monolítico antiguo de la raíz + 8 archivos `shell.qml*.bak`.
- `public/assets/aistudio/` (10 imágenes sin ninguna referencia en el proyecto).
- `package.json` de la raíz (solo apuntaba al workspace `Minato.1.0`).
- `scripts/__pycache__/dock-manager.cpython-311.pyc` (artefacto compilado de Python).

### D. REVISAR → Dictamen final
- `MINATO-Shell/backups/herramientas-auxiliares/action-runtime.js` y `kwin-controller.js`: scripts auxiliares de prueba KWin; `action-runtime.js` quedó completamente superado por `scripts/applications/minato-action.sh` y `kwin-controller.js` era solo un logger de diagnóstico manual. Clasificados finalmente en **C (eliminados tras respaldo)**.
- `MINATO-Shell/backups/pruebas-historicas/{kwin,test-toplevel}`: prototipos experimentales de D-Bus/Toplevel; reemplazados por `Bar.qml` y `minato-action.sh`. Clasificados finalmente en **C (eliminados tras respaldo)**.
- `HomeTab.qml`, `IndependentPanel.qml`, `CalendarPanel.qml`, `SessionBar.qml` y `src/widgets/*.qml`: aunque no son instanciados por `shell.qml` en el arranque por defecto, son módulos QML completos y reutilizables. Se decidió **CONSERVAR (A)** en `src/modules/`, `src/dashboard/` y `src/widgets/` corrigiendo sus `import` y rutas de imagen.
- `resources/images/brillo_fondo.jpg`: recurso gráfico alternativo de versiones previas de `BrightnessTab.qml`. Se decidió **CONSERVAR (A)** en `resources/images/` como activo disponible.
- `.aistudio/` y `metadata.json`: metadatos propios de la plataforma AI Studio; no forman parte de los scripts QML pero se mantienen intactos por restricción del entorno.
