# Plan de mejoras por fases — MINATO-NEXUS

> Objetivo: pasar de shell personal impresionante a producto pulido y mostrable,
> sin romper lo que ya funciona. Regla de oro: **edición antes que expansión**
> (recortar, consolidar y validar antes de agregar funciones nuevas).

## Reglas de trabajo (acordadas con Josué, 2026-12-27)

- Todos los cambios se hacen en esta misma carpeta del proyecto, sin copias sueltas.
- Cambios pequeños y verificados paso a paso; si algo se rompe, se arregla antes de seguir.
- Nada se sube a GitHub sin aprobación de Josué (modificar → probar → mostrar resumen/diff → subir).
- Cada fase visual termina con capturas de la demo web para iterar sobre lo que se ve.
- Lo que necesite Plasma 6 real se prueba en el Kubuntu de Josué; no se fuerza a ciegas.

## Estado al iniciar el plan

- Shell QML (Quickshell/Plasma 6) funcional contra herramientas reales del sistema.
- Demo web oficial (React+Vite) que simula el escritorio.
- Mejora de arquitectura ya aplicada en local (pendiente de commit): secretos Wi-Fi
  fuera de argv, instalador con respaldo/dry-run/desinstalador, documentación fiel,
  catálogo generado fuera de Git, lockfile web y reglas de arquitectura en la validación.
- Validación estática en verde (`tests/validate.sh`); demo web con typecheck y build en verde.
- Pendiente crítico: la versión consolidada aún no ha arrancado en Plasma 6 real.

---

## Fase 0 — Cerrar la base (publicada en GitHub el 2026-12-27)

**Objetivo:** dejar el repositorio honesto y seguro antes de seguir creciendo.

- [x] Contraseña Wi-Fi fuera de los argumentos visibles (stdin).
- [x] Instalador con respaldo, rutas con espacios y desinstalador.
- [x] Documentación fiel a la estructura real (incluida la demo web).
- [x] Higiene: catálogo generado fuera de Git, lockfile, permisos de ejecución.
- [x] Revisar el diff completo y subir a GitHub con un commit (aprobación de Josué).

**Aceptación:** `tests/validate.sh` en verde y commit publicado.

## Fase 1 — Validación en el Kubuntu real

**Objetivo:** comprobar que el shell real arranca y funciona; todo lo demás depende de esto.

- [ ] Arrancar con `quickshell -p .` en Plasma 6 (Wayland) y registrar errores de consola QML.
- [ ] Probar cada pestaña contra el sistema real: Inicio, Música, Wi-Fi (conectar con clave,
      red oculta, copiar de la Bóveda, hotspot), Bluetooth, Brillo y Ajustes.
- [ ] Probar instalación y desinstalación reales del autoarranque, y la recuperación
      (`docs/RECOVERY.md`) sin perder el panel de Plasma.
- [ ] Tomar capturas reales del shell y guardarlas para el README (Fase 6).
- [ ] Anotar cada fallo como issue/tarea con evidencia (log + captura) antes de corregirlo.

**Aceptación:** shell arranca sin errores de consola; las 6 pestañas responden;
autoarranque instala/desinstala limpio. **Responsable:** Josué en su máquina, Ash corrige.

## Fase 2 — Sistema de diseño y pulido visual (publicada en GitHub el 2026-12-27, aprobada por Josué)

**Objetivo:** que se vea profesional, no solo llamativo. Menos densidad, más jerarquía.

