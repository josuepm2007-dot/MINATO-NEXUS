# Créditos y origen de los assets — MINATO-NEXUS

El **código** de MINATO-NEXUS está bajo licencia MIT (ver `LICENSE`).
Esa licencia **no cubre** las imágenes de `resources/`: son assets
visuales cuyo origen se documenta aquí, archivo por archivo. Donde dice
«origen por confirmar», no consta autor ni licencia en el repositorio:
antes de redistribuir el proyecto como producto (Fase 7) hay que
confirmar el origen de cada uno o reemplazarlo por material propio o
con licencia libre verificada.

## Fondos de módulo (`resources/images/`)

Imagen de fondo de cada pestaña del Centro de Control (se ve a través
de las tarjetas de cristal). Se puede reemplazar cada archivo por otro
con el mismo nombre sin tocar código; el punto único de rutas es
`design/tokens.json`.

| Archivo | Uso | Origen |
|---|---|---|
| `fondo.jpg` | Fondo general / paneles auxiliares | Origen por confirmar |
| `musica.png` | Pestaña Música | Origen por confirmar |
| `wifi.png` | Pestaña Wi-Fi | Origen por confirmar |
| `blutu.png` | Pestaña Bluetooth | Origen por confirmar |
| `brillo.png` | Pestaña Brillo | Origen por confirmar |
| `ajustes.png` | Pestaña Ajustes | Origen por confirmar |
| `brillo_fondo.jpg` | Sin uso actual (inventario Fase 3, decisión pendiente) | Origen por confirmar |

## Wallpapers (`resources/wallpapers/`)

Colección de 11 fondos de escritorio seleccionables desde Ajustes.

| Archivo | Origen |
|---|---|
| `wp_azul.jpg` | Origen por confirmar |
| `wp_cyber.jpg` | Origen por confirmar |
| `wp_estacion.jpg` | Origen por confirmar |
| `wp_fuji.jpg` | Origen por confirmar |
| `wp_lluvia.jpg` | Origen por confirmar |
| `wp_luna_roja.jpg` | Origen por confirmar |
| `wp_paraguas.jpg` | Origen por confirmar |
| `wp_pueblo.jpg` | Origen por confirmar |
| `wp_ramen.jpg` | Origen por confirmar |
| `wp_sakura.jpg` | Origen por confirmar |
| `wp_torii.jpg` | Origen por confirmar |

## Capturas del README (`docs/assets/`)

Capturas de la **demo web oficial** del proyecto, generadas por el
propio equipo de desarrollo (2026-12-27). No son capturas del shell
QML real; esas llegarán con la validación en Plasma 6 (Fase 1).
Mismo régimen que el código del proyecto.

## Iconos y fuentes

- Los iconos de aplicaciones y del sistema provienen del tema de
  iconos de KDE Plasma del equipo donde corre el shell
  (`Quickshell.iconPath(...)`); no se redistribuyen en este repo.
- La demo web carga las fuentes Plus Jakarta Sans y JetBrains Mono
  desde Google Fonts (ambas con licencia SIL Open Font License).
  El shell QML usa las fuentes del sistema.
