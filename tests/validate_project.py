#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
errors = []


def check_forbidden_artifacts():
    # "public" se prohibió tras borrar los huérfanos de AI Studio (Fase 3,
    # 2026-12-27): Vite usa resources/ como publicDir, no debe reaparecer.
    forbidden_dirs = ["Minato.1.0", "Minato.2.0", "MINATO-Shell", "backups", ".next", "__pycache__", "public"]
    for d in forbidden_dirs:
        if (ROOT / d).exists():
            errors.append(f"Directorio residual/prohibido encontrado: {d}")

    forbidden_root_files = [
        ".env",
        ".env.local",
    ]
    for rf in forbidden_root_files:
        if (ROOT / rf).exists():
            errors.append(f"Archivo secreto residual en raíz: {rf}")

    for path in ROOT.rglob("*"):
        if ".aistudio" in path.parts or ".git" in path.parts or "node_modules" in path.parts or "dist" in path.parts:
            continue
        if path.is_dir() and path.name == "__pycache__":
            errors.append(f"Directorio __pycache__ residual: {path.relative_to(ROOT)}")
            continue
        if path.is_file():
            name = path.name
            if name.endswith((".bak", ".old", ".pyc", ".key", ".pem")) or ".bak-" in name or name in {"=", "0", ".env", ".env.local"}:
                errors.append(f"Archivo residual/backup/secreto encontrado: {path.relative_to(ROOT)}")


def check_shell_scripts():
    sh_files = [ROOT / "start-minato.sh", *sorted((ROOT / "scripts").rglob("*.sh"))]
    for sh in sh_files:
        if not sh.exists():
            errors.append(f"Script esperado inexistente: {sh.relative_to(ROOT)}")
            continue
        res = subprocess.run(["bash", "-n", str(sh)], capture_output=True, text=True)
        if res.returncode != 0:
            errors.append(f"Error bash -n en {sh.relative_to(ROOT)}: {res.stderr.strip()}")
        # Fase 4: el +x ya no es requisito (todo se invoca con bash/python3
        # explícitos, un clon sin permisos arranca igual); solo se exige shebang.
        if not sh.read_text(encoding="utf-8", errors="replace").startswith("#!"):
            errors.append(f"Falta shebang en {sh.relative_to(ROOT)}")


def check_python_scripts():
    import py_compile
    py_files = [*sorted((ROOT / "scripts").rglob("*.py")), *sorted((ROOT / "tests").rglob("*.py"))]
    for py in py_files:
        try:
            py_compile.compile(str(py), cfile=f"/tmp/minato_check_{py.stem}.pyc", doraise=True)
        except py_compile.PyCompileError as exc:
            errors.append(f"Error py_compile en {py.relative_to(ROOT)}: {exc}")
    # Fase 4: tampoco se exige +x en los .py (se invocan con python3 -B).


def check_json_configs():
    for jf in sorted((ROOT / "config").glob("*.json")):
        try:
            data = json.loads(jf.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"JSON inválido en {jf.relative_to(ROOT)}: {exc}")
            continue
        if jf.name == "config.example.json":
            if not isinstance(data, dict):
                errors.append("config/config.example.json debe contener un objeto JSON")
        elif not isinstance(data, list):
            errors.append(f"{jf.relative_to(ROOT)} debe contener una lista JSON")


def strip_qml_comments_and_strings(text: str) -> str:
    out = []
    i = 0
    n = len(text)
    in_line_comment = False
    in_block_comment = False
    in_str = None
    in_regex = False
    in_char_class = False
    last_non_ws = ""
    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if in_line_comment:
            if ch == "\n":
                in_line_comment = False
                out.append(ch)
                last_non_ws = "\n"
            i += 1
            continue
        if in_block_comment:
            if ch == "*" and nxt == "/":
                in_block_comment = False
                i += 2
            else:
                i += 1
            continue
        if in_str:
            if ch == "\\":
                i += 2
                continue
            if ch == in_str:
                in_str = None
                last_non_ws = '"'
            i += 1
            continue
        if in_regex:
            if ch == "\\":
                i += 2
                continue
            if ch == "[":
                in_char_class = True
            elif ch == "]" and in_char_class:
                in_char_class = False
            elif ch == "/" and not in_char_class:
                in_regex = False
                last_non_ws = ")"
            elif ch == "\n":
                in_regex = False
                in_char_class = False
                out.append(ch)
            i += 1
            continue
        if ch == "/" and nxt == "/":
            in_line_comment = True
            i += 2
            continue
        if ch == "/" and nxt == "*":
            in_block_comment = True
            i += 2
            continue
        if ch == "/" and last_non_ws in ("", "(", "=", ",", ":", "[", "!", "&", "|", "?", ";", "{", "}", "\n"):
            in_regex = True
            in_char_class = False
            i += 1
            continue
        if ch in ('"', "'"):
            in_str = ch
            i += 1
            continue
        if not ch.isspace():
            last_non_ws = ch
        elif ch == "\n":
            last_non_ws = "\n"
        out.append(ch)
        i += 1
    return "".join(out)


def discover_qml_files():
    ignored = {".aistudio", ".git", "node_modules", "dist", "backups"}
    found = []
    for p in ROOT.rglob("*.qml"):
        if any(part in ignored for part in p.relative_to(ROOT).parts):
            continue
        if p.is_file():
            found.append(p)
    return sorted(set(found))