- [x] **Trío neón** (pedido por Josué el 2026-12-27: «más neón, de 3 colores
      distintos: azul, morado, azul eléctrico, más transparentes»; antes fue
      un solo acento violeta neón ese mismo día). Reparto con criterio:
      morado `#BF6BFF` (fuerte `#9333EA`) = acento principal (pestaña activa,
      selección, toggles encendidos, botón primario, foco); azul eléctrico
      `#00E5FF` = datos/valores vivos (cifras %, °C, Mbps, sliders, anillos
      de progreso, indicadores en vivo); azul neón `#2E9BFF` = secundario/
      informativo (iconos de sección, etiquetas de grupo, bordes finos de
      tarjetas, acciones secundarias). Gradientes morado → azul eléctrico y
      glow de borde más marcado en activos. Verde/ámbar/rojo en tono neón
      sobrio, solo para estados reales. Excepción funcional: gradiente Kelvin.
      Tokens en `Theme.qml` (`accent`/`accentBlue`/`accentElectric`, con alias
      viejos de compatibilidad) y regla M-03 de la validación exigiendo los tres.
- [x] Cajas de **cristal semitransparente**, un escalón más (2026-12-27):
      tarjetas ~35 %, panel ~48 %, barra ~45 % y dock ~48 % de opacidad con
      borde fino azul neón, para que la imagen de fondo de cada módulo se vea
      a través sin perder legibilidad.
- [x] Corrección Wi-Fi «Opciones avanzadas» (Josué vio los botones salidos de
      su contenedor el 2026-12-27): en QML la fila era un `Row` con anchos
      calculados a mano y toggles sin tamaño declarado al layout; ahora es
      `RowLayout` con tercios exactos contenidos en la tarjeta. Misma
      auditoría: ecualizador de Música, chips de la Bóveda Wi-Fi (ahora
      `Flow`), menú contextual y gestor del Dock acotados, textos largos
      con elide (SSID, MAC, IPs, pestañas).
- [x] Imagen de fondo por módulo en un punto único: QML en `Theme.qml`
      (`bgOverview`, `bgMusic`, `bgBrightness`, `bgWifi`, `bgBluetooth`,
      `bgSettings` + `moduleBgOpacity`) y demo web en `TAB_BACKGROUNDS`
      (`web/data/minatoData.ts`) + `--module-bg-opacity` (`web/index.css`).
      Para poner otra imagen: reemplazar el archivo en `resources/images/`
      (y su espejo en `public/images/`) o cambiar la ruta en ese punto.
- [x] Escala tipográfica (11/12/13/15/18/24/32) y de espaciado (4/8/12/16/20/24) única
      en `resources/themes/Theme.qml`, reflejada como variables CSS en `web/index.css`.
- [x] Desaturar la pestaña Inicio: textos más grandes (nada bajo 11 px en la demo),
      más aire entre tarjetas y calendario compacto que ya no ocupa un tercio del panel.
- [x] Corregir detalles que delatan la demo: sin textos cortados en vistas principales,
      hora en 24 h en barra y panel, fuera los avisos de "referencia web/demo".
- [x] Estados vacíos y de error diseñados (sin Wi-Fi, sin música, sin Bluetooth).
- [x] Capturas antes/después de cada vista para aprobar el cambio visual
      (variante neón + cristal en `minato-nexus-capturas/fase2-neon/`).
- [ ] Validación visual del QML real en Plasma 6 (con la Fase 1, en el Kubuntu de Josué):
      import de Theme en Bar/Dock/MainDashboard y densidad de Inicio a ancho mínimo.

**Aceptación:** Centro de Control legible de un vistazo; una sola paleta;
cero textos cortados en las vistas principales.

## Fase 3 — Una sola fuente de verdad (QML ↔ demo web) (publicada en GitHub el 2026-12-27, aprobada por Josué; huérfanos claros borrados, resto del inventario pendiente de su decisión)

**Objetivo:** que mantener dos implementaciones deje de ser la mayor deuda.

- [x] Declarar la demo como vitrina: refleja el diseño aprobado, no inventa funciones
      (`docs/SYNC.md`).
- [x] Tokens de diseño compartidos desde una única definición: `design/tokens.json`
      (trío neón, neutros, estados, cristal, fondos de módulo, tipografía, espaciado,
      radios) + generador `scripts/dev/generate-tokens.py` que produce
      `resources/themes/Theme.qml`, el bloque de variables de `web/index.css` y
      `TAB_BACKGROUNDS`. La validación falla si algo se desincroniza; la regla M-03
      lee los colores desde la fuente única. Sin cambio visual (valores migrados tal cual;
      alias viejos de Theme retirados tras verificar cero usos).
