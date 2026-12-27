#!/usr/bin/env python3
"""Gestor del Dock de MINATO: aplicaciones fijadas, catálogo y activas.

Rutas por defecto (Fase 4, fuera del repositorio; misma resolución que
scripts/system/user-config.py):

- Fijadas: ``$MINATO_CONFIG_HOME/apps.json`` o
  ``${XDG_CONFIG_HOME:-~/.config}/minato-nexus/apps.json``.
- Catálogo generado: ``$MINATO_CACHE_HOME/apps-catalog.json`` o
  ``${XDG_CACHE_HOME:-~/.cache}/minato-nexus/apps-catalog.json``.
- Copias de apps.json corrupto: ``$MINATO_STATE_HOME`` o
  ``${XDG_STATE_HOME:-~/.local/state}/minato-nexus``.

``--apps-file``/``--catalog-file`` siguen permitiendo rutas explícitas
(pruebas). Sin esos argumentos, ``--ensure``/``--scan`` nunca escriben
dentro del repo: ``config/apps.json`` del repo es solo la plantilla
genérica que siembra la configuración del usuario la primera vez.
"""
import argparse
import configparser
import json
import os
import shlex
import sys
import tempfile
import time
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

REPO_ROOT = Path(__file__).resolve().parents[2]
APP_DIR_NAME = "minato-nexus"


def _env_path(name: str) -> Optional[Path]:
    raw = os.environ.get(name, "").strip()
    if not raw:
        return None
    path = Path(raw).expanduser()
    if not path.is_absolute():
        path = Path.cwd() / path
    return path


def _home() -> Path:
    try:
        return Path.home()
    except Exception:
        return Path(os.environ.get("HOME") or "/tmp")


def config_home() -> Path:
    override = _env_path("MINATO_CONFIG_HOME")
    if override is not None:
        return override
    return (_env_path("XDG_CONFIG_HOME") or (_home() / ".config")) / APP_DIR_NAME


def cache_home() -> Path:
    override = _env_path("MINATO_CACHE_HOME")
    if override is not None:
        return override
    return (_env_path("XDG_CACHE_HOME") or (_home() / ".cache")) / APP_DIR_NAME


def state_home() -> Path:
    override = _env_path("MINATO_STATE_HOME")
    if override is not None:
        return override
    return (_env_path("XDG_STATE_HOME") or (_home() / ".local/state")) / APP_DIR_NAME


def default_apps_file() -> Path:
    return config_home() / "apps.json"


def default_catalog_file() -> Path:
    return cache_home() / "apps-catalog.json"


# Resueltos al importar, por compatibilidad; la CLI resuelve en main()
# para respetar el entorno vigente en cada ejecución.
DEFAULT_APPS_FILE = default_apps_file()
DEFAULT_CATALOG_FILE = default_catalog_file()

DEFAULT_PINNED_APPS: List[Dict[str, Any]] = [
    {
        "name": "Spotify",
        "genericName": "Música",
        "icon": "spotify-client",
        "command": ["spotify"],
        "desktopId": "spotify",
        "wmClass": "spotify",
    },
    {
        "name": "Konsole",
        "genericName": "Terminal",
        "icon": "utilities-terminal",
        "command": ["konsole"],
        "desktopId": "org.kde.konsole",
        "wmClass": "konsole",
    },
    {
        "name": "Visual Studio Code",
        "genericName": "Código",
        "icon": "vscode",
        "command": ["code"],
        "desktopId": "code",
        "wmClass": "code",
    },
    {
        "name": "Dolphin",
        "genericName": "Archivos",
        "icon": "org.kde.dolphin",
        "command": ["dolphin"],
        "desktopId": "org.kde.dolphin",
        "wmClass": "dolphin",
    },
    {
        "name": "Kate",
        "genericName": "Editor de texto",
        "icon": "kate",
        "command": ["kate", "-b"],
        "desktopId": "org.kde.kate",
        "wmClass": "kate",
    },
    {
        "name": "Configuración",
        "genericName": "Ajustes del sistema",
        "icon": "preferences-system",
        "command": ["systemsettings"],
        "desktopId": "systemsettings",
        "wmClass": "systemsettings",
    },
    {
        "name": "Firefox",
        "genericName": "Navegador",
        "icon": "firefox",
        "command": ["firefox"],
        "desktopId": "firefox",
        "wmClass": "firefox",
    },
]

