#!/usr/bin/env python3
"""Historial del portapapeles de MINATO (opt-in, solo local).

Lo invoca `wl-paste --watch` desde ClipboardService SOLO si el usuario
activó el toggle "Historial del portapapeles" en Ajustes (bandera
~/.config/minato-nexus/clipboard-history-enabled, apagado por
defecto). El texto copiado llega por stdin, nunca por argv.

Guarda como máximo 30 entradas de texto en
$MINATO_CACHE_HOME/clipboard-history.json (por defecto
~/.cache/minato-nexus/clipboard-history.json), con permisos 0600.
Nada se sincroniza ni sale del equipo. OJO privacidad: si copias una
contraseña con el historial activado, quedará guardada ahí hasta que
limpies el historial o lo apagues; ver docs/PRIVACY.md.

Uso:
  wl-paste --type text --watch python3 clipboard-history.py
  python3 clipboard-history.py --clear   # borra el historial
  python3 clipboard-history.py --list    # imprime el JSON (para la UI)
"""

import json
import os
import subprocess
import sys
from pathlib import Path

MAX_ENTRIES = 30
MAX_CHARS = 10000


def history_path() -> Path:
    override = os.environ.get("MINATO_CACHE_HOME", "").strip()
    if override:
        base = Path(override).expanduser()
    else:
        xdg = os.environ.get("XDG_CACHE_HOME", "").strip()
        base = (Path(xdg).expanduser() if xdg else Path.home() / ".cache") / "minato-nexus"
    return base / "clipboard-history.json"


def load(path: Path) -> list:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        if isinstance(data, list):
            return [str(x) for x in data if isinstance(x, str)][:MAX_ENTRIES]
    except (OSError, ValueError):
        pass
    return []


def save(path: Path, entries: list) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(entries, ensure_ascii=False), encoding="utf-8")
    os.chmod(tmp, 0o600)
    tmp.replace(path)


def main(argv: list) -> int:
    path = history_path()
    if "--clear" in argv:
        save(path, [])
        return 0
    if "--list" in argv:
        print(json.dumps(load(path), ensure_ascii=False))
        return 0
    if "--copy" in argv:
        # La UI manda el texto por stdin terminado en una línea
        # centinela (el Process de Quickshell no cierra stdin), y
        # aquí se entrega a wl-copy también por stdin, nunca argv.
        chunks = []
        for line in sys.stdin:
            if line.rstrip("\n") == "__MINATO_END__":
                break
            chunks.append(line)
        text = "".join(chunks)
        if text.endswith("\n"):
            text = text[:-1]
        try:
            subprocess.run(["wl-copy"], input=text.encode("utf-8"),
                           check=False, timeout=5)
        except (OSError, subprocess.TimeoutExpired):
            pass
        return 0
    # Modo watch: el texto copiado llega por stdin.
    text = sys.stdin.read()
    if not text or not text.strip():
        return 0
    if len(text) > MAX_CHARS:
        text = text[:MAX_CHARS]
    entries = [e for e in load(path) if e != text]
    entries.insert(0, text)
    save(path, entries[:MAX_ENTRIES])
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
