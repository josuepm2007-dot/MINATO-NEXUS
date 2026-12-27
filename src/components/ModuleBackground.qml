import QtQuick
import "../../resources/themes"

// Fondo general de un módulo, igual en las seis pestañas. El estilo se
// elige en design/tokens.json (moduleBackgroundStyle.style) y llega aquí
// como Theme.moduleBgStyle:
//   "gradient" (por defecto) obsidiana con resplandor neón sutil en las
//              esquinas, sin imagen.
//   "image"    imagen del módulo muy atenuada (Theme.moduleBgOpacity)
//              con velo oscuro; solo se asoma entre las cajas opacas.
//   "pattern"  puntos neón muy tenues sobre obsidiana.
// Las cajas van OPACAS (glass*Opacity 0.97-0.98): este fondo nunca se ve
// a través de ellas, solo en los espacios entre cajas.
Item {
    id: root

    // Imagen del módulo (solo se usa en el estilo "image").
    property url imageSource
    readonly property string style: Theme.moduleBgStyle

    clip: true

    // Base obsidiana común a "gradient" y "pattern".
    Rectangle {
        anchors.fill: parent
        visible: root.style !== "image"
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0C1020" }
            GradientStop { position: 0.55; color: Theme.bgDeep }
            GradientStop { position: 1.0; color: "#0A0E1C" }
        }
    }

    // Resplandor neón en esquinas (morado arriba-izquierda, azul
    // eléctrico abajo-derecha, azul neón arriba-derecha muy tenue).
    Canvas {
        anchors.fill: parent
        visible: root.style === "gradient"
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            function glow(x, y, r, rgb, alpha) {
                var g = ctx.createRadialGradient(x, y, 0, x, y, r);
                g.addColorStop(0, "rgba(" + rgb + "," + alpha + ")");
                g.addColorStop(1, "rgba(" + rgb + ",0)");
                ctx.fillStyle = g;
                ctx.fillRect(0, 0, width, height);
            }
            var R = Math.max(width, height) * 0.75;
            glow(0, 0, R, "191,107,255", 0.16);            // morado
            glow(width, height, R, "0,229,255", 0.11);     // azul eléctrico
            glow(width, 0, R * 0.7, "46,155,255", 0.07);   // azul neón
        }
    }

    // Puntos neón tenues en rejilla (estilo tech).
    Canvas {
        anchors.fill: parent
        visible: root.style === "pattern"
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            var step = 26;
            for (var y = step / 2; y < height; y += step) {
                for (var x = step / 2; x < width; x += step) {
                    // Alterna morado / azul eléctrico por diagonal.
                    var diag = Math.round((x + y) / step) % 2 === 0;
                    ctx.fillStyle = diag ? "rgba(191,107,255,0.14)"
                                         : "rgba(0,229,255,0.11)";
                    ctx.beginPath();
                    ctx.arc(x, y, 1.3, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        }
    }

    // Imagen del módulo atenuada + velo (estilo "image").
    Image {
        anchors.fill: parent
        visible: root.style === "image"
        source: root.imageSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: Theme.moduleBgOpacity
    }
    Rectangle {
        anchors.fill: parent
        visible: root.style === "image"
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#73090B14" }
            GradientStop { position: 0.55; color: "#80090B14" }
            GradientStop { position: 1.0; color: "#99090B14" }
        }
    }
}