def check_qml_files():
    qml_files = discover_qml_files()
    import_re = re.compile(r'^\s*import\s+"([^"]+)"', re.MULTILINE)
    resolved_re = re.compile(r'Qt\.resolvedUrl\(\s*"([^"]+)"\s*(\+|\))')
    bare_img_re = re.compile(r'source:\s*"([^"]+\.(?:png|jpg|jpeg|svg))"')

    for qml in qml_files:
        rel = qml.relative_to(ROOT)
        if not qml.exists():
            errors.append(f"Archivo QML faltante: {rel}")
            continue
        raw = qml.read_text(encoding="utf-8")

        if "/home/jos_prrls" in raw or "MINATO-Shell" in raw and "User-Agent" not in raw and "--who=MINATO-Shell" not in raw:
            for idx, line in enumerate(raw.splitlines(), 1):
                if "/home/jos_prrls" in line:
                    errors.append(f"Ruta hardcodeada de usuario en {rel}:{idx}")
                elif "MINATO-Shell" in line and "User-Agent" not in line and "--who=MINATO-Shell" not in line:
                    errors.append(f"Referencia heredada a MINATO-Shell en {rel}:{idx}")

        cleaned = strip_qml_comments_and_strings(raw)
        if cleaned.count("{") != cleaned.count("}"):
            errors.append(f"Llaves desbalanceadas en {rel}: {{={cleaned.count('{')}, }}={cleaned.count('}')}")
        if cleaned.count("(") != cleaned.count(")"):
            errors.append(f"Paréntesis desbalanceados en {rel}: (={cleaned.count('(')}, )={cleaned.count(')')}")

        for match in import_re.finditer(raw):
            target = (qml.parent / match.group(1)).resolve()
            if not target.is_dir():
                errors.append(f"Import relativo inválido en {rel}: {match.group(1)}")

        for match in resolved_re.finditer(raw):
            rel_path = match.group(1)
            suffix = match.group(2)
            candidate = (qml.parent / rel_path).resolve()
            if suffix == "+":
                # Directory prefix e.g. "../../resources/wallpapers/"
                if not candidate.is_dir():
                    errors.append(f"Directorio Qt.resolvedUrl inexistente en {rel}: {rel_path}")
            else:
                if not candidate.exists():
                    errors.append(f"Ruta Qt.resolvedUrl inexistente en {rel}: {rel_path}")

        for match in bare_img_re.finditer(raw):
            errors.append(f"Ruta de imagen sin Qt.resolvedUrl en {rel}: {match.group(1)}")

    qmldir = ROOT / "resources" / "themes" / "qmldir"
    if not qmldir.exists():
        errors.append("Falta resources/themes/qmldir")
    else:
        for line in qmldir.read_text(encoding="utf-8").splitlines():
            parts = line.strip().split()
            if len(parts) >= 4 and parts[0] == "singleton":
                target = qmldir.parent / parts[3]
                if not target.exists():
                    errors.append(f"Archivo declarado en qmldir inexistente: {parts[3]}")


def check_required_files():
    required = [
        ".gitignore",
        "shell.qml",
        "start-minato.sh",
        "README.md",
        "LICENSE",
        "docs/ARCHITECTURE.md",
        "docs/AUDIT_REPORT.md",
        "docs/RECOVERY.md",
        "config/apps.json",
        "config/config.example.json",
        "scripts/system/check-dependencies.sh",
        "scripts/system/user-config.py",
        # El catálogo del Dock se genera en ~/.cache/minato-nexus (Fase 4);
        # config/apps-catalog.json ya no se usa ni se versiona.
        "package.json",
        "package-lock.json",
        "resources/themes/Theme.qml",
        "resources/themes/qmldir",
        "design/tokens.json",
        "scripts/dev/generate-tokens.py",
        "docs/SYNC.md",
        "docs/CREDITS.md",
        "docs/PRIVACY.md",
        "CONTRIBUTING.md",
        "CHANGELOG.md",
        "docs/DECISION-PRODUCTO.md",
        ".github/workflows/ci.yml",
        "scripts/system/install-autostart.sh",
        "scripts/system/uninstall-autostart.sh",
        "scripts/system/minato-shell.service",
        "scripts/system/monitor.sh",
        "scripts/system/stop-minato.sh",
    ]
    for item in required:
        if not (ROOT / item).exists():
            errors.append(f"Archivo requerido faltante: {item}")


def check_m02_security_and_regressions():
    code_files = [
        ROOT / "start-minato.sh",
        ROOT / "shell.qml",
        *sorted((ROOT / "scripts").rglob("*.sh")),
        *sorted((ROOT / "scripts").rglob("*.py")),
        *sorted((ROOT / "scripts").rglob("*.service")),
        *discover_qml_files(),
    ]
    secret_patterns = [
        ("clave privada PEM", re.compile(r"BEGIN (?:RSA |OPENSSH |EC |)PRIVATE KEY")),
        ("token API", re.compile(r"(?:sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{20,}|AIza[0-9A-Za-z_-]{35})")),
    ]

    for path in code_files:
        rel = path.relative_to(ROOT)
        text = path.read_text(encoding="utf-8", errors="replace")
        for idx, line in enumerate(text.splitlines(), 1):
            if "minato2026" in line:
                errors.append(f"Contraseña hardcodeada 'minato2026' encontrada en {rel}:{idx}")
            if re.search(r"pkill\b.*quickshell", line):
                errors.append(f"Uso inseguro de pkill sobre quickshell en {rel}:{idx}")
            if re.search(r"kquitapp6\b.*plasmashell|systemctl\b.*\bmask\b.*plasma", line):
                errors.append(f"Desactivación insegura de plasmashell en {rel}:{idx}")
            if "minato-only-shell" in line and not (str(rel) == "scripts/system/install-autostart.sh" and "rm -f" in line):
                errors.append(f"Referencia activa a minato-only-shell en {rel}:{idx}")
            for label, pat in secret_patterns:
                if pat.search(line):
                    errors.append(f"Posible secreto ({label}) en {rel}:{idx}")

    for sim_target in ["src/modules/OverviewTab.qml", "src/modules/HomeTab.qml", "src/dashboard/IndependentPanel.qml"]:
        text = (ROOT / sim_target).read_text(encoding="utf-8")
        if '"24°C"' in text or '"Despejado"' in text:
            errors.append(f"Valor meteorológico simulado encontrado en {sim_target}")

    music_text = (ROOT / "src/modules/MusicTab.qml").read_text(encoding="utf-8")
    if "var vol = 68" in music_text or "var pvol = 85" in music_text:
        errors.append("Valores simulados de volumen heredados en src/modules/MusicTab.qml")

    start_text = (ROOT / "start-minato.sh").read_text(encoding="utf-8")
    for token in ("stop-minato.sh", "minato.pid", "minato-shell.log"):
        if token not in start_text:
            errors.append(f"start-minato.sh no integra '{token}'")

    svc_text = (ROOT / "scripts/system/minato-shell.service").read_text(encoding="utf-8")
    if "ExecStop=" not in svc_text:
        errors.append("minato-shell.service debe definir ExecStop=")


