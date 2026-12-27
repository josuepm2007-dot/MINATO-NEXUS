#!/usr/bin/env python3
"""Genera los tokens de diseño de ambas mitades desde design/tokens.json.

Fuente única de verdad (Fase 3, ver docs/SYNC.md). Produce:
  - resources/themes/Theme.qml          (archivo completo)
  - web/index.css                       (bloque entre marcadores GENERATED TOKENS)
  - web/data/minatoData.ts              (bloque TAB_BACKGROUNDS entre marcadores)

Uso:
  python3 scripts/dev/generate-tokens.py           # escribe los archivos
  python3 scripts/dev/generate-tokens.py --check   # no escribe; sale 1 si hay desincronía

Sin dependencias fuera de la stdlib. Idempotente: correrlo dos veces
seguidas no cambia nada la segunda vez.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOKENS_PATH = ROOT / "design" / "tokens.json"
THEME_PATH = ROOT / "resources" / "themes" / "Theme.qml"
CSS_PATH = ROOT / "web" / "index.css"
DATA_PATH = ROOT / "web" / "data" / "minatoData.ts"

CSS_BEGIN = "    /* BEGIN GENERATED TOKENS"
CSS_END = "    /* END GENERATED TOKENS */"
TS_BEGIN = "// BEGIN GENERATED TOKENS"
TS_END = "// END GENERATED TOKENS"

HEADER_QML = """// ============================================================
// GENERADO desde design/tokens.json — NO EDITAR A MANO.
// Para cambiar el diseño: edita design/tokens.json y corre
//   python3 scripts/dev/generate-tokens.py
// La validación (tests/validate.sh) falla si esto se desincroniza.
// Ver docs/SYNC.md.
// ============================================================
"""


def load_tokens() -> dict:
    return json.loads(TOKENS_PATH.read_text(encoding="utf-8"))


def fmt_real(value: float) -> str:
    """0.35 -> '0.35', 0.4 -> '0.40' (formato estable de Theme.qml)."""
    return f"{value:.2f}"


def hex_to_rgba(hex_color: str) -> str:
    """'#BF6BFF' -> '191, 107, 255'; '#2EBF6BFF' -> '191, 107, 255, 0.18'."""
    h = hex_color.lstrip("#")
    if len(h) == 8:  # AARRGGBB (formato QML)
        alpha = int(h[0:2], 16) / 255
        r, g, b = (int(h[i:i + 2], 16) for i in (2, 4, 6))
        return f"rgba({r}, {g}, {b}, {alpha:.2f})"
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    return f"{r}, {g}, {b}"


def render_theme_qml(t: dict) -> str:
    c = t["colors"]
    g = t["glass"]
    bg = t["moduleBackgrounds"]
    ty = t["typography"]
    sp = t["spacing"]
    ra = t["radius"]
    sh = t["shell"]
    lines = [
        "pragma Singleton",
        "import QtQuick",
        "",
        HEADER_QML.rstrip("\n"),
        "// Sistema de diseño MINATO: TRÍO neón sobre cajas OPACAS.",
        "// Reparto: morado (accent) = principal; azul eléctrico (accentElectric)",
        "// = datos vivos; azul neón (accentBlue) = secundario/informativo.",
        "// Gradientes morado -> azul eléctrico; glow = borde halo neón.",
        "// Estados solo para estado real. Excepción funcional: gradiente Kelvin.",
        "QtObject {",
        "    // ---------- Trío neón ----------",
        f'    readonly property color accent: "{c["accent"]}"',
        f'    readonly property color accentStrong: "{c["accentStrong"]}"',
        f'    readonly property color accentBlue: "{c["accentBlue"]}"',
        f'    readonly property color accentElectric: "{c["accentElectric"]}"',
        "    // Suaves translúcidos (fondos de selección/hover por rol).",
        f'    readonly property color accentSoft: "{c["accentSoft"]}"',
        f'    readonly property color accentBlueSoft: "{c["accentBlueSoft"]}"',
        f'    readonly property color accentElectricSoft: "{c["accentElectricSoft"]}"',
        "    // Bordes finos luminosos por rol.",
        f'    readonly property color accentBorder: "{c["accentBorder"]}"',
        f'    readonly property color accentBlueBorder: "{c["accentBlueBorder"]}"',
        f'    readonly property color accentElectricBorder: "{c["accentElectricBorder"]}"',
        "    // Halo de brillo neón (bordes de panel/barra/dock y activos).",
        f'    readonly property color accentGlow: "{c["accentGlow"]}"',
        f'    readonly property color accentBlueGlow: "{c["accentBlueGlow"]}"',
        f'    readonly property color accentElectricGlow: "{c["accentElectricGlow"]}"',
        "",
        "    // ---------- Cajas opacas (la imagen no se ve a través) ----------",
        f"    readonly property real glassCardOpacity: {fmt_real(g['cardOpacity'])}",
        f"    readonly property real glassPanelOpacity: {fmt_real(g['panelOpacity'])}",
        f"    readonly property real glassBarOpacity: {fmt_real(g['barOpacity'])}",
        f"    readonly property real glassDockOpacity: {fmt_real(g['dockOpacity'])}",
        "",
        "    // ---------- Imagen de fondo por módulo ----------",
        "    // PUNTO ÚNICO en design/tokens.json (moduleBackgrounds): cada",
        "    // pestaña pinta esta imagen detrás de sus cajas de cristal, con",
        "    // un velo oscuro encima para mantener la legibilidad.",
        f'    readonly property url bgOverview: Qt.resolvedUrl("../{bg["overview"]}")',
        f'    readonly property url bgMusic: Qt.resolvedUrl("../{bg["music"]}")',
        f'    readonly property url bgBrightness: Qt.resolvedUrl("../{bg["brightness"]}")',
        f'    readonly property url bgWifi: Qt.resolvedUrl("../{bg["wifi"]}")',
        f'    readonly property url bgBluetooth: Qt.resolvedUrl("../{bg["bluetooth"]}")',
        f'    readonly property url bgSettings: Qt.resolvedUrl("../{bg["settings"]}")',
        "    // Intensidad de la imagen de módulo (solo estilo 'image').",
        f"    readonly property real moduleBgOpacity: {fmt_real(g['moduleBgOpacity'])}",
        "    // Fondo general de módulos: 'gradient' (obsidiana + resplandor",
        "    // neón, por defecto) | 'image' (imagen atenuada por módulo) |",
        "    // 'pattern' (puntos neón tenues). Se cambia en tokens.json",
        "    // (moduleBackgroundStyle.style) y se regenera.",
        f'    readonly property string moduleBgStyle: "{t["moduleBackgroundStyle"]["style"]}"',
        "",
        "    // ---------- Neutros ----------",
        f'    readonly property color bgDeep: "{c["bgDeep"]}"',
        f'    readonly property color bgSurface: "{c["bgSurface"]}"',
        f'    readonly property color bgElevated: "{c["bgElevated"]}"',
        "",
        f'    readonly property color textPrimary: "{c["textPrimary"]}"',
        f'    readonly property color textSecondary: "{c["textSecondary"]}"',
        f'    readonly property color textMuted: "{c["textMuted"]}"',
        "",
        "    // Bordes blancos translúcidos sobre vidrio oscuro.",
        f'    readonly property color borderHairline: "{c["borderHairline"]}"',
        f'    readonly property color borderSubtle: "{c["borderSubtle"]}"',
        f'    readonly property color specularTop: "{c["specularTop"]}"',
        "",
        "    // ---------- Estados (solo estado real) ----------",
        f'    readonly property color success: "{c["success"]}"',
        f'    readonly property color warning: "{c["warning"]}"',
        f'    readonly property color danger: "{c["danger"]}"',
        "",
        "    // ---------- Tipografía ----------",
        f"    readonly property int fontCaption: {ty['caption']}",
        f"    readonly property int fontBodySm: {ty['bodySm']}",
        f"    readonly property int fontBody: {ty['body']}",
        f"    readonly property int fontBodyLg: {ty['bodyLg']}",
        f"    readonly property int fontTitle: {ty['title']}",
        f"    readonly property int fontDisplay: {ty['display']}",
        f"    readonly property int fontHero: {ty['hero']}",
        "",
        "    // ---------- Espaciado ----------",
        f"    readonly property int spaceXs: {sp['xs']}",
        f"    readonly property int spaceSm: {sp['sm']}",
        f"    readonly property int spaceMd: {sp['md']}",
        f"    readonly property int spaceLg: {sp['lg']}",
        f"    readonly property int spaceXl: {sp['xl']}",
        f"    readonly property int spaceXxl: {sp['xxl']}",
        "",
        "    // ---------- Radios ----------",
        f"    readonly property int radiusSm: {ra['sm']}",
        f"    readonly property int radiusMd: {ra['md']}",
        f"    readonly property int radiusLg: {ra['lg']}",
        "",
        "    // ---------- Medidas de shell ----------",
        f"    readonly property int barHeight: {sh['barHeight']}",
        f"    readonly property int dockHeight: {sh['dockHeight']}",
        "}",
        "",
    ]
    return "\n".join(lines)


def render_css_block(t: dict) -> str:
    c = t["colors"]
    g = t["glass"]
    ty = t["typography"]
    sp = t["spacing"]
    ra = t["radius"]
    sh = t["shell"]
    web = t["webOverrides"]
    glow_rgb = hex_to_rgba(c["accent"])
    lines = [
        "    /* BEGIN GENERATED TOKENS — desde design/tokens.json, no editar a mano.",
        "       Regenerar: python3 scripts/dev/generate-tokens.py (ver docs/SYNC.md).",
        "       Trío neón: morado = principal, azul eléctrico = datos vivos,",
        "       azul neón = secundario. Estados solo para estado real. */",
        f"    --accent: {c['accent']};",
        f"    --accent-strong: {c['accentStrong']};",
        f"    --accent-glow: rgba({glow_rgb}, {web['accentGlowAlpha']:.2f});",
        f"    --neon-blue: {c['accentBlue']};",
        f"    --neon-electric: {c['accentElectric']};",
        f"    --accent-soft: {hex_to_rgba(c['accentSoft'])};",
        f"    --neon-blue-soft: {hex_to_rgba(c['accentBlueSoft'])};",
        f"    --neon-electric-soft: {hex_to_rgba(c['accentElectricSoft'])};",
        f"    --accent-border: {hex_to_rgba(c['accentBorder'])};",
        f"    --neon-blue-border: {hex_to_rgba(c['accentBlueBorder'])};",
        f"    --neon-electric-border: {hex_to_rgba(c['accentElectricBorder'])};",
        f"    --glass-card-opacity: {fmt_real(g['cardOpacity'])};",
        f"    --glass-panel-opacity: {fmt_real(g['panelOpacity'])};",
        f"    --glass-bar-opacity: {fmt_real(g['barOpacity'])};",
        f"    --glass-dock-opacity: {fmt_real(g['dockOpacity'])};",
        f"    --module-bg-opacity: {fmt_real(g['moduleBgOpacity'])};",
        f"    --module-bg-style: {t['moduleBackgroundStyle']['style']};",
        f"    --bg-deep: {c['bgDeep']};",
        f"    --bg-surface: {c['bgSurface']};",
        f"    --bg-elevated: {c['bgElevated']};",
        f"    --text-primary: {c['textPrimary']};",
        f"    --text-secondary: {c['textSecondary']};",
        f"    --text-muted: {web['textMuted']}; /* override web, ver tokens.json */",
        f"    --border-hairline: {hex_to_rgba(c['borderHairline'])};",
        f"    --border-subtle: {hex_to_rgba(c['borderSubtle'])};",
        f"    --specular-top: {hex_to_rgba(c['specularTop'])};",
        f"    --success: {c['success']};",
        f"    --warning: {c['warning']};",
        f"    --danger: {c['danger']};",
        f"    --font-caption: {ty['caption']}px;",
        f"    --font-body-sm: {ty['bodySm']}px;",
        f"    --font-body: {ty['body']}px;",
        f"    --font-body-lg: {ty['bodyLg']}px;",
        f"    --font-title: {ty['title']}px;",
        f"    --font-display: {ty['display']}px;",
        f"    --font-hero: {ty['hero']}px;",
        f"    --space-xs: {sp['xs']}px;",
        f"    --space-sm: {sp['sm']}px;",
        f"    --space-md: {sp['md']}px;",
        f"    --space-lg: {sp['lg']}px;",
        f"    --space-xl: {sp['xl']}px;",
        f"    --space-xxl: {sp['xxl']}px;",
        f"    --radius-sm: {ra['sm']}px;",
        f"    --radius-md: {ra['md']}px;",
        f"    --radius-lg: {ra['lg']}px;",
        f"    --bar-height: {sh['barHeight']}px;",
        f"    --dock-height: {sh['dockHeight']}px;",
        CSS_END,
    ]
    return "\n".join(lines)


def render_ts_block(t: dict) -> str:
    bg = t["moduleBackgrounds"]
    lines = [
        "// BEGIN GENERATED TOKENS — desde design/tokens.json, no editar a mano.",
        "// Imagen de fondo de cada módulo: la ruta vive en design/tokens.json",
        "// (moduleBackgrounds); el archivo es el mismo que usa QML porque Vite",
        "// sirve resources/ como publicDir. Intensidad: --module-bg-opacity.",
        "// MODULE_BG_STYLE: fondo general de módulos ('gradient' por defecto,",
        "// 'image' imagen atenuada, 'pattern' puntos neón); se cambia en",
        "// design/tokens.json (moduleBackgroundStyle.style) y se regenera.",
        f'export const MODULE_BG_STYLE: "gradient" | "image" | "pattern" = "{t["moduleBackgroundStyle"]["style"]}";',
        "// Regenerar: python3 scripts/dev/generate-tokens.py (ver docs/SYNC.md).",
        "export const TAB_BACKGROUNDS = {",
        f'  overview: `${{import.meta.env.BASE_URL}}{bg["overview"]}`,',
        f'  music: `${{import.meta.env.BASE_URL}}{bg["music"]}`,',
        f'  brightness: `${{import.meta.env.BASE_URL}}{bg["brightness"]}`,',
        f'  wifi: `${{import.meta.env.BASE_URL}}{bg["wifi"]}`,',
        f'  bluetooth: `${{import.meta.env.BASE_URL}}{bg["bluetooth"]}`,',
        f'  settings: `${{import.meta.env.BASE_URL}}{bg["settings"]}`,',
        "} as const;",
        TS_END,
    ]
    return "\n".join(lines)


def replace_block(text: str, begin: str, end: str, block: str, path: Path) -> str:
    pattern = re.compile(
        re.escape(begin) + r".*?" + re.escape(end), re.DOTALL
    )
    if not pattern.search(text):
        raise SystemExit(
            f"ERROR: no se encontraron los marcadores GENERATED TOKENS en "
            f"{path.relative_to(ROOT)}; restaura los marcadores antes de regenerar."
        )
    return pattern.sub(lambda _m: block, text, count=1)


def expected_outputs(t: dict) -> dict:
    css_text = CSS_PATH.read_text(encoding="utf-8")
    data_text = DATA_PATH.read_text(encoding="utf-8")
    return {
        THEME_PATH: render_theme_qml(t),
        CSS_PATH: replace_block(css_text, CSS_BEGIN, CSS_END, render_css_block(t), CSS_PATH),
        DATA_PATH: replace_block(data_text, TS_BEGIN, TS_END, render_ts_block(t), DATA_PATH),
    }


def main() -> int:
    check = "--check" in sys.argv[1:]
    tokens = load_tokens()
    outputs = expected_outputs(tokens)
    desync = []
    for path, expected in outputs.items():
        current = path.read_text(encoding="utf-8") if path.exists() else ""
        if current != expected:
            desync.append(path.relative_to(ROOT))
            if not check:
                path.write_text(expected, encoding="utf-8")
    if check:
        if desync:
            print("TOKENS DESINCRONIZADOS de design/tokens.json:")
            for rel in desync:
                print(f"  - {rel}")
            print("Regenera con: python3 scripts/dev/generate-tokens.py")
            return 1
        print("Tokens sincronizados con design/tokens.json.")
        return 0
    if desync:
        for rel in desync:
            print(f"Actualizado: {rel}")
    else:
        print("Sin cambios: todo ya estaba sincronizado con design/tokens.json.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
