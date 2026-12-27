import { ComponentType, useEffect, useMemo, useRef, useState } from "react";
import {
  AppWindow,
  Briefcase,
  Clapperboard,
  Code2,
  Download,
  FileText,
  FlaskConical,
  FolderOpen,
  Gamepad2,
  Globe,
  HelpCircle,
  Home,
  Image,
  LayoutGrid,
  LogOut,
  Moon,
  Music2,
  Palette,
  Pin,
  PinOff,
  Power,
  RotateCcw,
  Search,
  Settings,
  Star,
  Sun,
  Video,
  Volume2,
  VolumeX,
  Wrench,
} from "lucide-react";
import { DesktopWindowState, DockAppItem } from "../types";
import { AppGlyph } from "./TopBar";

/* ------------------------------------------------------------------ */
/* Lanzador estilo Kickoff + buscador universal                        */
/* (las notificaciones las muestra Plasma; MINATO no las gestiona)     */
/* ------------------------------------------------------------------ */

function normalizeText(value: string): string {
  return value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim();
}

// Calculadora segura: parser propio, sin eval.
function calcResult(expr: string): number | null {
  const s = expr.replace(/\s+/g, "").replace(/,/g, ".");
  if (!/^[0-9+\-*\/%().]+$/.test(s)) return null;
  if (!/[0-9]/.test(s) || !/[+\-*\/%]/.test(s.slice(1))) return null;
  let pos = 0;
  const parseExpr = (): number => {
    let v = parseTerm();
    while (s[pos] === "+" || s[pos] === "-") {
      const op = s[pos++];
      const r = parseTerm();
      v = op === "+" ? v + r : v - r;
    }
    return v;
  };
  const parseTerm = (): number => {
    let v = parseFactor();
    while (s[pos] === "*" || s[pos] === "/" || s[pos] === "%") {
      const op = s[pos++];
      const r = parseFactor();
      v = op === "*" ? v * r : op === "/" ? v / r : v % r;
    }
    return v;
  };
  const parseFactor = (): number => {
    if (s[pos] === "-") { pos++; return -parseFactor(); }
    if (s[pos] === "+") { pos++; return parseFactor(); }
    if (s[pos] === "(") {
      pos++;
      const v = parseExpr();
      if (s[pos] !== ")") throw new Error("paren");
      pos++;
      return v;
    }
    const start = pos;
    while (pos < s.length && /[0-9.]/.test(s[pos])) pos++;
    if (start === pos) throw new Error("num");
    return parseFloat(s.slice(start, pos));
  };
  try {
    const v = parseExpr();
    if (pos !== s.length || !Number.isFinite(v)) return null;
    return Math.round(v * 1e10) / 1e10;
  } catch {
    return null;
  }
}

const EXAMPLE_CLIPBOARD = [
  "https://github.com/josuepm2007-dot/MINATO-NEXUS",
  "bash start-minato.sh --stop",
  "Reunión mañana a las 10:00",
];

/* Categorías Kickoff en español; se mapean también las freedesktop. */
const CATEGORY_ORDER = [
  "Ayuda",
  "Ciencia y matemáticas",
  "Desarrollo",
  "Gráficos",
  "Internet",
  "Juegos",
  "Multimedia",
  "Oficina",
  "Sistema",
  "Utilidades",
] as const;

const CATEGORY_ALIASES: Record<string, string> = {
  development: "Desarrollo",
  graphics: "Gráficos",
  network: "Internet",
  game: "Juegos",
  audiovideo: "Multimedia",
  audio: "Multimedia",
  video: "Multimedia",
  office: "Oficina",
  system: "Sistema",
  utility: "Utilidades",
  education: "Ciencia y matemáticas",
  science: "Ciencia y matemáticas",
  settings: "Sistema",
  help: "Ayuda",
  documentation: "Ayuda",
};

type IconType = ComponentType<{ className?: string }>;

const CATEGORY_ICONS: Record<string, IconType> = {
  Favoritos: Star,
  "Todas las aplicaciones": LayoutGrid,
  Ayuda: HelpCircle,
  "Ciencia y matemáticas": FlaskConical,
  Desarrollo: Code2,
  Gráficos: Palette,
  Internet: Globe,
  Juegos: Gamepad2,
  Multimedia: Clapperboard,
  Oficina: Briefcase,
  Sistema: Settings,
  Utilidades: Wrench,
};