def check_functional_scripts():
    env = os.environ.copy()
    env["PYTHONDONTWRITEBYTECODE"] = "1"

    import tempfile as _tf
    with _tf.TemporaryDirectory(prefix="minato_check_home_") as _home:
        check_env = dict(env, HOME=_home, XDG_CONFIG_HOME=f"{_home}/.config",
                         XDG_CACHE_HOME=f"{_home}/.cache", XDG_STATE_HOME=f"{_home}/.local/state")
        chk = subprocess.run(["bash", str(ROOT / "start-minato.sh"), "--check"], capture_output=True, text=True, env=check_env)
    if chk.returncode != 0 or "OK:" not in chk.stdout:
        errors.append(f"start-minato.sh --check falló: rc={chk.returncode} out={chk.stdout.strip()} err={chk.stderr.strip()}")

    stp = subprocess.run(["bash", str(ROOT / "scripts/system/stop-minato.sh"), "--help"], capture_output=True, text=True, env=env)
    if stp.returncode != 0:
        errors.append(f"stop-minato.sh --help falló: rc={stp.returncode}")

    autostart = subprocess.run(["bash", str(ROOT / "scripts/system/install-autostart.sh"), "--only-minato"], capture_output=True, text=True, env=env)
    if autostart.returncode == 0:
        errors.append("install-autostart.sh --only-minato debería rechazarse con código distinto de 0")

    mon_bar = subprocess.run(["bash", str(ROOT / "scripts/system/monitor.sh")], capture_output=True, text=True, env=env)
    bar_line = mon_bar.stdout.strip()
    bar_parts = bar_line.split("|")
    if mon_bar.returncode != 0 or len(bar_parts) != 8:
        errors.append(f"monitor.sh formato Bar inválido: rc={mon_bar.returncode} salida='{bar_line}'")
    elif not (bar_parts[0].isdigit() and bar_parts[1].isdigit()):
        errors.append(f"monitor.sh debe reportar CPU y RAM reales numéricos en Linux: '{bar_line}'")

    mon_ext = subprocess.run(["bash", str(ROOT / "scripts/system/monitor.sh"), "--extended"], capture_output=True, text=True, env=env)
    ext_keys = {line.split("=", 1)[0] for line in mon_ext.stdout.splitlines() if "=" in line}
    expected_keys = {"cpu", "ram", "temp", "battery", "storage_pct", "volume", "brightness", "gpu"}
    missing_keys = sorted(expected_keys - ext_keys)
    if mon_ext.returncode != 0 or missing_keys:
        errors.append(f"monitor.sh --extended incompleto (faltan {missing_keys})")

    spd = subprocess.run(["bash", str(ROOT / "scripts/network/wifi-speed.sh"), "nonexistent_iface_xyz"], capture_output=True, text=True, env=env)
    if spd.returncode != 0 or spd.stdout.strip() != "N/D":
        errors.append(f"wifi-speed.sh ante interfaz inexistente devolvió '{spd.stdout.strip()}' (rc={spd.returncode})")

    wconn = subprocess.run(["bash", str(ROOT / "scripts/network/wifi-connect.sh"), ""], capture_output=True, text=True, env=env)
    if wconn.returncode == 0 or "ERR:empty_ssid" not in wconn.stdout:
        errors.append(f"wifi-connect.sh con SSID vacío debería fallar con ERR:empty_ssid (rc={wconn.returncode}, out='{wconn.stdout.strip()}')")


def load_design_tokens():
    """Fuente única de diseño (Fase 3): design/tokens.json."""
    try:
        return json.loads((ROOT / "design" / "tokens.json").read_text(encoding="utf-8"))
    except Exception as exc:
        errors.append(f"design/tokens.json ilegible: {exc}")
        return None


def check_design_tokens_sync():
    """Theme.qml, index.css y TAB_BACKGROUNDS deben derivar de tokens.json.

    Regenera en memoria vía scripts/dev/generate-tokens.py --check y
    compara; cualquier edición a mano de un archivo generado (o cambio
    en tokens.json sin regenerar) hace fallar la validación.
    """
    if load_design_tokens() is None:
        return
    env = os.environ.copy()
    env["PYTHONDONTWRITEBYTECODE"] = "1"
    res = subprocess.run(
        ["python3", "-B", str(ROOT / "scripts" / "dev" / "generate-tokens.py"), "--check"],
        capture_output=True,
        text=True,
        env=env,
    )
    if res.returncode != 0:
        detail = (res.stdout + res.stderr).strip().replace("\n", "; ")
        errors.append(
            "Tokens de diseño desincronizados de design/tokens.json "
            f"(regenera con scripts/dev/generate-tokens.py): {detail}"
        )