EXCLUDED_STEMS = {
    "apport-kde",
    "im-config",
    "org.kde.bluedevilsendfile",
    "org.kde.bluedevilwizard",
    "org.kde.drkonqi.coredump.gui",
    "org.kde.kdeconnect.nonplasma",
    "org.kfocus.web.howtos",
    "org.kubuntu.web.home",
    "org.kubuntu.restore-desktop-links",
    "kde_wacom_tabletfinder",
}

NOISE_EXECUTABLES = {
    "quickshell",
    "plasmashell",
    "kwin_wayland",
    "kwin_x11",
    "bash",
    "sh",
    "zsh",
    "fish",
    "dash",
    "python",
    "python3",
    "node",
    "dbus-daemon",
    "systemd",
    "env",
    "setsid",
    "sleep",
    "grep",
    "awk",
    "sed",
    "xwayland",
}

FIELD_CODES = {"%f", "%F", "%u", "%U", "%d", "%D", "%n", "%N", "%v", "%m", "%k"}


def atomic_write_json(path: Path, data: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    content = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    if path.exists():
        try:
            if path.read_text(encoding="utf-8") == content:
                return
        except Exception:
            pass

    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(content)
            fh.flush()
            os.fsync(fh.fileno())
        os.replace(tmp_name, path)
    finally:
        if os.path.exists(tmp_name):
            try:
                os.unlink(tmp_name)
            except OSError:
                pass


def get_desktop_dirs(override: Optional[str] = None) -> List[Path]:
    raw = override or os.environ.get("MINATO_DESKTOP_DIRS")
    if raw:
        return [Path(p).expanduser() for p in raw.split(":") if p.strip()]

    # XDG: primero lo del usuario, luego XDG_DATA_DIRS; Flatpak/Snap del
    # sistema se añaden porque no siempre vienen en XDG_DATA_DIRS.
    data_home = _env_path("XDG_DATA_HOME") or (_home() / ".local/share")
    dirs = [
        data_home / "applications",
        data_home / "flatpak/exports/share/applications",
    ]
    data_dirs_raw = os.environ.get("XDG_DATA_DIRS", "").strip()
    if data_dirs_raw:
        dirs.extend(
            Path(p).expanduser() / "applications"
            for p in data_dirs_raw.split(":")
            if p.strip()
        )
    else:
        dirs.extend([
            Path("/usr/local/share/applications"),
            Path("/usr/share/applications"),
        ])
    dirs.extend([
        Path("/var/lib/flatpak/exports/share/applications"),
        Path("/var/lib/snapd/desktop/applications"),
    ])

    seen = set()
    unique: List[Path] = []
    for directory in dirs:
        key = str(directory)
        if key not in seen:
            seen.add(key)
            unique.append(directory)
    return unique


def parse_exec_command(raw_exec: str, icon: str, app_name: str) -> List[str]:
    if not raw_exec.strip():
        return []
    try:
        tokens = shlex.split(raw_exec)
    except ValueError:
        tokens = raw_exec.split()

    out: List[str] = []
    for tok in tokens:
        if tok == "%%":
            out.append("%")
        elif tok == "%i":
            if icon:
                out.extend(["--icon", icon])
        elif tok == "%c":
            if app_name:
                out.append(app_name)
        elif tok in FIELD_CODES or (len(tok) == 2 and tok.startswith("%")):
            continue
        else:
            cleaned = tok
            for fc in FIELD_CODES:
                cleaned = cleaned.replace(fc, "")
            if cleaned:
                out.append(cleaned)

    # Strip wrapping `env` if used purely to pass command
    if out and Path(out[0]).name == "env":
        idx = 1
        while idx < len(out) and ("=" in out[idx] or out[idx].startswith("-")):
            idx += 1
        if idx < len(out):
            out = out[idx:]

    return out


def pick_localized_value(entry: configparser.SectionProxy, base_key: str, fallback: str = "") -> str:
    val = entry.get(base_key, "").strip()
    if val:
        return val
    for lang_key in (f"{base_key}[es]", f"{base_key}[es_ES]", f"{base_key}[en]", f"{base_key}[C]"):
        alt = entry.get(lang_key, "").strip()
        if alt:
            return alt
    return fallback


def scan_catalog(dirs: List[Path]) -> List[Dict[str, Any]]:
    by_desktop_id: Dict[str, Dict[str, Any]] = {}

    # Priority: first directory wins on desktop_id collisions (Freedesktop XDG spec)
    for directory in dirs:
        if not directory.exists():
            continue

        for file in sorted(directory.rglob("*.desktop")):
            stem = file.stem
            if stem in EXCLUDED_STEMS or stem in by_desktop_id:
                continue

            try:
                parser = configparser.ConfigParser(interpolation=None, strict=False)
                with file.open("r", encoding="utf-8", errors="replace") as fh:
                    parser.read_file(fh)
                if "Desktop Entry" not in parser:
                    continue
                entry = parser["Desktop Entry"]

                if entry.get("Type", "").strip() != "Application":
                    continue
                if entry.getboolean("NoDisplay", fallback=False):
                    continue
                if entry.getboolean("Hidden", fallback=False):
                    continue
                if entry.getboolean("Terminal", fallback=False):
                    continue

                only_show = [x.strip() for x in entry.get("OnlyShowIn", "").split(";") if x.strip()]
                if only_show and "KDE" not in only_show:
                    continue

                not_show = [x.strip() for x in entry.get("NotShowIn", "").split(";") if x.strip()]
                if "KDE" in not_show:
                    continue

                categories_raw = entry.get("Categories", "")
                if "ConsoleOnly" in categories_raw:
                    continue

                name = pick_localized_value(entry, "Name", stem)
                if not name:
                    name = stem

                generic_name = pick_localized_value(entry, "GenericName", "")
                icon = entry.get("Icon", "").strip() or "application-x-executable"
                raw_exec = entry.get("Exec", "").strip()
                command = parse_exec_command(raw_exec, icon, name)
                if not command:
                    continue

                wm_class = entry.get("StartupWMClass", "").strip() or Path(command[0]).name
                categories = [c.strip() for c in categories_raw.split(";") if c.strip()]

                by_desktop_id[stem] = {
                    "name": name,
                    "genericName": generic_name,
                    "icon": icon,
                    "command": command,
                    "desktopId": stem,
                    "wmClass": wm_class,
                    "categories": categories,
                }
            except Exception:
                continue

    # Secondary deduplication by (casefolded name, command)
    deduped: Dict[Tuple[str, Tuple[str, ...]], Dict[str, Any]] = {}
    for app in by_desktop_id.values():
        key = (app["name"].casefold(), tuple(app["command"]))
        if key not in deduped:
            deduped[key] = app

    return sorted(deduped.values(), key=lambda app: app["name"].casefold())


def normalize_app_entry(raw: Any) -> Optional[Dict[str, Any]]:
    if not isinstance(raw, dict):
        return None
    name = str(raw.get("name", "")).strip()
    cmd_raw = raw.get("command")
    if not name or not isinstance(cmd_raw, list):
        return None
    command = [str(part).strip() for part in cmd_raw if str(part).strip()]
    if not command:
        return None

    icon = str(raw.get("icon", "")).strip() or "application-x-executable"
    desktop_id = str(raw.get("desktopId", "")).strip() or Path(command[0]).name
    wm_class = str(raw.get("wmClass", "")).strip() or Path(command[0]).name

    entry: Dict[str, Any] = {
        "name": name,
        "icon": icon,
        "command": command,
        "desktopId": desktop_id,
        "wmClass": wm_class,
    }
    if raw.get("genericName"):
        entry["genericName"] = str(raw["genericName"]).strip()
    return entry


def validate_and_repair_apps(apps_file: Path, catalog: Optional[List[Dict[str, Any]]] = None) -> Tuple[List[Dict[str, Any]], bool]:
    repaired = False
    loaded: Any = None

    if apps_file.exists():
        try:
            loaded = json.loads(apps_file.read_text(encoding="utf-8"))
        except Exception:
            loaded = None
            repaired = True
    else:
        repaired = True

    cleaned: List[Dict[str, Any]] = []
    seen_keys = set()

    if isinstance(loaded, list):
        for item in loaded:
            norm = normalize_app_entry(item)
            if norm is None:
                repaired = True
                continue
            dedup_key = (norm["name"].casefold(), tuple(norm["command"]))
            if dedup_key in seen_keys:
                repaired = True
                continue
            seen_keys.add(dedup_key)
            cleaned.append(norm)
    else:
        repaired = True

    if not cleaned:
        repaired = True
        if apps_file.exists():
            try:
                state_dir = state_home()
                state_dir.mkdir(parents=True, exist_ok=True)
                corrupt_copy = state_dir / f"apps.json.corrupt.{int(time.time())}"
                corrupt_copy.write_text(apps_file.read_text(encoding="utf-8", errors="replace"), encoding="utf-8")
            except Exception:
                pass
        if catalog:
            cleaned = [normalize_app_entry(x) for x in catalog[:6]]
            cleaned = [x for x in cleaned if x is not None]
        if not cleaned:
            cleaned = [dict(x) for x in DEFAULT_PINNED_APPS]

    if repaired:
        atomic_write_json(apps_file, cleaned)

    return cleaned, repaired


def extract_app_signatures(app: Dict[str, Any]) -> Tuple[str, ...]:
    sigs = set()
    cmd = app.get("command") or []
    if cmd:
        first_base = Path(str(cmd[0])).name.lower()
        if first_base and first_base not in NOISE_EXECUTABLES:
            sigs.add(first_base)
        if first_base == "flatpak" and "run" in cmd:
            for part in cmd:
                if "." in part and not part.startswith("-"):
                    sigs.add(part.lower())
        if first_base == "snap" and len(cmd) >= 3 and cmd[1] == "run":
            sigs.add(str(cmd[2]).lower())

    for field in ("desktopId", "wmClass"):
        val = str(app.get(field, "")).strip().lower()
        if val and val not in NOISE_EXECUTABLES:
            sigs.add(val)
            if "." in val:
                sigs.add(val.rsplit(".", 1)[-1])

    return tuple(sorted(sigs))


def detect_running_apps(
    pinned_apps: List[Dict[str, Any]],
    catalog: List[Dict[str, Any]],
    proc_root: Path = Path("/proc"),
) -> List[Dict[str, Any]]:
    uid_now = os.getuid()
    custom_proc = proc_root != Path("/proc")
    proc_entries: List[Tuple[int, str, List[str]]] = []

    if proc_root.exists():
        for pdir in proc_root.iterdir():
            if not pdir.name.isdigit():
                continue
            pid = int(pdir.name)
            try:
                if not custom_proc:
                    status_text = (pdir / "status").read_text(encoding="utf-8", errors="ignore")
                    uid_match = None
                    for line in status_text.splitlines():
                        if line.startswith("Uid:"):
                            parts = line.split()
                            if len(parts) >= 2:
                                uid_match = int(parts[1])
                            break
                    if uid_match != uid_now:
                        continue

                comm = (pdir / "comm").read_text(encoding="utf-8", errors="ignore").strip().lower()
                raw_cmd = (pdir / "cmdline").read_bytes()
                argv = [arg.decode("utf-8", errors="ignore") for arg in raw_cmd.split(b"\x00") if arg]
                if not argv and not comm:
                    continue
                exe_base = Path(argv[0]).name.lower() if argv else comm
                if exe_base in NOISE_EXECUTABLES and comm in NOISE_EXECUTABLES:
                    continue
                proc_entries.append((pid, comm, argv))
            except Exception:
                continue

    candidates: List[Tuple[bool, Dict[str, Any]]] = []
    seen_identities = set()

    for is_pinned, source_list in ((True, pinned_apps), (False, catalog)):
        for app in source_list:
            norm = normalize_app_entry(app)
            if not norm:
                continue
            identity = (norm["name"].casefold(), tuple(norm["command"]))
            if identity in seen_identities:
                continue
            seen_identities.add(identity)
            candidates.append((is_pinned, norm))

    running: List[Dict[str, Any]] = []
    for is_pinned, app in candidates:
        sigs = extract_app_signatures(app)
        if not sigs:
            continue
        matched_pids: List[int] = []
        for pid, comm, argv in proc_entries:
            exe_base = Path(argv[0]).name.lower() if argv else ""
            # Match exact binary/comm/flatpak-id (never loose substrings)
            if exe_base in sigs or comm in sigs:
                matched_pids.append(pid)
                continue
            if any(Path(a).name.lower() in sigs or a.lower() in sigs for a in argv[:4] if not a.startswith("-")):
                if exe_base in {"flatpak", "snap", "python3", "electron", "java"} or "flatpak" in argv[0]:
                    matched_pids.append(pid)

        if matched_pids:
            running.append(
                {
                    "name": app["name"],
                    "icon": app["icon"],
                    "command": app["command"],
                    "desktopId": app.get("desktopId", ""),
                    "wmClass": app.get("wmClass", ""),
                    "pinned": is_pinned,
                    "pids": sorted(matched_pids),
                }
            )

    return running


def main() -> int:
    parser = argparse.ArgumentParser(description="Gestor universal del catálogo y estado del Dock MINATO")
    parser.add_argument("--scan", action="store_true", help="Escanea archivos .desktop y actualiza el catálogo")
    parser.add_argument("--ensure", action="store_true", help="Valida y repara apps.json y catálogo si faltan o están corruptos")
    parser.add_argument("--running", action="store_true", help="Lista aplicaciones activas coincidentes en JSON")
    parser.add_argument("--quiet", action="store_true", help="Reduce la salida en consola")
    parser.add_argument("--dirs", default=None, help="Lista de directorios .desktop separados por ':'")
    parser.add_argument(
        "--apps-file", default=None,
        help="Ruta al apps.json (por defecto: $MINATO_CONFIG_HOME/apps.json o "
             "${XDG_CONFIG_HOME:-~/.config}/minato-nexus/apps.json)")
    parser.add_argument(
        "--catalog-file", default=None,
        help="Ruta al apps-catalog.json (por defecto: "
             "$MINATO_CACHE_HOME/apps-catalog.json o "
             "${XDG_CACHE_HOME:-~/.cache}/minato-nexus/apps-catalog.json)")
    parser.add_argument("--proc-root", default="/proc", help="Ruta alternativa a /proc para pruebas")
    args = parser.parse_args()

    apps_path = Path(args.apps_file).expanduser() if args.apps_file else default_apps_file()
    catalog_path = (
        Path(args.catalog_file).expanduser()
        if args.catalog_file else default_catalog_file()
    )

    if args.running:
        pinned, _ = validate_and_repair_apps(apps_path)
        catalog_data: List[Dict[str, Any]] = []
        if catalog_path.exists():
            try:
                raw_cat = json.loads(catalog_path.read_text(encoding="utf-8"))
                if isinstance(raw_cat, list):
                    catalog_data = raw_cat
            except Exception:
                catalog_data = []
        running = detect_running_apps(pinned, catalog_data, proc_root=Path(args.proc_root))
        print(json.dumps({"running": running}, ensure_ascii=False))
        return 0

    if args.ensure:
        catalog_data = []
        need_scan = not catalog_path.exists()
        if not need_scan:
            try:
                parsed = json.loads(catalog_path.read_text(encoding="utf-8"))
                if not isinstance(parsed, list):
                    need_scan = True
                else:
                    catalog_data = parsed
            except Exception:
                need_scan = True
        if need_scan:
            catalog_data = scan_catalog(get_desktop_dirs(args.dirs))
            atomic_write_json(catalog_path, catalog_data)

        pinned, repaired = validate_and_repair_apps(apps_path, catalog_data)
        if not args.quiet:
            print(json.dumps({"ok": True, "pinnedCount": len(pinned), "catalogCount": len(catalog_data), "repaired": repaired}, ensure_ascii=False))
        return 0

    catalog = scan_catalog(get_desktop_dirs(args.dirs))
    atomic_write_json(catalog_path, catalog)
    validate_and_repair_apps(apps_path, catalog)

    if not args.quiet:
        print(f"Catálogo actualizado: {len(catalog)} aplicaciones.")
        for app in catalog:
            print(f"- {app['name']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