function appCategories(app: DockAppItem): string[] {
  return app.categories.map((c) => CATEGORY_ALIASES[normalizeText(c)] ?? c);
}

interface Place {
  id: string;
  name: string;
  path: string;
  icon: IconType;
}

const PLACES: Place[] = [
  { id: "inicio", name: "Inicio", path: "~/", icon: Home },
  { id: "descargas", name: "Descargas", path: "~/Descargas", icon: Download },
  { id: "documentos", name: "Documentos", path: "~/Documentos", icon: FileText },
  { id: "imagenes", name: "Imágenes", path: "~/Imágenes", icon: Image },
  { id: "musica", name: "Música", path: "~/Música", icon: Music2 },
  { id: "videos", name: "Vídeos", path: "~/Vídeos", icon: Video },
];

const SYSTEM_PREFERENCES: Array<{ id: string; title: string; subtitle: string; keywords: string }> = [
  { id: "ventanas", title: "Comportamiento de las ventanas", subtitle: "Foco, escritorios virtuales y bordes", keywords: "ventanas foco escritorio kwin preferencias ajustes" },
  { id: "estilo", title: "Estilo", subtitle: "Tema, colores y decoración de ventanas", keywords: "estilo tema colores apariencia preferencias ajustes" },
  { id: "cortafuegos", title: "Cortafuegos", subtitle: "Reglas de red y puertos", keywords: "cortafuegos firewall red seguridad preferencias ajustes" },
  { id: "pantalla", title: "Pantalla y monitor", subtitle: "Resolución, escala y luz nocturna", keywords: "pantalla monitor resolucion brillo preferencias ajustes" },
  { id: "energia", title: "Energía", subtitle: "Batería, suspensión y perfiles", keywords: "energia bateria suspension reposo preferencias ajustes" },
  { id: "sonido", title: "Sonido", subtitle: "Dispositivos de audio y volumen", keywords: "sonido audio volumen preferencias ajustes" },
  { id: "informacion", title: "Información del sistema", subtitle: "Equipo, Plasma y núcleo", keywords: "informacion sistema equipo version preferencias ajustes" },
];

const EXAMPLE_WINDOWS = [
  { id: "ejemplo-firefox", title: "Firefox", subtitle: "Ventana de ejemplo · Escritorio 1" },
  { id: "ejemplo-dolphin", title: "Dolphin — Inicio", subtitle: "Ventana de ejemplo · Escritorio 1" },
  { id: "ejemplo-konsole", title: "Konsole", subtitle: "Ventana de ejemplo · Escritorio 2" },
];

const POWER_ACTIONS: Array<{ id: string; label: string; icon: IconType }> = [
  { id: "reposo", label: "Reposo", icon: Moon },
  { id: "reiniciar", label: "Reiniciar", icon: RotateCcw },
  { id: "apagar", label: "Apagar", icon: Power },
  { id: "sesion", label: "Sesión", icon: LogOut },
];

interface LauncherItem {
  id: string;
  category: string;
  title: string;
  subtitle: string;
  glyph: string;
  app?: DockAppItem;
  text?: string;
  help?: string;
}

export interface LauncherFlags {
  barAutoHide: boolean;
  dockAutoHide: boolean;
  osdEnabled: boolean;
  clipboardEnabled: boolean;
}

