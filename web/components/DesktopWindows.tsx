import { useState } from "react";
import {
  FileText,
  Folder,
  Lock,
  Minus,
  RotateCcw,
  Search,
  Terminal,
  Unlock,
  X,
} from "lucide-react";
import { DesktopWindowState, DockAppItem } from "../types";
import { AppGlyph } from "./TopBar";

interface DesktopWindowsProps {
  windows: DesktopWindowState[];
  pinnedApps: DockAppItem[];
  catalogApps: DockAppItem[];
  currentWorkspace: number;
  onFocus: (appKey: string) => void;
  onMinimize: (appKey: string) => void;
  onClose: (appKey: string) => void;
  onOpenSettingsTab: (tab: "music" | "settings") => void;
  drawerOpen: boolean;
  onCloseDrawer: () => void;
  onLaunchApp: (app: DockAppItem) => void;
  onPinApp: (app: DockAppItem) => void;
  onUnpinApp: (appKey: string) => void;
  onResetPinned: () => void;
  locked: boolean;
  onUnlock: () => void;
}

const DOLPHIN_FOLDERS = [
  {
    name: "src/dashboard",
    files: ["Bar.qml", "Dock.qml", "MainDashboard.qml"],
  },
  {
    name: "src/components",
    files: ["GlassPanel.qml", "BtDeviceIcon.qml"],
  },
  {
    name: "src/modules",
    files: [
      "OverviewTab.qml",
      "MusicTab.qml",
      "BrightnessTab.qml",
      "WifiTab.qml",
      "BluetoothTab.qml",
      "SettingsTab.qml",
    ],
  },
  {
    name: "config",
    files: ["apps.json (7 fijadas)", "apps-catalog.json (57 apps)"],
  },
  {
    name: "web",
    files: ["App.tsx", "components/TopBar.tsx", "components/Dock.tsx", "components/ControlCenter.tsx"],
  },
] as const;