def check_m03_dock_suite():
    import tempfile

    tokens = load_design_tokens() or {}
    trio = tokens.get("colors", {})

    dock_qml = (ROOT / "src" / "dashboard" / "Dock.qml").read_text(encoding="utf-8")
    for required_token in (
        "iconSize: 48",
        "maxZoom: 1.45",
        "zoomRadius: 178",
        trio.get("accent", ""),
        "contextMenuPanel",
        "iconFailed",
    ):
        if required_token and required_token not in dock_qml:
            errors.append(f"Falta requisito M-03 '{required_token}' en src/dashboard/Dock.qml")

    # Fase 5: los procesos del Dock viven en DockService, no en la vista.
    dock_service = (ROOT / "src" / "services" / "DockService.qml").read_text(encoding="utf-8")
    for required_token in ("runningPoller", "repairRunner", "appLauncher"):
        if required_token not in dock_service:
            errors.append(f"Falta requisito M-03 '{required_token}' en src/services/DockService.qml")

    # Fase 1 (Plasma real): reconstruir el modelo del Dock con clear()
    # destruye el delegado que ejecuta el gesto y las referencias a
    # root tras moveApp dan "ReferenceError: root is not defined".
    # syncDockModel debe actualizar de forma incremental.
    if "dockModelInternal.clear()" in dock_service:
        errors.append(
            "DockService.qml no debe reconstruir dockModel con clear(): "
            "destruye los delegados a mitad de gesto (ReferenceError root)"
        )

    # Fase 1 (Plasma real): en el delegate del gestor de apps, Qt
    # convierte el array anidado `command` en QVariantList y
    # Array.isArray() da false; exigirlo en sanitizeAppEntry
    # rechazaba todas las entradas y Abrir/Fijar del gestor no
    # hacían nada (Quitar sí, porque solo usa el índice).
    if "Array.isArray(raw.command)" in dock_service:
        errors.append(
            "DockService.qml no debe exigir Array.isArray(raw.command): "
            "desde el delegate del gestor command es QVariantList y "
            "Abrir/Fijar quedarían rechazados en silencio"
        )

    # Sistema trío neón (pedido por Josué el 2026-12-27): morado principal,
    # azul neón secundario y azul eléctrico para datos vivos. Los valores
    # exactos viven en design/tokens.json (fuente única, Fase 3);
    # Theme.qml generado debe declararlos tal cual.
    theme_qml = (ROOT / "resources" / "themes" / "Theme.qml").read_text(encoding="utf-8")
    for token_name in ("accent", "accentBlue", "accentElectric"):
        token_hex = trio.get(token_name, "")
        if not token_hex or not re.search(
            rf"property color {token_name}:\s*\"{re.escape(token_hex)}\"", theme_qml
        ):
            errors.append(
                f"Falta token del trío neón M-03 '{token_name}: {token_hex}' en resources/themes/Theme.qml"
            )

    action_sh = (ROOT / "scripts" / "applications" / "minato-action.sh").read_text(encoding="utf-8")
    if "ERR:not_found:" not in action_sh or "CLASSES_JSON" not in action_sh:
        errors.append("minato-action.sh no implementa validación de comando o clases dinámicas")

    dock_py = ROOT / "scripts" / "applications" / "dock-manager.py"
    dock_py_text = dock_py.read_text(encoding="utf-8")
    if "shell=True" in dock_py_text or "os.system" in dock_py_text:
        errors.append("Uso inseguro de shell=True / os.system en dock-manager.py")

    env = os.environ.copy()
    env["PYTHONDONTWRITEBYTECODE"] = "1"

    with tempfile.TemporaryDirectory(prefix="minato_m03_test_") as tmp:
        tmp_path = Path(tmp)
        env["XDG_STATE_HOME"] = str(tmp_path / "state")

        dir_user = tmp_path / "apps_user"
        dir_sys = tmp_path / "apps_sys"
        dir_user.mkdir()
        dir_sys.mkdir()

        # 1. App normal con %U y duplicado en dir_sys (debe ganar dir_user)
        (dir_user / "org.example.editor.desktop").write_text(
            "[Desktop Entry]\nType=Application\nName=Minato Edit\nIcon=accessories-text-editor\nExec=/bin/true %U\nStartupWMClass=MinatoEdit\n",
            encoding="utf-8",
        )
        (dir_sys / "org.example.editor.desktop").write_text(
            "[Desktop Entry]\nType=Application\nName=Minato Edit Old\nIcon=old\nExec=/bin/false %U\n",
            encoding="utf-8",
        )
        # 2. App sin icono estándar y con espacios/comillas en Exec
        (dir_sys / "noicon.desktop").write_text(
            "[Desktop Entry]\nType=Application\nName=NoIconApp\nExec=\"/bin/true\" --flag %f\n",
            encoding="utf-8",
        )
        # 3. Entradas que deben filtrarse
        (dir_sys / "hidden.desktop").write_text(
            "[Desktop Entry]\nType=Application\nName=HiddenApp\nNoDisplay=true\nExec=/bin/true\n",
            encoding="utf-8",
        )
        (dir_sys / "term.desktop").write_text(
            "[Desktop Entry]\nType=Application\nName=TermApp\nTerminal=true\nExec=/bin/true\n",
            encoding="utf-8",
        )
        (dir_sys / "broken.desktop").write_text("<<<INVALID DESKTOP>>>\n", encoding="utf-8")

        cat_file = tmp_path / "apps-catalog.json"
        apps_file = tmp_path / "apps.json"

        scan_res = subprocess.run(
            [
                "python3",
                "-B",
                str(dock_py),
                "--scan",
                "--quiet",
                "--dirs",
                f"{dir_user}:{dir_sys}",
                "--catalog-file",
                str(cat_file),
                "--apps-file",
                str(apps_file),
            ],
            capture_output=True,
            text=True,
            env=env,
        )
        if scan_res.returncode != 0:
            errors.append(f"M-03 dock-manager --scan falló: {scan_res.stderr}")
            return

        cat_data = json.loads(cat_file.read_text(encoding="utf-8"))
        names = [a["name"] for a in cat_data]
        if "Minato Edit" not in names or "Minato Edit Old" in names:
            errors.append(f"M-03 deduplicación por desktopId falló: {names}")
        if "HiddenApp" in names or "TermApp" in names:
            errors.append(f"M-03 filtrado NoDisplay/Terminal falló: {names}")
        no_icon_item = next((a for a in cat_data if a["name"] == "NoIconApp"), None)
        if not no_icon_item or no_icon_item["icon"] != "application-x-executable" or "%f" in " ".join(no_icon_item["command"]):
            errors.append(f"M-03 manejo de app sin icono / códigos %f falló: {no_icon_item}")

        # 4. Recuperación ante JSON corrupto
        apps_file.write_text("{corrupto!!!", encoding="utf-8")
        rep_res = subprocess.run(
            [
                "python3",
                "-B",
                str(dock_py),
                "--ensure",
                "--apps-file",
                str(apps_file),
                "--catalog-file",
                str(cat_file),
            ],
            capture_output=True,
            text=True,
            env=env,
        )
        if rep_res.returncode != 0:
            errors.append(f"M-03 --ensure sobre JSON corrupto falló: {rep_res.stderr}")
        else:
            rep_info = json.loads(rep_res.stdout)
            repaired_apps = json.loads(apps_file.read_text(encoding="utf-8"))
            if not rep_info.get("repaired") or not isinstance(repaired_apps, list) or len(repaired_apps) == 0:
                errors.append(f"M-03 recuperación de configuración corrupta incompleta: {rep_info}")

        # 4b. Fijar, reordenar, persistir y quitar favoritos (simulando reinicio)
        pinned_seq = [
            {"name": "Visual Studio Code", "icon": "vscode", "command": ["/usr/share/code/code"], "desktopId": "code", "wmClass": "code"},
            {"name": "Spotify", "icon": "spotify", "command": ["spotify"], "desktopId": "spotify", "wmClass": "spotify"},
            no_icon_item,
        ]
        apps_file.write_text(json.dumps(pinned_seq), encoding="utf-8")
        # Reordenar: mover NoIconApp a posición 0 y quitar Spotify
        reordered = [pinned_seq[2], pinned_seq[0]]
        apps_file.write_text(json.dumps(reordered), encoding="utf-8")
        persist_res = subprocess.run(
            ["python3", "-B", str(dock_py), "--ensure", "--apps-file", str(apps_file), "--catalog-file", str(cat_file)],
            capture_output=True,
            text=True,
            env=env,
        )
        reloaded = json.loads(apps_file.read_text(encoding="utf-8"))
        if persist_res.returncode != 0 or [x["name"] for x in reloaded] != ["NoIconApp", "Visual Studio Code"]:
            errors.append(f"M-03 persistencia tras reordenar/quitar falló: {[x.get('name') for x in reloaded]}")

        # 5. Reconocimiento de aplicaciones abiertas sin falsos positivos
        apps_file.write_text(
            json.dumps(
                [
                    {"name": "Visual Studio Code", "icon": "vscode", "command": ["/usr/share/code/code"], "desktopId": "code", "wmClass": "code"},
                    {"name": "Spotify", "icon": "spotify", "command": ["spotify"], "desktopId": "spotify", "wmClass": "spotify"},
                ]
            ),
            encoding="utf-8",
        )
        mock_proc = tmp_path / "proc"
        for pid, comm, cmd in (
            ("101", "spotify", b"spotify\x00"),
            ("102", "codex", b"/usr/bin/codex\x00"),
            ("103", "noiconapp", b"/bin/true\x00--flag\x00"),
            ("104", "quickshell", b"quickshell\x00-p\x00.\x00"),
        ):
            p = mock_proc / pid
            p.mkdir(parents=True)
            (p / "comm").write_text(comm + "\n", encoding="utf-8")
            (p / "cmdline").write_bytes(cmd)

        # Añadimos Dolphin para verificar app abierta NO fijada sin confundir /bin/true
        cat_with_dolphin = cat_data + [
            {"name": "Dolphin", "icon": "org.kde.dolphin", "command": ["dolphin"], "desktopId": "org.kde.dolphin", "wmClass": "dolphin"}
        ]
        cat_file.write_text(json.dumps(cat_with_dolphin), encoding="utf-8")
        dp = mock_proc / "105"
        dp.mkdir(parents=True)
        (dp / "comm").write_text("dolphin\n", encoding="utf-8")
        (dp / "cmdline").write_bytes(b"/usr/bin/dolphin\x00")

        run_res = subprocess.run(
            [
                "python3",
                "-B",
                str(dock_py),
                "--running",
                "--apps-file",
                str(apps_file),
                "--catalog-file",
                str(cat_file),
                "--proc-root",
                str(mock_proc),
            ],
            capture_output=True,
            text=True,
            env=env,
        )
        if run_res.returncode != 0:
            errors.append(f"M-03 --running falló: {run_res.stderr}")
        else:
            running_list = json.loads(run_res.stdout).get("running", [])
            running_names = {r["name"]: r["pinned"] for r in running_list}
            if running_names.get("Spotify") is not True or running_names.get("Dolphin") is not False:
                errors.append(f"M-03 detección de abiertas/fijadas incorrecta: {running_names}")
            if "Visual Studio Code" in running_names:
                errors.append("M-03 falso positivo: 'codex' activó 'Visual Studio Code'")

    # 6. Pruebas de minato-action.sh (app inexistente y comando válido)
    missing_act = subprocess.run(
        ["bash", str(ROOT / "scripts" / "applications" / "minato-action.sh"), "fakeapp", "/nonexistent/minato_missing_bin"],
        capture_output=True,
        text=True,
        env=env,
    )
    if missing_act.returncode != 127 or "ERR:not_found:" not in missing_act.stderr:
        errors.append(f"M-03 minato-action.sh ante app inexistente falló: rc={missing_act.returncode} err={missing_act.stderr.strip()}")

    ok_act = subprocess.run(
        ["bash", str(ROOT / "scripts" / "applications" / "minato-action.sh"), "testtrue", "toggle", "/bin/true"],
        capture_output=True,
        text=True,
        env=env,
    )
    if ok_act.returncode != 0 or "OK:" not in ok_act.stdout:
        errors.append(f"M-03 minato-action.sh con comando válido falló: rc={ok_act.returncode} out={ok_act.stdout.strip()} err={ok_act.stderr.strip()}")


