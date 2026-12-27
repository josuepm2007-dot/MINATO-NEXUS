pragma Singleton
import QtQuick

// ============================================================
// GENERADO desde design/tokens.json — NO EDITAR A MANO.
// Para cambiar el diseño: edita design/tokens.json y corre
//   python3 scripts/dev/generate-tokens.py
// La validación (tests/validate.sh) falla si esto se desincroniza.
// Ver docs/SYNC.md.
// ============================================================
// Sistema de diseño MINATO: TRÍO neón sobre cajas OPACAS.
// Reparto: morado (accent) = principal; azul eléctrico (accentElectric)
// = datos vivos; azul neón (accentBlue) = secundario/informativo.
// Gradientes morado -> azul eléctrico; glow = borde halo neón.
// Estados solo para estado real. Excepción funcional: gradiente Kelvin.
QtObject {
    // ---------- Trío neón ----------
    readonly property color accent: "#BF6BFF"
    readonly property color accentStrong: "#9333EA"
    readonly property color accentBlue: "#2E9BFF"
    readonly property color accentElectric: "#00E5FF"
    // Suaves translúcidos (fondos de selección/hover por rol).
    readonly property color accentSoft: "#2EBF6BFF"
    readonly property color accentBlueSoft: "#2E2E9BFF"
    readonly property color accentElectricSoft: "#2E00E5FF"
    // Bordes finos luminosos por rol.
    readonly property color accentBorder: "#80BF6BFF"
    readonly property color accentBlueBorder: "#662E9BFF"
    readonly property color accentElectricBorder: "#8000E5FF"
    // Halo de brillo neón (bordes de panel/barra/dock y activos).
    readonly property color accentGlow: "#80BF6BFF"
    readonly property color accentBlueGlow: "#662E9BFF"
    readonly property color accentElectricGlow: "#8000E5FF"

    // ---------- Cajas opacas (la imagen no se ve a través) ----------
    readonly property real glassCardOpacity: 0.98
    readonly property real glassPanelOpacity: 0.98
    readonly property real glassBarOpacity: 0.97
    readonly property real glassDockOpacity: 0.97

    // ---------- Imagen de fondo por módulo ----------
    // PUNTO ÚNICO en design/tokens.json (moduleBackgrounds): cada
    // pestaña pinta esta imagen detrás de sus cajas de cristal, con
    // un velo oscuro encima para mantener la legibilidad.
    readonly property url bgOverview: Qt.resolvedUrl("../images/fondo.jpg")
    readonly property url bgMusic: Qt.resolvedUrl("../images/musica.png")
    readonly property url bgBrightness: Qt.resolvedUrl("../images/brillo.png")
    readonly property url bgWifi: Qt.resolvedUrl("../images/wifi.png")
    readonly property url bgBluetooth: Qt.resolvedUrl("../images/blutu.png")
    readonly property url bgSettings: Qt.resolvedUrl("../images/ajustes.png")
    // Intensidad de la imagen de módulo (solo estilo 'image').
    readonly property real moduleBgOpacity: 0.28
    // Fondo general de módulos: 'gradient' (obsidiana + resplandor
    // neón, por defecto) | 'image' (imagen atenuada por módulo) |
    // 'pattern' (puntos neón tenues). Se cambia en tokens.json
    // (moduleBackgroundStyle.style) y se regenera.
    readonly property string moduleBgStyle: "gradient"

    // ---------- Neutros ----------
    readonly property color bgDeep: "#090B14"
    readonly property color bgSurface: "#0F1424"
    readonly property color bgElevated: "#161C30"

    readonly property color textPrimary: "#F4F7FB"
    readonly property color textSecondary: "#C3CCDC"
    readonly property color textMuted: "#8B96AC"

    // Bordes blancos translúcidos sobre vidrio oscuro.
    readonly property color borderHairline: "#1EFFFFFF"
    readonly property color borderSubtle: "#14FFFFFF"
    readonly property color specularTop: "#2AFFFFFF"

    // ---------- Estados (solo estado real) ----------
    readonly property color success: "#2EE6A8"
    readonly property color warning: "#FFCE3A"
    readonly property color danger: "#FF4D7E"

    // ---------- Tipografía ----------
    readonly property int fontCaption: 11
    readonly property int fontBodySm: 12
    readonly property int fontBody: 13
    readonly property int fontBodyLg: 15
    readonly property int fontTitle: 18
    readonly property int fontDisplay: 24
    readonly property int fontHero: 32

    // ---------- Espaciado ----------
    readonly property int spaceXs: 4
    readonly property int spaceSm: 8
    readonly property int spaceMd: 12
    readonly property int spaceLg: 16
    readonly property int spaceXl: 20
    readonly property int spaceXxl: 24

    // ---------- Radios ----------
    readonly property int radiusSm: 10
    readonly property int radiusMd: 16
    readonly property int radiusLg: 22

    // ---------- Medidas de shell ----------
    readonly property int barHeight: 46
    readonly property int dockHeight: 74
}
