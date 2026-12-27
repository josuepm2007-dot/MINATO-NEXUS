# MINATO-NEXUS v0.1.0-alpha — borrador de notas de release

> Estado: **preparada, no publicada** (2026-12-27). Este archivo es el
> texto listo para pegar en la release de GitHub cuando Josué decida
> crearla, tras cerrar los bloqueos de abajo. Nada de esto se ha
> publicado todavía: no hay tag ni release.

## Qué es

MINATO-NEXUS es un shell de escritorio personal para **KDE Plasma 6
(Wayland)**, construido con Quickshell (Qt 6 / QML): barra superior,
dock y un Centro de Control de seis pestañas (Inicio, Música, Wi-Fi,
Bluetooth, Brillo y Ajustes) conectado a herramientas reales del
sistema, con estética de cristal semitransparente y trío neón morado /
azul / azul eléctrico. Ningún script usa `sudo`.

Incluye además la **demo web oficial** (React + Vite) del mismo diseño,
como vitrina: no se conecta al sistema y no sustituye al shell.

![Escritorio de MINATO-NEXUS (demo web oficial)](assets/escritorio.png)

> Las capturas son de la demo web oficial, no del shell QML corriendo en
> Plasma. Las capturas reales llegarán con la validación en Plasma 6.

## Qué trae esta primera versión

- Arquitectura segura: contraseñas Wi-Fi solo por stdin, Bóveda Wi-Fi con
  confirmación y auto-ocultado, instalador con respaldo y desinstalador.
- Diseño con una sola fuente de verdad (`design/tokens.json` genera QML
  y CSS) y capa de servicios QML: las vistas presentan, los servicios
  hablan con el sistema.
- Portabilidad: configuración fuera del repo, chequeo de dependencias
  en español, lanzador que no escribe en el proyecto.
- Calidad: validación estática del proyecto, CI en GitHub Actions,
  privacidad y créditos declarados. Detalle por fases en `CHANGELOG.md`.

## Instalación

Requisitos: Kubuntu/KDE Plasma 6 en Wayland, `bash`, `python3` y
`quickshell` (puede no estar en apt según la versión; el chequeo lo
explica). El resto de herramientas son recomendadas por función.

```bash
git clone https://github.com/josuepm2007-dot/MINATO-NEXUS.git
cd MINATO-NEXUS
bash scripts/system/check-dependencies.sh   # informa, no instala nada
bash start-minato.sh --check
bash start-minato.sh
```

Guía completa (configuración, autoarranque, desinstalación y
recuperación) en el `README.md`.

## Limitaciones honestas de esta alpha

- **Sin validar en Plasma 6 real todavía** (Fase 1): arranque de
  principio a fin, las seis pestañas contra el sistema real y el
  autoarranque están por probar en un Kubuntu real. Por eso es alpha y
  no 1.0.0.
- **Assets por confirmar:** el origen de los wallpapers e imágenes de
  `resources/` no consta; la licencia MIT cubre el código, no esos
  archivos (ver `docs/CREDITS.md`). Confirmar o reemplazar antes de
  redistribuir como producto.
- **Subidas manuales pendientes:** `.github/workflows/ci.yml`,
  `.github/workflows/pages.yml` y las capturas de `docs/assets/` deben
  subirlas Josué a mano (la integración usada para publicar no tiene
  permiso de workflows ni lleva binarios). Hasta entonces el CI no
  corre en GitHub y las capturas del README no se ven en la web.

## Bloqueos antes de crear la release

1. [ ] Fase 1: validación en el Kubuntu real de Josué (arranque sin
       errores de consola, seis pestañas, autoarranque, capturas reales).
2. [ ] Origen/licencia de assets confirmado o assets reemplazados.
3. [ ] Subida manual de `ci.yml`, `pages.yml` y capturas de
       `docs/assets/`.
4. [ ] CI en verde en GitHub y demo de Pages desplegada.
5. [ ] Decisión de producto tomada (`docs/DECISION-PRODUCTO.md`).

## Cómo crear el tag y la release (cuando Josué decida)

Desde la web de GitHub, en el repo `josuepm2007-dot/MINATO-NEXUS`:

1. Pestaña **Releases** → **Draft a new release**.
2. En **Choose a tag**, escribe `v0.1.0-alpha` y elige
   **Create new tag: v0.1.0-alpha on publish**, apuntando a `main`.
3. Título: `MINATO-NEXUS v0.1.0-alpha`.
4. Descripción: pega las secciones «Qué es», «Qué trae», «Instalación»
   y «Limitaciones honestas» de este archivo (sin esta cabecera ni los
   bloqueos ya cerrados).
5. Marca **Set as a pre-release** (es alpha).
6. **Publish release**.

Para activar la demo en GitHub Pages (una sola vez):

1. Sube `.github/workflows/pages.yml` a `main` (web: *Add file →
   Create new file*, nombre `.github/workflows/pages.yml`, pega el
   contenido; o `git push` propio).
2. **Settings → Pages → Build and deployment → Source: GitHub Actions**.
3. La demo quedará en
   `https://josuepm2007-dot.github.io/MINATO-NEXUS/` y se redespliega
   en cada push a `main`.
