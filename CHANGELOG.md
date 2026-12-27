# Registro de cambios — MINATO-NEXUS

Todos los cambios notables de este proyecto se documentan en este archivo.

El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/)
y el proyecto usa [versionado semántico](https://semver.org/lang/es/).
La versión vigente vive en `package.json` (y su espejo en
`package-lock.json`); este archivo y las notas de release deben coincidir
con ella (la validación lo comprueba).

## [Sin publicar]

### Pendiente antes de publicar la primera versión

- Validación del shell en un Kubuntu real con Plasma 6 (Fase 1).
- Confirmar el origen/licencia de wallpapers e imágenes, o reemplazarlos
  (ver `docs/CREDITS.md`).
- Subida manual de `.github/workflows/ci.yml`,
  `.github/workflows/pages.yml` y las capturas de `docs/assets/`, y CI en
  verde en GitHub.

## [0.1.0-alpha] - pendiente de publicación

Primera versión preparada (2026-12-27). Es **alpha** a propósito: el
shell consolidado aún no se ha validado de principio a fin en una sesión
Plasma 6 real (Fase 1). Notas completas en
`docs/RELEASE-v0.1.0-alpha.md`.

### Añadido

- **Fase 0 — Arquitectura segura:** contraseñas Wi-Fi solo por stdin
  (nunca como argumento visible), instalador de autoarranque con respaldo,
  `--dry-run` y desinstalador, documentación fiel a la estructura real.
- **Fase 2 — Pulido visual:** trío neón (morado/azul/azul eléctrico),
  cajas de cristal semitransparente, imagen de fondo por módulo, escala
  tipográfica y de espaciado única, estados vacíos diseñados.
- **Fase 3 — Una sola fuente de verdad:** `design/tokens.json` genera el
  tema QML y el CSS de la demo; la validación falla si se desincronizan.
- **Fase 4 — Portabilidad:** configuración de usuario fuera del repo
  (`~/.config/minato-nexus/`), chequeo de dependencias en español que no
  instala nada, lanzador que no escribe en el proyecto y Bóveda Wi-Fi con
  confirmación y auto-ocultado.
- **Fase 5 — Capa de servicios QML:** 9 servicios en `src/services/`
  hablan con el sistema; las vistas activas solo presentan.
- **Fase 6 — Calidad y presentación:** CI en GitHub Actions, README como
  portada con capturas de la demo, créditos de assets, privacidad
  declarada, timeouts en toda llamada externa y guía de contribución.
- **Fase 7 — Producto mostrable (preparación):** esta versión y su
  changelog, demo web lista para GitHub Pages y nota de decisión de
  producto (`docs/DECISION-PRODUCTO.md`).

### Limitaciones conocidas

- Sin validar aún en Plasma 6 real: arranque, las seis pestañas contra el
  sistema, autoarranque y capturas reales están pendientes (Fase 1).
- Las capturas del README son de la demo web oficial, no del shell real.
- El origen de los wallpapers e imágenes de `resources/` está por
  confirmar; la licencia MIT cubre el código, no esos assets.