def check_architecture_rules():
    """Reglas de arquitectura: secretos fuera de argv e instalador seguro."""
    # Ningún script ni QML puede pasar una contraseña como argumento de proceso:
    # argv es legible por cualquier usuario local vía /proc/<pid>/cmdline.
    argv_secret_patterns = [
        ("password como argumento shell", re.compile(r'\bpassword\s+"\$')),
        ("psk como argumento shell", re.compile(r'wifi-sec\.psk\s+"\$')),
        ("password en argv QML", re.compile(r'push\(\s*"password"\s*\)')),
        ("secreto como $1 en shell -c", re.compile(r'printf[^"\n]*"\$1"[^"\n]*(?:wl-copy|xclip)')),
    ]
    code_files = [
        *sorted((ROOT / "scripts").rglob("*.sh")),
        *discover_qml_files(),
    ]
    for path in code_files:
        rel = path.relative_to(ROOT)
        text = path.read_text(encoding="utf-8", errors="replace")
        for idx, line in enumerate(text.splitlines(), 1):
            for label, pat in argv_secret_patterns:
                if pat.search(line):
                    errors.append(f"Secreto en argv ({label}) en {rel}:{idx}")

    wifi_connect = (ROOT / "scripts" / "network" / "wifi-connect.sh").read_text(encoding="utf-8")
    if "read -r pass" not in wifi_connect or "--ask" not in wifi_connect:
        errors.append("wifi-connect.sh debe leer la contraseña de stdin y usar nmcli --ask")

    # Fase 5: la conexión vive en NetworkService; la pestaña solo presenta.
    network_service = (ROOT / "src" / "services" / "NetworkService.qml").read_text(encoding="utf-8")
    if "wifiConnectScript" not in network_service or "stdinEnabled: true" not in network_service:
        errors.append("NetworkService.qml debe conectar vía wifi-connect.sh enviando el secreto por stdin")

    gitignore = (ROOT / ".gitignore").read_text(encoding="utf-8")
    if "config/apps-catalog.json" not in gitignore:
        errors.append(".gitignore debe cubrir el catálogo heredado config/apps-catalog.json (Fase 4: ahora vive en ~/.cache/minato-nexus)")

    template = (ROOT / "scripts" / "system" / "minato-shell.service").read_text(encoding="utf-8")
    if "__MINATO_DIR__" not in template or "Desktop/MINATO" in template:
        errors.append("minato-shell.service debe ser plantilla con __MINATO_DIR__, sin ruta personal fija")

    env = os.environ.copy()
    env["PYTHONDONTWRITEBYTECODE"] = "1"

    # La contraseña como argumento extra debe rechazarse.
    argv_pass = subprocess.run(
        ["bash", str(ROOT / "scripts" / "network" / "wifi-connect.sh"), "RedEjemplo", "clave-en-argv"],
        input="",
        capture_output=True,
        text=True,
        env=env,
    )
    if argv_pass.returncode == 0 or "ERR:usage" not in argv_pass.stdout:
        errors.append("wifi-connect.sh debe rechazar la contraseña pasada como argumento (ERR:usage)")

    # El instalador en dry-run renderiza la unidad sin escribir ni usar systemctl.
    dry = subprocess.run(
        ["bash", str(ROOT / "scripts" / "system" / "install-autostart.sh"), "--dry-run"],
        capture_output=True,
        text=True,
        env=env,
    )
    if dry.returncode != 0 or "__MINATO_DIR__" in dry.stdout or 'ExecStart=/bin/bash "' not in dry.stdout:
        errors.append(f"install-autostart.sh --dry-run no renderizó una unidad válida: rc={dry.returncode}")

    undry = subprocess.run(
        ["bash", str(ROOT / "scripts" / "system" / "uninstall-autostart.sh"), "--dry-run"],
        capture_output=True,
        text=True,
        env=env,
    )
    if undry.returncode != 0 or "Dry-run" not in undry.stdout:
        errors.append(f"uninstall-autostart.sh --dry-run falló: rc={undry.returncode}")


