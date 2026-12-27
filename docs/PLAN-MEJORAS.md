# Plan de mejoras por fases — MINATO-NEXUS

> Objetivo: pasar de shell personal impresionante a producto pulido y mostrable,
> sin romper lo que ya funciona. Regla de oro: **edición antes que expansión**
> (recortar, consolidar y validar antes de agregar funciones nuevas).

## Reglas de trabajo (acordadas con Josué, 2026-12-27)

- Todos los cambios se hacen en esta misma carpeta del proyecto, sin copias sueltas.
- Cambios pequeños y verificados paso a paso; si algo se rompe, se arregla antes de seguir.
- Nada se sube a GitHub sin aprobación de Josué (modificar → probar → mostrar resumen/diff → subir).
- Cada fase visual termina con capturas de la demo web para iterar sobre lo que se ve.
- Lo que necesite Plasma 6 real se prueba en el Kubuntu de Josué; no se fuerza a ciegas.

## Estado al iniciar el plan

- Shell QML (Quickshell/Plasma 6) funcional contra herramientas reales del sistema.
- Demo web oficial (React+Vite) que simula el escritorio.
- Mejora de arquitectura ya aplicada en local (pendiente de commit): secretos Wi-Fi
  fuera de argv, instalador con respaldo/dry-run/desinstalador, documentación fiel,
  catálogo generado fuera de Git, lockfile web y reglas de arquitectura en la validación.
- Validación estática en verde (`tests/validate.sh`); demo web con typecheck y build en verde.
- Pendiente crítico: la versión consolidada aún no ha arrancado en Plasma 6 real.

---

## Fase 0 — Cerrar la base (hecha en local, falta publicar)

**Objetivo:** dejar el repositorio honesto y seguro antes de seguir creciendo.

- [x] Contraseña Wi-Fi fuera de los argumentos visibles (stdin).
- [x] Instalador con respaldo, rutas con espacios y desinstalador.
- [x] Documentación fiel a la estructura real (incluida la demo web).
- [x] Higiene: catálogo generado fuera de Git, lockfile, permisos de ejecución.
- [ ] Revisar el diff completo y subir a GitHub con un commit (aprobación de Josué).

**Aceptación:** `tests/validate.sh` en verde y commit publicado.

## Fase 1 — Validación en el Kubuntu real

**Objetivo:** comprobar que el shell real arranca y funciona; todo lo demás depende de esto.

- [ ] Arrancar con `quickshell -p .` en Plasma 6 (Wayland) y registrar errores de consola QML.
- [ ] Probar cada pestaña contra el sistema real: Inicio, Música, Wi-Fi (conectar con clave,
      red oculta, copiar de la Bóveda, hotspot), Bluetooth, Brillo y Ajustes.
- [ ] Probar instalación y desinstalación reales del autoarranque, y la recuperación
      (`docs/RECOVERY.md`) sin perder el panel de Plasma.
- [ ] Tomar capturas reales del shell y guardarlas para el README (Fase 6).
- [ ] Anotar cada fallo como issue/tarea con evidencia (log + captura) antes de corregirlo.

**Aceptación:** shell arranca sin errores de consola; las 6 pestañas responden;
autoarranque instala/desinstala limpio. **Responsable:** Josué en su máquina, Ash corrige.

## Fase 2 — Sistema de diseño y pulido visual

**Objetivo:** que se vea profesional, no solo llamativo. Menos densidad, más jerarquía.

- [ ] Un solo color de acento + neutros (hoy compiten cian, morado, verde, naranja y rosa);
      los demás colores solo para estados (éxito, aviso, error).
- [ ] Escala tipográfica y de espaciado única en `resources/themes/Theme.qml`,
      reutilizada por QML y reflejada en la demo web.
- [ ] Desaturar la pestaña Inicio: menos tarjetas, textos más grandes, calendario
      reducido o movido (hoy ocupa un tercio del panel para lo poco que aporta).
- [ ] Corregir detalles que delatan la demo: textos cortados con "…", hora consistente
      (24 h en barra y panel), fuera los avisos de "referencia web" de la interfaz.
- [ ] Estados vacíos y de error diseñados (sin Wi-Fi, sin música, sin Bluetooth).
- [ ] Capturas antes/después de cada vista para aprobar el cambio visual.

**Aceptación:** Centro de Control legible de un vistazo; una sola paleta;
cero textos cortados en las vistas principales.

## Fase 3 — Una sola fuente de verdad (QML ↔ demo web)

**Objetivo:** que mantener dos implementaciones deje de ser la mayor deuda.

- [ ] Declarar la demo como vitrina: refleja el diseño aprobado, no inventa funciones.
- [ ] Tokens de diseño compartidos (colores, radios, espaciados) generados o espejados
      desde una única definición.
