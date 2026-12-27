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
      <img
        src={TAB_BACKGROUNDS.settings}
        alt=""
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 h-full w-full object-cover opacity-[0.14]"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 bg-gradient-to-b from-[#090C16]/78 via-[#090C16]/88 to-[#090C16]/94"
      />

      <div className="relative z-10 grid h-full grid-cols-1 gap-2.5 overflow-y-auto p-1.5 lg:grid-cols-2 lg:overflow-hidden">
        {/* LEFT COLUMN: Energía y Panel BOE + Hardware XTRATECH */}
        <div className="flex flex-col gap-2">
          {/* Card 1: Energía y Panel BOE */}
          <section className="flex flex-col gap-2.5 rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-1.5">
                <BatteryCharging className="h-4 w-4 text-[#00BFFF]" />
                <span className="text-[13px] font-bold text-[#F4F6FF]">
                  Energía y Panel BOE
                </span>
              </div>
              <span className="text-[10px] text-[#98A4C8]">i3-1215U · 57 Wh</span>
            </div>

            <div className="grid grid-cols-3 gap-1.5">
              {(
                [
                  { key: "performance", label: "Rendimiento", hint: "Máximo i3" },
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
                      showHint(`Perfil ${prof.label} en vista demo (QML usa powerprofilesctl)`);
                    }}
                    className={`flex h-[46px] flex-col items-center justify-center rounded-[10px] border transition ${
                      active
                        ? "border-[#00BFFF]/55 bg-[#B84DFF]/25"
                        : "border-white/[0.11] bg-[#141A30]/60 hover:border-white/25"
                    }`}
                  >
                    <span className="text-[11px] font-bold text-[#F4F6FF]">{prof.label}</span>
                    <span
                      className={`text-[9px] ${
                        active ? "text-[#00BFFF]" : "text-[#98A4C8]"
                      }`}
                    >
                      {prof.hint}
                    </span>
                  </button>
                );
              })}
            </div>

            <div className="flex items-center gap-2">
              <Monitor className="h-4 w-4 shrink-0 text-[#00BFFF]" />
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F6FF]">
                  Frecuencia 1080p (eDP-1)
                </div>
                <div className="truncate text-[10px] text-[#98A4C8]">
                  {settings.refreshRateHz === 60
                    ? "60 Hz · Fluidez estándar"
                    : "48 Hz · Ahorro batería"}
                </div>
              </div>
              <div className="flex gap-1.5">
                {([60, 48] as const).map((hz) => (
                  <button
                    key={hz}
                    type="button"
                    onClick={() => {
                      onUpdate({ refreshRateHz: hz });
                      showHint(`Panel BOE demo ajustado a ${hz} Hz (QML usa kscreen-doctor)`);
                    }}
                    className={`h-[26px] w-[50px] rounded-[8px] border text-[11px] font-bold transition ${
                      settings.refreshRateHz === hz
                        ? "border-[#00BFFF]/55 bg-[#00BFFF]/20 text-[#F4F6FF]"
                        : "border-white/[0.11] bg-[#141A30]/60 text-[#CBD5F0]"
                    }`}
                  >
                    {hz} Hz
                  </button>
                ))}
              </div>
            </div>
          </section>

          {/* Card 2: Hardware XTRATECH */}
          <section className="flex flex-1 flex-col justify-between gap-2 rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-1.5">
                <Keyboard className="h-4 w-4 text-[#00BFFF]" />
                <span className="text-[13px] font-bold text-[#F4F6FF]">
                  Hardware XTRATECH
                </span>
              </div>
              <span className="text-[10px] text-[#00BFFF]">Vista demo (Fn / KWin en QML)</span>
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
                      showHint(`Retroiluminación teclado demo: ${k.label}`);
                    }}
                    className={`h-7 rounded-[8px] border text-[11px] transition ${
                      active
                        ? "border-[#00BFFF]/55 bg-[#00BFFF]/20 font-bold text-[#F4F6FF]"
                        : "border-white/[0.11] bg-[#141A30]/60 text-[#CBD5F0]"
                    }`}
                  >
                    {k.label}
                  </button>
                );
              })}
            </div>

            {/* Touchpad Pill */}
            <div className="flex items-center gap-2">
              <Sliders className="h-4 w-4 shrink-0 text-[#C4B5FD]" />
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F6FF]">
                  Touchpad integrado
                </div>
                <div className="truncate text-[10px] text-[#98A4C8]">
                  {settings.touchpadEnabled
                    ? "Activo en KWin Wayland (demo web)"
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
                    ? "border-[#00BFFF] bg-[#B84DFF]"
                    : "border-white/15 bg-[#1E243E]"
                }`}
              >
                <span
                  className={`absolute top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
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
              <MousePointerClick className="h-4 w-4 shrink-0 text-[#C4B5FD]" />
              <span className="min-w-0 flex-1 truncate text-[12px] text-[#F4F6FF]">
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
                    ? "border-[#00BFFF] bg-[#B84DFF]"
                    : "border-white/15 bg-[#1E243E]"
                }`}
              >
                <span
                  className={`absolute top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.touchpadEnabled && settings.touchpadTap
                      ? "translate-x-[21px]"
                      : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Modo Cafeína Pill */}
            <div className="flex items-center gap-2">
              <Coffee className="h-4 w-4 shrink-0 text-[#34D399]" />
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F6FF]">Modo Cafeína</div>
                <div
                  className={`truncate text-[10px] ${
                    settings.caffeineOn ? "text-[#34D399]" : "text-[#98A4C8]"
                  }`}
                >
                  {settings.caffeineOn
                    ? "Evitando suspensión (systemd-inhibit en QML)"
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
                    ? "border-[#00BFFF] bg-[#B84DFF]"
                    : "border-white/15 bg-[#1E243E]"
                }`}
              >
                <span
                  className={`absolute top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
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
          <section className="flex min-h-0 flex-1 flex-col justify-between gap-2 rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-1.5">
                <Sparkles className="h-4 w-4 text-[#C4B5FD]" />
                <span className="text-[13px] font-bold text-[#F4F6FF]">
                  Personalización MINATO
                </span>
              </div>
              <button
                type="button"
                onClick={() => {
                  onUpdate({ darkMode: !settings.darkMode });
                  showHint(
                    settings.darkMode
                      ? "Tema claro demo activado (QML aplica BreezeLight)"
                      : "Tema obsidiana activado (QML aplica BreezeDark)"
                  );
                }}
                className="h-[26px] w-[78px] rounded-[8px] border border-white/15 bg-[#141A30]/75 text-[11px] font-bold text-[#F4F6FF] hover:border-white/30"
              >
                {settings.darkMode ? "Oscuro" : "Claro"}
              </button>
            </div>

            {/* 3-Column Scrollable Wallpaper Grid (all 11 real MINATO wallpapers) */}
            <div className="grid max-h-[104px] grid-cols-3 gap-1.5 overflow-y-auto pr-0.5">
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
                    className={`group relative h-[46px] overflow-hidden rounded-[9px] border text-left transition ${
                      selected
                        ? "border-2 border-[#00BFFF]"
                        : "border-white/20 hover:border-white/45"
                    }`}
                  >
                    <img
                      src={`/wallpapers/${wp.file}`}
                      alt={wp.label}
                      className="h-full w-full object-cover transition duration-300 group-hover:scale-105"
                    />
                    <div className="absolute inset-0 bg-gradient-to-t from-black/80 via-black/15 to-transparent" />
                    <span className="absolute bottom-1 left-1.5 right-1.5 truncate text-[10px] font-bold text-white">
                      {wp.label}
                    </span>
                  </button>
                );
              })}
            </div>

            {/* Auto-ocultar Dock */}
            <div className="flex items-center gap-2">
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F6FF]">
                  Auto-ocultar Dock
                </div>
                <div className="truncate text-[10px] text-[#98A4C8]">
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
                    ? "border-[#00BFFF] bg-[#B84DFF]"
                    : "border-white/15 bg-[#1E243E]"
                }`}
              >
                <span
                  className={`absolute top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.dockAutoHide ? "translate-x-[21px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Mantener panel fijo */}
            <div className="flex items-center gap-2">
              <div className="min-w-0 flex-1">
                <div className="truncate text-[12px] font-bold text-[#F4F6FF]">
                  Mantener panel fijo
                </div>
                <div className="truncate text-[10px] text-[#98A4C8]">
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
                    ? "border-[#00BFFF] bg-[#B84DFF]"
                    : "border-white/15 bg-[#1E243E]"
                }`}
              >
                <span
                  className={`absolute top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    settings.panelPinned ? "translate-x-[21px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {statusHint && (
              <div className="truncate text-[10px] text-[#00BFFF]">{statusHint}</div>
            )}
          </section>

          {/* Card 4: Mantenimiento Kubuntu */}
          <section className="flex flex-col gap-2 rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-1.5">
                <HardDrive className="h-4 w-4 text-[#00BFFF]" />
                <span className="text-[13px] font-bold text-[#F4F6FF]">
                  Mantenimiento Kubuntu
                </span>
              </div>
              <span className="text-[11px] font-bold text-[#34D399]">{freeDiskLabel}</span>
            </div>

            <div className="grid grid-cols-4 gap-1.5">
              <button
                type="button"
                onClick={() =>
                  showHint("Suspensión de host disponible únicamente en QML (systemctl suspend)")
                }
                className="flex h-[38px] flex-col items-center justify-center rounded-[10px] border border-white/[0.12] bg-[#141A30]/65 hover:border-white/25"
              >
                <Power className="h-3.5 w-3.5 text-[#00BFFF]" />
                <span className="text-[10px] font-bold text-[#00BFFF]">Suspender</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  onReloadPreview();
                  showHint("Vista previa MINATO recargada");
                }}
                className="flex h-[38px] flex-col items-center justify-center rounded-[10px] border border-white/[0.12] bg-[#141A30]/65 hover:border-white/25"
              >
                <RefreshCw className="h-3.5 w-3.5 text-[#C4B5FD]" />
                <span className="text-[10px] font-bold text-[#C4B5FD]">Recargar</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  try {
                    localStorage.removeItem("minato-web-history");
                  } catch {
                    // ignore
                  }
                  showHint("Historial de vista previa limpiado (QML limpia ~/.cache y Papelera)");
                }}
                className="flex h-[38px] flex-col items-center justify-center rounded-[10px] border border-white/[0.12] bg-[#141A30]/65 hover:border-white/25"
              >
                <Trash2 className="h-3.5 w-3.5 text-[#E879F9]" />
                <span className="text-[10px] font-bold text-[#E879F9]">Limpiar</span>
              </button>
              <button
                type="button"
                onClick={() =>
                  showHint("Host objetivo QML: XTRATECH i3-1215U · KDE Plasma 6 Wayland")
                }
                className="flex h-[38px] flex-col items-center justify-center rounded-[10px] border border-white/[0.12] bg-[#141A30]/65 hover:border-white/25"
              >
                <Info className="h-3.5 w-3.5 text-[#34D399]" />
                <span className="text-[10px] font-bold text-[#34D399]">Info PC</span>
              </button>
            </div>

            <button
              type="button"
              onClick={onLaunchSystemSettings}
              className="flex h-9 items-center justify-center gap-2 rounded-[11px] border border-white/25 bg-gradient-to-r from-[#7D3CFF] to-[#00BFFF] text-[12px] font-bold text-white transition hover:brightness-110"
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
