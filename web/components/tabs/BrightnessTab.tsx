import { Clock, Monitor, Moon, RotateCcw, Sun } from "lucide-react";
import { TAB_BACKGROUNDS } from "../../data/minatoData";
import { DisplayState } from "../../types";

interface BrightnessTabProps {
  display: DisplayState;
  refreshRateHz: 60 | 48;
  onUpdate: (patch: Partial<DisplayState>) => void;
  onApplyPreset: (preset: "study" | "reading" | "cinema" | "night") => void;
  onToggleRestMode: () => void;
  onReset: () => void;
}

export function BrightnessTab({
  display,
  refreshRateHz,
  onUpdate,
  onApplyPreset,
  onToggleRestMode,
  onReset,
}: BrightnessTabProps) {
  const shownBrightness = display.target === "hdmi" ? display.extBrightness : display.brightness;
  const blueFilterPct = display.nightOn
    ? Math.max(0, Math.round(((6500 - display.kelvin) / 3800) * 78))
    : 0;

  const setTargetBrightness = (raw: number) => {
    const val = Math.max(2, Math.min(100, Math.round(raw)));
    if (display.target === "hdmi") {
      onUpdate({ extBrightness: val, preset: "custom" });
    } else if (display.target === "sync") {
      onUpdate({ brightness: val, extBrightness: val, preset: "custom" });
    } else {
      onUpdate({ brightness: val, preset: "custom" });
    }
  };

  // Arc SVG Gauge geometry (r = 50, circumference = ~314.16)
  const r = 50;
  const circ = 2 * Math.PI * r;
  const dashOffset = circ * (1 - shownBrightness / 100);
  const estWatts = (1.1 + (shownBrightness / 100) * 4.2).toFixed(1);

  return (
    <div className="relative h-full overflow-hidden rounded-[16px]">
      <img
        src={TAB_BACKGROUNDS.brightness}
        alt=""
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 h-full w-full object-cover opacity-[0.14]"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 bg-gradient-to-b from-[#090C16]/78 via-[#090C16]/88 to-[#090C16]/94"
      />

      <div className="relative z-10 flex h-full flex-col gap-2.5 overflow-y-auto p-1.5 lg:overflow-hidden">
        {/* 1. Top Bar: Monitor Target Selector (Left) + Presets (Right) */}
        <div className="grid grid-cols-1 gap-2.5 lg:grid-cols-2">
          <div className="grid grid-cols-3 gap-1 rounded-[13px] border border-white/[0.12] bg-[#0F1426]/82 p-1">
            {(
              [
                { id: "edp", label: "Integrada eDP-1" },
                { id: "hdmi", label: "Externa HDMI-1" },
                { id: "sync", label: "Sincronizar" },
              ] as const
            ).map((opt) => (
              <button
                key={opt.id}
                type="button"
                onClick={() => onUpdate({ target: opt.id })}
                className={`rounded-[9px] border py-1.5 text-[11px] transition-colors whitespace-nowrap ${
                  display.target === opt.id
                    ? "border-[#00BFFF]/55 bg-[#B84DFF]/20 font-bold text-[#F4F6FF]"
                    : "border-transparent text-[#CBD5F0] hover:bg-white/[0.05]"
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>

          <div className="grid grid-cols-4 gap-1 rounded-[13px] border border-white/[0.12] bg-[#0F1426]/82 p-1">
            {(
              [
                { id: "study", label: "Estudio" },
                { id: "reading", label: "Lectura" },
                { id: "cinema", label: "Cine" },
                { id: "night", label: "Noche" },
              ] as const
            ).map((p) => {
              const active = display.preset === p.id;
              return (
                <button
                  key={p.id}
                  type="button"
                  onClick={() => onApplyPreset(p.id)}
                  className={`flex items-center justify-center gap-1.5 rounded-[9px] border py-1.5 text-[11px] font-bold transition-colors ${
                    active
                      ? "border-[#C4B5FD]/45 bg-[#B84DFF]/22 text-[#F4F6FF]"
                      : "border-transparent text-[#CBD5F0] hover:bg-white/[0.05]"
                  }`}
                >
                  <span
                    className={`h-1.5 w-1.5 rounded-full ${
                      active ? "bg-[#00BFFF]" : "bg-[#8F9BBF]"
                    }`}
                  />
                  <span>{p.label}</span>
                </button>
              );
            })}
          </div>
        </div>

        {/* 2. Middle Grid: Arc Gauge + Sliders (Left) | Rest Mode + Night Light + Kelvin (Right) */}
        <div className="grid min-h-0 flex-1 grid-cols-1 gap-2.5 lg:grid-cols-2">
          {/* Left Column */}
          <div className="flex flex-col gap-2.5">
            {/* Arc Gauge Card */}
            <div className="relative flex flex-1 flex-col justify-between gap-3 overflow-hidden rounded-[18px] border border-white/[0.11] bg-[#0F1426]/86 p-3.5">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />

              <div className="flex items-center justify-between gap-3">
                <div className="space-y-1">
                  <div className="flex items-center gap-1.5 text-base font-bold text-white">
                    <Sun className="h-4 w-4 text-[#00BFFF]" />
                    <span>Brillo de pantalla</span>
                  </div>
                  <div className="text-[11px] text-[#D6CCFF]">
                    {display.target === "hdmi"
                      ? "Monitor externo HDMI-1 (simulado en web)"
                      : display.target === "sync"
                        ? "Sincronizando eDP-1 y HDMI-1"
                        : "Panel integrado eDP-1"}
                  </div>
                  <div className="font-mono-tabular text-[11px] font-bold text-[#00BFFF]">
                    Consumo estimado: ~{estWatts} W
                  </div>
                </div>

                {/* 128px Circular Purple->Cyan SVG Arc Gauge */}
                <div className="relative flex h-[126px] w-[126px] shrink-0 items-center justify-center">
                  <svg className="h-full w-full -rotate-90" viewBox="0 0 120 120" aria-hidden="true">
                    <defs>
                      <linearGradient id="minatoBriGrad" x1="0%" y1="0%" x2="100%" y2="100%">
                        <stop offset="0%" stopColor="#B84DFF" />
                        <stop offset="100%" stopColor="#00BFFF" />
                      </linearGradient>
                    </defs>
                    <circle
                      cx="60"
                      cy="60"
                      r={r}
                      fill="none"
                      stroke="rgba(255,255,255,0.08)"
                      strokeWidth="10"
                    />
                    <circle
                      cx="60"
                      cy="60"
                      r={r}
                      fill="none"
                      stroke="url(#minatoBriGrad)"
                      strokeWidth="10"
                      strokeLinecap="round"
                      strokeDasharray={circ}
                      strokeDashoffset={dashOffset}
                    />
                  </svg>
                  <span className="font-mono-tabular absolute text-2xl font-bold text-white">
                    {shownBrightness}%
                  </span>
                </div>
              </div>

              <input
                type="range"
                min={5}
                max={100}
                value={shownBrightness}
                onChange={(e) => setTargetBrightness(Number(e.target.value))}
                aria-label="Brillo de pantalla"
                className="h-1.5 w-full cursor-pointer accent-[#00BFFF]"
              />

              {/* 5 Quick Step Buttons */}
              <div className="grid grid-cols-5 gap-1.5">
                <button
                  type="button"
                  onClick={() => setTargetBrightness(shownBrightness - 10)}
                  className="font-mono-tabular h-7 rounded-[8px] border border-white/[0.12] bg-[#141A30]/60 text-[11px] font-bold text-[#00BFFF] hover:border-[#00BFFF]/45"
                >
                  -10%
                </button>
                {[25, 50, 75].map((pct) => (
                  <button
                    key={pct}
                    type="button"
                    onClick={() => setTargetBrightness(pct)}
                    className={`font-mono-tabular h-7 rounded-[8px] border text-[11px] font-bold transition-colors ${
                      shownBrightness === pct
                        ? "border-[#00BFFF]/60 bg-[#B84DFF]/24 text-white"
                        : "border-white/[0.10] bg-[#141A30]/55 text-[#CBD5F0] hover:border-white/[0.24]"
                    }`}
                  >
                    {pct}%
                  </button>
                ))}
                <button
                  type="button"
                  onClick={() => setTargetBrightness(shownBrightness + 10)}
                  className="font-mono-tabular h-7 rounded-[8px] border border-white/[0.12] bg-[#141A30]/60 text-[11px] font-bold text-[#00BFFF] hover:border-[#00BFFF]/45"
                >
                  +10%
                </button>
              </div>
            </div>

            {/* Bottom-Left Compact Card: Atenuación & Contraste */}
            <div className="relative grid grid-cols-2 gap-3.5 overflow-hidden rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 px-3.5 py-2.5">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
              <div>
                <div className="mb-1 flex justify-between text-[11px] font-bold">
                  <span className="text-white">Atenuación</span>
                  <span className="font-mono-tabular text-[#00BFFF]">{display.extraDim}%</span>
                </div>
                <input
                  type="range"
                  min={0}
                  max={50}
                  value={display.extraDim}
                  onChange={(e) => onUpdate({ extraDim: Number(e.target.value), preset: "custom" })}
                  aria-label="Atenuación extra"
                  className="h-1.5 w-full cursor-pointer accent-[#B84DFF]"
                />
              </div>
              <div>
                <div className="mb-1 flex justify-between text-[11px] font-bold">
                  <span className="text-white">Contraste</span>
                  <span className="font-mono-tabular text-[#00BFFF]">{display.contrastPct}%</span>
                </div>
                <input
                  type="range"
                  min={85}
                  max={115}
                  value={display.contrastPct}
                  onChange={(e) => onUpdate({ contrastPct: Number(e.target.value) })}
                  aria-label="Contraste"
                  className="h-1.5 w-full cursor-pointer accent-[#00BFFF]"
                />
              </div>
            </div>
          </div>

          {/* Right Column: Modo Descanso + Luz Nocturna + Temperatura de Color */}
          <div className="flex flex-col gap-2.5">
            {/* Card 1: Modo descanso */}
            <div className="relative flex items-center justify-between gap-3 overflow-hidden rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 px-3.5 py-3">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
              <div className="min-w-0">
                <div className="text-[13px] font-bold text-white">Modo descanso</div>
                <div className="truncate text-[10px] text-[#CBD5F0]">
                  Baja a 20%, activa tono cálido y atenuación extra
                </div>
              </div>
              <button
                type="button"
                role="switch"
                aria-checked={display.restMode}
                aria-label="Modo descanso"
                onClick={onToggleRestMode}
                className={`relative h-[23px] w-[44px] shrink-0 rounded-full border transition-colors ${
                  display.restMode
                    ? "border-[#00BFFF] bg-[#B84DFF]"
                    : "border-white/[0.16] bg-[#1E243E]"
                }`}
              >
                <span
                  className={`absolute top-[2px] h-[17px] w-[17px] rounded-full bg-white transition-transform ${
                    display.restMode ? "left-[23px]" : "left-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Card 2: Luz nocturna + Horario automático */}
            <div className="relative space-y-2 overflow-hidden rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 px-3.5 py-3">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
              <div className="flex items-center justify-between gap-3">
                <div className="flex items-center gap-2.5 min-w-0">
                  <Moon className="h-4 w-4 shrink-0 text-[#FBBF24]" />
                  <div className="min-w-0">
                    <div className="text-[13px] font-bold text-white">Luz nocturna</div>
                    <div
                      className={`truncate text-[10px] ${
                        display.nightOn ? "text-[#00BFFF]" : "text-[#CBD5F0]"
                      }`}
                    >
                      {display.nightOn
                        ? `Filtro de luz azul al ${blueFilterPct}%`
                        : "Reduce la fatiga visual de noche"}
                    </div>
                  </div>
                </div>
                <button
                  type="button"
                  role="switch"
                  aria-checked={display.nightOn}
                  aria-label="Luz nocturna"
                  onClick={() => onUpdate({ nightOn: !display.nightOn, preset: "custom" })}
                  className={`relative h-[23px] w-[44px] shrink-0 rounded-full border transition-colors ${
                    display.nightOn
                      ? "border-white/75 bg-[#00BFFF]"
                      : "border-white/[0.16] bg-[#1E243E]"
                  }`}
                >
                  <span
                    className={`absolute top-[2px] h-[17px] w-[17px] rounded-full bg-white transition-transform ${
                      display.nightOn ? "left-[23px]" : "left-[3px]"
                    }`}
                  />
                </button>
              </div>

              <div className="h-px bg-white/[0.10]" />

              <div className="flex items-center justify-between gap-2 text-[10px]">
                <span className="flex items-center gap-1.5 text-[#CBD5F0]">
                  <Clock className="h-3.5 w-3.5 text-[#8F9BBF]" />
                  Horario automático (19:00 – 06:30)
                </span>
                <button
                  type="button"
                  onClick={() => onUpdate({ nightSchedule: !display.nightSchedule })}
                  className={`rounded-[6px] border px-2.5 py-0.5 font-bold transition-colors ${
                    display.nightSchedule
                      ? "border-[#00BFFF]/55 bg-[#00BFFF]/18 text-[#00BFFF]"
                      : "border-white/[0.14] bg-[#141A30]/60 text-[#8F9BBF]"
                  }`}
                >
                  {display.nightSchedule ? "Programado" : "Manual"}
                </button>
              </div>
            </div>

            {/* Card 3: Temperatura de color continuous spectrum */}
            <div className="relative flex flex-1 flex-col justify-between overflow-hidden rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 px-3.5 py-3">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
              <div className="flex items-center justify-between">
                <span className="text-[13px] font-bold text-white">Temperatura de color</span>
                <span className="font-mono-tabular text-[13px] font-bold text-[#00BFFF]">
                  {display.kelvin}K
                </span>
              </div>

              <div className="my-2">
                <div
                  className="h-2.5 w-full rounded-full border border-white/[0.20]"
                  style={{
                    background:
                      "linear-gradient(90deg, #FF9436 0%, #FFD59E 42%, #F6F4FF 72%, #8CE8FF 100%)",
                  }}
                />
                <input
                  type="range"
                  min={2700}
                  max={6500}
                  step={100}
                  value={display.kelvin}
                  onChange={(e) => onUpdate({ kelvin: Number(e.target.value), nightOn: true })}
                  aria-label="Temperatura de color Kelvin"
                  className="-mt-2.5 h-3 w-full cursor-pointer opacity-85 accent-white"
                />
              </div>

              <div className="flex justify-between text-[10px] text-[#B8C4FF]">
                <span>2700K Cálida</span>
                <span>4500K Neutra</span>
                <span>6500K Fría</span>
              </div>
            </div>
          </div>
        </div>

        {/* 3. Bottom Summary & Reset Bar */}
        <div className="relative flex items-center justify-between gap-3 overflow-hidden rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 px-3.5 py-2">
          <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
          <div className="flex min-w-0 items-center gap-2.5">
            <Monitor className="h-4 w-4 shrink-0 text-[#00BFFF]" />
            <div className="min-w-0">
              <div className="font-mono-tabular truncate text-xs font-bold text-white">
                eDP-1 ({display.brightness}%) · HDMI-1 ({display.extBrightness}%)
              </div>
              <div className="truncate text-[10px] text-[#CBD5F0]">
                1920×1080 · {refreshRateHz} Hz · {display.nightOn ? `${display.kelvin}K activo` : "Tono estándar"} · Vista previa CSS (ddcutil/brightnessctl en QML)
              </div>
            </div>
          </div>

          <button
            type="button"
            onClick={onReset}
            className="flex shrink-0 items-center gap-1.5 rounded-[9px] border border-white/[0.18] bg-[#141A30]/75 px-3 py-1.5 text-[11px] font-bold text-[#F4F6FF] transition-colors hover:border-[#00BFFF]/50"
          >
            <RotateCcw className="h-3.5 w-3.5 text-[#00BFFF]" />
            <span>Restablecer</span>
          </button>
        </div>
      </div>
    </div>
  );
}