- [x] Checklist de sincronización en `docs/SYNC.md`: qué se espeja, qué no, excepciones
      documentadas y flujo «tokens.json → regenerar → validar → capturas».
- [ ] Decidir el destino de los huérfanos inventariados en `docs/SYNC.md`
      (`resources/images/brillo_fondo.jpg`, `src/widgets/`,
      `CalendarPanel`, `SessionBar`, `IndependentPanel`, `HomeTab`):
      componerlos, archivarlos o eliminarlos con registro. **Decisión de Josué**
      pendiente. Los huérfanos claros (`public/assets/aistudio/` y
      `metadata.json`) se borraron el 2026-12-27 con su aprobación.

**Aceptación:** ningún cambio visual queda en una sola mitad sin anotarlo;
sin archivos huérfanos sin decidir (inventario listo, decisión pendiente).

## Fase 4 — Portabilidad e instalación amable (publicada en GitHub el 2026-12-27, aprobada por Josué; validación real pendiente junto a la Fase 1 en su Kubuntu)

**Objetivo:** que funcione en otra máquina sin editar código.

- [x] Fuera lo atado a la máquina de Josué: rutas de apps (`/snap/bin/firefox`,
      `/usr/share/code/code`) → comandos por nombre en la plantilla
      `config/apps.json` y apps reales en `~/.config/minato-nexus/apps.json`;
      ciudad del clima (Nobol) → `weather.query/locationLabel` en
      `~/.config/minato-nexus/config.json` (vacío = no consulta y pide
      configurarla); modelo de laptop (XTRATECH/BOE/i3, 60/48 Hz, 1080p
      fijo) → detección de `kscreen-doctor` + `display.preferredRefreshRates`.
      Catálogo generado a `~/.cache/minato-nexus/`, estado/log a
      `~/.local/state/minato-nexus/`, banderas Dock/panel a
      `~/.config/minato-nexus/` (con lectura heredada). Demo web con datos
      de ejemplo genéricos, sin importar el catálogo del equipo.
- [x] Comprobación de dependencias (`scripts/system/check-dependencies.sh`):
      críticas/recomendadas/opcionales en español, para qué sirve cada una
      y paquete Kubuntu/Ubuntu sugerido; no instala nada. Integrada al
      lanzador: si falta una crítica, mensaje amable y salida limpia.
- [x] El lanzador no modifica el repo: sin `chmod +x` masivo (todo con
      `bash`/`python3` explícitos; un clon sin permisos arranca con
      `bash start-minato.sh`), catálogo/config/estado fuera del repo,
      servicio systemd vía `/bin/bash`.
- [x] Bóveda Wi-Fi con barrera extra: contraseña y QR bloqueados por
      defecto, confirmación explícita para revelar/copiar y auto-ocultado
      (`vault.autoHideSeconds`, 15 s por defecto), en QML y demo web.
- [x] Guía de instalación en README probada en limpio simulado en `/tmp`
      (clon sin `+x`, HOME temporal, `--check`, dependencias, dry-run de
      autoarranque y build de la demo sin catálogo personal).
- [ ] Validación real en el Kubuntu de Josué (con la Fase 1): arranque
      Plasma 6, migración de su configuración y Bóveda real.

**Aceptación:** clon limpio en otro Kubuntu arranca siguiendo solo el README,
o falla diciendo exactamente qué dependencia falta. (Simulado en `/tmp`;
falta la prueba real de la Fase 1.)

## Fase 5 — Capa de servicios QML (publicada en GitHub el 2026-12-27, aprobada por Josué; validación real pendiente junto a la Fase 1 en su Kubuntu)

**Objetivo:** adelgazar las pestañas monolito (800–2.000 líneas) sin romper nada.
Detalle en `docs/ARCHITECTURE.md` §7.

