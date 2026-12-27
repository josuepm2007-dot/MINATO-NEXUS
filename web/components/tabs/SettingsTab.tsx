import { useState } from "react";
import {
  BatteryCharging,
  Coffee,
  HardDrive,
  Info,
  Keyboard,
  Monitor,
  MousePointerClick,
  Power,
  RefreshCw,
  Settings,
  Sliders,
  Sparkles,
  Trash2,
} from "lucide-react";
import { TAB_BACKGROUNDS, WALLPAPERS } from "../../data/minatoData";
import ModuleBackground from "../ModuleBackground";
import { SystemSettingsState } from "../../types";

interface SettingsTabProps {
  settings: SystemSettingsState;
  onUpdate: (patch: Partial<SystemSettingsState>) => void;
  onReloadPreview: () => void;
  onLaunchSystemSettings: () => void;
  freeDiskLabel?: string;
}

export function SettingsTab({
  settings,
  onUpdate,
  onReloadPreview,
  onLaunchSystemSettings,
  freeDiskLabel = "24 GB libres",
}: SettingsTabProps) {
  const [statusHint, setStatusHint] = useState<string | null>(null);

  const showHint = (msg: string) => {
    setStatusHint(msg);
    window.setTimeout(() => {
      setStatusHint((cur) => (cur === msg ? null : cur));
    }, 3200);
  };

  return (
    <div className="relative h-full overflow-hidden rounded-[16px]">
      {/* Fondo general del módulo (estilo en tokens.json) */}
      <ModuleBackground image={TAB_BACKGROUNDS.settings} />

      <div className="relative z-10 grid h-full grid-cols-1 gap-2.5 overflow-y-auto p-1.5 lg:grid-cols-2 lg:overflow-hidden">
        {/* LEFT COLUMN: Energía y pantalla + Hardware */}
        <div className="flex flex-col gap-2">
          {/* Card 1: Energía y pantalla */}
          <section className="flex flex-col gap-2.5 rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/98 backdrop-blur-xl p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-1.5">
                <BatteryCharging className="h-4 w-4 text-[#2E9BFF]" />
                <span className="text-[13px] font-bold text-[#F4F7FB]">
                  Energía y pantalla
                </span>
              </div>
              <span className="text-[11px] text-[#9AA7BE]">Panel integrado</span>
            </div>

            <div className="grid grid-cols-3 gap-1.5">
              {(
                [
                  { key: "performance", label: "Rendimiento", hint: "Máximo" },
                  { key: "balanced", label: "Equilibrado", hint: "Diario" },
                  { key: "power-saver", label: "Ahorro", hint: "Batería" },
                ] as const
              ).map((prof) => {
                const active = settings.energyProfile === prof.key;
                return (
                  <button
                    key={prof.key}
                    type="button"
                    onClick={() => {
                      onUpdate({ energyProfile: prof.key });
                      showHint(`Perfil de energía: ${prof.label}`);
                    }}
                    className={`flex h-[46px] flex-col items-center justify-center rounded-[10px] border transition ${
                      active
                        ? "border-[#BF6BFF]/55 bg-[#9333EA]/25"
                        : "border-[#2E9BFF]/35 bg-[#161C30]/32 hover:border-white/25"
                    }`}
                  >
                    <span className="text-[11px] font-bold text-[#F4F7FB]">{prof.label}</span>
                    <span
                      className={`text-[11px] ${
                        active ? "text-[#BF6BFF]" : "text-[#9AA7BE]"
                      }`}
                    >
                      {prof.hint}
                    </span>
                  </button>
                );
              })}
            </div>

            <div className="flex items-center gap-2">
              <Monitor className="h-4 w-4 shrink-0 text-[#2E9BFF]" />
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F7FB]">
                  Frecuencia de pantalla (panel integrado)
                </div>
                <div className="truncate text-[11px] text-[#9AA7BE]">
                  {`${settings.refreshRateHz} Hz · ${
                    settings.refreshRateHz >= 60
                      ? "Fluidez estándar"
                      : "Ahorro batería"
                  }`}
                </div>
              </div>
              <div className="flex gap-1.5">
                {([60, 48] as const).map((hz) => (
                  <button
                    key={hz}
                    type="button"
                    onClick={() => {
                      onUpdate({ refreshRateHz: hz });
                      showHint(`Frecuencia de pantalla: ${hz} Hz`);
                    }}
                    className={`h-[26px] w-[50px] rounded-[10px] border text-[11px] font-bold transition ${
                      settings.refreshRateHz === hz
                        ? "border-[#BF6BFF]/55 bg-[#BF6BFF]/20 text-[#F4F7FB]"
                        : "border-[#2E9BFF]/35 bg-[#161C30]/32 text-[#C3CCDC]"
                    }`}
                  >
                    {hz} Hz
                  </button>
                ))}
              </div>
            </div>
          </section>

          {/* Card 2: Hardware */}
          <section className="flex flex-1 flex-col justify-between gap-2 rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/98 backdrop-blur-xl p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-1.5">
                <Keyboard className="h-4 w-4 text-[#2E9BFF]" />
                <span className="text-[13px] font-bold text-[#F4F7FB]">
                  Hardware
                </span>
              </div>
              <span className="text-[11px] text-[#9AA7BE]">Teclado · Touchpad · Energía</span>
            </div>

            <div className="grid grid-cols-3 gap-1.5">
              {(
                [
                  { lvl: 0 as const, label: "Apagado" },
                  { lvl: 1 as const, label: "50%" },
                  { lvl: 2 as const, label: "100%" },
                ] as const
              ).map((k) => {
                const active = settings.kbdLevel === k.lvl;
                return (
                  <button
                    key={k.lvl}
                    type="button"
                    onClick={() => {
                      onUpdate({ kbdLevel: k.lvl });
                      showHint(`Retroiluminación del teclado: ${k.label}`);
                    }}
                    className={`h-7 rounded-[10px] border text-[11px] transition ${
                      active
                        ? "border-[#BF6BFF]/55 bg-[#BF6BFF]/20 font-bold text-[#F4F7FB]"
                        : "border-[#2E9BFF]/35 bg-[#161C30]/32 text-[#C3CCDC]"
                    }`}
                  >
                    {k.label}
                  </button>
                );
              })}
            </div>

            {/* Touchpad Pill */}
            <div className="flex items-center gap-2">
              <Sliders className="h-4 w-4 shrink-0 text-[#C3CCDC]" />
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F7FB]">
                  Touchpad integrado
                </div>
                <div className="truncate text-[11px] text-[#9AA7BE]">
                  {settings.touchpadEnabled
                    ? "Activo"
                    : "Desactivado"}
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={settings.touchpadEnabled}
                onClick={() => onUpdate({ touchpadEnabled: !settings.touchpadEnabled })}
                className={`relative h-[22px] w-[42px] shrink-0 rounded-full border transition-colors ${
                  settings.touchpadEnabled
                    ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                    : "border-white/15 bg-[#161C30]/43"
                }`}
              >
                <span
                  className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.touchpadEnabled ? "translate-x-[21px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Tap-to-Click Pill */}
            <div
              className={`flex items-center gap-2 ${
                settings.touchpadEnabled ? "opacity-100" : "opacity-45"
              }`}
            >
              <MousePointerClick className="h-4 w-4 shrink-0 text-[#C3CCDC]" />
              <span className="min-w-0 flex-1 truncate text-[12px] text-[#F4F7FB]">
                Tocar para hacer clic (Tap)
              </span>
              <button
                type="button"
                role="switch"
                aria-checked={settings.touchpadEnabled && settings.touchpadTap}
                disabled={!settings.touchpadEnabled}
                onClick={() => onUpdate({ touchpadTap: !settings.touchpadTap })}
                className={`relative h-[22px] w-[42px] shrink-0 rounded-full border transition-colors ${
                  settings.touchpadEnabled && settings.touchpadTap
                    ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                    : "border-white/15 bg-[#161C30]/43"
                }`}
              >
                <span
                  className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.touchpadEnabled && settings.touchpadTap
                      ? "translate-x-[21px]"
                      : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Modo Cafeína Pill */}
            <div className="flex items-center gap-2">
              <Coffee className="h-4 w-4 shrink-0 text-[#2E9BFF]" />
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F7FB]">Modo Cafeína</div>
                <div
                  className={`truncate text-[11px] ${
                    settings.caffeineOn ? "text-[#2EE6A8]" : "text-[#9AA7BE]"
                  }`}
                >
                  {settings.caffeineOn
                    ? "Evitando suspensión"
                    : "Suspensión automática normal"}
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={settings.caffeineOn}
                onClick={() => onUpdate({ caffeineOn: !settings.caffeineOn })}
                className={`relative h-[22px] w-[42px] shrink-0 rounded-full border transition-colors ${
                  settings.caffeineOn
                    ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                    : "border-white/15 bg-[#161C30]/43"
                }`}
              >
                <span
                  className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.caffeineOn ? "translate-x-[21px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>
          </section>
        </div>

        {/* RIGHT COLUMN: Personalización MINATO + Mantenimiento Kubuntu */}
        <div className="flex flex-col gap-2">
          {/* Card 3: Personalización MINATO */}
          <section className="flex min-h-0 flex-1 flex-col justify-between gap-2 rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/98 backdrop-blur-xl p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-1.5">
                <Sparkles className="h-4 w-4 text-[#C3CCDC]" />
                <span className="text-[13px] font-bold text-[#F4F7FB]">
                  Personalización MINATO
                </span>
              </div>
              <button
                type="button"
                onClick={() => {
                  onUpdate({ darkMode: !settings.darkMode });
                  showHint(
                    settings.darkMode
                      ? "Tema claro activado"
                      : "Tema obsidiana activado"
                  );
                }}
                className="h-[26px] w-[78px] rounded-[10px] border border-white/15 bg-[#161C30]/38 text-[11px] font-bold text-[#F4F7FB] hover:border-white/30"
              >
                {settings.darkMode ? "Oscuro" : "Claro"}
              </button>
            </div>

            {/* 3-Column Scrollable Wallpaper Grid (all 11 real MINATO wallpapers) */}
            <div className="grid max-h-[46px] grid-cols-3 gap-1.5 overflow-y-auto pr-0.5">
              {WALLPAPERS.map((wp) => {
                const selected = settings.wallpaper === wp.file;
                return (
                  <button
                    key={wp.file}
                    type="button"
                    onClick={() => {
                      onUpdate({ wallpaper: wp.file });
                      showHint(`Fondo aplicado: ${wp.label}`);
                    }}
                    className={`group relative h-[46px] overflow-hidden rounded-[10px] border text-left transition ${
                      selected
                        ? "border-2 border-[#BF6BFF]"
                        : "border-white/20 hover:border-white/45"
                    }`}
                  >
                    <img
                      src={`${import.meta.env.BASE_URL}wallpapers/${wp.file}`}
                      alt={wp.label}
                      className="h-full w-full object-cover transition duration-300 group-hover:scale-105"
                    />
                    <div className="absolute inset-0 bg-gradient-to-t from-black/80 via-black/15 to-transparent" />
                    <span className="absolute bottom-1 left-1.5 right-1.5 truncate text-[11px] font-bold text-white">
                      {wp.label}
                    </span>
                  </button>
                );
              })}
            </div>

            {/* Auto-ocultar Dock */}
            <div className="flex items-center gap-2">
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F7FB]">
                  Auto-ocultar Dock
                </div>
                <div className="truncate text-[11px] text-[#9AA7BE]">
                  Mostrar Dock solo al bajar puntero
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={settings.dockAutoHide}
                onClick={() => {
                  const next = !settings.dockAutoHide;
                  onUpdate({ dockAutoHide: next });
                  showHint(next ? "Auto-ocultar Dock activado" : "Auto-ocultar Dock desactivado");
                }}
                className={`relative h-[22px] w-[42px] shrink-0 rounded-full border transition-colors ${
                  settings.dockAutoHide
                    ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                    : "border-white/15 bg-[#161C30]/43"
                }`}
              >
                <span
                  className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.dockAutoHide ? "translate-x-[21px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Auto-ocultar barra superior */}
            <div className="flex items-center gap-2">
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F7FB]">
                  Auto-ocultar barra superior
                </div>
                <div className="truncate text-[11px] text-[#9AA7BE]">
                  Mostrar barra solo al subir puntero
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={settings.barAutoHide}
                onClick={() => {
                  const next = !settings.barAutoHide;
                  onUpdate({ barAutoHide: next });
                  showHint(next ? "Auto-ocultar barra superior activado" : "Auto-ocultar barra superior desactivado");
                }}
                className={`relative h-[22px] w-[42px] shrink-0 rounded-full border transition-colors ${
                  settings.barAutoHide
                    ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                    : "border-white/15 bg-[#161C30]/43"
                }`}
              >
                <span
                  className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.barAutoHide ? "translate-x-[21px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Mantener panel fijo */}
            <div className="flex items-center gap-2">
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F7FB]">
                  Mantener panel fijo
                </div>
                <div className="truncate text-[11px] text-[#9AA7BE]">
                  No cerrar al abrir apps o pulsar Escape
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={settings.panelPinned}
                onClick={() => {
                  const next = !settings.panelPinned;
                  onUpdate({ panelPinned: next });
                  showHint(next ? "Panel fijado en pantalla" : "Panel con cierre automático");
                }}
                className={`relative h-[22px] w-[42px] shrink-0 rounded-full border transition-colors ${
                  settings.panelPinned
                    ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                    : "border-white/15 bg-[#161C30]/43"
                }`}
              >
                <span
                  className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.panelPinned ? "translate-x-[21px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* OSD de MINATO */}
            <div className="flex items-center gap-2">
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F7FB]">
                  OSD de MINATO
                </div>
                <div className="truncate text-[11px] text-[#9AA7BE]">
                  Aviso al cambiar volumen/brillo
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={settings.osdEnabled}
                onClick={() => {
                  const next = !settings.osdEnabled;
                  onUpdate({ osdEnabled: next });
                  showHint(next ? "OSD de MINATO activado" : "OSD de MINATO desactivado");
                }}
                className={`relative h-[22px] w-[42px] shrink-0 rounded-full border transition-colors ${
                  settings.osdEnabled
                    ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                    : "border-white/15 bg-[#161C30]/43"
                }`}
              >
                <span
                  className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.osdEnabled ? "translate-x-[21px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Historial del portapapeles (opt-in, privacidad) */}
            <div className="flex items-center gap-2">
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F7FB]">
                  Historial del portapapeles
                </div>
                <div className="truncate text-[11px] text-[#9AA7BE]">
                  Buscar textos copiados (solo local)
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={settings.clipboardHistoryEnabled}
                onClick={() => {
                  const next = !settings.clipboardHistoryEnabled;
                  onUpdate({ clipboardHistoryEnabled: next });
                  showHint(
                    next
                      ? "Historial del portapapeles activado (solo en este equipo)"
                      : "Historial del portapapeles apagado"
                  );
                }}
                className={`relative h-[22px] w-[42px] shrink-0 rounded-full border transition-colors ${
                  settings.clipboardHistoryEnabled
                    ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                    : "border-white/15 bg-[#161C30]/43"
                }`}
              >
                <span
                  className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.clipboardHistoryEnabled ? "translate-x-[21px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {statusHint && (
              <div className="text-[12px] leading-snug text-[#2E9BFF]">{statusHint}</div>
            )}
          </section>

          {/* Card 4: Mantenimiento Kubuntu */}
          <section className="flex flex-col gap-2 rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/98 backdrop-blur-xl p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-1.5">
                <HardDrive className="h-4 w-4 text-[#2E9BFF]" />
                <span className="text-[13px] font-bold text-[#F4F7FB]">
                  Mantenimiento Kubuntu
                </span>
              </div>
              <span className="text-[11px] font-bold text-[#2EE6A8]">{freeDiskLabel}</span>
            </div>

            <div className="grid grid-cols-4 gap-1.5">
              <button
                type="button"
                onClick={() =>
                  showHint("Suspendiendo el equipo…")
                }
                className="flex h-[38px] flex-col items-center justify-center rounded-[10px] border border-[#2E9BFF]/38 bg-[#161C30]/34 hover:border-white/25"
              >
                <Power className="h-3.5 w-3.5 text-[#2E9BFF]" />
                <span className="text-[11px] font-bold text-[#2E9BFF]">Suspender</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  onReloadPreview();
                  showHint("Interfaz MINATO recargada");
                }}
                className="flex h-[38px] flex-col items-center justify-center rounded-[10px] border border-[#2E9BFF]/38 bg-[#161C30]/34 hover:border-white/25"
              >
                <RefreshCw className="h-3.5 w-3.5 text-[#2E9BFF]" />
                <span className="text-[11px] font-bold text-[#2E9BFF]">Recargar</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  try {
                    localStorage.removeItem("minato-web-history");
                  } catch {
                    // ignore
                  }
                  showHint("Historial y caché limpiados");
                }}
                className="flex h-[38px] flex-col items-center justify-center rounded-[10px] border border-[#2E9BFF]/38 bg-[#161C30]/34 hover:border-white/25"
              >
                <Trash2 className="h-3.5 w-3.5 text-[#2E9BFF]" />
                <span className="text-[11px] font-bold text-[#2E9BFF]">Limpiar</span>
              </button>
              <button
                type="button"
                onClick={() =>
                  showHint("Equipo genérico · MINATO Shell (demo)")
                }
                className="flex h-[38px] flex-col items-center justify-center rounded-[10px] border border-[#2E9BFF]/38 bg-[#161C30]/34 hover:border-white/25"
              >
                <Info className="h-3.5 w-3.5 text-[#2E9BFF]" />
                <span className="text-[11px] font-bold text-[#2E9BFF]">Info PC</span>
              </button>
            </div>

            <button
              type="button"
              onClick={onLaunchSystemSettings}
              className="flex h-9 items-center justify-center gap-2 rounded-[10px] border border-white/25 bg-gradient-to-r from-[#9333EA] to-[#00E5FF] text-[12px] font-bold text-white transition hover:brightness-110"
            >
              <Settings className="h-4 w-4" />
              <span>Configuración completa de KDE</span>
            </button>
          </section>
        </div>
      </div>
    </div>
  );
}
