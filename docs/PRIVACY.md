# Privacidad — MINATO-NEXUS

MINATO-NEXUS es un shell de escritorio local: no tiene cuentas, no
envía telemetría y no incluye analítica. Todo lo que sabe de tu equipo
se queda en tu equipo, salvo las consultas externas puntuales que se
listan abajo, cada una con su forma de desactivarla.

## Lo que nunca sale de tu equipo

- **Contraseñas Wi-Fi**: nunca viajan como argumento de proceso ni se
  envían a ningún servidor. Al conectar, la contraseña va por stdin a
  `scripts/network/wifi-connect.sh` y de ahí a `nmcli --ask`, también
  por stdin. La Bóveda (contraseña guardada y su QR) está bloqueada
  por defecto: revelarla o copiarla exige confirmación explícita y se
  auto-oculta a los pocos segundos.
- **Configuración y estado**: tu configuración vive fuera del repo, en
  `~/.config/minato-nexus/` (clima, pantalla, Bóveda, apps fijadas),
  el catálogo de aplicaciones generado en `~/.cache/minato-nexus/` y
  el log en `~/.local/state/minato-nexus/` (respetando las variables
  XDG y los overrides `MINATO_*_HOME`).
- **Historial del portapapeles** (solo si lo activas): apagado por
  defecto. Si enciendes «Historial del portapapeles» en Ajustes, los
  textos que copies se guardan (máx. 30, permisos 0600) en
  `~/.cache/minato-nexus/clipboard-history.json`, solo en tu equipo,
  para buscarlos desde el buscador universal. Riesgo honesto: si
  copias una contraseña con el historial activo, quedará guardada ahí
  hasta que limpies el historial (buscador → «limpiar portapapeles»)
  o apagues el toggle. Copiar una entrada de vuelta va por stdin a
  `wl-copy`, nunca como argumento de proceso.
- **Telemetría del sistema** (CPU, RAM, batería, red local, Bluetooth,
  reproductores MPRIS): se lee de herramientas locales (`/proc`,
  `nmcli`, `bluetoothctl`, `playerctl`, `wpctl`, …) y solo se muestra
  en pantalla. El historial y favoritos de música se guardan en local.

## Consultas que sí salen a internet

Todas tienen timeout (4–6 s) para que un servicio lento nunca congele
la interfaz, y ninguna se hace sin que la función correspondiente esté
en uso:

| Función | Servicio | Qué se envía | Cómo desactivarlo |
|---|---|---|---|
| Clima (pestaña Inicio) | `wttr.in` | El nombre de ciudad que tú configures en `weather.query` | Deja `weather.query` vacío en `~/.config/minato-nexus/config.json`: no se consulta nada y la tarjeta pide configurarla |
| Letras de canciones (pestaña Música) | `lrclib.net`, con respaldo en `api.lyrics.ovh` | Artista y título de la canción en reproducción | No abrir la pestaña Música / no reproducir música; sin canción no hay consulta |
| Carátula cuando el reproductor no la trae | `api.deezer.com` (búsqueda) y la URL de imagen resultante; también la URL de carátula que publique tu reproductor MPRIS | Artista y título de la canción | Igual que letras: solo ocurre con música en reproducción |
| Latencia de red (pestaña Wi-Fi) | Ping ICMP a `1.1.1.1` (1 paquete, timeout 2 s) | Nada más que el propio ping | No abrir la pestaña Wi-Fi |
| Botón «abrir Spotify» sin app instalada | `open.spotify.com` en tu navegador | Lo que tu navegador envíe al abrir la página | Instalar la app o no usar el botón |
| Fuentes de la demo web | Google Fonts (`fonts.googleapis.com` / `fonts.gstatic.com`) | La petición estándar de fuentes del navegador | La demo es opcional; sin red usa fuentes de respaldo del sistema |

## Demo web

La demo web (`web/`) usa datos de ejemplo genéricos: no lee tu
configuración, no se conecta a tu sistema y su única petición externa
son las fuentes de Google Fonts indicadas arriba.