- [x] Servicio de sistema (`SystemService`: telemetría, clima, mini-MPRIS,
      toggles) fuera de la pestaña Inicio; `BarService` para la barra
      (su `monitor.sh` difiere del de Inicio, no se unificó a ciegas).
- [x] Servicios de red (`NetworkService` Wi-Fi/Bóveda con secreto por stdin,
      `BluetoothService`) dejando `WifiTab`/`BluetoothTab` como vista.
- [x] Servicios de medios y pantalla (`MediaService` MPRIS/volumen/EQ/letras,
      `DisplayService` brillo/Kelvin/Hz) y de ajustes/sesión/dock
      (`SettingsService`, `SessionService`, `DockService`).
- [x] Pestañas y dashboard activos solo presentan; los `Process` viven en
      `src/services/` (instancia por consumidor, no singleton, para preservar
      el ciclo de sondeo ligado a visibilidad sin runtime para validar).
      Regla en la validación: vistas activas sin `Process`/`execDetached`/
      comandos directos y servicios sin UI, probada con violación deliberada.
- [ ] Validar en Plasma real tras la extracción (Fase 1 como red de
      seguridad): arranque sin errores de consola, cada servicio contra el
      sistema real y `qmllint`. Excepciones inactivas documentadas:
      `HomeTab`, `IndependentPanel` y `src/widgets/` conservan sus
      `Process` hasta que Josué decida su destino (inventario Fase 3).

**Aceptación:** ninguna vista activa invoca comandos del sistema
directamente (comprobado por validación); falta el arranque real en verde.

## Fase 6 — Calidad invisible y presentación (publicada en GitHub el 2026-12-27, aprobada por Josué; capturas del README pendientes de subida manual por Josué y `.github/workflows/ci.yml` pendiente de subida: la integración de GitHub no tiene permiso de workflows, así que el CI aún no corre en GitHub)

**Objetivo:** que el repo demuestre el mismo nivel que la interfaz.

- [x] CI en GitHub (`.github/workflows/ci.yml`): `tests/validate.sh`
      (incluye chequeo de tokens) + demo web (`npm ci`, lint, build) en
      push/PR a `main`. `qmllint` como paso informativo no bloqueante:
      sin Quickshell ni imports del shell en el runner, sus avisos solo
      se pueden juzgar en Plasma real (Fase 1); pasará a obligatorio
      tras esa validación.
- [x] Capturas en el README (`docs/assets/`, escritorio + Inicio +
      Música + Wi-Fi del trío neón, optimizadas a 1280×720), declaradas
      como capturas de la demo web oficial; las reales del shell siguen
      pendientes de la Fase 1. Los PNG no viajan por la subida snapshot
      de texto: quedan en local para subida manual de Josué una vez
      (web de GitHub o `git push` propio).
- [x] Créditos/origen de wallpapers e imágenes en `docs/CREDITS.md`;
      la licencia MIT no cubre assets de terceros (origen por confirmar
      archivo por archivo; LICENSE y README coherentes).
- [x] Privacidad declarada en `docs/PRIVACY.md`: qué sale a internet
      (clima wttr.in solo con ciudad configurada, letras LRCLIB/
      lyrics.ovh, carátulas Deezer/MPRIS, ping a 1.1.1.1, fuentes de la
      demo) y cómo desactivarlo. Timeouts en toda llamada externa
      (faltaba el `curl` de `scripts/audio/get-lyrics.sh`: ahora
      `--connect-timeout 3 --max-time 6`; el resto ya tenía 4–6 s).
- [x] Historial de commits incremental y legible: convención
      documentada en `CONTRIBUTING.md` (un cambio con sentido por
      commit, prefijo de fase/área), junto a reglas del proyecto.
- [x] README como portada (qué es, capturas, estado por fases,
      arquitectura en cinco líneas con servicios/tokens, privacidad,
      licencia) y reglas nuevas en la validación (CI y docs presentes,
      sin enlaces rotos en el README, timeouts obligatorios), probadas
      con violación deliberada.

