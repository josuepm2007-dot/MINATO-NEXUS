# Sincronización QML ↔ demo web — una sola fuente de verdad

> Fase 3 del plan de mejoras (2026-12-27). Objetivo: que el diseño viva en
> **un solo lugar** y ambas mitades deriven de ahí, en vez de espejar a mano
> cada cambio como pasó en la Fase 2.

## La regla

La **demo web es vitrina y laboratorio visual**: refleja el diseño aprobado
del shell QML, no inventa funciones ni paleta propia. El producto real es el
shell QML (`src/`); la demo (`web/`) existe para visualizar e iterar sin
Plasma 6. Ningún cambio visual queda en una sola mitad sin anotarlo aquí o
en el commit.

## Fuente única de tokens

```text
design/tokens.json                  ← EDITA SOLO ESTO
        │  python3 scripts/dev/generate-tokens.py
        ├──► resources/themes/Theme.qml        (archivo completo generado)
        ├──► web/index.css                     (bloque GENERATED TOKENS)
        └──► web/data/minatoData.ts            (TAB_BACKGROUNDS generado)
```

En `design/tokens.json` viven: el trío neón y sus derivados (suaves,
bordes, halo), neutros, estados, opacidades de las cajas (OPACAS,
0.97-0.98: el fondo no se ve a través de ellas), estilo de fondo general
de módulos (`moduleBackgroundStyle`: `gradient` por defecto, `image`
atenuada o `pattern` de puntos) e imagen por módulo, tipografía,
espaciado, radios y medidas de shell. Los archivos
generados llevan cabecera «GENERADO desde design/tokens.json — NO EDITAR A
MANO» (o marcadores `BEGIN/END GENERATED TOKENS`).

**Verificación automática:** `tests/validate.sh` corre el generador en modo
`--check` (regenera en memoria y compara). Si editas un archivo generado a
mano, o cambias `tokens.json` sin regenerar, la validación **falla** y dice
qué archivo está desincronizado. La regla M-03 también lee los colores del
trío desde `tokens.json`, ya no hay hex duplicados en la validación.

### Flujo para cambiar el diseño

1. Edita `design/tokens.json`.
2. `python3 scripts/dev/generate-tokens.py` (idempotente).
3. `bash tests/validate.sh` + `npm run lint && npm run build`.
4. Capturas de la demo para aprobar el cambio visual.
5. Commit con ambas mitades regeneradas en el mismo commit.

### Excepciones documentadas (no son desincronía)

| Excepción | Dónde | Por qué |
|---|---|---|
| `--text-muted` web `#9AA7BE` vs QML `#8B96AC` | `webOverrides` en tokens.json | Legibilidad sobre cristal con backdrop-blur en web |
| Glow web `rgba(...,0.65)` box-shadow vs QML borde halo alfa `#80` | `webOverrides` + CSS manual bajo el bloque generado | Misma intención, distinta técnica por plataforma |
| Blur, sombras neón, velo de módulo, sliders Kelvin | `web/index.css` fuera del bloque generado | Solo existe en web; en QML la caja opaca es alfa 0.97-0.98 + borde |
| Gradiente Kelvin cálido→frío | Componentes de Brillo (ambas mitades) | Representa temperatura, no es decoración |
| Popups/tooltips del Dock QML al 97 % de opacidad | `src/dashboard/Dock.qml` | Coherentes con las cajas opacas (token glassDockOpacity) |
| Literales de color dentro de componentes | `src/**/*.qml`, `web/components/**` | Deuda conocida: aún hay hex/rgba del trío escritos en componentes. No añadas nuevos: usa `Theme.*` en QML y variables CSS en web. Migrarlos es trabajo futuro acotado |

## Qué se espeja y qué no

| Se espeja (mismo commit) | No se espeja |
|---|---|
| Tokens de diseño (vía tokens.json) | Llamadas al sistema: solo QML + `scripts/` |
| Imagen de fondo por módulo (vía tokens.json) | Datos de ejemplo de la demo (`web/data/`) |
| Estructura de pestañas y controles visibles | Estados vacíos/error: misma idea, texto puede variar |
| Textos de interfaz y formato 24 h | Blur/glow web vs borde halo QML (excepción arriba) |
| Correcciones de desborde/alineación | Comportamiento real (Wi-Fi, Bluetooth…): la demo simula |
| Barrera de la Bóveda Wi-Fi (confirmación + auto-ocultado) | Configuración de usuario real: la demo usa datos de ejemplo genéricos, nunca `~/.config/minato-nexus` ni el catálogo del equipo |

