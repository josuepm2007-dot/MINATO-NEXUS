import { useEffect, useRef, useState } from "react";
import { ArrowLeft, ArrowRight, Pin, PinOff, Play, X } from "lucide-react";
import { DesktopWindowState, DockAppItem } from "../types";
import { AppGlyph } from "./TopBar";

interface DockProps {
  pinnedApps: DockAppItem[];
  allApps: DockAppItem[];
  windows: DesktopWindowState[];
  currentWorkspace: number;
  autoHide: boolean;
  drawerOpen: boolean;
  onLaunchApp: (app: DockAppItem) => void;
  onCloseApp: (appKey: string) => void;
  onToggleDrawer: () => void;
  onMovePinned: (fromIndex: number, toIndex: number) => void;
  onPinApp: (app: DockAppItem) => void;
  onUnpinApp: (appKey: string) => void;
}

export function Dock({
  pinnedApps,
  allApps,
  windows,
  currentWorkspace,
  autoHide,
  drawerOpen,
  onLaunchApp,
  onCloseApp,
  onToggleDrawer,
  onMovePinned,
  onPinApp,
  onUnpinApp,
}: DockProps) {
  const [hoveredDock, setHoveredDock] = useState(false);
  const [pointerX, setPointerX] = useState<number | null>(null);
  const [dragKey, setDragKey] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);
  const [contextMenu, setContextMenu] = useState<{
    app: DockAppItem;
    pinned: boolean;
    pinnedIndex: number;
    leftPx: number;
  } | null>(null);

  const rowRef = useRef<HTMLDivElement | null>(null);
  const slotRefs = useRef<Record<string, HTMLButtonElement | null>>({});

  const prefersReducedMotion =
    typeof window !== "undefined" &&
    window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;

  const showToast = (msg: string) => {
    setToast(msg);
  };

  useEffect(() => {
    if (!toast) return;
    const t = window.setTimeout(() => setToast(null), 2600);
    return () => window.clearTimeout(t);
  }, [toast]);

  useEffect(() => {
    if (!contextMenu) return;
    const close = () => setContextMenu(null);
    window.addEventListener("click", close);
    window.addEventListener("keydown", close);
    return () => {
      window.removeEventListener("click", close);
      window.removeEventListener("keydown", close);
    };
  }, [contextMenu]);

  // Compute unpinned running apps (open in current workspace or any workspace)
  const pinnedKeySet = new Set(pinnedApps.map((a) => a.appKey));
  const unpinnedRunning: DockAppItem[] = [];
  const seenUnpinned = new Set<string>();
  for (const w of windows) {
    if (pinnedKeySet.has(w.appKey) || seenUnpinned.has(w.appKey)) continue;
    seenUnpinned.add(w.appKey);
    const catalogMatch = allApps.find((a) => a.appKey === w.appKey);
    unpinnedRunning.push(
      catalogMatch ?? {
        id: w.id,
        appKey: w.appKey,
        name: w.name,
        genericName: "Aplicación abierta",
        icon: w.icon,
        command: w.command,
        desktopId: w.id,
        wmClass: w.id,
        categories: [],
        description: "Aplicación abierta",
        accent: w.accent,
      }
    );
  }

  const getScaleForKey = (key: string): number => {
    if (prefersReducedMotion || pointerX === null || !rowRef.current) return 1;
    const btn = slotRefs.current[key];
    if (!btn) return 1;
    const rowRect = rowRef.current.getBoundingClientRect();
    const btnRect = btn.getBoundingClientRect();
    const center = btnRect.left - rowRect.left + btnRect.width / 2;
    const dist = Math.abs(pointerX - center);
    const zoomRadius = 178;
    if (dist >= zoomRadius) return 1;
    // Caída en coseno, espejo del Dock QML: suave en centro y borde.
    const influence = (Math.cos((Math.PI * dist) / zoomRadius) + 1) / 2;
    return 1 + 0.45 * influence;
  };

  const renderSlot = (
    app: DockAppItem,
    opts: { pinned: boolean; pinnedIndex: number }
  ) => {
    const scale = getScaleForKey(app.appKey);
    const liftPx = Math.round((scale - 1) * 24);
    const isCurrentWs = windows.some(
      (w) => w.appKey === app.appKey && w.workspace === currentWorkspace && !w.minimized
    );
    const isRunning = windows.some((w) => w.appKey === app.appKey);

    return (
      <div
        key={app.appKey}
        draggable={opts.pinned}
        onDragStart={(e) => {
          if (!opts.pinned) return;
          setDragKey(app.appKey);
          e.dataTransfer.effectAllowed = "move";
          e.dataTransfer.setData("text/plain", app.appKey);
        }}
        onDragOver={(e) => {
          if (!opts.pinned || !dragKey) return;
          e.preventDefault();
          e.dataTransfer.dropEffect = "move";
        }}
        onDrop={(e) => {
          if (!opts.pinned || !dragKey) return;
          e.preventDefault();
          const fromIdx = pinnedApps.findIndex((p) => p.appKey === dragKey);
          if (fromIdx >= 0 && fromIdx !== opts.pinnedIndex) {
            onMovePinned(fromIdx, opts.pinnedIndex);
            showToast(`Orden actualizado: ${pinnedApps[fromIdx]?.name ?? ""}`);
          }
          setDragKey(null);
        }}
        onDragEnd={() => setDragKey(null)}
        className="group relative flex flex-col items-center"
      >
        {/* Tooltip */}
        <span className="pointer-events-none absolute -top-9 z-20 whitespace-nowrap rounded-[var(--radius-sm)] border border-[#BF6BFF]/55 bg-[#090B14]/97 px-3 py-1.5 text-[12px] font-medium text-[#F4F7FB] shadow-xl opacity-0 transition-opacity duration-150 group-hover:opacity-100">
          {app.name}
          {isRunning ? " · Abierta" : ""}
        </span>

        <button
          ref={(el) => {
            slotRefs.current[app.appKey] = el;
          }}
          type="button"
          onClick={() => onLaunchApp(app)}
          onContextMenu={(e) => {
            e.preventDefault();
            e.stopPropagation();
            setContextMenu({
              app,
              pinned: opts.pinned,
              pinnedIndex: opts.pinnedIndex,
              leftPx: Math.max(24, Math.min(window.innerWidth - 224, e.clientX - 96)),
            });
          }}
          aria-label={app.name}
          style={{
            transform: `translateY(${-liftPx}px) scale(${scale.toFixed(3)})`,
            transformOrigin: "bottom center",
          }}
          className={`relative flex h-12 w-12 items-center justify-center rounded-[var(--radius-md)] border transition-[background-color,border-color,transform] duration-100 focus-visible:outline-2 focus-visible:outline-[#BF6BFF] ${
            dragKey === app.appKey
              ? "opacity-45 border-[#BF6BFF]"
              : isCurrentWs
                ? "border-white/[0.24] bg-[#161C30]/46"
                : "border-[#2E9BFF]/38 bg-[#161C30]/62 hover:border-[#BF6BFF]/55 hover:bg-[#161C30]/44"
          }`}
        >
          <span style={{ color: app.accent }}>
            <AppGlyph id={app.id} iconName={app.icon} className="h-6 w-6" />
          </span>
        </button>

        {/* Running indicator dot/pill below slot */}
        {isRunning && (
          <span
            aria-hidden="true"
            className={`mt-1 h-[3px] rounded-full transition-all ${
              opts.pinned
                ? isCurrentWs
                  ? "w-3.5 bg-[#BF6BFF] shadow-[0_0_8px_rgba(191,107,255,0.85)]"
                  : "w-2 bg-[#00E5FF]/80 shadow-[0_0_6px_rgba(0,229,255,0.70)]"
                : "w-2 bg-[#2E9BFF]"
            }`}
          />
        )}
      </div>
    );
  };

  const inicioScale = getScaleForKey("__inicio__");
  const inicioLift = Math.round((inicioScale - 1) * 24);

  return (
    <div
      className="fixed inset-x-0 bottom-2 z-40 flex flex-col items-center px-4 pointer-events-none"
      onMouseEnter={() => setHoveredDock(true)}
      onMouseLeave={() => {
        setHoveredDock(false);
        setPointerX(null);
      }}
    >
      {/* Toast above Dock */}
      {toast && (
        <div className="mb-2 rounded-[var(--radius-sm)] border border-[#BF6BFF]/45 bg-[#090B14]/97 px-3.5 py-1.5 text-[12px] font-medium text-[#C3CCDC] shadow-lg backdrop-blur-xl">
          {toast}
        </div>
      )}

      {/* Context Menu */}
      {contextMenu && (
        <div
          onClick={(e) => e.stopPropagation()}
          style={{ left: `${contextMenu.leftPx}px` }}
          className="pointer-events-auto fixed bottom-[88px] z-50 w-[220px] overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/46 bg-[#090B14]/97 p-2 shadow-2xl backdrop-blur-2xl"
        >
          <span
            aria-hidden="true"
            className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.18]"
          />
          <div className="truncate px-2 py-1 text-[12px] font-bold text-[#C3CCDC]">
            {contextMenu.app.name}
          </div>
          <div className="my-1 h-px bg-white/[0.10]" />
          <div className="space-y-0.5 text-[12px]">
            <button
              type="button"
              onClick={() => {
                onLaunchApp(contextMenu.app);
                setContextMenu(null);
              }}
              className="flex w-full items-center gap-2 rounded-[10px] px-2 py-1.5 text-left font-medium text-[#F4F7FB] hover:bg-[#BF6BFF]/20"
            >
              <Play className="h-3.5 w-3.5 text-[#2E9BFF]" />
              Abrir / Enfocar
            </button>

            {contextMenu.pinned && contextMenu.pinnedIndex > 0 && (
              <button
                type="button"
                onClick={() => {
                  onMovePinned(contextMenu.pinnedIndex, contextMenu.pinnedIndex - 1);
                  setContextMenu(null);
                }}
                className="flex w-full items-center gap-2 rounded-[10px] px-2 py-1.5 text-left text-[#F4F7FB] hover:bg-[#9333EA]/20"
              >
                <ArrowLeft className="h-3.5 w-3.5 text-[#C3CCDC]" />
                Mover a la izquierda
              </button>
            )}

            {contextMenu.pinned && contextMenu.pinnedIndex < pinnedApps.length - 1 && (
              <button
                type="button"
                onClick={() => {
                  onMovePinned(contextMenu.pinnedIndex, contextMenu.pinnedIndex + 1);
                  setContextMenu(null);
                }}
                className="flex w-full items-center gap-2 rounded-[10px] px-2 py-1.5 text-left text-[#F4F7FB] hover:bg-[#9333EA]/20"
              >
                <ArrowRight className="h-3.5 w-3.5 text-[#C3CCDC]" />
                Mover a la derecha
              </button>
            )}

            {!contextMenu.pinned ? (
              <button
                type="button"
                onClick={() => {
                  onPinApp(contextMenu.app);
                  showToast(`Fijada en el Dock: ${contextMenu.app.name}`);
                  setContextMenu(null);
                }}
                className="flex w-full items-center gap-2 rounded-[10px] px-2 py-1.5 text-left font-medium text-[#BF6BFF] hover:bg-[#BF6BFF]/18"
              >
                <Pin className="h-3.5 w-3.5" />
                Fijar en el Dock
              </button>
            ) : (
              <button
                type="button"
                onClick={() => {
                  onUnpinApp(contextMenu.app.appKey);
                  showToast(`Quitada del Dock: ${contextMenu.app.name}`);
                  setContextMenu(null);
                }}
                className="flex w-full items-center gap-2 rounded-[10px] px-2 py-1.5 text-left font-medium text-[#FF4D7E] hover:bg-[#FF4D7E]/18"
              >
                <PinOff className="h-3.5 w-3.5" />
                Quitar del Dock
              </button>
            )}

            {windows.some((w) => w.appKey === contextMenu.app.appKey) && (
              <button
                type="button"
                onClick={() => {
                  onCloseApp(contextMenu.app.appKey);
                  setContextMenu(null);
                }}
                className="flex w-full items-center gap-2 rounded-[10px] px-2 py-1.5 text-left text-[#C3CCDC] hover:bg-white/[0.08]"
              >
                <X className="h-3.5 w-3.5 text-[#FF4D7E]" />
                Cerrar ventana
              </button>
            )}
          </div>
        </div>
      )}

      {/* Dock Capsule */}
      <div
        ref={rowRef}
        onMouseMove={(e) => {
          if (!rowRef.current) return;
          const rect = rowRef.current.getBoundingClientRect();
          setPointerX(e.clientX - rect.left);
        }}
        className={`pointer-events-auto relative flex items-end gap-2.5 rounded-[var(--radius-lg)] border border-[#2E9BFF]/44 bg-[#090B14]/97 px-3.5 pt-2.5 pb-2.5 backdrop-blur-2xl neon-glow-soft glass-text transition-all duration-200 ${
          autoHide && !hoveredDock && !drawerOpen && !contextMenu
            ? "translate-y-12 opacity-20"
            : "translate-y-0 opacity-100"
        }`}
      >
        {/* Top specular hairline */}
        <span
          aria-hidden="true"
          className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.18]"
        />
        {/* Resplandor ambiental superior en acento */}
        <span
          aria-hidden="true"
          className="pointer-events-none absolute left-1/2 top-[1px] h-px w-[58%] -translate-x-1/2 bg-gradient-to-r from-[#9333EA]/0 via-[#BF6BFF]/45 to-[#BF6BFF]/0"
        />

        {/* Botón Inicio: catálogo de aplicaciones */}
        <div className="group relative flex flex-col items-center">
          <span className="pointer-events-none absolute -top-9 z-20 whitespace-nowrap rounded-[var(--radius-sm)] border border-[#BF6BFF]/55 bg-[#090B14]/97 px-3 py-1.5 text-[12px] font-medium text-[#F4F7FB] shadow-xl opacity-0 transition-opacity duration-150 group-hover:opacity-100">
            Inicio · {allApps.length} apps
          </span>
          <button
            ref={(el) => {
              slotRefs.current["__inicio__"] = el;
            }}
            type="button"
            onClick={onToggleDrawer}
            aria-label="Inicio · Aplicaciones"
            aria-expanded={drawerOpen}
            style={{
              transform: `translateY(${-inicioLift}px) scale(${inicioScale.toFixed(3)})`,
              transformOrigin: "bottom center",
            }}
            className={`flex h-12 w-12 items-center justify-center rounded-[var(--radius-md)] border transition-[background-color,border-color,transform] duration-100 focus-visible:outline-2 focus-visible:outline-[#BF6BFF] ${
              drawerOpen
                ? "border-[#BF6BFF]/65 bg-[#161C30]/42"
                : "border-[#2E9BFF]/38 bg-[#161C30]/42 hover:border-[#BF6BFF]/55 hover:bg-[#161C30]/35"
            }`}
          >
            <div className="grid grid-cols-2 gap-1">
              {[0, 1, 2, 3].map((sq) => (
                <span
                  key={sq}
                  className={`h-[7px] w-[7px] rounded-[2px] border-[1.5px] ${
                    drawerOpen
                      ? "border-[#BF6BFF] bg-[#BF6BFF]/25"
                      : "border-[#C3CCDC] bg-transparent"
                  }`}
                />
              ))}
            </div>
          </button>
        </div>

        <div className="mx-0.5 mb-2.5 h-7 w-px bg-[#9AA7BE]/30" aria-hidden="true" />

        {/* Aplicaciones favoritas fijadas */}
        {pinnedApps.map((app, index) => renderSlot(app, { pinned: true, pinnedIndex: index }))}

        {/* Unpinned running apps separator & slots */}
        {unpinnedRunning.length > 0 && (
          <>
            <div className="mx-0.5 mb-2.5 h-7 w-px bg-[#9AA7BE]/30" aria-hidden="true" />
            {unpinnedRunning.map((app) => renderSlot(app, { pinned: false, pinnedIndex: -1 }))}
          </>
        )}
      </div>
    </div>
  );
}