def check_service_layer_rules():
    """Fase 5: las vistas activas no hablan con el sistema; los servicios no pintan.

    Excepciones documentadas (inventario Fase 3, decisión de Josué pendiente):
    HomeTab, IndependentPanel y src/widgets/ están inactivos (nadie los
    instancia) y conservan sus Process hasta decidir si se archivan o se
    componen; si alguno vuelve a usarse, debe pasar por un servicio antes.
    """
    active_views = [
        "src/modules/OverviewTab.qml",
        "src/modules/MusicTab.qml",
        "src/modules/BrightnessTab.qml",
        "src/modules/WifiTab.qml",
        "src/modules/BluetoothTab.qml",
        "src/modules/SettingsTab.qml",
        "src/dashboard/Bar.qml",
        "src/dashboard/Dock.qml",
        "src/dashboard/MainDashboard.qml",
        "src/dashboard/SessionBar.qml",
        "src/dashboard/CalendarPanel.qml",
        "src/dashboard/Essentials.qml",
    ]
    forbidden_in_view = [
        ("Process directo", re.compile(r"^\s*Process\s*\{", re.M)),
        ("execDetached directo", re.compile(r"execDetached\s*\(")),
        ("FileView directo", re.compile(r"^\s*FileView\s*\{", re.M)),
        (
            "comando de sistema directo",
            re.compile(
                r"[\"'](?:nmcli|bluetoothctl|playerctl|wpctl|pactl|rfkill|qdbus6|gdbus|"
                r"systemctl|loginctl|brightnessctl|kscreen-doctor|kwriteconfig6|gammastep|"
                r"ddcutil|notify-send|plasma-apply-wallpaperimage|plasma-apply-colorscheme|"
                r"powerprofilesctl|upower)[\"']"
            ),
        ),
        ("script puente directo", re.compile(r"scripts/(?:system|network|audio|applications)/")),
    ]
    for rel in active_views:
        text = (ROOT / rel).read_text(encoding="utf-8")
        for label, pat in forbidden_in_view:
            if pat.search(text):
                errors.append(
                    f"Capa de servicios (Fase 5): {label} en {rel}; "
                    "debe vivir en src/services/"
                )

    services_dir = ROOT / "src" / "services"
    expected_services = {
        "BarService.qml",
        "BluetoothService.qml",
        "ClipboardService.qml",
        "DisplayService.qml",
        "DockService.qml",
        "MediaService.qml",
        "NetworkService.qml",
        "LauncherService.qml",
        "OsdService.qml",
        "SessionService.qml",
        "SettingsService.qml",
        "SystemService.qml",
    }
    found_services = {p.name for p in services_dir.glob("*.qml")} if services_dir.is_dir() else set()
    for missing in sorted(expected_services - found_services):
        errors.append(f"Capa de servicios (Fase 5): falta src/services/{missing}")

    # Registro explícito de tipos: sin qmldir, Quickshell sintetiza el
    # módulo escaneando la carpeta, y un servicio recién agregado puede
    # no quedar registrado en el equipo del usuario (recarga en
    # caliente durante un git pull / caché QML), rompiendo el arranque
    # con «ClipboardService is not a type» (2026-12-27). El qmldir
    # declara los tipos a mano y esta regla lo mantiene completo:
    # todo *Service instanciado en una vista activa debe existir como
    # archivo, estar registrado en el qmldir y la vista debe importar
    # el directorio de servicios.
    qmldir_path = services_dir / "qmldir"
    registered_services = set()
    if not qmldir_path.is_file():
        errors.append(
            "Capa de servicios: falta src/services/qmldir; sin registro "
            "explícito un servicio nuevo puede dar «is not a type» al arrancar"
        )
    else:
        for line in qmldir_path.read_text(encoding="utf-8").splitlines():
            m = re.match(r"^([A-Za-z]\w*)\s+\d+\.\d+\s+([A-Za-z]\w*\.qml)$", line.strip())
            if m:
                registered_services.add(m.group(1))
                if m.group(2) != f"{m.group(1)}.qml":
                    errors.append(
                        f"Capa de servicios: qmldir registra {m.group(1)} "
                        f"en {m.group(2)}; debe ser {m.group(1)}.qml"
                    )
        found_stems = {name[:-4] for name in found_services}
        for missing in sorted(found_stems - registered_services):
            errors.append(
                f"Capa de servicios: {missing} existe en src/services/ pero "
                "no está registrado en src/services/qmldir («is not a type» al arrancar)"
            )
        for extra in sorted(registered_services - found_stems):
            errors.append(
                f"Capa de servicios: qmldir registra {extra} pero no existe "
                f"src/services/{extra}.qml"
            )
    service_use = re.compile(r"^\s*([A-Za-z]\w*Service)\s*\{", re.M)
    services_import = re.compile(r'import\s+(?:"\.\./services"|qs\.src\.services)(?=\s|$)')
    for rel in active_views:
        text = (ROOT / rel).read_text(encoding="utf-8")
        used = set(service_use.findall(text))
        if used and not services_import.search(text):
            errors.append(
                f"Capa de servicios: {rel} usa {', '.join(sorted(used))} "
                'sin importar "../services"'
            )
        for name in sorted(used - registered_services):
            errors.append(
                f"Capa de servicios: {rel} instancia {name}, que no está "
                "registrado en src/services/qmldir («is not a type» al arrancar)"
            )

    forbidden_in_service = [
        ("componente visual", re.compile(r"^\s*(?:Rectangle|Text|MouseArea|Canvas|Image|IconImage)\s*\{", re.M)),
        ("import de componentes UI", re.compile(r'import\s+"[^"]*(?:components|themes)"')),
        ("uso de Theme", re.compile(r"\bTheme\.")),
    ]
    for path in sorted(services_dir.glob("*.qml")) if services_dir.is_dir() else []:
        rel = path.relative_to(ROOT)
        text = path.read_text(encoding="utf-8")
        for label, pat in forbidden_in_service:
            if pat.search(text):
                errors.append(
                    f"Capa de servicios (Fase 5): {label} en {rel}; "
                    "los servicios no pintan ni conocen la UI"
                )


