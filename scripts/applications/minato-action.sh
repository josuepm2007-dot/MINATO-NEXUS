#!/usr/bin/env bash
set -u

APP_NAME="${1:-}"
if [ -z "$APP_NAME" ]; then
  echo "ERR:missing_app" >&2
  exit 2
fi
shift || true

[ "${1:-}" = "toggle" ] && shift || true
CMD=("$@")

if [ "${#CMD[@]}" -eq 0 ]; then
  echo "ERR:missing_command" >&2
  exit 2
fi

BIN="${CMD[0]}"
if [[ "$BIN" == /* ]]; then
  if [ ! -x "$BIN" ]; then
    echo "ERR:not_found:$BIN" >&2
    exit 127
  fi
else
  if ! command -v "$BIN" >/dev/null 2>&1; then
    echo "ERR:not_found:$BIN" >&2
    exit 127
  fi
fi

# Construye clases candidatas de forma segura mediante JSON (sin interpolación JS insegura)
CLASSES_JSON=$(python3 -c '
import json, os, sys
app = sys.argv[1].strip().lower()
bin_base = os.path.basename(sys.argv[2]).strip().lower()
aliases = {
    "code": ["code", "visual studio code", "code-url-handler"],
    "konsole": ["org.kde.konsole", "konsole"],
    "spotify": ["spotify"],
    "systemsettings": ["systemsettings", "org.kde.systemsettings"],
    "kmenuedit": ["kmenuedit", "org.kde.kmenuedit"],
    "firefox": ["firefox_firefox", "firefox", "org.mozilla.firefox"],
    "kate": ["kate", "org.kde.kate", "org.kde.kate.desktop"],
}
cands = []
for token in (app, bin_base):
    if token and token not in cands:
        cands.append(token)
    if "." in token:
        tail = token.rsplit(".", 1)[-1]
        if tail and tail not in cands:
            cands.append(tail)
    for extra in aliases.get(token, []):
        if extra not in cands:
            cands.append(extra)
print(json.dumps(cands))
' "$APP_NAME" "$BIN" 2>/dev/null || printf '["%s"]' "$(printf '%s' "$APP_NAME" | tr -cd 'A-Za-z0-9._-')")

if command -v qdbus6 >/dev/null 2>&1; then
  TOKEN="MINATO_ACTION_${BASHPID}_${RANDOM}"
  SCRIPT_NAME="minato-action-${BASHPID}-${RANDOM}"
  SCRIPT_FILE="/tmp/${SCRIPT_NAME}.js"
  trap 'rm -f "$SCRIPT_FILE"' EXIT

  cat > "$SCRIPT_FILE" <<JS
var token = "$TOKEN";
var classes = $CLASSES_JSON;
var windows = workspace.stackingOrder;
var matches = [];

for (var i = 0; i < windows.length; i++) {
    var w = windows[i];
    var cls = String(w.resourceClass || "").toLowerCase();
    var desktop = String(w.desktopFileName || "").toLowerCase();
    var title = String(w.caption || "").trim();

    if (title.length > 0 &&
        (classes.indexOf(cls) >= 0 || classes.indexOf(desktop) >= 0)) {
        matches.push(w);
    }
}

var currentDesktop = workspace.currentDesktop;
var currentWindows = [];

for (var i = 0; i < matches.length; i++) {
    var w = matches[i];
    var desktops = w.desktops || [];
    if (w.onAllDesktops || desktops.indexOf(currentDesktop) !== -1)
        currentWindows.push(w);
}

var active = null;
for (var i = currentWindows.length - 1; i >= 0; i--) {
    if (currentWindows[i].active) {
        active = currentWindows[i];
        break;
    }
}

if (active) {
    active.minimized = true;
    print(token + ":MINIMIZED");
} else if (currentWindows.length > 0) {
    var target = null;
    for (var i = currentWindows.length - 1; i >= 0; i--) {
        if (!currentWindows[i].minimized) {
            target = currentWindows[i];
            break;
        }
    }
    if (!target)
        target = currentWindows[currentWindows.length - 1];

    target.minimized = false;
    workspace.activeWindow = target;
    print(token + ":RESTORED");
} else {
    print(token + ":NOT_FOUND");
}
JS

  SCRIPT_ID=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$SCRIPT_FILE" "$SCRIPT_NAME" 2>/dev/null || true)
  if [[ "$SCRIPT_ID" =~ ^[0-9]+$ ]]; then
    qdbus6 org.kde.KWin "/Scripting/Script${SCRIPT_ID}" org.kde.kwin.Script.run >/dev/null 2>&1 || true
    sleep 0.05
    RESULT=$(journalctl --user -b -o cat --no-pager 2>/dev/null | grep -F "$TOKEN:" | tail -n 1 || true)
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$SCRIPT_ID" >/dev/null 2>&1 || true
    rm -f "$SCRIPT_FILE"

    if [[ "$RESULT" == *":MINIMIZED" || "$RESULT" == *":RESTORED" ]]; then
      echo "OK:$RESULT"
      exit 0
    fi
  fi
  rm -f "$SCRIPT_FILE"
fi

# Lanzamiento desacoplado sin bloquear Quickshell ni usar shell eval
setsid "${CMD[@]}" </dev/null >/dev/null 2>&1 &
LAUNCH_PID=$!
sleep 0.05
if kill -0 "$LAUNCH_PID" 2>/dev/null; then
  echo "OK:launched:$LAUNCH_PID"
  exit 0
fi

wait "$LAUNCH_PID" 2>/dev/null
RC=$?
if [ "$RC" -eq 0 ]; then
  echo "OK:completed"
  exit 0
fi
echo "ERR:launch_failed:$RC" >&2
exit "$RC"