export function LauncherOverlay({
  open,
  apps,
  favorites,
  windows,
  flags,
  onClose,
  onLaunch,
  onToggleFavorite,
  onAction,
}: {
  open: boolean;
  apps: DockAppItem[];
  favorites: DockAppItem[];
  windows: DesktopWindowState[];
  flags: LauncherFlags;
  onClose: () => void;
  onLaunch: (app: DockAppItem) => void;
  onToggleFavorite: (app: DockAppItem) => void;
  onAction: (id: string) => void;
}) {
  const [query, setQuery] = useState("");
  const [selected, setSelected] = useState(0);
  const [notice, setNotice] = useState("");
  const [confirmStop, setConfirmStop] = useState(false);
  const [clipboard, setClipboard] = useState<string[]>(EXAMPLE_CLIPBOARD);
  const [tab, setTab] = useState<"apps" | "places">("apps");
  const [section, setSection] = useState<string>("Favoritos");
  const [pendingPower, setPendingPower] = useState<string | null>(null);
  const inputRef = useRef<HTMLInputElement | null>(null);
  const listRef = useRef<HTMLDivElement | null>(null);

  const favoriteKeys = useMemo(
    () => new Set(favorites.map((a) => a.appKey)),
    [favorites]
  );

  const categories = useMemo(() => {
    const present = new Set<string>();
    for (const app of apps) for (const c of appCategories(app)) present.add(c);
    const ordered = CATEGORY_ORDER.filter((c) => present.has(c));
    const extra = [...present].filter(
      (c) => !(CATEGORY_ORDER as readonly string[]).includes(c)
    );
    return [...ordered, ...extra.sort()];
  }, [apps]);

  const sectionApps = useMemo(() => {
    if (section === "Favoritos") return favorites;
    if (section === "Todas las aplicaciones") {
      return [...apps].sort((a, b) => a.name.localeCompare(b.name, "es"));
    }
    return apps
      .filter((app) => appCategories(app).includes(section))
      .sort((a, b) => a.name.localeCompare(b.name, "es"));
  }, [apps, favorites, section]);

  const searching = query.trim().length > 0;

  const items = useMemo<LauncherItem[]>(() => {
    const q = normalizeText(query);
    if (!q) return [];
    const out: LauncherItem[] = [];
    const match = (text: string) => normalizeText(text).includes(q);

    const calc = calcResult(query);
    if (calc !== null) {
      out.push({
        id: "calc", category: "Calculadora", glyph: "=",
        title: `${query.trim()} = ${calc}`,
        subtitle: "Enter copia el resultado", text: String(calc),
      });
    }

    for (const app of apps
      .filter(
        (app) =>
          match(app.name) ||
          match(app.genericName) ||
          appCategories(app).some((c) => match(c))
      )
      .slice(0, 6)) {
      out.push({
        id: `app:${app.appKey}`, category: "Aplicaciones", glyph: "▦",
        title: app.name,
        subtitle: [app.genericName || app.description, appCategories(app)[0]]
          .filter(Boolean)
          .join(" · "),
        app,
      });
    }

    for (const pref of SYSTEM_PREFERENCES.filter((p) =>
      match(`${p.title} ${p.subtitle} ${p.keywords}`)
    ).slice(0, 4)) {
      out.push({
        id: `pref:${pref.id}`, category: "Preferencias del sistema", glyph: "⚙",
        title: pref.title, subtitle: pref.subtitle,
      });
    }

    if (windows.length > 0) {
      for (const win of windows.filter((w) => match(`${w.name} ventana`)).slice(0, 4)) {
        const app = apps.find((a) => a.appKey === win.appKey);
        out.push({
          id: `window:${win.appKey}`, category: "Ventanas", glyph: "▭",
          title: win.name,
          subtitle: `Escritorio ${win.workspace}${win.minimized ? " · minimizada" : ""}`,
          app,
        });
      }
    } else {
      for (const win of EXAMPLE_WINDOWS.filter((w) =>
        match(`${w.title} ventana`)
      ).slice(0, 4)) {
        out.push({
          id: `window:${win.id}`, category: "Ventanas", glyph: "▭",
          title: win.title, subtitle: win.subtitle,
          help: `Ventana de ejemplo (demo): «${win.title}». En Plasma, Enter la traería al frente.`,
        });
      }
    }

    for (const place of PLACES.filter((p) =>
      match(`${p.name} ${p.path} lugares carpeta`)
    ).slice(0, 4)) {
      out.push({
        id: `place:${place.id}`, category: "Lugares", glyph: "📁",
        title: place.name, subtitle: place.path,
        help: `Lugar de ejemplo (demo): ${place.path}. En Plasma se abriría en Dolphin.`,
      });
    }

    const clipQuery =
      "portapapeles pegar copiar clipboard historial".includes(q) ||
      q.includes("porta") || q.includes("pegar") || q.includes("limpiar");
    if (!flags.clipboardEnabled) {
      if (clipQuery) {
        out.push({
          id: "enable-clip", category: "Portapapeles", glyph: "📋",
          title: "Activar historial del portapapeles",
          subtitle: "Opt-in: guarda textos copiados solo en este equipo",
        });
      }
    } else {
      const entries = clipboard
        .filter((e) => normalizeText(e).includes(q) || clipQuery)
        .slice(0, 5);
      for (const entry of entries) {
        const oneLine = entry.replace(/\s+/g, " ").trim();
        out.push({
          id: `clip:${entry}`, category: "Portapapeles", glyph: "📋",
          title: oneLine.length > 70 ? `${oneLine.slice(0, 70)}…` : oneLine,
          subtitle: "Enter copia de nuevo", text: entry,
        });
      }
      if (clipQuery && clipboard.length > 0) {
        out.push({
          id: "clear-clip", category: "Portapapeles", glyph: "🗑",
          title: "Limpiar historial del portapapeles",
          subtitle: "Borra los textos guardados en este equipo",
        });
      }
    }

    const tabs: Array<[string, string]> = [
      ["overview", "Inicio"], ["music", "Música"], ["brightness", "Brillo"],
      ["wifi", "Wi-Fi"], ["bluetooth", "Bluetooth"], ["settings", "Ajustes"],
    ];
    const actions: LauncherItem[] = [
      ...tabs.map(([id, label]) => ({
        id: `tab:${id}`, category: "Acciones y ayuda de MINATO", glyph: "▦",
        title: `Abrir ${label}`, subtitle: "Pestaña del Centro de Control",
      })),
      { id: "manager", category: "Acciones y ayuda de MINATO", glyph: "⊞",
        title: "Abrir gestor de aplicaciones", subtitle: "Fijar, quitar y abrir apps del dock" },
      { id: "toggle-bar", category: "Acciones y ayuda de MINATO", glyph: "⇕",
        title: `${flags.barAutoHide ? "Desactivar" : "Activar"} auto-ocultar barra superior`,
        subtitle: `Ahora: ${flags.barAutoHide ? "activado" : "desactivado"}` },
      { id: "toggle-dock", category: "Acciones y ayuda de MINATO", glyph: "⇕",
        title: `${flags.dockAutoHide ? "Desactivar" : "Activar"} auto-ocultar Dock`,
        subtitle: `Ahora: ${flags.dockAutoHide ? "activado" : "desactivado"}` },
      { id: "toggle-osd", category: "Acciones y ayuda de MINATO", glyph: "🔊",
        title: `${flags.osdEnabled ? "Desactivar" : "Activar"} OSD de MINATO`,
        subtitle: `Aviso al cambiar volumen/brillo · ahora: ${flags.osdEnabled ? "activado" : "desactivado"}` },
      { id: "stop", category: "Acciones y ayuda de MINATO", glyph: "⏻",
        title: "Detener MINATO", subtitle: "Cierra barra, dock y Centro de Control" },
      { id: "help-shortcut", category: "Acciones y ayuda de MINATO", glyph: "?",
        title: "Ayuda: atajo del buscador", subtitle: "Cómo abrir este buscador con el teclado",
        help: "Atajo recomendado: Meta+Espacio. Créalo en Preferencias de Plasma → Atajos personalizados con el comando: qs ipc call launcher toggle" },
      { id: "help-clip", category: "Acciones y ayuda de MINATO", glyph: "?",
        title: "Ayuda: portapapeles e historial", subtitle: "Privacidad y cómo se guarda",
        help: "El historial es opt-in (Ajustes → «Historial del portapapeles»), guarda máx. 30 textos solo en ~/.cache/minato-nexus y nada sale del equipo. Si copias una contraseña con el historial activo quedará guardada: límpialo buscando «limpiar portapapeles»." },
      { id: "readme", category: "Acciones y ayuda de MINATO", glyph: "📖",
        title: "Abrir documentación (README)", subtitle: "Guía completa de MINATO-NEXUS" },
    ];
    out.push(
      ...actions.filter((a) => match(`${a.title} ${a.subtitle}`)).slice(0, 8)
    );
    return out;
  }, [apps, windows, query, flags, clipboard]);

  useEffect(() => {
    if (!open) return;
    setQuery("");
    setSelected(0);
    setNotice("");
    setConfirmStop(false);
    setTab("apps");
    setSection("Favoritos");
    setPendingPower(null);
    const id = window.setTimeout(() => inputRef.current?.focus(), 0);
    return () => window.clearTimeout(id);
  }, [open]);

  useEffect(() => {
    setSelected(0);
    setNotice("");
    setConfirmStop(false);
  }, [query]);

  useEffect(() => {
    const el = listRef.current?.querySelector<HTMLElement>(`[data-launcher-index="${selected}"]`);
    el?.scrollIntoView({ block: "nearest" });
  }, [selected, items]);

  if (!open) return null;

  const activate = (item: LauncherItem | undefined) => {
    if (!item) return;
    if (item.help) {
      setNotice(item.help);
      return;
    }
    if (item.id === "stop" && !confirmStop) {
      setConfirmStop(true);
      setNotice("¿Seguro? Pulsa Enter otra vez para detener MINATO, o Esc para cancelar.");
      return;
    }
    if (item.app) {
      onLaunch(item.app);
      return;
    }
    if (item.id === "calc" || item.id.startsWith("clip:")) {
      if (item.text) void navigator.clipboard?.writeText(item.text).catch(() => undefined);
      onClose();
      return;
    }
    if (item.id === "clear-clip") {
      setClipboard([]);
      onClose();
      return;
    }
    onAction(item.id);
  };

  const chooseSection = (next: string) => {
    setSection(next);
    setTab("apps");
    setQuery("");
    setNotice("");
    inputRef.current?.focus();
  };

  const pendingPowerLabel = POWER_ACTIONS.find((p) => p.id === pendingPower)?.label;

  let lastCategory = "";
  return (
    <div
      className="fixed inset-0 z-[70] flex items-end justify-center bg-[#090B14]/70 px-3 pb-[92px] pt-14 sm:justify-start sm:pl-4"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label="Lanzador de aplicaciones de MINATO"
        className="flex h-[min(640px,calc(100vh-7.5rem))] w-[min(880px,96vw)] flex-col overflow-hidden rounded-[var(--radius-lg)] border border-[#BF6BFF]/60 bg-[#0F1424] shadow-2xl neon-glow-soft"
      >
        {/* Cabecera: avatar + nombre + Buscar */}
        <div className="flex items-center gap-3 border-b border-[#2E9BFF]/30 px-4 py-3">
          <span
            aria-hidden="true"
            className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full border border-[#BF6BFF]/70 bg-gradient-to-br from-[#9333EA] to-[#2E9BFF] text-[17px] font-bold text-white neon-glow"
          >
            U
          </span>
          <div className="hidden shrink-0 sm:block">
            <div className="text-[14px] font-bold leading-tight text-[#F4F7FB]">Usuario</div>
            <div className="text-[11px] leading-tight text-[#9AA7BE]">
              Cuenta de ejemplo · MINATO
            </div>
          </div>
          <div className="ml-1 flex min-w-0 flex-1 items-center gap-2.5 rounded-[12px] border border-[#2E9BFF]/40 bg-[#161C30] px-3 py-2 focus-within:border-[#00E5FF]/70">
            <Search className="h-5 w-5 shrink-0 text-[#00E5FF]" />
            <input
              ref={inputRef}
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === "ArrowDown") {
                  e.preventDefault();
                  if (items.length === 0) return;
                  setSelected((s) => Math.min(items.length - 1, s + 1));
                } else if (e.key === "ArrowUp") {
                  e.preventDefault();
                  setSelected((s) => Math.max(0, s - 1));
                } else if (e.key === "Enter") {
                  e.preventDefault();
                  activate(items[selected]);
                } else if (e.key === "Escape") {
                  e.preventDefault();
                  onClose();
                }
              }}
              placeholder="Buscar"
              aria-label="Buscar aplicaciones, preferencias, ventanas, lugares…"
              className="min-w-0 flex-1 bg-transparent text-[15px] text-[#F4F7FB] outline-none placeholder:text-[#9AA7BE]"
            />
            <span className="shrink-0 rounded-[6px] border border-white/15 bg-[#0F1424] px-1.5 py-0.5 text-[10px] font-bold text-[#9AA7BE]">
              Ctrl+Espacio
            </span>
          </div>
        </div>

        {/* Cuerpo: categorías a la izquierda, rejilla/resultados a la derecha */}
        <div className="flex min-h-0 flex-1">
          <nav
            aria-label="Categorías de aplicaciones"
            className="flex w-[168px] shrink-0 flex-col gap-0.5 overflow-y-auto border-r border-[#2E9BFF]/25 bg-[#0B0F1D] p-2 sm:w-[212px]"
          >
            {["Favoritos", "Todas las aplicaciones", ...categories].map((name) => {
              const Icon = CATEGORY_ICONS[name] ?? AppWindow;
              const active = !searching && tab === "apps" && section === name;
              return (
                <button
                  key={name}
                  type="button"
                  onClick={() => chooseSection(name)}
                  aria-pressed={active}
                  className={`flex items-center gap-2.5 rounded-[10px] border px-2.5 py-2 text-left text-[13px] transition ${
                    active
                      ? "border-[#BF6BFF]/60 bg-[#9333EA]/25 font-bold text-[#F4F7FB]"
                      : "border-transparent text-[#C3CCDC] hover:bg-[#161C30] hover:text-[#F4F7FB]"
                  }`}
                >
                  <Icon
                    className={`h-4 w-4 shrink-0 ${active ? "text-[#00E5FF]" : "text-[#9AA7BE]"}`}
                  />
                  <span className="min-w-0 flex-1 truncate">{name}</span>
                </button>
              );
            })}
          </nav>

          <div className="flex min-w-0 flex-1 flex-col">
            {searching ? (
              <div ref={listRef} className="min-h-0 flex-1 overflow-y-auto p-1.5">
                {items.length === 0 ? (
                  <p className="px-3 py-6 text-center text-[12px] leading-relaxed text-[#9AA7BE]">
                    Sin resultados para «{query.trim()}». Prueba con una app (firefox),
                    preferencias (estilo, cortafuegos), una ventana, un lugar
                    (descargas), el portapapeles, ayuda, o una cuenta (15*3).
                  </p>
                ) : (
                  items.map((item, idx) => {
                    const active = idx === selected;
                    const header = item.category !== lastCategory ? item.category : null;
                    lastCategory = item.category;
                    return (
                      <div key={item.id}>
                        {header && (
                          <div className="px-3 pb-1 pt-2.5 text-[10px] font-bold uppercase tracking-wider text-[#00E5FF]">
                            {header}
                          </div>
                        )}
                        <button
                          type="button"
                          data-launcher-index={idx}
                          onMouseEnter={() => setSelected(idx)}
                          onClick={() => activate(item)}
                          className={`flex w-full items-center gap-3 rounded-[12px] border px-3 py-2 text-left transition ${
                            active
                              ? "border-[#BF6BFF]/60 bg-[#9333EA]/25"
                              : "border-transparent bg-transparent hover:bg-[#161C30]"
                          }`}
                        >
                          <span
                            aria-hidden="true"
                            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-[10px] border bg-[#161C30] text-[14px]"
                            style={
                              item.app
                                ? { borderColor: `${item.app.accent}88`, color: item.app.accent }
                                : { borderColor: "#2E9BFF88", color: "#00E5FF" }
                            }
                          >
                            {item.app ? (
                              <AppGlyph id={item.app.id} iconName={item.app.icon} className="h-4 w-4" />
                            ) : (
                              item.glyph
                            )}
                          </span>
                          <span className="min-w-0 flex-1">
                            <span className="block truncate text-[13px] font-bold text-[#F4F7FB]">
                              {item.title}
                            </span>
                            <span className="block truncate text-[11px] text-[#9AA7BE]">
                              {item.subtitle}
                            </span>
                          </span>
                          {active && (
                            <span className="shrink-0 text-[11px] font-bold text-[#00E5FF]">Enter ↵</span>
                          )}
                        </button>
                      </div>
                    );
                  })
                )}
              </div>
            ) : tab === "places" ? (
              <div className="min-h-0 flex-1 overflow-y-auto p-3">
                <div className="px-1 pb-2 text-[11px] font-bold uppercase tracking-wider text-[#00E5FF]">
                  Lugares
                </div>
                <div className="grid grid-cols-[repeat(auto-fill,minmax(104px,1fr))] gap-1.5">
                  {PLACES.map((place) => {
                    const Icon = place.icon;
                    return (
                      <button
                        key={place.id}
                        type="button"
                        onClick={() =>
                          setNotice(
                            `Lugar de ejemplo (demo): ${place.path}. En Plasma se abriría en Dolphin.`
                          )
                        }
                        className="flex flex-col items-center gap-1.5 rounded-[14px] border border-transparent px-2 py-3 text-center transition hover:border-[#2E9BFF]/50 hover:bg-[#161C30]"
                      >
                        <span className="flex h-14 w-14 items-center justify-center rounded-[16px] border border-[#2E9BFF]/55 bg-[#161C30] text-[#2E9BFF]">
                          <Icon className="h-7 w-7" />
                        </span>
                        <span className="w-full truncate text-[12px] font-bold text-[#F4F7FB]">
                          {place.name}
                        </span>
                        <span className="w-full truncate text-[10px] text-[#9AA7BE]">
                          {place.path}
                        </span>
                      </button>
                    );
                  })}
                </div>
              </div>
            ) : (
              <div className="min-h-0 flex-1 overflow-y-auto p-3">
                <div className="flex items-baseline justify-between px-1 pb-2">
                  <span className="text-[11px] font-bold uppercase tracking-wider text-[#00E5FF]">
                    {section}
                  </span>
                  <span className="text-[11px] text-[#9AA7BE]">
                    Clic abre · clic derecho fija/quita de favoritos
                  </span>
                </div>
                {sectionApps.length === 0 ? (
                  <p className="px-3 py-6 text-center text-[12px] leading-relaxed text-[#9AA7BE]">
                    Sin favoritos todavía. Fija apps con el botón de pin o con clic
                    derecho en cualquier categoría.
                  </p>
                ) : (
                  <div className="grid grid-cols-[repeat(auto-fill,minmax(104px,1fr))] gap-1.5">
                    {sectionApps.map((app) => {
                      const pinned = favoriteKeys.has(app.appKey);
                      return (
                        <div
                          key={app.appKey}
                          className="group relative"
                          onContextMenu={(e) => {
                            e.preventDefault();
                            onToggleFavorite(app);
                          }}
                        >
                          <button
                            type="button"
                            onClick={() => onLaunch(app)}
                            title={`${app.name}${app.genericName ? ` — ${app.genericName}` : ""}`}
                            className="flex w-full flex-col items-center gap-1.5 rounded-[14px] border border-transparent px-2 py-3 text-center transition hover:border-[#BF6BFF]/50 hover:bg-[#161C30]"
                          >
                            <span
                              className="flex h-14 w-14 items-center justify-center rounded-[16px] border bg-[#161C30]"
                              style={{ borderColor: `${app.accent}88`, color: app.accent }}
                            >
                              <AppGlyph id={app.id} iconName={app.icon} className="h-7 w-7" />
                            </span>
                            <span className="w-full truncate text-[12px] font-bold text-[#F4F7FB]">
                              {app.name}
                            </span>
                            <span className="w-full truncate text-[10px] text-[#9AA7BE]">
                              {app.genericName || app.description}
                            </span>
                          </button>
                          <button
                            type="button"
                            onClick={() => onToggleFavorite(app)}
                            aria-label={
                              pinned
                                ? `Quitar ${app.name} de favoritos`
                                : `Fijar ${app.name} en favoritos`
                            }
                            aria-pressed={pinned}
                            title={pinned ? "Quitar de favoritos" : "Fijar en favoritos"}
                            className={`absolute right-1 top-1 flex h-6 w-6 items-center justify-center rounded-[8px] border transition ${
                              pinned
                                ? "border-[#BF6BFF]/70 bg-[#9333EA]/35 text-[#BF6BFF] opacity-100"
                                : "border-white/12 bg-[#0F1424] text-[#9AA7BE] opacity-0 hover:text-[#00E5FF] focus:opacity-100 group-hover:opacity-100"
                            }`}
                          >
                            {pinned ? <PinOff className="h-3.5 w-3.5" /> : <Pin className="h-3.5 w-3.5" />}
                          </button>
                        </div>
                      );
                    })}
                  </div>
                )}
              </div>
            )}
          </div>
        </div>

        {notice && (
          <p className="border-t border-[#2E9BFF]/30 px-4 py-2.5 text-[12px] leading-snug text-[#00E5FF]">
            {notice}
          </p>
        )}

        {pendingPower && pendingPowerLabel && (
          <div className="flex flex-wrap items-center gap-2 border-t border-[#FF4D7E]/40 bg-[#161C30] px-4 py-2.5">
            <span className="min-w-0 flex-1 text-[12px] text-[#F4F7FB]">
              ¿Seguro que quieres «{pendingPowerLabel}»? En la demo no se ejecutará
              nada real.
            </span>
            <button
              type="button"
              onClick={() => {
                setNotice(
                  `Demo: «${pendingPowerLabel}» confirmado, pero no se ejecutó nada real.`
                );
                setPendingPower(null);
              }}
              className="rounded-[8px] border border-[#FF4D7E]/60 bg-[#FF4D7E]/20 px-3 py-1 text-[11px] font-bold text-[#F4F7FB] transition hover:bg-[#FF4D7E]/35"
            >
              Confirmar
            </button>
            <button
              type="button"
              onClick={() => setPendingPower(null)}
              className="rounded-[8px] border border-white/15 bg-[#0F1424] px-3 py-1 text-[11px] font-bold text-[#C3CCDC] transition hover:border-[#BF6BFF]/60 hover:text-[#F4F7FB]"
            >
              Cancelar
            </button>
          </div>
        )}

        {/* Pie: Aplicaciones/Lugares + energía */}
        <div className="flex flex-wrap items-center gap-2 border-t border-[#2E9BFF]/30 bg-[#0B0F1D] px-3 py-2.5">
          <div className="flex items-center gap-1" role="tablist" aria-label="Aplicaciones o lugares">
            <button
              type="button"
              role="tab"
              aria-selected={!searching && tab === "apps"}
              onClick={() => {
                setTab("apps");
                setQuery("");
                inputRef.current?.focus();
              }}
              className={`flex items-center gap-1.5 rounded-[10px] border px-3 py-1.5 text-[12px] font-bold transition ${
                !searching && tab === "apps"
                  ? "border-[#BF6BFF]/60 bg-[#9333EA]/25 text-[#F4F7FB]"
                  : "border-transparent text-[#9AA7BE] hover:bg-[#161C30] hover:text-[#F4F7FB]"
              }`}
            >
              <LayoutGrid className="h-4 w-4" />
              Aplicaciones
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={!searching && tab === "places"}
              onClick={() => {
                setTab("places");
                setQuery("");
                setNotice("");
                inputRef.current?.focus();
              }}
              className={`flex items-center gap-1.5 rounded-[10px] border px-3 py-1.5 text-[12px] font-bold transition ${
                !searching && tab === "places"
                  ? "border-[#BF6BFF]/60 bg-[#9333EA]/25 text-[#F4F7FB]"
                  : "border-transparent text-[#9AA7BE] hover:bg-[#161C30] hover:text-[#F4F7FB]"
              }`}
            >
              <FolderOpen className="h-4 w-4" />
              Lugares
            </button>
          </div>

          <span className="hidden flex-1 text-center text-[11px] text-[#9AA7BE] lg:block">
            ↑↓ elegir · Enter abrir · Esc cerrar
          </span>

          <div className="ml-auto flex items-center gap-1">
            {POWER_ACTIONS.map((action) => {
              const Icon = action.icon;
              const active = pendingPower === action.id;
              return (
                <button
                  key={action.id}
                  type="button"
                  onClick={() => {
                    setPendingPower(active ? null : action.id);
                    setNotice("");
                  }}
                  aria-pressed={active}
                  className={`flex items-center gap-1.5 rounded-[10px] border px-2.5 py-1.5 text-[12px] font-bold transition ${
                    active
                      ? "border-[#FF4D7E]/70 bg-[#FF4D7E]/20 text-[#F4F7FB]"
                      : "border-transparent text-[#C3CCDC] hover:border-[#BF6BFF]/50 hover:bg-[#161C30] hover:text-[#F4F7FB]"
                  }`}
                >
                  <Icon className="h-4 w-4" />
                  <span className="hidden sm:inline">{action.label}</span>
                </button>
              );
            })}
          </div>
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
