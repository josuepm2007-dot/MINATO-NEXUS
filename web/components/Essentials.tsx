import { useEffect, useMemo, useRef, useState } from "react";
import {
  Bell,
  BellOff,
  MoonStar,
  Search,
  Sun,
  Trash2,
  Volume2,
  VolumeX,
  X,
} from "lucide-react";
import { DockAppItem } from "../types";
import { AppGlyph } from "./TopBar";

/* ------------------------------------------------------------------ */
/* Notificaciones de ejemplo (sin servidor real: espejo de la demo)    */
/* ------------------------------------------------------------------ */

export type NotificationUrgency = "baja" | "normal" | "critica";

export interface MinatoNotification {
  id: string;
  app: string;
  title: string;
  body: string;
  timeLabel: string;
  urgency: NotificationUrgency;
  actions?: string[];
  read: boolean;
}

const URGENCY_BORDER: Record<NotificationUrgency, string> = {
  baja: "border-[#2E9BFF]/45",
  normal: "border-[#BF6BFF]/60",
  critica: "border-[#FF4D7E]/80",
};

const URGENCY_ACCENT: Record<NotificationUrgency, string> = {
  baja: "#2E9BFF",
  normal: "#BF6BFF",
  critica: "#FF4D7E",
};

function NotificationCard({
  item,
  onDismiss,
  onAction,
  autoExpire,
}: {
  item: MinatoNotification;
  onDismiss: (id: string) => void;
  onAction: (id: string, action: string) => void;
  autoExpire: boolean;
}) {
  useEffect(() => {
    if (!autoExpire || item.urgency === "critica") return;
    const id = window.setTimeout(() => onDismiss(item.id), 6000);
    return () => window.clearTimeout(id);
  }, [autoExpire, item.id, item.urgency, onDismiss]);

  return (
    <article
      className={`pointer-events-auto w-full rounded-[var(--radius-md)] border bg-[#0F1424] p-3 shadow-2xl neon-glow-soft ${URGENCY_BORDER[item.urgency]}`}
      role={item.urgency === "critica" ? "alert" : "status"}
    >
      <div className="flex items-start gap-2.5">
        <span
          aria-hidden="true"
          className="flex h-9 w-9 shrink-0 items-center justify-center rounded-[10px] border text-[14px] font-bold"
          style={{
            borderColor: `${URGENCY_ACCENT[item.urgency]}88`,
            color: URGENCY_ACCENT[item.urgency],
            backgroundColor: "#161C30",
          }}
        >
          {item.app.charAt(0).toUpperCase()}
        </span>
        <div className="min-w-0 flex-1">
          <div className="flex items-baseline justify-between gap-2">
            <span className="truncate text-[11px] font-bold uppercase tracking-wide text-[#9AA7BE]">
              {item.app}
            </span>
            <span className="shrink-0 text-[11px] text-[#9AA7BE]">{item.timeLabel}</span>
          </div>
          <div className="text-[13px] font-bold leading-snug text-[#F4F7FB]">{item.title}</div>
          <p className="mt-0.5 text-[12px] leading-snug text-[#C3CCDC]">{item.body}</p>
          {item.actions && item.actions.length > 0 && (
            <div className="mt-2 flex flex-wrap gap-1.5">
              {item.actions.map((action) => (
                <button
                  key={action}
                  type="button"
                  onClick={() => onAction(item.id, action)}
                  className="rounded-[8px] border border-[#BF6BFF]/55 bg-[#9333EA]/25 px-2.5 py-1 text-[11px] font-bold text-[#F4F7FB] transition hover:border-[#00E5FF]/70 hover:bg-[#9333EA]/40"
                >
                  {action}
                </button>
              ))}
            </div>
          )}
        </div>
        <button
          type="button"
          aria-label={`Descartar notificación de ${item.app}`}
          onClick={() => onDismiss(item.id)}
          className="shrink-0 rounded-[8px] border border-white/10 bg-[#161C30] p-1 text-[#9AA7BE] transition hover:border-[#FF4D7E]/60 hover:text-[#F4F7FB]"
        >
          <X className="h-3.5 w-3.5" />
        </button>
      </div>
    </article>
  );
}

