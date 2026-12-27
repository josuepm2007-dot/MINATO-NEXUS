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
        className="pointer-events-none absolute inset-0 h-full w-full object-cover module-bg-img"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 module-bg-veil"
      />

      <div className="relative z-10 flex h-full flex-col gap-2.5 overflow-y-auto p-1.5 lg:overflow-hidden">
        {/* 1. Top Bar: Monitor Target Selector (Left) + Presets (Right) */}
        <div className="grid grid-cols-1 gap-2.5 lg:grid-cols-2">
          <div className="grid grid-cols-3 gap-1 rounded-[16px] border border-[#2E9BFF]/38 bg-[#0F1424]/35 backdrop-blur-xl p-1">
            {(
              [
                { id: "edp", label: "Panel integrado" },
                { id: "hdmi", label: "Monitor externo" },
                { id: "sync", label: "Sincronizar" },
              ] as const
            ).map((opt) => (
              <button
                key={opt.id}
                type="button"
                onClick={() => onUpdate({ target: opt.id })}
                className={`rounded-[10px] border py-1.5 text-[11px] transition-colors whitespace-nowrap ${
                  display.target === opt.id
                    ? "border-[#BF6BFF]/55 bg-[#9333EA]/20 font-bold text-[#F4F7FB]"
                    : "border-transparent text-[#C3CCDC] hover:bg-white/[0.05]"
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>

          <div className="grid grid-cols-4 gap-1 rounded-[16px] border border-[#2E9BFF]/38 bg-[#0F1424]/35 backdrop-blur-xl p-1">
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
                  className={`flex items-center justify-center gap-1.5 rounded-[10px] border py-1.5 text-[11px] font-bold transition-colors ${
                    active
                      ? "border-[#C3CCDC]/45 bg-[#9333EA]/22 text-[#F4F7FB]"
                      : "border-transparent text-[#C3CCDC] hover:bg-white/[0.05]"
                  }`}
                >
                  <span
                    className={`h-1.5 w-1.5 rounded-full ${
                      active ? "bg-[#BF6BFF]" : "bg-[#9AA7BE]"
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
            <div className="relative flex flex-1 flex-col justify-between gap-3 overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl p-3.5">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />

              <div className="flex items-center justify-between gap-3">
                <div className="space-y-1">
                  <div className="flex items-center gap-1.5 text-[15px] font-bold text-white">
                    <Sun className="h-4 w-4 text-[#2E9BFF]" />
                    <span>Brillo de pantalla</span>
                  </div>
                  <div className="text-[11px] text-[#C3CCDC]">
                    {display.target === "hdmi"
                      ? "Monitor externo"
                      : display.target === "sync"
                        ? "Sincronizando panel integrado y monitor externo"
                        : "Panel integrado"}
                  </div>
                  <div className="font-mono-tabular text-[11px] font-bold text-[#00E5FF]">
                    Consumo estimado: ~{estWatts} W
                  </div>
                </div>

                {/* Indicador circular de brillo en acento */}
                <div className="relative flex h-[126px] w-[126px] shrink-0 items-center justify-center">
                  <svg className="h-full w-full -rotate-90 drop-shadow-[0_0_10px_rgba(0,229,255,0.50)]" viewBox="0 0 120 120" aria-hidden="true">
                    <defs>
                      <linearGradient id="minatoBriGrad" x1="0%" y1="0%" x2="100%" y2="100%">
                        <stop offset="0%" stopColor="#9333EA" />
                        <stop offset="100%" stopColor="#00E5FF" />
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
                  <span className="neon-text-electric font-mono-tabular absolute text-2xl font-bold">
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
                className="h-1.5 w-full cursor-pointer accent-[#00E5FF]"
              />

              {/* 5 Quick Step Buttons */}
              <div className="grid grid-cols-5 gap-1.5">
                <button
                  type="button"
                  onClick={() => setTargetBrightness(shownBrightness - 10)}
                  className="font-mono-tabular h-7 rounded-[10px] border border-[#2E9BFF]/38 bg-[#161C30]/32 text-[11px] font-bold text-[#2E9BFF] hover:border-[#2E9BFF]/55"
                >
                  -10%
                </button>
                {[25, 50, 75].map((pct) => (
                  <button
                    key={pct}
                    type="button"
                    onClick={() => setTargetBrightness(pct)}
                    className={`font-mono-tabular h-7 rounded-[10px] border text-[11px] font-bold transition-colors ${
                      shownBrightness === pct
                        ? "border-[#BF6BFF]/60 bg-[#9333EA]/24 text-white"
                        : "border-[#2E9BFF]/32 bg-[#161C30]/43 text-[#C3CCDC] hover:border-white/[0.24]"
                    }`}
                  >
                    {pct}%
                  </button>
                ))}
                <button
                  type="button"
                  onClick={() => setTargetBrightness(shownBrightness + 10)}
                  className="font-mono-tabular h-7 rounded-[10px] border border-[#2E9BFF]/38 bg-[#161C30]/32 text-[11px] font-bold text-[#2E9BFF] hover:border-[#2E9BFF]/55"
                >
                  +10%
                </button>
              </div>
            </div>

            {/* Bottom-Left Compact Card: Atenuación & Contraste */}
            <div className="relative grid grid-cols-2 gap-3.5 overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-3.5 py-2.5">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
              <div>
                <div className="mb-1 flex justify-between text-[11px] font-bold">
                  <span className="text-white">Atenuación</span>
                  <span className="font-mono-tabular text-[#00E5FF]">{display.extraDim}%</span>
                </div>
                <input
                  type="range"
                  min={0}
                  max={50}
                  value={display.extraDim}
                  onChange={(e) => onUpdate({ extraDim: Number(e.target.value), preset: "custom" })}
                  aria-label="Atenuación extra"
                  className="h-1.5 w-full cursor-pointer accent-[#00E5FF]"
                />
              </div>
              <div>
                <div className="mb-1 flex justify-between text-[11px] font-bold">
                  <span className="text-white">Contraste</span>
                  <span className="font-mono-tabular text-[#00E5FF]">{display.contrastPct}%</span>
                </div>
                <input
                  type="range"
                  min={85}
                  max={115}
                  value={display.contrastPct}
                  onChange={(e) => onUpdate({ contrastPct: Number(e.target.value) })}
                  aria-label="Contraste"
                  className="h-1.5 w-full cursor-pointer accent-[#00E5FF]"
                />
              </div>
            </div>
          </div>

          {/* Right Column: Modo Descanso + Luz Nocturna + Temperatura de Color */}
          <div className="flex flex-col gap-2.5">
            {/* Card 1: Modo descanso */}
            <div className="relative flex items-center justify-between gap-3 overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-3.5 py-3">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
              <div className="min-w-0">
                <div className="text-[13px] font-bold text-white">Modo descanso</div>
                <div className="truncate text-[11px] text-[#C3CCDC]">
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
                    ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                    : "border-[#2E9BFF]/46 bg-[#161C30]/43"
                }`}
              >
                <span
                  className={`absolute top-[2px] h-[17px] w-[17px] rounded-full bg-white transition-[left] ${
                    display.restMode ? "left-[23px]" : "left-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Card 2: Luz nocturna + Horario automático */}
            <div className="relative space-y-2 overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-3.5 py-3">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
              <div className="flex items-center justify-between gap-3">
                <div className="flex items-center gap-2.5 min-w-0">
                  <Moon className="h-4 w-4 shrink-0 text-[#2E9BFF]" />
                  <div className="min-w-0">
                    <div className="text-[13px] font-bold text-white">Luz nocturna</div>
                    <div
                      className={`truncate text-[11px] ${
                        display.nightOn ? "text-[#BF6BFF]" : "text-[#C3CCDC]"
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
                      ? "border-white/75 bg-[#BF6BFF] neon-glow"
                      : "border-[#2E9BFF]/46 bg-[#161C30]/43"
                  }`}
                >
                  <span
                    className={`absolute top-[2px] h-[17px] w-[17px] rounded-full bg-white transition-[left] ${
                      display.nightOn ? "left-[23px]" : "left-[3px]"
                    }`}
                  />
                </button>
              </div>

              <div className="h-px bg-white/[0.10]" />

              <div className="flex items-center justify-between gap-2 text-[11px]">
                <span className="flex items-center gap-1.5 text-[#C3CCDC]">
                  <Clock className="h-3.5 w-3.5 text-[#9AA7BE]" />
                  Horario automático (19:00 – 06:30)
                </span>
                <button
                  type="button"
                  onClick={() => onUpdate({ nightSchedule: !display.nightSchedule })}
                  className={`rounded-[6px] border px-2.5 py-0.5 font-bold transition-colors ${
                    display.nightSchedule
                      ? "border-[#BF6BFF]/55 bg-[#BF6BFF]/18 text-[#BF6BFF]"
                      : "border-[#2E9BFF]/42 bg-[#161C30]/32 text-[#9AA7BE]"
                  }`}
                >
                  {display.nightSchedule ? "Programado" : "Manual"}
                </button>
              </div>
            </div>

            {/* Card 3: Temperatura de color continuous spectrum */}
            <div className="relative flex flex-1 flex-col justify-between overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-3.5 py-3">
              <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
              <div className="flex items-center justify-between">
                <span className="text-[13px] font-bold text-white">Temperatura de color</span>
                <span className="font-mono-tabular text-[13px] font-bold text-[#00E5FF]">
                  {display.kelvin}K
                </span>
              </div>

              <div className="relative my-2 flex h-5 items-center">
                <div
                  className="h-2.5 w-full rounded-full border border-white/[0.20] shadow-[0_0_12px_rgba(0,229,255,0.35)]"
                  style={{
                    background:
                      "linear-gradient(90deg, #FF9436 0%, #FFD59E 42%, #F4F7FB 72%, #00E5FF 100%)",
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
                  className="kelvin-range absolute inset-0 h-5 w-full cursor-pointer"
                />
              </div>

              <div className="flex justify-between text-[11px] text-[#C3CCDC]">
                <span>2700K Cálida</span>
                <span>4500K Neutra</span>
                <span>6500K Fría</span>
              </div>
            </div>
          </div>
        </div>

        {/* 3. Bottom Summary & Reset Bar */}
        <div className="relative flex items-center justify-between gap-3 overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-3.5 py-2">
          <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
          <div className="flex min-w-0 items-center gap-2.5">
            <Monitor className="h-4 w-4 shrink-0 text-[#2E9BFF]" />
            <div className="min-w-0">
              <div className="font-mono-tabular truncate text-xs font-bold text-white">
                Panel integrado ({display.brightness}%) · Monitor externo ({display.extBrightness}%)
              </div>
              <div className="truncate text-[11px] text-[#C3CCDC]">
                Frecuencia de pantalla · {refreshRateHz} Hz · {display.nightOn ? `${display.kelvin}K activo` : "Tono estándar"}
              </div>
            </div>
          </div>

          <button
            type="button"
            onClick={onReset}
            className="flex shrink-0 items-center gap-1.5 rounded-[10px] border border-white/[0.18] bg-[#161C30]/38 px-3 py-1.5 text-[11px] font-bold text-[#F4F7FB] transition-colors hover:border-[#BF6BFF]/50"
          >
            <RotateCcw className="h-3.5 w-3.5 text-[#2E9BFF]" />
            <span>Restablecer</span>
          </button>
        </div>
      </div>
    </div>
  );
}
