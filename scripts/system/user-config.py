#!/usr/bin/env python3
"""Configuración de usuario de MINATO NEXUS (Fase 4: portabilidad).

La configuración personal vive fuera del repositorio:

- Configuración: ``$MINATO_CONFIG_HOME`` o
  ``${XDG_CONFIG_HOME:-~/.config}/minato-nexus``
  (``config.json`` y ``apps.json`` del Dock).
- Caché: ``$MINATO_CACHE_HOME`` o
  ``${XDG_CACHE_HOME:-~/.cache}/minato-nexus``
  (``apps-catalog.json`` generado desde los ``.desktop`` locales).
- Estado: ``$MINATO_STATE_HOME`` o
  ``${XDG_STATE_HOME:-~/.local/state}/minato-nexus``
  (log y copias de seguridad de archivos corruptos).

En el repo solo quedan plantillas versionadas y genéricas:
``config/config.example.json`` y ``config/apps.json``.

Uso:
    python3 scripts/system/user-config.py --init
        Crea los directorios de usuario y copia las plantillas solo si
        faltan (nunca sobrescribe la configuración existente). Si falta
        el ``apps.json`` de usuario y existe ``config/apps.json`` en el
        repo, lo usa como semilla (migración desde la configuración
        antigua dentro del repo).

    python3 scripts/system/user-config.py --export-shell
        Imprime ``export NOMBRE=valor`` (POSIX, escapado con shlex.quote)
        para que el lanzador haga ``eval`` y Quickshell herede el entorno.
        La lectura es tolerante: configuración ausente, corrupta o con
        tipos/rangos inválidos cae a los valores por defecto con un aviso
        por stderr; nunca termina con un traceback.

Solo biblioteca estándar de Python 3.
"""

import argparse
import copy
import json
import os
import re
import shlex
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
EXAMPLE_CONFIG = REPO_ROOT / "config" / "config.example.json"
APPS_TEMPLATE = REPO_ROOT / "config" / "apps.json"

APP_DIR_NAME = "minato-nexus"

DEFAULTS = {
    "weather": {
        "locationLabel": "",
        "query": "",
        "latitude": None,
        "longitude": None,
        "timezone": "auto",
    },
    "display": {
        "preferredRefreshRates": [60, 48],
        "resolution": "",
    },
    "vault": {
        "autoHideSeconds": 15,
    },
}

RESOLUTION_RE = re.compile(r"^[0-9]{3,5}x[0-9]{3,5}(@[0-9]+(\.[0-9]+)?)?$")


def warn(message):
    print("AVISO (configuración de usuario): %s" % message, file=sys.stderr)


def _env_path(name):
    """Ruta absoluta desde una variable de entorno, o None si no viene."""
    raw = os.environ.get(name, "").strip()
    if not raw:
        return None
    path = Path(raw).expanduser()
    if not path.is_absolute():
        path = Path.cwd() / path
    return path


def _home():
    try:
        return Path.home()
    except Exception:
        return Path(os.environ.get("HOME") or "/tmp")


def config_home():
    override = _env_path("MINATO_CONFIG_HOME")
    if override is not None:
        return override
    base = _env_path("XDG_CONFIG_HOME") or (_home() / ".config")
    return base / APP_DIR_NAME


def cache_home():
    override = _env_path("MINATO_CACHE_HOME")
    if override is not None:
        return override
    base = _env_path("XDG_CACHE_HOME") or (_home() / ".cache")
    return base / APP_DIR_NAME


def state_home():
    override = _env_path("MINATO_STATE_HOME")
    if override is not None:
        return override
    base = _env_path("XDG_STATE_HOME") or (_home() / ".local" / "state")
    return base / APP_DIR_NAME


def config_file():
    return config_home() / "config.json"


def apps_file():
    return config_home() / "apps.json"


def catalog_file():
    return cache_home() / "apps-catalog.json"


# ---------------------------------------------------------------------------
# Lectura tolerante y validación
# ---------------------------------------------------------------------------