export function NotificationPopups({
  items,
  onDismiss,
  onAction,
}: {
  items: MinatoNotification[];
  onDismiss: (id: string) => void;
  onAction: (id: string, action: string) => void;
}) {
  if (items.length === 0) return null;
  return (
    <div className="pointer-events-none fixed right-4 top-[58px] z-[60] flex w-[min(340px,calc(100vw-2rem))] flex-col items-end gap-2">
      {items.map((item) => (
        <NotificationCard
          key={item.id}
          item={item}
          onDismiss={onDismiss}
          onAction={onAction}
          autoExpire
        />
      ))}
    </div>
  );
}

export function NotificationPanel({
  open,
  enabled,
  items,
  dndOn,
  onToggleDnd,
  onClearAll,
  onRemove,
  onAction,
  onClose,
}: {
  open: boolean;
  enabled: boolean;
  items: MinatoNotification[];
  dndOn: boolean;
  onToggleDnd: () => void;
  onClearAll: () => void;
  onRemove: (id: string) => void;
  onAction: (id: string, action: string) => void;
  onClose: () => void;
}) {
  if (!open) return null;
  return (
    <aside
      aria-label="Historial de notificaciones"
      className="fixed bottom-4 right-4 top-[58px] z-[60] flex w-[min(360px,calc(100vw-2rem))] flex-col rounded-[var(--radius-lg)] border border-[#BF6BFF]/50 bg-[#0F1424] p-3 shadow-2xl neon-glow-soft"
    >
      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-1.5">
          {enabled && !dndOn ? (
            <Bell className="h-4 w-4 text-[#BF6BFF]" />
          ) : (
            <BellOff className="h-4 w-4 text-[#9AA7BE]" />
          )}
          <span className="text-[13px] font-bold text-[#F4F7FB]">Notificaciones</span>
        </div>
        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={onClearAll}
            disabled={items.length === 0}
            className="flex items-center gap-1 rounded-[8px] border border-white/12 bg-[#161C30] px-2 py-1 text-[11px] font-bold text-[#C3CCDC] transition hover:border-[#FF4D7E]/60 hover:text-[#F4F7FB] disabled:opacity-40"
          >
            <Trash2 className="h-3 w-3" />
            Limpiar todo
          </button>
          <button
            type="button"
            aria-label="Cerrar historial de notificaciones"
            onClick={onClose}
            className="rounded-[8px] border border-white/10 bg-[#161C30] p-1 text-[#9AA7BE] transition hover:border-[#BF6BFF]/60 hover:text-[#F4F7FB]"
          >
            <X className="h-3.5 w-3.5" />
          </button>
        </div>
      </div>

      {!enabled && (
        <p className="mt-2.5 rounded-[10px] border border-[#2E9BFF]/40 bg-[#161C30] px-2.5 py-2 text-[12px] leading-snug text-[#C3CCDC]">
          Las notificaciones de MINATO están desactivadas. Actívalas en{" "}
          <span className="font-bold text-[#F4F7FB]">Ajustes → Notificaciones de MINATO</span>{" "}
          para ver los avisos emergentes.
        </p>
      )}

      <div className="mt-2.5 flex items-center gap-2 rounded-[10px] border border-white/10 bg-[#161C30] px-2.5 py-2">
        <MoonStar className={`h-4 w-4 shrink-0 ${dndOn ? "text-[#BF6BFF]" : "text-[#9AA7BE]"}`} />
        <div className="min-w-0 flex-1">
          <div className="truncate text-[12px] font-bold text-[#F4F7FB]">No molestar</div>
          <div className="truncate text-[11px] text-[#9AA7BE]">
            {dndOn ? "Avisos emergentes silenciados" : "Los avisos se muestran al llegar"}
          </div>
        </div>
        <button
          type="button"
          role="switch"
          aria-checked={dndOn}
          aria-label="No molestar"
          onClick={onToggleDnd}
          className={`relative h-[22px] w-[42px] shrink-0 rounded-full border transition-colors ${
            dndOn ? "border-[#BF6BFF] bg-[#9333EA] neon-glow" : "border-white/15 bg-[#0F1424]"
          }`}
        >
          <span
            className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
              dndOn ? "translate-x-[21px]" : "translate-x-[3px]"
            }`}
          />
        </button>
      </div>

      <div className="mt-2.5 flex min-h-0 flex-1 flex-col gap-2 overflow-y-auto pr-0.5">
        {items.length === 0 ? (
          <p className="px-1 py-6 text-center text-[12px] text-[#9AA7BE]">
            Sin notificaciones. Todo tranquilo por aquí.
          </p>
        ) : (
          items.map((item) => (
            <NotificationCard
              key={item.id}
              item={item}
              onDismiss={onRemove}
              onAction={onAction}
              autoExpire={false}
            />
          ))
        )}
      </div>
    </aside>
  );
}

/* ------------------------------------------------------------------ */
/* Buscador / lanzador estilo Spotlight                                */
/* ------------------------------------------------------------------ */

function normalizeText(value: string): string {
  return value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim();
}

export function LauncherOverlay({
  open,
  apps,
  onClose,
  onLaunch,
}: {
  open: boolean;
  apps: DockAppItem[];
  onClose: () => void;
  onLaunch: (app: DockAppItem) => void;
}) {
  const [query, setQuery] = useState("");
  const [selected, setSelected] = useState(0);
  const inputRef = useRef<HTMLInputElement | null>(null);
  const listRef = useRef<HTMLDivElement | null>(null);

  const results = useMemo(() => {
    const q = normalizeText(query);
    if (!q) return apps;
    return apps.filter(
      (app) =>
        normalizeText(app.name).includes(q) || normalizeText(app.genericName).includes(q)
    );
  }, [apps, query]);

  useEffect(() => {
    if (!open) return;
    setQuery("");
    setSelected(0);
    const id = window.setTimeout(() => inputRef.current?.focus(), 0);
    return () => window.clearTimeout(id);
  }, [open ]);

  useEffect(() => {
    setSelected(0);
  }, [query]);

  useEffect(() => {
    const el = listRef.current?.querySelector<HTMLElement>(`[data-launcher-index="${selected}"]`);
    el?.scrollIntoView({ block: "nearest" });
  }, [selected, results]);

  if (!open) return null;

  const launchSelected = () => {
    const app = results[selected];
    if (app) onLaunch(app);
  };

  return (
    <div
      className="fixed inset-0 z-[70] flex items-start justify-center bg-[#090B14]/70 px-4 pt-[14vh]"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label="Buscar aplicaciones"
        className="w-[min(560px,92vw)] overflow-hidden rounded-[var(--radius-lg)] border border-[#BF6BFF]/60 bg-[#0F1424] shadow-2xl neon-glow-soft"
      >
        <div className="flex items-center gap-2.5 border-b border-[#2E9BFF]/30 px-4 py-3">
          <Search className="h-5 w-5 shrink-0 text-[#00E5FF]" />
          <input
            ref={inputRef}
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === "ArrowDown") {
                e.preventDefault();
                if (results.length === 0) return;
                setSelected((s) => Math.min(results.length - 1, s + 1));
              } else if (e.key === "ArrowUp") {
                e.preventDefault();
                setSelected((s) => Math.max(0, s - 1));
              } else if (e.key === "Enter") {
                e.preventDefault();
                launchSelected();
              } else if (e.key === "Escape") {
                e.preventDefault();
                onClose();
              }
            }}
            placeholder="Buscar aplicaciones…"
            aria-label="Buscar aplicaciones"
            className="min-w-0 flex-1 bg-transparent text-[15px] text-[#F4F7FB] outline-none placeholder:text-[#9AA7BE]"
          />
          <span className="shrink-0 rounded-[6px] border border-white/15 bg-[#161C30] px-1.5 py-0.5 text-[10px] font-bold text-[#9AA7BE]">
            Ctrl+Espacio
          </span>
        </div>

        <div ref={listRef} className="max-h-[46vh] overflow-y-auto p-1.5">
          {results.length === 0 ? (
            <p className="px-3 py-6 text-center text-[12px] text-[#9AA7BE]">
              Sin resultados para «{query.trim()}».
            </p>
          ) : (
            results.map((app, idx) => {
              const active = idx === selected;
              return (
                <button
                  key={app.appKey}
                  type="button"
                  data-launcher-index={idx}
                  onMouseEnter={() => setSelected(idx)}
                  onClick={() => onLaunch(app)}
                  className={`flex w-full items-center gap-3 rounded-[12px] border px-3 py-2 text-left transition ${
                    active
                      ? "border-[#BF6BFF]/60 bg-[#9333EA]/25"
                      : "border-transparent bg-transparent hover:bg-[#161C30]"
                  }`}
                >
                  <span
                    aria-hidden="true"
                    className="flex h-9 w-9 shrink-0 items-center justify-center rounded-[10px] border bg-[#161C30]"
                    style={{ borderColor: `${app.accent}88`, color: app.accent }}
                  >
                    <AppGlyph id={app.id} iconName={app.icon} className="h-4.5 w-4.5" />
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="block truncate text-[13px] font-bold text-[#F4F7FB]">
                      {app.name}
                    </span>
                    <span className="block truncate text-[11px] text-[#9AA7BE]">
                      {app.genericName || app.description}
                    </span>
                  </span>
                  {active && (
                    <span className="shrink-0 text-[11px] font-bold text-[#00E5FF]">Enter ↵</span>
                  )}
                </button>
              );
            })
          )}
        </div>

        <div className="flex items-center justify-between border-t border-[#2E9BFF]/30 px-4 py-2 text-[11px] text-[#9AA7BE]">
          <span>↑↓ navegar · Enter abrir · Esc cerrar</span>
          <span className="font-mono-tabular">{results.length} aplicaciones</span>
        </div>
      </div>
    </div>
  );
}

/* ------------------------------------------------------------------ */
/* OSD de volumen / brillo                                             */
/* ------------------------------------------------------------------ */

export interface OsdState {
  kind: "volume" | "brightness";
  value: number;
  muted?: boolean;
}

export function OsdOverlay({ osd, visible }: { osd: OsdState | null; visible: boolean }) {
  if (!osd) return null;
  const pct = Math.max(0, Math.min(100, Math.round(osd.value)));
  const isVolume = osd.kind === "volume";
  return (
    <div
      aria-live="polite"
      className={`pointer-events-none fixed bottom-[96px] left-1/2 z-[65] -translate-x-1/2 transition-opacity duration-300 ${
        visible ? "opacity-100" : "opacity-0"
      }`}
    >
      <div className="flex w-[min(320px,86vw)] items-center gap-3 rounded-[var(--radius-md)] border border-[#00E5FF]/55 bg-[#0F1424] px-4 py-3 shadow-2xl neon-glow-electric">
        {isVolume ? (
          osd.muted || pct === 0 ? (
            <VolumeX className="h-5 w-5 shrink-0 text-[#FF4D7E]" />
          ) : (
            <Volume2 className="h-5 w-5 shrink-0 text-[#00E5FF]" />
          )
        ) : (
          <Sun className="h-5 w-5 shrink-0 text-[#BF6BFF]" />
        )}
        <div className="min-w-0 flex-1">
          <div className="mb-1 flex items-baseline justify-between">
            <span className="text-[11px] font-bold uppercase tracking-wide text-[#9AA7BE]">
              {isVolume ? (osd.muted ? "Silencio" : "Volumen") : "Brillo"}
            </span>
            <span className="font-mono-tabular text-[13px] font-bold text-[#F4F7FB]">{pct}%</span>
          </div>
          <div className="h-1.5 overflow-hidden rounded-full bg-[#161C30]">
            <div
              className={`h-full rounded-full transition-[width] duration-100 ${
                isVolume
                  ? "bg-gradient-to-r from-[#2E9BFF] to-[#00E5FF]"
                  : "bg-gradient-to-r from-[#9333EA] to-[#BF6BFF]"
              }`}
              style={{ width: `${pct}%` }}
            />
          </div>
        </div>
      </div>
    </div>
  );
}