def check_essentials_rules():
    """Lanzador Kickoff + OSD opt-in; sin notificaciones de MINATO.

    Josué pidió quitar las notificaciones propias: Plasma es el
    único servidor. El OSD pelea con el de Plasma, así que nace
    apagado tras su bandera; el lanzador se abre por IPC para el
    atajo global de KWin y usa las categorías del catálogo.
    """
    if (ROOT / "src" / "services" / "NotificationService.qml").exists():
        errors.append("Esenciales: no debe existir NotificationService (las notificaciones son de Plasma)")
    for rel in ("src/dashboard/Essentials.qml", "src/dashboard/Bar.qml",
                "src/modules/SettingsTab.qml", "src/services/SettingsService.qml"):
        text = (ROOT / rel).read_text(encoding="utf-8")
        if "notificationsEnabled" in text or "NotificationServer" in text:
            errors.append(f"Esenciales: {rel} no debe referenciar notificaciones de MINATO")
    osd = (ROOT / "src" / "services" / "OsdService.qml").read_text(encoding="utf-8")
    if "osd-enabled" not in osd or "root.enabled" not in osd:
        errors.append("Esenciales: OsdService debe depender de la bandera osd-enabled (apagado por defecto)")
    ess = (ROOT / "src" / "dashboard" / "Essentials.qml").read_text(encoding="utf-8")
    if "IpcHandler" not in ess or 'target: "launcher"' not in ess:
        errors.append("Esenciales: el lanzador debe exponerse por IPC (target launcher)")
    for token in ("Favoritos", "Todas las aplicaciones", "Lugares",
                  "Preferencias del sistema", "Ventanas"):
        if token not in ess:
            errors.append(f"Lanzador Kickoff: Essentials debe incluir «{token}»")
    dock_svc = (ROOT / "src" / "services" / "DockService.qml").read_text(encoding="utf-8")
    if "categories" not in dock_svc or "categoryParts" not in dock_svc:
        errors.append("Lanzador Kickoff: DockService debe conservar las categorías .desktop del catálogo")
    launcher_svc = (ROOT / "src" / "services" / "LauncherService.qml").read_text(encoding="utf-8")
    for token in ("userName", "places", "windows", "openSettingsModule", "focusWindow"):
        if token not in launcher_svc:
            errors.append(f"Lanzador Kickoff: LauncherService debe exponer {token}")
    # Buscador universal: portapapeles opt-in y copia por stdin.
    clip = (ROOT / "src" / "services" / "ClipboardService.qml").read_text(encoding="utf-8")
    if "clipboard-history-enabled" not in clip or "root.enabled" not in clip:
        errors.append("Buscador universal: ClipboardService debe depender de la bandera clipboard-history-enabled (apagado por defecto)")
    if "wl-paste" not in clip or "--watch" not in clip:
        errors.append("Buscador universal: la captura debe usar wl-paste --watch solo con el opt-in")
    if "stdinEnabled: true" not in clip:
        errors.append("Buscador universal: copiar una entrada debe ir por stdin, nunca por argv")
    helper = ROOT / "scripts" / "system" / "clipboard-history.py"
    if not helper.is_file():
        errors.append("Buscador universal: falta scripts/system/clipboard-history.py")
    else:
        htext = helper.read_text(encoding="utf-8")
        if "MAX_ENTRIES = 30" not in htext or "0o600" not in htext:
            errors.append("Buscador universal: el historial debe caparse a 30 y guardarse 0600")


def check_portability_rules():
    """Fase 4: nada atado a la máquina de Josué; config/caché fuera del repo."""
    personal_patterns = [
        ("ruta de usuario absoluta", re.compile(r"/home/[A-Za-z0-9_.-]+")),
        ("ciudad personal del clima", re.compile(r"\bNobol\b")),
        ("modelo de laptop personal", re.compile(r"XTRATECH|BOE 3550|i3-1215U")),
        ("ruta Snap personal", re.compile(r"/snap/(?:bin|firefox)/")),
        ("ruta VS Code personal", re.compile(r"/usr/share/code/")),
        ("ruta Desktop personal", re.compile(r"Desktop/MINATO")),
        ("coordenadas personales", re.compile(r"latitude=-1\.9094|longitude=-80\.0044")),
    ]
    code_files = [
        ROOT / "start-minato.sh",
        ROOT / "index.html",
        *sorted((ROOT / "src").rglob("*.qml")),
        *sorted((ROOT / "scripts").rglob("*.sh")),
        *sorted((ROOT / "scripts").rglob("*.py")),
        *sorted((ROOT / "web").rglob("*.ts")),
        *sorted((ROOT / "web").rglob("*.tsx")),
        # apps-catalog.json heredado local (generado, no versionado) se excluye:
        *[f for f in sorted((ROOT / "config").glob("*.json")) if f.name != "apps-catalog.json"],
    ]
    for path in code_files:
        rel = path.relative_to(ROOT)
        text = path.read_text(encoding="utf-8", errors="replace")
        for idx, line in enumerate(text.splitlines(), 1):
            for label, pat in personal_patterns:
                if pat.search(line):
                    errors.append(f"Portabilidad: {label} en {rel}:{idx}")

    start_text = (ROOT / "start-minato.sh").read_text(encoding="utf-8")
    if "chmod +x" in start_text:
        errors.append("Portabilidad: start-minato.sh no debe hacer chmod +x (invoca con bash/python3)")
    for token in ("check-dependencies.sh", "user-config.py"):
        if token not in start_text:
            errors.append(f"Portabilidad: start-minato.sh debe integrar {token}")
    install_text = (ROOT / "scripts" / "system" / "install-autostart.sh").read_text(encoding="utf-8")
    if "chmod +x" in install_text:
        errors.append("Portabilidad: install-autostart.sh no debe hacer chmod +x en el repo")

    dock_qml = (ROOT / "src" / "dashboard" / "Dock.qml").read_text(encoding="utf-8")
    if "../../config/apps" in dock_qml:
        errors.append("Portabilidad: Dock.qml debe leer apps/catálogo de ~/.config y ~/.cache minato-nexus, no del repo")
    dock_py = (ROOT / "scripts" / "applications" / "dock-manager.py").read_text(encoding="utf-8")
    if "minato-nexus" not in dock_py or 'REPO_ROOT / "config" / "apps-catalog.json"' in dock_py:
        errors.append("Portabilidad: dock-manager.py debe generar el catálogo en ~/.cache/minato-nexus")
    web_data = (ROOT / "web" / "data" / "minatoData.ts").read_text(encoding="utf-8")
    if "config/apps" in web_data:
        errors.append("Portabilidad: la demo web no debe importar config/apps*.json (clon limpio sin catálogo)")

    example = ROOT / "config" / "config.example.json"
    try:
        cfg = json.loads(example.read_text(encoding="utf-8"))
        for section in ("weather", "display", "vault"):
            if section not in cfg:
                errors.append(f"Portabilidad: config.example.json sin sección '{section}'")
        if cfg.get("weather", {}).get("query"):
            errors.append("Portabilidad: config.example.json debe traer la ciudad vacía (sin datos personales)")
    except Exception as exc:
        errors.append(f"Portabilidad: config.example.json ilegible: {exc}")

    # Barrera de la Bóveda Wi-Fi en ambas mitades (Fase 4).
    for rel in ("src/modules/WifiTab.qml", "web/components/tabs/WifiTab.tsx"):
        text = (ROOT / rel).read_text(encoding="utf-8")
        for token in ("confirming", "revealed", "¿Mostrar la contraseña de"):
            if token not in text:
                errors.append(f"Bóveda Wi-Fi: falta barrera de confirmación ('{token}') en {rel}")