def _section(data, name):
    value = data.get(name)
    if value is None:
        return {}
    if not isinstance(value, dict):
        warn("la sección '%s' no es un objeto; se usan sus valores por defecto" % name)
        return {}
    return value


def _text(section, key, default, where):
    value = section.get(key, default)
    if not isinstance(value, str):
        warn("%s.%s no es texto; se usa el valor por defecto" % (where, key))
        return default
    return value.strip()


def _coordinate(section, key, low, high):
    value = section.get(key)
    if value is None:
        return None
    # bool es subclase de int: no es una coordenada válida.
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        warn("weather.%s no es un número; se ignora" % key)
        return None
    number = float(value)
    if number != number or number in (float("inf"), float("-inf")):
        warn("weather.%s no es un número finito; se ignora" % key)
        return None
    if not (low <= number <= high):
        warn(
            "weather.%s=%s está fuera del rango %s..%s; se ignora"
            % (key, value, low, high)
        )
        return None
    return number


def _refresh_rates(section):
    default = list(DEFAULTS["display"]["preferredRefreshRates"])
    value = section.get("preferredRefreshRates", default)
    if not isinstance(value, list):
        warn("display.preferredRefreshRates no es una lista; se usan %s" % default)
        return default
    rates = []
    for item in value:
        if isinstance(item, bool) or not isinstance(item, int):
            warn("tasa de refresco no entera ignorada: %r" % (item,))
            continue
        if not (24 <= item <= 240):
            warn("tasa de refresco fuera de rango (24-240) ignorada: %s" % item)
            continue
        if item not in rates:
            rates.append(item)
    if not rates:
        warn("sin tasas de refresco válidas; se usan %s" % default)
        return default
    return rates


def _auto_hide_seconds(section):
    default = DEFAULTS["vault"]["autoHideSeconds"]
    value = section.get("autoHideSeconds", default)
    if isinstance(value, bool) or not isinstance(value, int):
        warn("vault.autoHideSeconds no es un entero; se usa %s" % default)
        return default
    if not (5 <= value <= 120):
        warn(
            "vault.autoHideSeconds=%s está fuera del rango 5-120; se usa %s"
            % (value, default)
        )
        return default
    return value


def load_config():
    """Configuración efectiva: archivo de usuario validado sobre defaults."""
    config = copy.deepcopy(DEFAULTS)
    path = config_file()
    if not path.exists():
        warn(
            "no existe %s; se usan los valores por defecto "
            "(créalo con: python3 scripts/system/user-config.py --init)" % path
        )
        return config
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:
        warn("%s no se pudo leer como JSON (%s); se usan los valores por defecto"
             % (path, exc.__class__.__name__))
        return config
    if not isinstance(data, dict):
        warn("%s no contiene un objeto JSON; se usan los valores por defecto" % path)
        return config

    weather = _section(data, "weather")
    config["weather"]["locationLabel"] = _text(
        weather, "locationLabel", "", "weather")
    config["weather"]["query"] = _text(weather, "query", "", "weather")
    config["weather"]["latitude"] = _coordinate(weather, "latitude", -90, 90)
    config["weather"]["longitude"] = _coordinate(weather, "longitude", -180, 180)
    timezone = _text(weather, "timezone", "auto", "weather")
    config["weather"]["timezone"] = timezone or "auto"

    display = _section(data, "display")
    config["display"]["preferredRefreshRates"] = _refresh_rates(display)
    resolution = _text(display, "resolution", "", "display")
    if resolution and not RESOLUTION_RE.match(resolution):
        warn(
            "display.resolution=%r no tiene formato ANCHOxALTO; se ignora"
            % resolution
        )
        resolution = ""
    config["display"]["resolution"] = resolution

    vault = _section(data, "vault")
    config["vault"]["autoHideSeconds"] = _auto_hide_seconds(vault)
    return config


# ---------------------------------------------------------------------------
# --init: directorios y plantillas, solo si faltan
# ---------------------------------------------------------------------------