**Aceptación:** CI en verde en cada push (se comprueba al subir);
README con capturas (pendiente subida manual de los PNG) y privacidad
declarada.

## Fase 7 — Producto mostrable (preparación publicada en GitHub el 2026-12-27, aprobada por Josué; release real bloqueada por la Fase 1, el origen de los assets y la subida manual de workflows/capturas; sin tag ni release creados)

**Objetivo:** cerrar como pieza de portafolio (y, si Josué quiere, para otros usuarios).

- [x] Versión preparada **`v0.1.0-alpha`** (no 1.0.0: falta la Fase 1),
      con fuente única en `package.json` (+ espejo en `package-lock.json`),
      `CHANGELOG.md` (Keep a Changelog, con sección «Sin publicar») y
      borrador de notas en `docs/RELEASE-v0.1.0-alpha.md` con los pasos
      exactos para crear tag/release en la web de GitHub. La validación
      comprueba la coherencia de versión entre archivos.
- [x] Guía de instalación probada en limpio simulado (2026-12-27, copia
      sin `.git`/`node_modules`/`dist`, scripts sin `+x`, HOME temporal,
      siguiendo el README al pie de la letra): chequeo de dependencias,
      `start-minato.sh --check` sin crear configuración, dry-run de
      autoarranque, `npm ci` + lint + build de la demo, y cero escrituras
      en el proyecto. Único fallo esperado: `tests/validate.sh` marca los
      4 enlaces a `docs/assets/*.png` porque las capturas aún no están en
      GitHub (subida manual pendiente); el CI fallará igual hasta subirlas.
- [x] Demo web lista para GitHub Pages: base configurable
      (`VITE_BASE_PATH` en `vite.config.ts`), assets con
      `import.meta.env.BASE_URL` (fondos generados desde tokens y
      wallpapers) y `.github/workflows/pages.yml` preparado en local.
      Build con base `/MINATO-NEXUS/` servido bajo esa subruta y
      verificado (página, JS, fondos y wallpapers responden 200). Falta
      la subida manual del workflow y activar Settings → Pages.
- [x] Nota de decisión en `docs/DECISION-PRODUCTO.md`: shell personal /
      producto para otros / ambos, con implicaciones de mantenimiento,
      soporte y assets, y recomendación razonada (ambos, alpha honesta).
      **Decisión de Josué pendiente.**
- [ ] **Bloqueos para la release real:** (1) Fase 1 en su Kubuntu con
      Plasma 6; (2) origen/licencia de wallpapers e imágenes confirmado
      o assets reemplazados (`docs/CREDITS.md`); (3) subida manual de
      `ci.yml`, `pages.yml` y las 4 capturas de `docs/assets/`;
      (4) CI en verde en GitHub y demo de Pages desplegada;
      (5) decisión de producto tomada.

**Aceptación:** alguien que no conoce el proyecto entiende qué es, lo ve en capturas
y puede instalarlo sin ayuda en menos de 15 minutos. (Preparación hecha;
aceptación completa al cerrar los bloqueos.)

---

## Orden y dependencias

```text
Fase 0 ──► Fase 1 ──► Fase 2 ──► Fase 3
              │          │
              ├────► Fase 5 (necesita runtime real para validar)
              │
Fase 4 ───────┴────► Fase 6 ──► Fase 7
```

- La Fase 1 desbloquea casi todo: sin arranque real validado, el resto es teoría.
- Las Fases 2 y 4 pueden avanzar en paralelo (diseño en demo web, portabilidad en scripts).
- La Fase 5 es la más delicada: solo con la red de seguridad de las Fases 1 y 6.

## Lo que NO haremos (por ahora)

- Agregar funciones nuevas antes de cerrar las Fases 0–2.
- Reescribir pestañas enteras sin runtime QML para validar.
- Borrar la demo web: es la vitrina y el laboratorio visual del proyecto.
- Subir nada a GitHub sin que Josué vea antes el resumen o el diff.