- [ ] Checklist de sincronización: todo cambio visual en QML anota su espejo en la demo
      (y viceversa) en el mismo commit.
- [ ] Decidir el destino de `public/assets/aistudio/` (3 imágenes huérfanas) y de los
      widgets/paneles inactivos (`src/widgets/`, `CalendarPanel`, `SessionBar`,
      `IndependentPanel`): componerlos, archivarlos o eliminarlos con registro.

**Aceptación:** ningún cambio visual queda en una sola mitad sin anotarlo;
sin archivos huérfanos sin decidir.

## Fase 4 — Portabilidad e instalación amable

**Objetivo:** que funcione en otra máquina sin editar código.

- [ ] Sacar a configuración lo atado a la máquina de Josué: rutas de apps
      (`/snap/bin/firefox`, `/usr/share/code/code`), ajustes de su laptop
      (modelo, 60/48 Hz) y ciudad del clima; valores por defecto sensatos.
- [ ] Comprobación previa de dependencias (quickshell, gammastep, playerctl, wpctl…)
      con mensaje claro de qué falta y cómo instalarlo en Kubuntu.
- [ ] El lanzador deja de modificar el repo al arrancar (sin `chmod +x` masivo;
      regenerar el catálogo solo si cambió algo).
- [ ] Bóveda Wi-Fi con barrera extra antes de revelar contraseña/QR.

**Aceptación:** clon limpio en otro Kubuntu arranca siguiendo solo el README,
o falla diciendo exactamente qué dependencia falta.

## Fase 5 — Capa de servicios QML

**Objetivo:** adelgazar las pestañas monolito (800–2.000 líneas) sin romper nada.
Detalle y criterio por subfase en `docs/ARCHITECTURE.md` §7.

- [ ] Servicio de sistema (CPU/RAM/temperatura/batería) fuera de la pestaña Inicio.
- [ ] Servicio de red (Wi-Fi/Bluetooth) compartido por barra y pestañas.
- [ ] Servicio de medios (reproductor, volumen, brillo).
- [ ] Pestañas solo presentan; los `Process` viven en los servicios.
- [ ] Validar en Plasma real tras cada extracción (Fase 1 como red de seguridad).

**Aceptación:** ninguna pestaña invoca comandos del sistema directamente;
validación y arranque real en verde tras cada paso.

## Fase 6 — Calidad invisible y presentación

**Objetivo:** que el repo demuestre el mismo nivel que la interfaz.

- [ ] CI en GitHub: `tests/validate.sh`, `qmllint` si está disponible,
      typecheck/build de la demo web.
- [ ] Capturas reales en el README (de la Fase 1) y descripción del repo presentable.
- [ ] Créditos/origen de wallpapers e imágenes; la licencia MIT no cubre assets de terceros.
- [ ] Declarar privacidad: qué datos salen a internet (letras, carátulas, clima)
      y cómo desactivarlo; timeouts en los `curl` externos.
- [ ] Historial de commits incremental y legible (un cambio, un commit con sentido).

**Aceptación:** CI en verde en cada push; README con capturas y privacidad declarada.

## Fase 7 — Producto mostrable

**Objetivo:** cerrar como pieza de portafolio (y, si Josué quiere, para otros usuarios).

- [ ] Versión etiquetada (p. ej. `v1.0.0`) con notas de cambios.
- [ ] Guía de instalación de principio a fin probada en limpio.
- [ ] Demo web publicada como vitrina enlazada desde el README.
- [ ] Decisión explícita: ¿shell personal, producto para otros, o ambos?
      El alcance futuro depende de esa respuesta.

**Aceptación:** alguien que no conoce el proyecto entiende qué es, lo ve en capturas
y puede instalarlo sin ayuda en menos de 15 minutos.

---

## Orden y dependencias

```text
Fase 0 ──► Fase 1 ──► Fase 2 ──► Fase 3
              │          │
              ├────► Fase 5 (necesita runtime real para validar)
              │
Fase 4 ───────┴────► Fase 6 ──► Fase 7
```

- La Fase 1 desbloquea casi todo: sin arranque real validado, el resto es teoría.
- Las Fases 2 y 4 pueden avanzar en paralelo (diseño en demo web, portabilidad en scripts).
- La Fase 5 es la más delicada: solo con la red de seguridad de las Fases 1 y 6.

## Lo que NO haremos (por ahora)

- Agregar funciones nuevas antes de cerrar las Fases 0–2.
- Reescribir pestañas enteras sin runtime QML para validar.
- Borrar la demo web: es la vitrina y el laboratorio visual del proyecto.
- Subir nada a GitHub sin que Josué vea antes el resumen o el diff.
