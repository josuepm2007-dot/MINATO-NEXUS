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
    files: ["apps.json", "apps-catalog.json", "config.example.json"],
  },
  {
    name: "docs",
    files: ["PLAN-MEJORAS.md", "ARCHITECTURE.md", "RECOVERY.md"],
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
    "MINATO Terminal — escribe 'help' para ver los comandos disponibles.",
  ]);
  const [konsoleInput, setKonsoleInput] = useState("");
  const [kateText, setKateText] = useState(() => {
    try {
      return (
        localStorage.getItem("minato-web-kate") ??
        "# Notas de sesión MINATO\n\n- Entorno: MINATO Shell\n- Catálogo de aplicaciones de ejemplo + favoritas en Dock\n- Atajos: Escape cierra panel/cajón · Rueda en escritorios 1-5 cambia workspace\n"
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
      output = `MINATO Shell · ${navigator.hardwareConcurrency || 4} hilos`;
    } else if (cmd === "ls") {
      output = "Documentos  Descargas  Imágenes  Música  Proyectos";
    } else if (cmd === "status") {
      output = `Workspace ${currentWorkspace}/5 · Catálogo: ${catalogApps.length} apps · Dock: ${pinnedApps.length} fijadas`;
    } else {
      output = `minato: comando no encontrado: '${cmd}'. Escribe 'help' para ver los comandos.`;
    }
    setKonsoleHistory((prev) => [...prev, `$ ${cmd}`, output]);
    setKonsoleInput("");
  };

  const renderWindowBody = (win: DesktopWindowState) => {
    switch (win.id) {
      case "konsole":
        return (
          <div className="flex h-full flex-col bg-[#090B14]/78 p-3 font-mono-tabular text-xs text-[#C3CCDC]">
            <div className="flex-1 space-y-1.5 overflow-y-auto pr-1">
              {konsoleHistory.map((line, i) => (
                <div
                  key={i}
                  className={line.startsWith("$ ") ? "text-[#00E5FF]" : "text-[#C3CCDC]"}
                >
                  {line}
                </div>
              ))}
            </div>
            <form
              className="mt-2 flex items-center gap-2 border-t border-[#2E9BFF]/32 pt-2"
              onSubmit={(e) => {
                e.preventDefault();
                runKonsoleCommand(konsoleInput);
              }}
            >
              <span className="text-[#00E5FF]">minato$</span>
              <input
                type="text"
                value={konsoleInput}
                onChange={(e) => setKonsoleInput(e.target.value)}
                placeholder="Escribe 'help'..."
                className="flex-1 bg-transparent text-[#F4F7FB] outline-none placeholder:text-[#9AA7BE]"
              />
            </form>
          </div>
        );

      case "dolphin": {
        const folder = DOLPHIN_FOLDERS[dolphinFolderIdx] ?? DOLPHIN_FOLDERS[0];
        return (
          <div className="flex h-full flex-col bg-[#090B14]/54 text-xs">
            <div className="flex items-center gap-1.5 border-b border-white/[0.08] bg-[#0F1424]/66 px-3 py-2 font-mono-tabular text-[11px] text-[#00E5FF]">
              <span>~/MINATO/{folder.name}</span>
              <span className="ml-auto text-[11px] text-[#9AA7BE]">Vista de proyecto (solo lectura)</span>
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
                        ? "bg-[#BF6BFF]/15 font-semibold text-[#F4F7FB]"
                        : "text-[#9AA7BE] hover:bg-white/[0.05] hover:text-[#C3CCDC]"
                    }`}
                  >
                    <Folder className="h-3.5 w-3.5 shrink-0 text-[#2E9BFF]" />
                    <span className="truncate">{f.name}</span>
                  </button>
                ))}
              </aside>
              <div className="flex-1 space-y-1.5 overflow-y-auto p-3">
                {folder.files.map((file) => (
                  <div
                    key={file}
                    className="flex items-center gap-2 rounded-lg border border-white/[0.08] bg-[#161C30]/32 px-2.5 py-2 text-[#C3CCDC]"
                  >
                    <FileText className="h-3.5 w-3.5 shrink-0 text-[#C3CCDC]" />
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
              className="h-full w-full resize-none rounded-xl border border-[#2E9BFF]/35 bg-[#090B14]/43 p-3 font-mono-tabular text-xs leading-relaxed text-[#F4F7FB] outline-none focus:border-[#BF6BFF]/55"
            />
          </div>
        );

      case "vscode":
        return (
          <div className="flex h-full flex-col gap-3 p-4 text-xs text-[#C3CCDC]">
            <div className="font-semibold text-[#F4F7FB]">Estructura consolidada MINATO</div>
            <pre className="flex-1 overflow-auto rounded-xl border border-[#2E9BFF]/35 bg-[#090B14]/50 p-3 font-mono-tabular text-[11px] leading-relaxed text-[#C3CCDC]">
{`MINATO/
├── shell.qml              # Entrypoint Quickshell (Bar + Dock)
├── start-minato.sh        # Arranque seguro por PID + flock
├── src/dashboard/         # Bar, Dock, MainDashboard
├── src/components/        # GlassPanel, BtDeviceIcon
├── src/modules/           # Overview, Music, Brightness, Wi-Fi, BT, Settings
├── config/                # apps fijadas + catálogo de aplicaciones
├── scripts/system/        # monitor.sh, stop-minato.sh, autostart
└── docs/                  # Documentación del proyecto`}
            </pre>
          </div>
        );

      case "spotify":
        return (
          <div className="flex h-full flex-col items-center justify-center gap-3 p-5 text-center">
            <div className="text-[15px] font-semibold text-[#F4F7FB]">
              Reproductor integrado en Centro de Control
            </div>
            <p className="text-xs text-[#9AA7BE]">
              Controla la reproducción, la cola y el ecualizador desde la pestaña Música del Centro de Control.
            </p>
            <button
              type="button"
              onClick={() => onOpenSettingsTab("music")}
              className="rounded-xl border border-[#BF6BFF]/45 bg-[#BF6BFF]/15 px-4 py-2 text-xs font-semibold text-[#BF6BFF] transition-colors hover:bg-[#BF6BFF]/25"
            >
              Abrir pestaña Música
            </button>
          </div>
        );

      case "systemsettings":
        return (
          <div className="flex h-full flex-col items-center justify-center gap-3 p-5 text-center">
            <div className="text-[15px] font-semibold text-[#F4F7FB]">
              Preferencias de MINATO Shell
            </div>
            <p className="text-xs text-[#9AA7BE]">
              Cambia fondos de pantalla, perfil de energía, panel fijado y auto-ocultar Dock desde Ajustes.
            </p>
            <button
              type="button"
              onClick={() => onOpenSettingsTab("settings")}
              className="rounded-xl border border-[#BF6BFF]/45 bg-[#BF6BFF]/15 px-4 py-2 text-xs font-semibold text-[#BF6BFF] transition-colors hover:bg-[#BF6BFF]/25"
            >
              Abrir Ajustes del Sistema
            </button>
          </div>
        );

      case "firefox":
        return (
          <div className="flex h-full flex-col gap-3 p-4 text-xs">
            <div className="rounded-xl border border-[#2E9BFF]/35 bg-[#090B14]/50 px-3 py-2 font-mono-tabular text-[#9AA7BE]">
              minato://workspace/{currentWorkspace}
            </div>
            <div className="grid grid-cols-2 gap-2.5">
              <div className="rounded-xl border border-[#2E9BFF]/32 bg-[#161C30]/34 p-3">
                <div className="font-semibold text-[#F4F7FB]">MINATO Shell</div>
                <div className="mt-1 text-[#9AA7BE]">
                  Un solo acento cian, neutros profundos y cristal esmerilado en todo el escritorio.
                </div>
              </div>
              <div className="rounded-xl border border-[#2E9BFF]/32 bg-[#161C30]/34 p-3">
                <div className="font-semibold text-[#F4F7FB]">Escritorios virtuales</div>
                <div className="mt-1 text-[#9AA7BE]">
                  Cinco espacios de trabajo: cambia con la rueda sobre la barra superior.
                </div>
              </div>
            </div>
          </div>
        );

      default:
        return (
          <div className="flex h-full flex-col items-center justify-center gap-3 p-5 text-center text-xs">
            <div className="flex h-11 w-11 items-center justify-center rounded-2xl border border-[#2E9BFF]/42 bg-[#161C30]/42" style={{ color: win.accent }}>
              <AppGlyph id={win.id} iconName={win.icon} className="h-6 w-6" />
            </div>
            <div>
              <div className="text-[15px] font-semibold text-[#F4F7FB]">{win.name}</div>
              <p className="mt-1 text-[#9AA7BE]">
La aplicación está en ejecución en este escritorio.
              </p>
            </div>
            <div className="flex items-center gap-2 rounded-xl border border-[#2E9BFF]/32 bg-[#090B14]/50 px-3 py-1.5 font-mono-tabular text-[11px] text-[#00E5FF]">
              <Terminal className="h-3.5 w-3.5 shrink-0" />
              <span className="truncate max-w-[300px]">{win.command.join(" ")}</span>
            </div>
            <span className="text-[11px] text-[#9AA7BE]">
Proceso en ejecución · Escritorio {currentWorkspace} de 5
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
          className="fixed flex h-[320px] w-[min(470px,calc(100vw-2rem))] flex-col overflow-hidden rounded-[22px] border border-[#2E9BFF]/42 bg-[#090B14]/54 backdrop-blur-2xl shadow-2xl"
        >
          <div className="relative flex h-10 items-center justify-between border-b border-[#2E9BFF]/32 bg-[#0F1424]/98 backdrop-blur-xl px-3.5">
            <span
              aria-hidden="true"
              className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]"
            />
            <div className="flex items-center gap-2 text-xs font-semibold text-[#F4F7FB]">
              <span style={{ color: win.accent }}>
                <AppGlyph id={win.id} iconName={win.icon} className="h-4 w-4" />
              </span>
              <span>{win.name}</span>
              <span className="text-[#9AA7BE]" aria-hidden="true">·</span>
              <span className="font-mono-tabular text-[11px] font-normal text-[#9AA7BE]">
                Escritorio {win.workspace}
              </span>
            </div>
            <div className="flex items-center gap-1">
              <button
                type="button"
                onClick={() => onMinimize(win.appKey)}
                aria-label={`Minimizar ${win.name}`}
                className="flex h-6 w-6 items-center justify-center rounded-md text-[#C3CCDC] transition-colors hover:bg-white/[0.10]"
              >
                <Minus className="h-3.5 w-3.5" />
              </button>
              <button
                type="button"
                onClick={() => onClose(win.appKey)}
                aria-label={`Cerrar ${win.name}`}
                className="flex h-6 w-6 items-center justify-center rounded-md text-[#FF4D7E] transition-colors hover:bg-[#FF4D7E]/20"
              >
                <X className="h-3.5 w-3.5" />
              </button>
            </div>
          </div>
          <div className="min-h-0 flex-1">{renderWindowBody(win)}</div>
        </section>
      ))}

      {/* Lanzador de aplicaciones */}
      {drawerOpen && (
        <div
          className="fixed inset-0 z-50 flex items-end justify-center bg-[#090B14]/52 px-4 pb-[92px] backdrop-blur-sm"
          onClick={onCloseDrawer}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="relative flex h-[min(430px,calc(100vh-140px))] w-full max-w-[600px] flex-col overflow-hidden rounded-[22px] border border-[#2E9BFF]/46 bg-[#090B14]/60 p-5 backdrop-blur-2xl shadow-2xl"
          >
            <span
              aria-hidden="true"
              className="pointer-events-none absolute inset-x-5 top-0 h-px bg-white/[0.18]"
            />

            <div className="flex items-start justify-between gap-3">
              <div>
                <h2 className="text-[18px] font-semibold text-[#F4F7FB]">Inicio · Aplicaciones</h2>
                <p className="mt-0.5 text-[11px] text-[#9AA7BE]">
                  {catalogApps.length} aplicaciones disponibles · {pinnedApps.length} fijadas en el Dock
                </p>
              </div>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => setKdeMenuNotice((v) => !v)}
                  className="rounded-[10px] border border-[#2E9BFF]/42 bg-[#161C30]/42 px-2.5 py-1.5 text-[11px] font-medium text-[#C3CCDC] transition-colors hover:border-[#9333EA]/55 hover:bg-[#9333EA]/15"
                >
                  Menú KDE
                </button>
                <button
                  type="button"
                  onClick={onResetPinned}
                  title="Restaurar favoritas por defecto"
                  className="flex items-center gap-1 rounded-[10px] border border-[#2E9BFF]/42 bg-[#161C30]/42 px-2.5 py-1.5 text-[11px] font-medium text-[#BF6BFF] transition-colors hover:border-[#BF6BFF]/55 hover:bg-[#BF6BFF]/15"
                >
                  <RotateCcw className="h-3 w-3" />
                  Restaurar
                </button>
                <button
                  type="button"
                  onClick={onCloseDrawer}
                  aria-label="Cerrar lanzador"
                  className="flex h-8 w-8 items-center justify-center rounded-full border border-[#2E9BFF]/42 bg-white/[0.08] text-[#F4F7FB] transition-colors hover:border-[#FF4D7E]/45 hover:bg-[#FF4D7E]/20"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>
            </div>

            {kdeMenuNotice && (
              <div className="mt-2 rounded-[10px] border border-[#9333EA]/40 bg-[#9333EA]/12 px-3 py-1.5 text-[11px] text-[#C3CCDC]">
                Usa el buscador para filtrar por nombre, categoría o comando.
              </div>
            )}

            <div className="mt-3 flex items-center gap-2 rounded-[10px] border border-[#2E9BFF]/42 bg-[#161C30]/38 px-3 py-2 focus-within:border-[#BF6BFF]/55">
              <Search className="h-4 w-4 text-[#9AA7BE]" />
              <input
                type="text"
                value={drawerQuery}
                onChange={(e) => setDrawerQuery(e.target.value)}
                placeholder="Buscar aplicación por nombre, categoría o comando…"
                className="w-full bg-transparent text-xs text-[#F4F7FB] outline-none placeholder:text-[#9AA7BE]"
              />
            </div>

            <div className="mt-3 min-h-0 flex-1 space-y-1.5 overflow-y-auto pr-1">
              {filteredCatalog.length === 0 ? (
                <div className="flex flex-col items-center gap-2 px-4 py-10 text-center">
                  <Search className="h-7 w-7 text-[#9AA7BE]" aria-hidden="true" />
                  <p className="text-[13px] font-semibold text-[#C3CCDC]">
                    Sin resultados para “{drawerQuery}”
                  </p>
                  <p className="text-[12px] text-[#9AA7BE]">
                    Prueba con otro nombre, categoría o comando.
                  </p>
                  <button
                    type="button"
                    onClick={() => setDrawerQuery("")}
                    className="mt-1 h-8 rounded-[var(--radius-sm)] border border-[#BF6BFF]/45 bg-[#BF6BFF]/15 px-3.5 text-[12px] font-bold text-[#BF6BFF] transition-colors hover:bg-[#BF6BFF]/25"
                  >
                    Limpiar búsqueda
                  </button>
                </div>
              ) : (
                filteredCatalog.map((app) => {
                  const isPinned = pinnedKeys.has(app.appKey) || pinnedApps.some((p) => p.name === app.name);
                  return (
                    <div
                      key={app.appKey}
                      className="flex items-center gap-2.5 rounded-[10px] border border-[#2E9BFF]/32 bg-[#161C30]/43 px-3 py-2 transition-colors hover:border-white/[0.20]"
                    >
                      <div
                        className="flex h-8 w-8 shrink-0 items-center justify-center rounded-[10px] border border-[#2E9BFF]/38 bg-[#161C30]/43"
                        style={{ color: app.accent }}
                      >
                        <AppGlyph id={app.id} iconName={app.icon} className="h-4 w-4" />
                      </div>
                      <div className="min-w-0 flex-1">
                        <div className="truncate text-xs font-medium text-[#F4F7FB]">{app.name}</div>
                        <div className="truncate font-mono-tabular text-[11px] text-[#9AA7BE]">
                          {app.description}
                        </div>
                      </div>
                      <button
                        type="button"
                        onClick={() => {
                          onLaunchApp(app);
                          onCloseDrawer();
                        }}
                        className="rounded-[10px] border border-[#BF6BFF]/40 bg-[#BF6BFF]/15 px-2.5 py-1 text-[11px] font-semibold text-[#BF6BFF] transition-colors hover:bg-[#BF6BFF]/25"
                      >
                        Abrir
                      </button>
                      <button
                        type="button"
                        disabled={isPinned}
                        onClick={() => onPinApp(app)}
                        className={`rounded-[10px] border px-2.5 py-1 text-[11px] font-semibold transition-colors ${
                          isPinned
                            ? "border-[#2E9BFF]/42 bg-[#161C30]/28 text-[#9AA7BE] opacity-65"
                            : "border-[#BF6BFF]/40 bg-[#BF6BFF]/15 text-[#BF6BFF] hover:bg-[#BF6BFF]/25"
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
                        className={`rounded-[10px] border border-[#FF4D7E]/35 bg-[#FF4D7E]/14 px-2.5 py-1 text-[11px] font-semibold text-[#FF4D7E] transition-colors ${
                          isPinned ? "hover:bg-[#FF4D7E]/25" : "opacity-35 cursor-not-allowed"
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
        <div className="fixed inset-0 z-50 flex flex-col items-center justify-center gap-4 bg-[#090B14]/54 backdrop-blur-2xl">
          <div className="flex h-16 w-16 items-center justify-center rounded-[22px] border border-[#2E9BFF]/44 bg-[#161C30]/46 text-[#BF6BFF] shadow-xl">
            <Lock className="h-7 w-7" />
          </div>
          <div className="text-center">
            <h2 className="text-lg font-semibold text-[#F4F7FB]">Sesión bloqueada</h2>
            <p className="mt-1 text-xs text-[#9AA7BE]">
              Tu sesión sigue activa en segundo plano
            </p>
          </div>
          <button
            type="button"
            onClick={onUnlock}
            className="flex items-center gap-2 rounded-xl border border-[#BF6BFF]/50 bg-[#BF6BFF]/15 px-5 py-2.5 text-xs font-semibold text-[#BF6BFF] transition-colors hover:bg-[#BF6BFF]/25"
          >
            <Unlock className="h-4 w-4" />
            Desbloquear escritorio
          </button>
        </div>
      )}
    </>
  );
}
