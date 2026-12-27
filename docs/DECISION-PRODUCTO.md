# Decisión de producto — MINATO-NEXUS (Fase 7)

> Nota para que **Josué decida**. Preparada el 2026-12-27; ninguna
> opción está tomada todavía.

## La pregunta

¿MINATO-NEXUS es un shell personal, un producto para otros, o ambos?
La respuesta cambia cuánto hay que mantener, a quién se le da soporte
y qué pasa con los assets de origen por confirmar.

## Opción A — Shell personal (portafolio)

El proyecto es tuyo, para tu Kubuntu; el repo público es la vitrina.

- **Mantenimiento:** el que tú quieras; rompes y arreglas a tu ritmo.
- **Soporte:** ninguno prometido; issues se atienden si apetece.
- **Assets:** menor riesgo práctico, pero siguen sin licencia clara:
  conviene al menos declararlo (ya está en `docs/CREDITS.md`).
- **A favor:** cero presión, iteración rápida, sigue siendo tu juguete.
- **En contra:** menos «producto» que mostrar; la alpha puede quedarse
  alpha para siempre sin que pase nada.

## Opción B — Producto para otros

MINATO-NEXUS se ofrece para que otra gente lo instale y lo use.

- **Mantenimiento:** compatibilidad con equipos ajenos (otras pantallas,
  GPU, distros KDE), releases con changelog y correcciones puntuales.
- **Soporte:** issues reales, preguntas de instalación, expectativas de
  que «funcione» fuera de tu máquina.
- **Assets:** **bloqueante**: hay que confirmar origen/licencia de cada
  wallpaper e imagen o reemplazarlos por material propio/libre antes de
  redistribuir.
- **A favor:** es la opción que más luce en portafolio y la que más
  enseña (usuarios reales, feedback real).
- **En contra:** la Fase 1 (validación en Plasma real) y el CI en verde
  dejan de ser opcionales; cada función nueva cuesta el doble.

## Opción C — Ambos (personal primero, producto después)

Se usa a diario como shell personal y se publica como alpha honesta
para quien quiera probarlo, sin promesas de soporte.

- **Mantenimiento:** el personal, más el mínimo de producto: releases
  etiquetadas, changelog y guía de instalación probada en limpio.
- **Soporte:** «best effort» declarado en el README: se aceptan issues,
  no se garantiza respuesta.
- **Assets:** hay que resolverlos igual que en B antes de invitar a
  otros a redistribuirlo; mientras tanto, la alpha lo declara.
- **A favor:** equilibrio realista hoy: muestras producto sin casarte
  con el soporte; si gana usuarios, se pasa a B con datos.
- **En contra:** exige disciplina de release (versiones, notas) aunque
  el único usuario seas tú.

## Recomendación

**Opción C**, en este orden: cerrar la Fase 1 en tu Kubuntu, resolver
los assets, subir a mano `ci.yml`/`pages.yml`/capturas, y publicar la
`v0.1.0-alpha` ya preparada declarando soporte «best effort». Si tras
eso hay interés de otros, la decisión B se toma con evidencia, no a
ciegas. Pero la decisión es de Josué: esta nota solo ordena el mapa.