### Checklist por cambio visual

- [ ] ¿El cambio es de tokens? → `design/tokens.json` + regenerar + validar.
- [ ] ¿Toca layout/textos de una pestaña? → mismo cambio en la otra mitad,
      o anotar aquí por qué no aplica.
- [ ] ¿Añade un color/medida? → token nuevo en tokens.json, nunca literal
      suelto en un componente.
- [ ] ¿Añade una imagen? → `resources/images/` (Vite sirve `resources/`
      como publicDir: la demo usa el mismo archivo, **no** copies a `public/`).
- [ ] Capturas de la demo si el cambio se ve; validación en verde.

## Capa de servicios QML (Fase 5)

La Fase 5 movió procesos/comandos/parseo de las vistas activas a
`src/services/` (ver `docs/ARCHITECTURE.md` §7). Es un cambio interno del
shell QML: la demo web no se toca y no hay nada que espejar, porque el
comportamiento visible no cambia. Si un servicio cambia un comportamiento
visible (textos, estados, intervalos que se notan), ese cambio sí se espeja
en la demo o se anota aquí como excepción.

## Inventario de huérfanos (decisión de Josué, Fase 3)

Los huérfanos claros (`public/assets/aistudio/` y `metadata.json`) se
borraron el 2026-12-27 con aprobación de Josué, junto con los alias de
Theme. El resto de grupos sigue esperando decisión: borrar, archivar o
conservar.

| Grupo | Estado verificado | Recomendación |
|---|---|---|
| ~~`public/assets/aistudio/` (3 PNG, ~2,0 MB)~~ | Sin ninguna referencia en código; Vite ni siquiera usa `public/` (publicDir es `resources/`) | **Borrado el 2026-12-27** con aprobación de Josué; `public/` quedó prohibido en la validación |
| `resources/images/brillo_fondo.jpg` (~2,4 MB) | Sin referencias en código (solo mención en AUDIT_REPORT, que decidió conservarlo como activo) | **Decidir**: o es el fondo futuro de Brillo (apuntarlo en tokens.json) o sale del repo; hoy es peso muerto |
| Imágenes duplicadas QML/web | **No existen**: la demo sirve `resources/` directo; no hay `public/images/` | Nada que hacer; mantener la regla de no copiar |
| `src/widgets/` (5 widgets, 707 líneas) | Ninguno se instancia desde el shell; solo `CalendarPanel` usa `CalendarWidget` | **Archivar o componer**: si no habrá widgets de escritorio, mover a `archive/` o borrar; conservarlos «por si acaso» confunde |
| `src/dashboard/CalendarPanel.qml`, `SessionBar.qml`, `IndependentPanel.qml` (834 líneas) y `src/modules/HomeTab.qml` (979 líneas) | No se instancian desde `shell.qml`/`MainDashboard`; son paneles alternativos de versiones previas | **Archivar**: `IndependentPanel`+`HomeTab` duplican el Centro de Control; si Josué quiere rescatar ideas, que sea desde el archivo, no conviviendo con el código vivo |
| Alias viejos en Theme (`cyan`, `blue`, `violet`, `lilac`, `magenta`, `emerald`, `amber`) | Cero usos en todo el repo (grep exhaustivo 2026-12-27) | **Ya retirados** en la Fase 3 al generar Theme.qml desde tokens.json; sin cambio visual |
| Nombres locales heredados `cPink`/`cViolet`/`cPurple`/`cEdgeCyan` | Viven solo dentro de `HomeTab`/`IndependentPanel` (inactivos) | Se resuelven solos con la decisión de archivar esos paneles; no tocar antes |
| ~~`metadata.json` (raíz)~~ | Metadato de AI Studio, sin uso en build ni shell | **Borrado el 2026-12-27** con aprobación de Josué, junto con `public/assets/aistudio/` |

## Configuración de usuario (Fase 4)

Lo personal ya no vive en el repo: clima, pantalla y Bóveda se configuran
en `~/.config/minato-nexus/config.json` (plantilla
`config/config.example.json`), las apps fijadas en
`~/.config/minato-nexus/apps.json` y el catálogo generado en
`~/.cache/minato-nexus/apps-catalog.json`. La demo web **no** importa
ninguno de esos archivos: sus datos de ejemplo genéricos viven en
`web/data/minatoData.ts`, así un clon limpio compila sin catálogo del
equipo. La validación (`check_portability_rules`) falla si reaparecen
rutas/ciudad/modelo personales en código o si la demo vuelve a importar
`config/apps*.json`.
