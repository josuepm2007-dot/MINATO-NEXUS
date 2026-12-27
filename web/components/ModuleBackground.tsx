import { MODULE_BG_STYLE } from "../data/minatoData";

/**
 * Fondo general de un módulo, igual en las seis pestañas (espejo de
 * src/components/ModuleBackground.qml). El estilo se elige en
 * design/tokens.json (moduleBackgroundStyle.style) y llega generado como
 * MODULE_BG_STYLE:
 *   "gradient" (por defecto) obsidiana con resplandor neón en esquinas.
 *   "image"    imagen del módulo muy atenuada, solo entre cajas opacas.
 *   "pattern"  puntos neón muy tenues sobre obsidiana.
 * Las cajas van OPACAS: este fondo nunca se ve a través de ellas.
 */
export default function ModuleBackground({ image }: { image: string }) {
  if (MODULE_BG_STYLE === "image") {
    return (
      <>
        <img
          src={image}
          alt=""
          aria-hidden="true"
          className="pointer-events-none absolute inset-0 h-full w-full object-cover module-bg-img"
        />
        <div
          aria-hidden="true"
          className="pointer-events-none absolute inset-0 module-bg-veil"
        />
      </>
    );
  }
  return (
    <div
      aria-hidden="true"
      className={`pointer-events-none absolute inset-0 ${
        MODULE_BG_STYLE === "pattern" ? "module-bg-pattern" : "module-bg-gradient"
      }`}
    />
  );
}