def _seed_file(destination, source, fallback_text, quiet):
    """Copia source -> destination solo si destination no existe."""
    if destination.exists():
        if not quiet:
            print("Ya existe (no se toca): %s" % destination)
        return
    if source is not None and source.exists():
        payload = source.read_bytes()
        origin = str(source)
    else:
        payload = fallback_text.encode("utf-8")
        origin = "valores por defecto integrados"
    # 'xb': si otro proceso lo creó entre medias, no se sobrescribe.
    try:
        with open(str(destination), "xb") as handle:
            handle.write(payload)
    except FileExistsError:
        if not quiet:
            print("Ya existe (no se toca): %s" % destination)
        return
    if not quiet:
        print("Creado: %s (desde %s)" % (destination, origin))


def init_user_config(quiet=False):
    for directory in (config_home(), cache_home(), state_home()):
        directory.mkdir(parents=True, exist_ok=True)
        if not quiet:
            print("Directorio de usuario: %s" % directory)
    _seed_file(
        config_file(),
        EXAMPLE_CONFIG,
        json.dumps(DEFAULTS, ensure_ascii=False, indent=2) + "\n",
        quiet,
    )
    # Migración/plantilla: config/apps.json del repo siembra el Dock del
    # usuario la primera vez; después manda el archivo del usuario.
    _seed_file(apps_file(), APPS_TEMPLATE, "[]\n", quiet)
    return 0


# ---------------------------------------------------------------------------
# --export-shell
# ---------------------------------------------------------------------------

def _format_coordinate(value):
    if value is None:
        return ""
    if float(value).is_integer():
        return str(int(value))
    return repr(float(value))


def export_shell():
    config = load_config()
    weather = config["weather"]
    display = config["display"]
    values = [
        ("MINATO_CONFIG_HOME", str(config_home())),
        ("MINATO_CACHE_HOME", str(cache_home())),
        ("MINATO_STATE_HOME", str(state_home())),
        ("MINATO_WEATHER_LABEL", weather["locationLabel"]),
        ("MINATO_WEATHER_QUERY", weather["query"]),
        ("MINATO_WEATHER_LATITUDE", _format_coordinate(weather["latitude"])),
        ("MINATO_WEATHER_LONGITUDE", _format_coordinate(weather["longitude"])),
        ("MINATO_WEATHER_TIMEZONE", weather["timezone"]),
        ("MINATO_REFRESH_RATES",
         ",".join(str(rate) for rate in display["preferredRefreshRates"])),
        ("MINATO_DISPLAY_RESOLUTION", display["resolution"]),
        ("MINATO_VAULT_AUTOHIDE_SECONDS", str(config["vault"]["autoHideSeconds"])),
    ]
    for name, value in values:
        print("export %s=%s" % (name, shlex.quote(str(value))))
    return 0


def print_paths():
    print("Configuración de usuario: %s" % config_home())
    print("  config.json: %s" % config_file())
    print("  apps.json (Dock): %s" % apps_file())
    print("Caché: %s" % cache_home())
    print("  apps-catalog.json: %s" % catalog_file())
    print("Estado: %s" % state_home())
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Configuración de usuario de MINATO NEXUS (fuera del repo)")
    parser.add_argument(
        "--init", action="store_true",
        help="crea los directorios de usuario y copia las plantillas si faltan")
    parser.add_argument(
        "--export-shell", action="store_true",
        help="imprime exports POSIX (shlex.quote) de la configuración efectiva")
    parser.add_argument(
        "--quiet", action="store_true", help="reduce la salida de --init")
    args = parser.parse_args(argv)

    try:
        if args.init:
            init_user_config(quiet=args.quiet)
        if args.export_shell:
            return export_shell()
        if not args.init:
            return print_paths()
        return 0
    except OSError as exc:
        print(
            "ERROR: no se pudo preparar la configuración de usuario: %s" % exc,
            file=sys.stderr,
        )
        return 1


if __name__ == "__main__":
    sys.exit(main())
