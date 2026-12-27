# Contribuir a MINATO-NEXUS

Gracias por el interés. Antes de tocar código, tres lecturas cortas:
`docs/ARCHITECTURE.md` (cómo está armado), `docs/SYNC.md` (qué se
espeja entre el shell QML y la demo web) y `docs/PLAN-MEJORAS.md`
(qué fase va y qué no se hace todavía).

## Reglas del proyecto

- **Edición antes que expansión**: recortar, consolidar y validar
  antes de agregar funciones nuevas.
- Cambios pequeños y verificados: si algo se rompe, se arregla antes
  de seguir.
- El diseño se edita en `design/tokens.json` y se regenera con
  `python3 scripts/dev/generate-tokens.py`; los archivos generados
  (`Theme.qml`, bloque CSS, `TAB_BACKGROUNDS`) no se editan a mano.
- Las vistas activas no ejecutan comandos del sistema: eso vive en
  `src/services/`. La validación lo hace cumplir.
- Los secretos nunca viajan por argumentos de proceso (solo stdin).

## Antes de proponer un cambio

```bash
bash tests/validate.sh   # estructura, seguridad, tokens y reglas
npm ci && npm run lint && npm run build   # demo web
```

El CI de GitHub corre exactamente eso en cada push y PR a `main`.

## Commits legibles

Un cambio con sentido por commit, en español, con el prefijo de la
fase o del área cuando aplique:

```text
Fase 5: capa de servicios QML
Fase 4: marcar como publicada en el plan de mejoras
Wi-Fi: corregir toggles de Opciones avanzadas
```

El mensaje dice **qué** cambió; el cuerpo (si hace falta) dice **por
qué**. Nada de «fix», «update» o «cambios» a secas.