export function DesktopWindows({
  windows,
  pinnedApps,
  catalogApps,
  currentWorkspace,
  onFocus,
  onMinimize,
  onClose,
  onOpenSettingsTab,
  drawerOpen,
  onCloseDrawer,
  onLaunchApp,
  onPinApp,
  onUnpinApp,
  onResetPinned,
  locked,
  onUnlock,
}: DesktopWindowsProps) {
  const [konsoleHistory, setKonsoleHistory] = useState<string[]>([
    "MINATO Terminal (vista web) — escribe 'help' para comandos de inspección.",
  ]);
  const [konsoleInput, setKonsoleInput] = useState("");
  const [kateText, setKateText] = useState(() => {
    try {
      return (
        localStorage.getItem("minato-web-kate") ??
        "# Notas de sesión MINATO\n\n- Entorno real: KDE Plasma 6 + Quickshell 0.3.2\n- Catálogo: 57 aplicaciones (.desktop) + 7 favoritas en Dock\n- Atajos: Escape cierra panel/cajón · Rueda en escritorios 1-5 cambia workspace\n"
      );
    } catch {
      return "";
    }
  });
  const [dolphinFolderIdx, setDolphinFolderIdx] = useState(0);
  const [drawerQuery, setDrawerQuery] = useState("");
  const [kdeMenuNotice, setKdeMenuNotice] = useState(false);

  const visibleWindows = windows.filter(
    (w) => w.workspace === currentWorkspace && !w.minimized
  );

  const runKonsoleCommand = (raw: string) => {
    const cmd = raw.trim();
    if (!cmd) return;
    let output = "";
    if (cmd === "help") {
      output = "Comandos: help, clear, date, uname, ls, status";
    } else if (cmd === "clear") {
      setKonsoleHistory([]);
      setKonsoleInput("");
      return;
    } else if (cmd === "date") {
      output = new Date().toString();
    } else if (cmd === "uname") {
      output = `Browser Sandbox · ${navigator.platform || "Web"} · ${navigator.hardwareConcurrency || 4} hilos`;
    } else if (cmd === "ls") {
      output = "shell.qml  start-minato.sh  src/  scripts/  resources/  config/  docs/  tests/  web/";
    } else if (cmd === "status") {
      output = `Workspace ${currentWorkspace}/5 · Catálogo: ${catalogApps.length} apps · Dock: ${pinnedApps.length} fijadas`;
    } else {
      output = `Vista web: '${cmd}' no ejecuta binarios locales. Usa 'help' o abre QML en Plasma 6.`;
    }
    setKonsoleHistory((prev) => [...prev, `$ ${cmd}`, output]);
    setKonsoleInput("");
  };

  const renderWindowBody = (win: DesktopWindowState) => {
    switch (win.id) {
      case "konsole":
        return (
          <div className="flex h-full flex-col bg-[#090C16]/95 p-3 font-mono-tabular text-xs text-[#CBD5F0]">
            <div className="flex-1 space-y-1.5 overflow-y-auto pr-1">
              {konsoleHistory.map((line, i) => (
                <div
                  key={i}
                  className={line.startsWith("$ ") ? "text-[#00BFFF]" : "text-[#CBD5F0]"}
                >
                  {line}
                </div>
              ))}
            </div>
            <form
              className="mt-2 flex items-center gap-2 border-t border-white/[0.10] pt-2"
              onSubmit={(e) => {
                e.preventDefault();
                runKonsoleCommand(konsoleInput);
              }}
            >
              <span className="text-[#34D399]">minato$</span>
              <input
                type="text"
                value={konsoleInput}
                onChange={(e) => setKonsoleInput(e.target.value)}
                placeholder="Escribe 'help'..."
                className="flex-1 bg-transparent text-[#F4F6FF] outline-none placeholder:text-[#8F9BBF]"
              />
            </form>
          </div>
        );

      case "dolphin": {
        const folder = DOLPHIN_FOLDERS[dolphinFolderIdx] ?? DOLPHIN_FOLDERS[0];
        return (
          <div className="flex h-full flex-col bg-[#090C16]/92 text-xs">
            <div className="flex items-center gap-1.5 border-b border-white/[0.08] bg-[#0F1426]/80 px-3 py-2 font-mono-tabular text-[11px] text-[#00BFFF]">
              <span>~/MINATO/{folder.name}</span>
              <span className="ml-auto text-[10px] text-[#8F9BBF]">Vista de proyecto (solo lectura)</span>
            </div>
            <div className="flex min-h-0 flex-1">
              <aside className="w-36 shrink-0 space-y-1 border-r border-white/[0.08] p-2">
                {DOLPHIN_FOLDERS.map((f, idx) => (
                  <button
                    key={f.name}
                    type="button"
                    onClick={() => setDolphinFolderIdx(idx)}
                    className={`flex w-full items-center gap-1.5 rounded-lg px-2 py-1.5 text-left text-[11px] transition-colors ${
                      dolphinFolderIdx === idx
                        ? "bg-[#00BFFF]/15 font-semibold text-[#F4F6FF]"
                        : "text-[#8F9BBF] hover:bg-white/[0.05] hover:text-[#CBD5F0]"
                    }`}
                  >
                    <Folder className="h-3.5 w-3.5 shrink-0 text-[#00BFFF]" />
                    <span className="truncate">{f.name}</span>
                  </button>
                ))}
              </aside>
              <div className="flex-1 space-y-1.5 overflow-y-auto p-3">
                {folder.files.map((file) => (
                  <div
                    key={file}
                    className="flex items-center gap-2 rounded-lg border border-white/[0.08] bg-[#141A30]/60 px-2.5 py-2 text-[#CBD5F0]"
                  >
                    <FileText className="h-3.5 w-3.5 shrink-0 text-[#C4B5FD]" />
                    <span className="font-mono-tabular truncate text-[11px]">{file}</span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        );
      }

      case "kate":
        return (
          <div className="flex h-full flex-col p-3">
            <textarea
              value={kateText}
              onChange={(e) => {
                const next = e.target.value;
                setKateText(next);
                try {
                  localStorage.setItem("minato-web-kate", next);
                } catch {
                  // Ignore storage quota errors
                }
              }}
              className="h-full w-full resize-none rounded-xl border border-white/[0.11] bg-[#090C16]/85 p-3 font-mono-tabular text-xs leading-relaxed text-[#F4F6FF] outline-none focus:border-[#00BFFF]/55"
            />
          </div>
        );

      case "vscode":
        return (
          <div className="flex h-full flex-col gap-3 p-4 text-xs text-[#CBD5F0]">
            <div className="font-semibold text-[#F4F6FF]">Estructura consolidada MINATO</div>
            <pre className="flex-1 overflow-auto rounded-xl border border-white/[0.11] bg-[#090C16]/90 p-3 font-mono-tabular text-[11px] leading-relaxed text-[#C4B5FD]">
{`MINATO/
├── shell.qml              # Entrypoint Quickshell (Bar + Dock)
├── start-minato.sh        # Arranque seguro por PID + flock
├── src/dashboard/         # Bar, Dock, MainDashboard
├── src/components/        # GlassPanel, BtDeviceIcon
├── src/modules/           # Overview, Music, Brightness, Wi-Fi, BT, Settings
├── config/                # apps.json (7) + apps-catalog.json (57)
├── scripts/system/        # monitor.sh, stop-minato.sh, autostart
└── web/                   # Vista previa web interactiva React`}
            </pre>
          </div>
        );

      case "spotify":
        return (
          <div className="flex h-full flex-col items-center justify-center gap-3 p-5 text-center">
            <div className="text-sm font-semibold text-[#F4F6FF]">
              Reproductor integrado en Centro de Control
            </div>
            <p className="text-xs text-[#8F9BBF]">
              En Plasma 6 abre Spotify / MPRIS. En la vista previa web controla el sintetizador Web Audio desde la pestaña Música.
            </p>
            <button
              type="button"
              onClick={() => onOpenSettingsTab("music")}
              className="rounded-xl border border-[#34D399]/45 bg-[#34D399]/15 px-4 py-2 text-xs font-semibold text-[#34D399] transition-colors hover:bg-[#34D399]/25"
            >
              Abrir pestaña Música
            </button>
          </div>
        );

      case "systemsettings":
        return (
          <div className="flex h-full flex-col items-center justify-center gap-3 p-5 text-center">
            <div className="text-sm font-semibold text-[#F4F6FF]">
              Preferencias de MINATO Shell
            </div>
            <p className="text-xs text-[#8F9BBF]">
              Cambia fondos de pantalla, perfil de energía, panel fijado y auto-ocultar Dock desde Ajustes.
            </p>
            <button
              type="button"
              onClick={() => onOpenSettingsTab("settings")}
              className="rounded-xl border border-[#00BFFF]/45 bg-[#00BFFF]/15 px-4 py-2 text-xs font-semibold text-[#00BFFF] transition-colors hover:bg-[#00BFFF]/25"
            >
              Abrir Ajustes del Sistema
            </button>
          </div>
        );

      case "firefox":
        return (
          <div className="flex h-full flex-col gap-3 p-4 text-xs">
            <div className="rounded-xl border border-white/[0.11] bg-[#090C16]/90 px-3 py-2 font-mono-tabular text-[#8F9BBF]">
              minato://workspace/{currentWorkspace}
            </div>
            <div className="grid grid-cols-2 gap-2.5">
              <div className="rounded-xl border border-white/[0.10] bg-[#141A30]/65 p-3">
                <div className="font-semibold text-[#F4F6FF]">Paridad QML + React</div>
                <div className="mt-1 text-[#8F9BBF]">
                  Estética Tahoe Obsidian compartida entre Quickshell y la vista previa web.
                </div>
              </div>
              <div className="rounded-xl border border-white/[0.10] bg-[#141A30]/65 p-3">
                <div className="font-semibold text-[#F4F6FF]">Modo Navegador</div>
                <div className="mt-1 text-[#8F9BBF]">
                  Acciones de sistema KDE (nmcli, bluetoothctl, ddcutil) operan solo en Linux/Plasma.
                </div>
              </div>
            </div>
          </div>
        );

      default:
        return (
          <div className="flex h-full flex-col items-center justify-center gap-3 p-5 text-center text-xs">
            <div className="flex h-11 w-11 items-center justify-center rounded-2xl border border-white/[0.14] bg-[#141A30]/80" style={{ color: win.accent }}>
              <AppGlyph id={win.id} iconName={win.icon} className="h-6 w-6" />
            </div>
            <div>
              <div className="text-sm font-semibold text-[#F4F6FF]">{win.name}</div>
              <p className="mt-1 text-[#8F9BBF]">
                Aplicación del catálogo <span className="font-mono-tabular text-[#C4B5FD]">.desktop</span> simulada en la vista previa web.
              </p>
            </div>
            <div className="flex items-center gap-2 rounded-xl border border-white/[0.10] bg-[#090C16]/90 px-3 py-1.5 font-mono-tabular text-[11px] text-[#00BFFF]">
              <Terminal className="h-3.5 w-3.5 shrink-0" />
              <span className="truncate max-w-[300px]">{win.command.join(" ")}</span>
            </div>
            <span className="text-[11px] text-[#8F9BBF]">
              En sesión Quickshell/Plasma 6 inicia el proceso nativo mediante <code className="text-[#CBD5F0]">minato-action.sh</code>.
            </span>
          </div>
        );
    }
  };

  const normalizedQuery = drawerQuery.trim().toLowerCase();
  const filteredCatalog = catalogApps.filter((app) => {
    if (!normalizedQuery) return true;
    const haystack = `${app.name} ${app.genericName} ${app.desktopId} ${app.command.join(" ")} ${app.categories.join(" ")}`.toLowerCase();
    return haystack.includes(normalizedQuery);
  });

  const pinnedKeys = new Set(pinnedApps.map((p) => p.appKey));

  return (
    <>
      {visibleWindows.map((win) => (
        <section
          key={`${win.appKey}-${win.workspace}`}
          onMouseDown={() => onFocus(win.appKey)}
          style={{
            left: `${win.x}px`,
            top: `${win.y}px`,
            zIndex: win.zIndex,
          }}
          aria-label={win.name}
          className="fixed flex h-[320px] w-[min(470px,calc(100vw-2rem))] flex-col overflow-hidden rounded-[20px] border border-white/[0.14] bg-[#0A0D18]/92 backdrop-blur-2xl shadow-2xl"
        >
          <div className="relative flex h-10 items-center justify-between border-b border-white/[0.10] bg-[#0F1426]/85 px-3.5">
            <span
              aria-hidden="true"
              className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]"
            />
            <div className="flex items-center gap-2 text-xs font-semibold text-[#F4F6FF]">
              <span style={{ color: win.accent }}>
                <AppGlyph id={win.id} iconName={win.icon} className="h-4 w-4" />
              </span>
              <span>{win.name}</span>
              <span className="text-[#8F9BBF]" aria-hidden="true">·</span>
              <span className="font-mono-tabular text-[11px] font-normal text-[#8F9BBF]">
                Escritorio {win.workspace}
              </span>
            </div>
            <div className="flex items-center gap-1">
              <button
                type="button"
                onClick={() => onMinimize(win.appKey)}
                aria-label={`Minimizar ${win.name}`}
                className="flex h-6 w-6 items-center justify-center rounded-md text-[#CBD5F0] transition-colors hover:bg-white/[0.10]"
              >
                <Minus className="h-3.5 w-3.5" />
              </button>
              <button
                type="button"
                onClick={() => onClose(win.appKey)}
                aria-label={`Cerrar ${win.name}`}
                className="flex h-6 w-6 items-center justify-center rounded-md text-[#FB7185] transition-colors hover:bg-[#FB7185]/20"
              >
                <X className="h-3.5 w-3.5" />
              </button>
            </div>
          </div>
          <div className="min-h-0 flex-1">{renderWindowBody(win)}</div>
        </section>
      ))}

      {/* Gestor universal de aplicaciones (.desktop) alineado con Dock.qml */}
      {drawerOpen && (
        <div
          className="fixed inset-0 z-50 flex items-end justify-center bg-[#060810]/65 px-4 pb-[92px] backdrop-blur-sm"
          onClick={onCloseDrawer}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="relative flex h-[min(430px,calc(100vh-140px))] w-full max-w-[600px] flex-col overflow-hidden rounded-[20px] border border-white/[0.16] bg-[#0A0D18]/96 p-5 backdrop-blur-2xl shadow-2xl"
          >
            <span
              aria-hidden="true"
              className="pointer-events-none absolute inset-x-5 top-0 h-px bg-white/[0.18]"
            />

            <div className="flex items-start justify-between gap-3">
              <div>
                <h2 className="text-[17px] font-semibold text-[#F4F6FF]">Inicio · Aplicaciones</h2>
                <p className="mt-0.5 text-[11px] text-[#8F9BBF]">
                  {catalogApps.length} aplicaciones disponibles (.desktop) · {pinnedApps.length} fijadas en el Dock
                </p>
              </div>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => setKdeMenuNotice((v) => !v)}
                  className="rounded-[10px] border border-white/[0.14] bg-[#13182E]/80 px-2.5 py-1.5 text-[11px] font-medium text-[#C4B5FD] transition-colors hover:border-[#B84DFF]/55 hover:bg-[#B84DFF]/15"
                >
                  Menú KDE
                </button>
                <button
                  type="button"
                  onClick={onResetPinned}
                  title="Restaurar 7 favoritas por defecto"
                  className="flex items-center gap-1 rounded-[10px] border border-white/[0.14] bg-[#13182E]/80 px-2.5 py-1.5 text-[11px] font-medium text-[#00BFFF] transition-colors hover:border-[#00BFFF]/55 hover:bg-[#00BFFF]/15"
                >
                  <RotateCcw className="h-3 w-3" />
                  Restaurar
                </button>
                <button
                  type="button"
                  onClick={onCloseDrawer}
                  aria-label="Cerrar lanzador"
                  className="flex h-8 w-8 items-center justify-center rounded-full border border-white/[0.14] bg-white/[0.08] text-[#F4F6FF] transition-colors hover:border-[#FB7185]/45 hover:bg-[#FB7185]/20"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>
            </div>

            {kdeMenuNotice && (
              <div className="mt-2 rounded-[10px] border border-[#B84DFF]/40 bg-[#B84DFF]/12 px-3 py-1.5 text-[11px] text-[#CBD5F0]">
                El lanzador Kickoff nativo de KDE solo se ejecuta en sesión Plasma 6 Wayland (QML).
              </div>
            )}

            <div className="mt-3 flex items-center gap-2 rounded-[11px] border border-white/[0.14] bg-[#13182E]/75 px-3 py-2 focus-within:border-[#00BFFF]/55">
              <Search className="h-4 w-4 text-[#8F9BBF]" />
              <input
                type="text"
                value={drawerQuery}
                onChange={(e) => setDrawerQuery(e.target.value)}
                placeholder="Buscar aplicación por nombre, categoría o comando..."
                className="w-full bg-transparent text-xs text-[#F4F6FF] outline-none placeholder:text-[#8F9BBF]"
              />
            </div>

            <div className="mt-3 min-h-0 flex-1 space-y-1.5 overflow-y-auto pr-1">
              {filteredCatalog.length === 0 ? (
                <div className="py-10 text-center text-xs text-[#8F9BBF]">
                  No se encontraron aplicaciones que coincidan con “{drawerQuery}”.
                </div>
              ) : (
                filteredCatalog.map((app) => {
                  const isPinned = pinnedKeys.has(app.appKey) || pinnedApps.some((p) => p.name === app.name);
                  return (
                    <div
                      key={app.appKey}
                      className="flex items-center gap-2.5 rounded-[12px] border border-white/[0.10] bg-[#13182E]/55 px-3 py-2 transition-colors hover:border-white/[0.20]"
                    >
                      <div
                        className="flex h-8 w-8 shrink-0 items-center justify-center rounded-[9px] border border-white/[0.12] bg-[#1A223D]"
                        style={{ color: app.accent }}
                      >
                        <AppGlyph id={app.id} iconName={app.icon} className="h-4 w-4" />
                      </div>
                      <div className="min-w-0 flex-1">
                        <div className="truncate text-xs font-medium text-[#F4F6FF]">{app.name}</div>
                        <div className="truncate font-mono-tabular text-[10px] text-[#8F9BBF]">
                          {app.description}
                        </div>
                      </div>
                      <button
                        type="button"
                        onClick={() => {
                          onLaunchApp(app);
                          onCloseDrawer();
                        }}
                        className="rounded-[8px] border border-[#00BFFF]/40 bg-[#00BFFF]/15 px-2.5 py-1 text-[11px] font-semibold text-[#00BFFF] transition-colors hover:bg-[#00BFFF]/25"
                      >
                        Abrir
                      </button>
                      <button
                        type="button"
                        disabled={isPinned}
                        onClick={() => onPinApp(app)}
                        className={`rounded-[8px] border px-2.5 py-1 text-[11px] font-semibold transition-colors ${
                          isPinned
                            ? "border-white/[0.14] bg-[#283450]/35 text-[#8F9BBF] opacity-65"
                            : "border-[#34D399]/40 bg-[#34D399]/15 text-[#34D399] hover:bg-[#34D399]/25"
                        }`}
                      >
                        {isPinned ? "Fijada" : "Fijar"}
                      </button>
                      <button
                        type="button"
                        disabled={!isPinned}
                        onClick={() => {
                          const match = pinnedApps.find((p) => p.appKey === app.appKey || p.name === app.name);
                          if (match) onUnpinApp(match.appKey);
                        }}
                        className={`rounded-[8px] border border-[#FB7185]/35 bg-[#FB7185]/14 px-2.5 py-1 text-[11px] font-semibold text-[#FB7185] transition-colors ${
                          isPinned ? "hover:bg-[#FB7185]/25" : "opacity-35 cursor-not-allowed"
                        }`}
                      >
                        Quitar
                      </button>
                    </div>
                  );
                })
              )}
            </div>
          </div>
        </div>
      )}

      {locked && (
        <div className="fixed inset-0 z-50 flex flex-col items-center justify-center gap-4 bg-[#090B14]/92 backdrop-blur-2xl">
          <div className="flex h-16 w-16 items-center justify-center rounded-[20px] border border-white/[0.15] bg-[#111526]/90 text-[#00BFFF] shadow-xl">
            <Lock className="h-7 w-7" />
          </div>
          <div className="text-center">
            <h2 className="text-lg font-semibold text-[#F4F6FF]">Sesión bloqueada</h2>
            <p className="mt-1 text-xs text-[#8F9BBF]">
              Vista previa web · En KDE Plasma ejecuta <code className="text-[#CBD5F0]">loginctl lock-session</code>
            </p>
          </div>
          <button
            type="button"
            onClick={onUnlock}
            className="flex items-center gap-2 rounded-xl border border-[#00BFFF]/50 bg-[#00BFFF]/15 px-5 py-2.5 text-xs font-semibold text-[#00BFFF] transition-colors hover:bg-[#00BFFF]/25"
          >
            <Unlock className="h-4 w-4" />
            Desbloquear escritorio
          </button>
        </div>
      )}
    </>
  );
}
