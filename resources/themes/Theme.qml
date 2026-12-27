pragma Singleton
import QtQuick

// Sistema de diseño MINATO (Fase 2): TRÍO neón sobre cristal
// semitransparente, para que el fondo de cada módulo se vea a través de
// las cajas. Pedido por Josué el 2026-12-27: "más neón, de 3 colores
// distintos: azul, morado, azul eléctrico, más transparentes".
// Reparto con criterio (no mezclar al azar):
//   · Morado (accent)      = acento principal: pestaña activa, selección,
//                            toggles encendidos, botón primario, foco.
//   · Azul eléctrico       = datos/valores vivos: cifras (%, °C, Mbps),
//     (accentElectric)       sliders, anillos de progreso, indicadores.
//   · Azul neón            = secundario/informativo: iconos de sección,
//     (accentBlue)           títulos/etiquetas de grupo, bordes finos de
//                            tarjetas, acciones secundarias.
// Gradientes: morado → azul eléctrico. Glow: borde halo neón más marcado
// en elementos activos. Excepción funcional: gradiente Kelvin.
// Los colores de estado (success/warning/danger) van en tono neón sobrio
// y se usan SOLO para estado real, nunca como decoración.
// Espejo exacto de los tokens de la demo web (web/index.css).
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

    // ---------- Cristal semitransparente ----------
    // Un escalón más transparente (2026-12-27): se ve el fondo del módulo
    // a través sin perder legibilidad del texto.
    readonly property real glassCardOpacity: 0.35
    readonly property real glassPanelOpacity: 0.48
    readonly property real glassBarOpacity: 0.45
    readonly property real glassDockOpacity: 0.48

    // ---------- Imagen de fondo por módulo ----------
    // PUNTO ÚNICO: para cambiar la imagen de fondo de un módulo, basta
    // reemplazar el archivo en resources/images/ o apuntar aquí a otro.
    // Cada pestaña pinta esta imagen detrás de sus cajas de cristal,
    // con un velo oscuro encima para mantener la legibilidad.
    // Espejo web: TAB_BACKGROUNDS en web/data/minatoData.ts.
    readonly property url bgOverview: Qt.resolvedUrl("../images/fondo.jpg")
    readonly property url bgMusic: Qt.resolvedUrl("../images/musica.png")
    readonly property url bgBrightness: Qt.resolvedUrl("../images/brillo.png")
    readonly property url bgWifi: Qt.resolvedUrl("../images/wifi.png")
    readonly property url bgBluetooth: Qt.resolvedUrl("../images/blutu.png")
    readonly property url bgSettings: Qt.resolvedUrl("../images/ajustes.png")
    // Intensidad de la imagen de módulo (0 = invisible, 1 = plena).
    readonly property real moduleBgOpacity: 0.40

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

    // ---------- Alias de compatibilidad (nombres anteriores) ----------
    // Red de seguridad para referencias viejas: cyan ahora sí es el azul
    // eléctrico, blue el azul neón y violet/magenta el morado principal.
    readonly property color cyan: accentElectric
    readonly property color blue: accentBlue
    readonly property color violet: accent
    readonly property color lilac: textSecondary
    readonly property color magenta: accent
    readonly property color emerald: success
    readonly property color amber: warning
}
