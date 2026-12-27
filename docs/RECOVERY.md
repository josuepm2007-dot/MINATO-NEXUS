# Guía de recuperación segura del escritorio (KDE Plasma 6 + MINATO)

Este documento describe cómo detener MINATO de forma limpia, revisar logs, restaurar el panel estándar de **KDE Plasma 6 (`plasmashell`)** si en alguna prueba previa quedó oculto o enmascarado, y recuperar respaldos verificados con SHA-256.

---

## 1. Detener únicamente MINATO (sin tocar Plasma ni otras sesiones)

Nunca uses `pkill -u "$USER" -x quickshell` ni mates `plasmashell`.
Para detener solo la instancia asociada a esta carpeta del proyecto:

```bash
bash scripts/system/stop-minato.sh
```

Alternativamente desde el lanzador principal:

```bash
bash start-minato.sh --stop
```

Qué hace `stop-minato.sh`:
1. Lee el archivo de PID por sesión `${XDG_RUNTIME_DIR:-/tmp}/minato-shell-$(id -u)/minato.pid`.
2. Comprueba en `/proc/<pid>/cmdline` y `/proc/<pid>/cwd` que el proceso pertenece al usuario actual y corresponde exclusivamente a `quickshell` ejecutando esta ruta del repositorio.
3. Envía `SIGTERM` controlado (y solo `SIGKILL` tras 5 segundos si no responde) sin afectar `~/.config/quickshell`, `plasmashell` ni otras instancias de Quickshell.

Para consultar si está activo:

```bash
bash start-minato.sh --status
```

---

## 2. Revisar registros (logs) de arranque y ejecución

Cada ejecución de `start-minato.sh` registra eventos en:

```text
${XDG_STATE_HOME:-$HOME/.local/state}/minato-nexus/minato-shell.log
```

Comandos útiles:

```bash
tail -n 60 "${XDG_STATE_HOME:-$HOME/.local/state}/minato-nexus/minato-shell.log"
```

Si configuraste el servicio de usuario opcional `minato-shell.service`:

```bash
journalctl --user -u minato-shell.service -n 80 --no-pager
```

---

## 3. Desactivar autostart opcional de MINATO

Si en algún momento habilitaste el servicio `systemd --user` en tu equipo real y deseas quitarlo, usa el desinstalador (desactiva el servicio y respalda la unidad con marca de tiempo antes de retirarla):

```bash
bash scripts/system/uninstall-autostart.sh
```

Equivalente manual:

```bash
systemctl --user disable --now minato-shell.service
rm -f "$HOME/.config/systemd/user/minato-shell.service"
systemctl --user daemon-reload
```

---

## 4. Restaurar el panel estándar de KDE Plasma 6 (`plasmashell`)

En la fase M-02 se deshabilitó `--only-minato` para evitar que MINATO vuelva a enmascarar o cerrar `plasmashell`.
Si ejecutaste `--only-minato` en una versión anterior o perdiste tu barra/panel de KDE Plasma:

```bash
bash scripts/system/install-autostart.sh --restore-plasma
```

Si prefieres ejecutar los pasos manualmente en una sesión gráfica Wayland o desde una TTY (`Ctrl+Alt+F3` -> volver con `Ctrl+Alt+F1`/`F2`):

```bash
rm -f "$HOME/.config/minato-only-shell"
systemctl --user unmask plasma-plasmashell.service
systemctl --user restart plasma-plasmashell.service
```

En sistemas donde `plasma-plasmashell.service` no esté activo como unidad de usuario, puedes relanzar el panel en segundo plano con:

```bash
kstart plasmashell || plasmashell --replace &
```

Comprueba también que tu configuración personal de Quickshell en `~/.config/quickshell` permanezca intacta:

```bash
ls -la "$HOME/.config/quickshell"
```

---

## 5. Verificar y restaurar respaldos M-02

Antes y después de M-02 se generaron respaldos completos externos con manifiesto SHA-256.

1. Verifica la integridad del respaldo antes de extraerlo (ejemplo con el respaldo final o inicial):

```bash
cd /ruta/al/respaldo
sha256sum -c MANIFEST_M02_FINAL.sha256
```

2. Restaura en una carpeta limpia (por ejemplo `~/Desktop/MINATO-RESTAURADO`):

```bash
mkdir -p "$HOME/Desktop/MINATO-RESTAURADO"
tar -xzf MINATO_M02_final.tar.gz -C "$HOME/Desktop/MINATO-RESTAURADO"
```

3. Valida la estructura restaurada sin iniciar GUI:

```bash
cd "$HOME/Desktop/MINATO-RESTAURADO"
bash tests/validate.sh
bash start-minato.sh --check
```

---

## 6. Funciones retiradas (2026-12-27)

A pedido de Josué se quitaron las notificaciones propias, el OSD de
volumen/brillo, el historial del portapapeles y el lanzador estilo
Kickoff/buscador universal. Las notificaciones y el OSD vuelven a ser
los de Plasma, y las aplicaciones se abren/fijan/quitan desde el
gestor «Inicio · Aplicaciones» del dock, como antes. El botón de
búsqueda de la barra y el IPC del lanzador se eliminaron con él.

Si en `~/.config/minato-nexus/` quedaron las banderas
`notifications-enabled`, `osd-enabled` o `clipboard-history-enabled`,
ya no hacen nada; puedes borrarlas. El historial guardado en
`~/.cache/minato-nexus/clipboard-history.json` tampoco se usa ni se
actualiza; bórralo si quieres eliminar esos textos.