def check_presentation_rules():
    """Fase 6: CI presente, docs de créditos/privacidad, README sin enlaces
    rotos a archivos del repo y timeouts en toda llamada externa."""
    ci = ROOT / ".github" / "workflows" / "ci.yml"
    if ci.exists():
        ci_text = ci.read_text(encoding="utf-8")
        for token in ("tests/validate.sh", "npm ci", "npm run lint", "npm run build"):
            if token not in ci_text:
                errors.append(f"Presentación: el CI debe correr '{token}'")

    # Enlaces e imágenes locales del README deben existir en el repo
    # (las capturas de docs/assets/ existen en local; su subida a GitHub
    # es manual porque el snapshot solo lleva texto).
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    for target in re.findall(r"!?\[[^\]]*\]\(([^)\s]+)\)", readme):
        if target.startswith(("http://", "https://", "#", "mailto:")):
            continue
        if not (ROOT / target.split("#")[0]).exists():
            errors.append(f"Presentación: enlace roto en README.md -> {target}")

    # Timeouts: ningún curl sin --max-time ni urlopen sin timeout=.
    for path in sorted((ROOT / "scripts").rglob("*.sh")):
        for idx, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if re.search(r"\bcurl\s+-", line) and "--max-time" not in line:
                errors.append(
                    f"Privacidad/timeouts: curl sin --max-time en {path.relative_to(ROOT)}:{idx}"
                )
    for path in sorted((ROOT / "src").rglob("*.qml")):
        for idx, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if "urlopen(" in line and "timeout=" not in line:
                errors.append(
                    f"Privacidad/timeouts: urlopen sin timeout en {path.relative_to(ROOT)}:{idx}"
                )


def check_release_rules():
    """Fase 7: versión coherente entre package.json, package-lock.json,
    CHANGELOG, README y notas de release; demo lista para GitHub Pages
    (base configurable y sin rutas absolutas que rompan bajo /<repo>/)."""
    pkg = json.loads((ROOT / "package.json").read_text(encoding="utf-8"))
    version = pkg.get("version", "")
    if not re.fullmatch(r"\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?", version or ""):
        errors.append(f"Release: versión no semántica en package.json: {version!r}")
        return
    lock = json.loads((ROOT / "package-lock.json").read_text(encoding="utf-8"))
    if lock.get("version") != version or lock.get("packages", {}).get("", {}).get("version") != version:
        errors.append("Release: package-lock.json no coincide con la versión de package.json")
    changelog = ROOT / "CHANGELOG.md"
    if changelog.exists():
        text = changelog.read_text(encoding="utf-8")
        if "## [Sin publicar]" not in text:
            errors.append("Release: CHANGELOG.md debe tener sección '## [Sin publicar]'")
        if f"## [{version}]" not in text:
            errors.append(f"Release: CHANGELOG.md no documenta la versión [{version}]")
    release_doc = ROOT / "docs" / f"RELEASE-v{version}.md"
    if not release_doc.exists():
        errors.append(f"Release: faltan las notas docs/RELEASE-v{version}.md")
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    if f"v{version}" not in readme:
        errors.append(f"Release: README.md no menciona la versión v{version}")

    # Demo para GitHub Pages: base configurable en Vite y assets con
    # BASE_URL (una ruta "/images/..." rompería bajo /MINATO-NEXUS/).
    vite = (ROOT / "vite.config.ts").read_text(encoding="utf-8")
    if "VITE_BASE_PATH" not in vite:
        errors.append("Release/Pages: vite.config.ts debe leer VITE_BASE_PATH como base")
    for path in sorted((ROOT / "web").rglob("*.ts*")):
        text = path.read_text(encoding="utf-8")
        for bad in ('"/images/', '"/wallpapers/', "`/wallpapers/"):
            if bad in text:
                errors.append(
                    f"Release/Pages: ruta absoluta {bad} en {path.relative_to(ROOT)}; usa import.meta.env.BASE_URL"
                )
    # pages.yml se comprueba solo si existe: su subida es manual (sin
    # permiso de workflows) y el CI no debe fallar mientras tanto.
    pages = ROOT / ".github" / "workflows" / "pages.yml"
    if pages.exists():
        text = pages.read_text(encoding="utf-8")
        for token in ("VITE_BASE_PATH", "npm ci", "npm run build", "deploy-pages"):
            if token not in text:
                errors.append(f"Release/Pages: pages.yml debe contener '{token}'")


def main():
    check_required_files()
    check_forbidden_artifacts()
    check_shell_scripts()
    check_python_scripts()
    check_json_configs()
    check_qml_files()
    check_m02_security_and_regressions()
    check_functional_scripts()
    check_m03_dock_suite()
    check_design_tokens_sync()
    check_architecture_rules()
    check_service_layer_rules()
    check_essentials_rules()
    check_portability_rules()
    check_presentation_rules()
    check_release_rules()

    if errors:
        print("FALLO EN VALIDACIÓN MINATO:")
        for e in errors:
            print(f"  - {e}")
        sys.exit(1)

    qml_count = len(discover_qml_files())
    sh_count = len([ROOT / "start-minato.sh", *list((ROOT / "scripts").rglob("*.sh"))])
    json_count = len(list((ROOT / "config").glob("*.json")))
    wall_count = len(list((ROOT / "resources" / "wallpapers").glob("*.jpg")))
    img_count = len(list((ROOT / "resources" / "images").glob("*")))
    print(
        f"VALIDACIÓN ESTÁTICA Y FUNCIONAL M-02/M-03 EXITOSA: {qml_count} QML, {sh_count} scripts Bash, "
        f"{json_count} JSON, {img_count} imágenes UI, {wall_count} wallpapers verificados."
    )


if __name__ == "__main__":
    main()
