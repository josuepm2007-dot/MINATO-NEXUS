import { useEffect, useMemo, useState } from "react";
import {
  BatteryCharging,
  BatteryMedium,
  BellOff,
  Bluetooth,
  Calendar as CalendarIcon,
  Camera,
  ChevronLeft,
  ChevronRight,
  Cloud,
  CloudLightning,
  CloudRain,
  CloudSun,
  HardDrive,
  Music2,
  Pause,
  Plane,
  Play,
  RefreshCw,
  SkipBack,
  SkipForward,
  Sun,
  Volume2,
  VolumeX,
  Wifi,
} from "lucide-react";
import { FALLBACK_WEATHER_NOBOL, TAB_BACKGROUNDS } from "../../data/minatoData";
import { DisplayState, NobolWeatherState, TrackItem } from "../../types";

interface OverviewTabProps {
  volume: number;
  muted: boolean;
  onChangeVolume: (val: number) => void;
  onToggleMute: () => void;
  display: DisplayState;
  onChangeBrightness: (val: number) => void;
  currentTrack: TrackItem;
  isPlaying: boolean;
  progressSec: number;
  onSeekTrack: (sec: number) => void;
  onTogglePlay: () => void;
  onPrevTrack: () => void;
  onNextTrack: () => void;
  onOpenTab: (tab: "music" | "brightness" | "wifi" | "bluetooth" | "settings") => void;
  onLaunchDolphin: () => void;
  wifiConnected: boolean;
  wifiSsid: string;
  onToggleWifi: () => void;
  btPowered: boolean;
  btPrimaryName: string | null;
  onToggleBt: () => void;
  airplaneOn: boolean;
  onToggleAirplane: () => void;
  dndOn: boolean;
  onToggleDnd: () => void;
  batteryPct: number | null;
  batteryCharging: boolean;
}

const MONTH_NAMES = [
  "Enero",
  "Febrero",
  "Marzo",
  "Abril",
  "Mayo",
  "Junio",
  "Julio",
  "Agosto",
  "Septiembre",
  "Octubre",
  "Noviembre",
  "Diciembre",
];

function WeatherGlyph({
  condition,
  className,
}: {
  condition: NobolWeatherState["condition"];
  className?: string;
}) {
  switch (condition) {
    case "clear":
      return <Sun className={className} />;
    case "partly-cloudy":
      return <CloudSun className={className} />;
    case "rain":
      return <CloudRain className={className} />;
    case "storm":
      return <CloudLightning className={className} />;
    default:
      return <Cloud className={className} />;
  }
}

function wmoToWeather(code: number): {
  condition: NobolWeatherState["condition"];
  description: string;
} {
  if (code === 0) return { condition: "clear", description: "Despejado" };
  if (code === 1 || code === 2) return { condition: "partly-cloudy", description: "Parcialmente nublado" };
  if (code === 3 || code === 45 || code === 48) return { condition: "cloudy", description: "Nublado" };
  if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return { condition: "rain", description: "Lluvia ligera" };
  if (code >= 95) return { condition: "storm", description: "Tormenta eléctrica" };
  return { condition: "partly-cloudy", description: "Variable" };
}

function RadialGauge({
  value,
  max = 100,
  displayText,
  label,
  color,
}: {
  value: number;
  max?: number;
  displayText: string;
  label: string;
  color: string;
}) {
  const radius = 21;
  const circumference = 2 * Math.PI * radius;
  const pct = Math.max(0.03, Math.min(1, value / max));
  const strokeDashoffset = circumference * (1 - pct);

  return (
    <div className="flex flex-col items-center gap-1">
      <div className="relative flex h-[60px] w-[60px] items-center justify-center">
        <svg className="h-full w-full -rotate-90 drop-shadow-[0_0_6px_rgba(0,229,255,0.55)]" viewBox="0 0 52 52" aria-hidden="true">
          <circle
            cx="26"
            cy="26"
            r={radius}
            fill="none"
            stroke="#161C30"
            strokeWidth="4.2"
          />
          <circle
            cx="26"
            cy="26"
            r={radius}
            fill="none"
            stroke={color}
            strokeWidth="4.2"
            strokeLinecap="round"
            strokeDasharray={circumference}
            strokeDashoffset={strokeDashoffset}
          />
        </svg>
        <span className="neon-text-electric font-mono-tabular absolute text-[12px] font-bold">
          {displayText}
        </span>
      </div>
      <span className="text-[12px] text-[#C3CCDC]">{label}</span>
    </div>
  );
}

function formatSec(sec: number): string {
  const m = Math.floor(sec / 60);
  const s = Math.floor(sec % 60);
  return `${m}:${String(s).padStart(2, "0")}`;
}

export function OverviewTab({
  volume,
  muted,
  onChangeVolume,
  onToggleMute,
  display,
  onChangeBrightness,
  currentTrack,
  isPlaying,
  progressSec,
  onSeekTrack,
  onTogglePlay,
  onPrevTrack,
  onNextTrack,
  onOpenTab,
  onLaunchDolphin,
  wifiConnected,
  wifiSsid,
  onToggleWifi,
  btPowered,
  btPrimaryName,
  onToggleBt,
  airplaneOn,
  onToggleAirplane,
  dndOn,
  onToggleDnd,
  batteryPct,
  batteryCharging,
}: OverviewTabProps) {
  const [now, setNow] = useState(() => new Date());
  const [calYear, setCalYear] = useState(() => new Date().getFullYear());
  const [calMonth, setCalMonth] = useState(() => new Date().getMonth());
  const [weather, setWeather] = useState<NobolWeatherState>(FALLBACK_WEATHER_NOBOL);
  const [shotNotice, setShotNotice] = useState(false);

  useEffect(() => {
    const id = window.setInterval(() => setNow(new Date()), 1000);
    return () => window.clearInterval(id);
  }, []);

  useEffect(() => {
    if (!shotNotice) return;
    const t = window.setTimeout(() => setShotNotice(false), 2600);
    return () => window.clearTimeout(t);
  }, [shotNotice]);

  const fetchNobolWeather = async () => {
    setWeather((prev) => ({ ...prev, loading: true }));
    try {
      const url =
        "https://api.open-meteo.com/v1/forecast?latitude=-1.9094&longitude=-80.0044&current=temperature_2m,weather_code&daily=weather_code,temperature_2m_max&timezone=America%2FGuayaquil&forecast_days=3";
      const controller = new AbortController();
      const timeoutId = window.setTimeout(() => controller.abort(), 3500);
      const res = await fetch(url, { signal: controller.signal });
      window.clearTimeout(timeoutId);
      if (!res.ok) throw new Error("weather_http");
      const data = (await res.json()) as {
        current?: { temperature_2m?: number; weather_code?: number };
        daily?: { time?: string[]; weather_code?: number[]; temperature_2m_max?: number[] };
      };
      if (!data.current || typeof data.current.temperature_2m !== "number") {
        throw new Error("weather_payload");
      }
      const cur = wmoToWeather(data.current.weather_code ?? 1);
      const shortDays = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"];
      const forecast = (data.daily?.time ?? []).slice(0, 3).map((iso, idx) => {
        const d = new Date(`${iso}T12:00:00`);
        const wCode = data.daily?.weather_code?.[idx] ?? 1;
        const maxT = Math.round(data.daily?.temperature_2m_max?.[idx] ?? 29);
        return {
          day: idx === 0 ? "Hoy" : shortDays[d.getDay()],
          condition: wmoToWeather(wCode).condition,
          tempLabel: `${maxT}°`,
        };
      });
      setWeather({
        tempC: Math.round(data.current.temperature_2m),
        description: cur.description,
        condition: cur.condition,
        forecast: forecast.length === 3 ? forecast : FALLBACK_WEATHER_NOBOL.forecast,
        sourceLabel: "Open-Meteo",
        loading: false,
      });
    } catch {
      setWeather({ ...FALLBACK_WEATHER_NOBOL, loading: false });
    }
  };

  useEffect(() => {
    void fetchNobolWeather();
  }, []);

  const calendarCells = useMemo(() => {
    const firstDay = new Date(calYear, calMonth, 1).getDay();
    const mondayOffset = (firstDay + 6) % 7;
    const daysInMonth = new Date(calYear, calMonth + 1, 0).getDate();
    const prevMonthLast = new Date(calYear, calMonth, 0).getDate();
    const cells: { day: number; inMonth: boolean; today: boolean }[] = [];

    for (let i = mondayOffset - 1; i >= 0; i--) {
      cells.push({ day: prevMonthLast - i, inMonth: false, today: false });
    }
    for (let d = 1; d <= daysInMonth; d++) {
      const isToday =
        d === now.getDate() && calMonth === now.getMonth() && calYear === now.getFullYear();
      cells.push({ day: d, inMonth: true, today: isToday });
    }
    let nextDay = 1;
    while (cells.length % 7 !== 0 || cells.length < 35) {
      cells.push({ day: nextDay++, inMonth: false, today: false });
    }
    return cells;
  }, [calYear, calMonth, now]);

  const shiftMonth = (delta: number) => {
    const next = new Date(calYear, calMonth + delta, 1);
    setCalYear(next.getFullYear());
    setCalMonth(next.getMonth());
  };

  const hh = String(now.getHours()).padStart(2, "0");
  const mm = String(now.getMinutes()).padStart(2, "0");
  const dateLabel = now.toLocaleDateString("es-ES", {
    weekday: "short",
    day: "numeric",
    month: "short",
    year: "numeric",
  });

  const shownBri = display.target === "hdmi" ? display.extBrightness : display.brightness;
  const cpuSample = 28;
  const ramSample = 54;
  const tempSample = 44;
  const storagePct = 57;

  return (
    <div className="relative h-full overflow-hidden rounded-[16px]">
      {/* Fondo ambiental sutil + velo obsidiana */}
      <img
        src={TAB_BACKGROUNDS.overview}
        alt=""
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 h-full w-full object-cover module-bg-img"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 module-bg-veil"
      />

      {/* Inicio en 3 columnas: reloj/sistema · clima/calendario · música/controles */}
      <div className="relative z-10 grid h-full grid-cols-1 gap-3 overflow-y-auto p-2 lg:grid-cols-3 lg:overflow-hidden">
        {/* ================= COLUMNA 1: Reloj + Volumen/Brillo + Sistema + Batería ================= */}
        <div className="flex flex-col gap-3 min-h-0">
          {/* Card 1: reloj digital 24 h + fecha + captura */}
          <div className="relative flex flex-1 min-h-[112px] flex-col items-center justify-center overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-4 py-4 text-center">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]" />

            <button
              type="button"
              onClick={() => setShotNotice(true)}
              title="Captura de pantalla"
              aria-label="Captura de pantalla"
              className="absolute top-2.5 right-2.5 flex h-7 w-7 items-center justify-center rounded-[7px] border border-[#9333EA]/40 bg-white/[0.08] text-[#C3CCDC] transition-colors hover:border-[#BF6BFF]/60 hover:bg-[#BF6BFF]/20"
            >
              <Camera className="h-3.5 w-3.5" />
            </button>

            <div className="font-mono-tabular flex items-baseline justify-center gap-0.5 leading-none">
              <span className="text-[32px] font-bold tracking-tight text-[var(--text-primary)]">{hh}</span>
              <span className="neon-text-electric text-[32px] font-bold tracking-tight">:{mm}</span>
            </div>

            <div className="mt-1.5 text-[13px] capitalize text-[#C3CCDC]">{dateLabel}</div>

            {shotNotice && (
              <div className="mt-1 rounded-md border border-[#2E9BFF]/45 bg-[#090B14]/50 px-2 py-0.5 text-[11px] text-[#C3CCDC]">
                Captura guardada en Imágenes.
              </div>
            )}
          </div>

          {/* Card 2: Volumen & Brillo */}
          <div className="relative space-y-3 overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-4 py-3.5">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]" />

            <div>
              <div className="mb-1.5 flex items-center justify-between text-[13px]">
                <button
                  type="button"
                  onClick={onToggleMute}
                  className="flex items-center gap-1.5 font-bold text-[#F4F7FB] hover:text-[#BF6BFF]"
                >
                  {muted || volume === 0 ? (
                    <VolumeX className="h-3.5 w-3.5 text-[#FF4D7E]" />
                  ) : (
                    <Volume2 className="h-3.5 w-3.5 text-[#2E9BFF]" />
                  )}
                  <span>Volumen</span>
                </button>
                <span
                  className={`font-mono-tabular font-bold ${
                    muted ? "text-[#FF4D7E]" : "text-[#00E5FF]"
                  }`}
                >
                  {muted ? `Mudo (${volume}%)` : `${volume}%`}
                </span>
              </div>
              <input
                type="range"
                min={0}
                max={100}
                value={volume}
                onChange={(e) => onChangeVolume(Number(e.target.value))}
                aria-label="Volumen"
                className="h-1.5 w-full cursor-pointer accent-[#00E5FF]"
              />
            </div>

            <div>
              <div className="mb-1.5 flex items-center justify-between text-[13px]">
                <button
                  type="button"
                  onClick={() => onOpenTab("brightness")}
                  className="flex items-center gap-1.5 font-bold text-[#F4F7FB] hover:text-[#BF6BFF]"
                >
                  <Sun className="h-3.5 w-3.5 text-[#2E9BFF]" />
                  <span>Brillo</span>
                </button>
                <span className="font-mono-tabular font-bold text-[#00E5FF]">{shownBri}%</span>
              </div>
              <input
                type="range"
                min={5}
                max={100}
                value={shownBri}
                onChange={(e) => onChangeBrightness(Number(e.target.value))}
                aria-label="Brillo"
                className="h-1.5 w-full cursor-pointer accent-[#00E5FF]"
              />
            </div>
          </div>

          {/* Card 3: Radial Gauges CPU, RAM, Temp */}
          <div className="relative overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-4 py-3.5">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]" />
            <div className="mb-2 text-[11px] font-bold tracking-[0.14em] text-[#2E9BFF]">SISTEMA</div>
            <div className="grid grid-cols-3 gap-2">
              <RadialGauge value={cpuSample} displayText={`${cpuSample}%`} label="CPU" color="#00E5FF" />
              <RadialGauge value={ramSample} displayText={`${ramSample}%`} label="RAM" color="#2E9BFF" />
              <RadialGauge value={tempSample} displayText={`${tempSample}°`} label="Temp." color="#00E5FF" />
            </div>
          </div>

          {/* Card 4: Batería */}
          <div className="relative overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-4 py-3.5">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]" />
            <div className="flex items-center justify-between text-[13px]">
              <span className="flex items-center gap-1.5 font-bold text-[#F4F7FB]">
                {batteryCharging ? (
                  <BatteryCharging className="h-3.5 w-3.5 text-[#2EE6A8]" />
                ) : (
                  <BatteryMedium className="h-3.5 w-3.5 text-[#2E9BFF]" />
                )}
                Batería
              </span>
              <span className="font-mono-tabular font-bold text-[#00E5FF]">
                {batteryPct !== null ? `${batteryPct}%` : "AC"}
              </span>
            </div>
            <div className="mt-1.5 h-1.5 w-full overflow-hidden rounded-full bg-[#161C30]/43">
              <div
                className="h-full rounded-full bg-gradient-to-r from-[#9333EA] to-[#00E5FF]"
                style={{ width: `${batteryPct !== null ? batteryPct : 100}%` }}
              />
            </div>
            <div className="mt-2 flex items-center justify-between text-[12px]">
              <span className="text-[#C3CCDC]">
                {batteryPct !== null
                  ? batteryCharging
                    ? "Conectada a corriente"
                    : "En batería"
                  : "AC conectado"}
              </span>
              <span className="text-[12px] text-[#9AA7BE]">GPU integrada</span>
            </div>
          </div>
        </div>

        {/* ================= COLUMNA 2: Clima Nobol, EC + Almacenamiento + Calendario ================= */}
        <div className="flex flex-col gap-3 min-h-0">
          {/* Card 5: Clima Nobol, EC + Pronóstico 3 días */}
          <div className="relative flex flex-1 flex-col justify-center overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-4 py-4">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]" />

            <button
              type="button"
              onClick={() => void fetchNobolWeather()}
              title="Actualizar clima de Nobol, EC"
              aria-label="Actualizar clima"
              className="absolute top-2 right-2 flex h-5 w-5 items-center justify-center rounded-md text-[#C3CCDC] transition-colors hover:bg-[#BF6BFF]/20 hover:text-[#BF6BFF]"
            >
              <RefreshCw className={`h-3 w-3 ${weather.loading ? "animate-spin text-[#00E5FF]" : ""}`} />
            </button>

            <div className="flex items-center gap-3 pr-4">
              <WeatherGlyph condition={weather.condition} className="h-9 w-9 shrink-0 text-[#2E9BFF] drop-shadow-[0_0_8px_rgba(46,155,255,0.65)]" />
              <div className="min-w-0 flex-1">
                <div className="neon-text-electric font-mono-tabular text-[24px] font-bold leading-none">
                  {weather.tempC}°C
                </div>
                <div className="mt-1 text-[12px] leading-tight text-[#2E9BFF]">{weather.description}</div>
                <div className="text-[11px] leading-tight text-[#9AA7BE]">
                  Nobol, EC
                </div>
              </div>

              <div className="h-14 w-px bg-[#9AA7BE]/35" aria-hidden="true" />

              <div className="flex items-center gap-2">
                {weather.forecast.map((fc) => (
                  <div key={fc.day} className="flex flex-col items-center gap-0.5 text-center">
                    <span className="text-[11px] text-[#C3CCDC]">{fc.day}</span>
                    <WeatherGlyph condition={fc.condition} className="h-4 w-4 text-[#2E9BFF]" />
                    <span className="font-mono-tabular text-[12px] font-semibold text-[#00E5FF]">
                      {fc.tempLabel}
                    </span>
                  </div>
                ))}
              </div>
            </div>
          </div>

          {/* Card 6: Almacenamiento */}
          <button
            type="button"
            onClick={onLaunchDolphin}
            title="Abrir en Archivos"
            className="relative w-full overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-4 py-3.5 text-left transition-colors hover:border-[#BF6BFF]/40"
          >
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]" />
            <div className="flex items-center justify-between text-[13px]">
              <span className="flex items-center gap-1.5 font-bold text-[#F4F7FB]">
                <HardDrive className="h-3.5 w-3.5 text-[#2E9BFF]" />
                Almacenamiento
              </span>
              <span className="font-mono-tabular font-bold text-[#00E5FF]">{storagePct}%</span>
            </div>
            <div className="mt-1.5 h-1.5 w-full overflow-hidden rounded-full bg-[#161C30]/43">
              <div
                className="h-full rounded-full bg-gradient-to-r from-[#BF6BFF] to-[#00E5FF]"
                style={{ width: `${storagePct}%` }}
              />
            </div>
            <div className="mt-2 truncate text-[12px] text-[#C3CCDC]">
              32 GB usados · 24 GB libres
            </div>
          </button>

          {/* Card 7: Calendario Mensual Interactivo */}
          <div className="relative flex flex-col overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-4 py-3">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]" />
            <div className="flex items-center justify-between">
              <button
                type="button"
                onClick={() => shiftMonth(-1)}
                aria-label="Mes anterior"
                className="flex h-6 w-6 items-center justify-center rounded-md text-[#2E9BFF] transition-colors hover:bg-[#2E9BFF]/20"
              >
                <ChevronLeft className="h-4 w-4" />
              </button>
              <div className="flex items-center gap-1.5 text-[13px] font-bold text-[#F4F7FB]">
                <CalendarIcon className="h-3.5 w-3.5 text-[#C3CCDC]" />
                <span>
                  {MONTH_NAMES[calMonth]} {calYear}
                </span>
              </div>
              <button
                type="button"
                onClick={() => shiftMonth(1)}
                aria-label="Mes siguiente"
                className="flex h-6 w-6 items-center justify-center rounded-md text-[#2E9BFF] transition-colors hover:bg-[#2E9BFF]/20"
              >
                <ChevronRight className="h-4 w-4" />
              </button>
            </div>

            <div className="mt-2 grid grid-cols-7 gap-0.5 text-center text-[11px] font-semibold text-[#9AA7BE]">
              <span>Lun</span>
              <span>Mar</span>
              <span>Mié</span>
              <span>Jue</span>
              <span>Vie</span>
              <span>Sáb</span>
              <span>Dom</span>
            </div>

            <div className="font-mono-tabular mt-1 grid grid-cols-7 gap-0.5 text-center text-[11px]">
              {calendarCells.map((cell, idx) => (
                <div key={idx} className="flex items-center justify-center">
                  <span
                    className={`flex h-5 w-6 items-center justify-center rounded-full ${
                      cell.today
                        ? "border border-white/80 bg-gradient-to-br from-[#9333EA] to-[#00E5FF] font-bold text-white shadow-sm"
                        : cell.inMonth
                          ? "text-[#F4F7FB] hover:bg-white/[0.08]"
                          : "text-[#9AA7BE]"
                    }`}
                  >
                    {cell.day}
                  </span>
                </div>
              ))}
            </div>
          </div>
        </div>

        {/* ================= COLUMNA 3: Reproductor Compacto + 4 Tiles Rápidos ================= */}
        <div className="flex flex-col gap-3 min-h-0">
          {/* Card 8: Reproductor musical compacto */}
          <div className="relative flex flex-col gap-3 overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-4 py-4">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]" />

            <div className="flex items-center gap-2.5">
              <button
                type="button"
                onClick={() => onOpenTab("music")}
                aria-label="Abrir reproductor completo"
                className="flex h-14 w-14 shrink-0 items-center justify-center rounded-[var(--radius-sm)] border border-white/[0.20] bg-gradient-to-br from-[#9333EA] to-[#00E5FF] text-white shadow-md transition-transform hover:scale-105"
              >
                <Music2 className="h-5 w-5" />
              </button>

              <button
                type="button"
                onClick={() => onOpenTab("music")}
                className="min-w-0 flex-1 text-left"
              >
                <div className="flex items-center gap-1.5 text-[11px] font-bold">
                  <span
                    className={`h-1.5 w-1.5 rounded-full ${
                      isPlaying ? "bg-[#2EE6A8]" : "bg-[#BF6BFF]"
                    }`}
                  />
                  <span className={isPlaying ? "text-[#00E5FF]" : "text-[#9AA7BE]"}>
                    {isPlaying ? "Reproduciendo" : "En pausa"}
                  </span>
                </div>
                <div className="mt-0.5 truncate text-[15px] font-bold text-[#F4F7FB]">
                  {currentTrack.title}
                </div>
                <div className="truncate text-[13px] text-[#C3CCDC]">{currentTrack.artist}</div>
              </button>
            </div>

            <div>
              <input
                type="range"
                min={0}
                max={currentTrack.durationSec}
                value={Math.min(progressSec, currentTrack.durationSec)}
                onChange={(e) => onSeekTrack(Number(e.target.value))}
                aria-label="Progreso de pista"
                className="h-1 w-full cursor-pointer accent-[#00E5FF]"
              />
              <div className="font-mono-tabular mt-1 flex justify-between text-[11px] text-[#9AA7BE]">
                <span>{formatSec(progressSec)}</span>
                <span>{formatSec(currentTrack.durationSec)}</span>
              </div>
            </div>

            <div className="flex items-center justify-center gap-4">
              <button
                type="button"
                onClick={onPrevTrack}
                aria-label="Pista anterior"
                className="flex h-7 w-7 items-center justify-center rounded-full text-[#C3CCDC] transition-colors hover:bg-white/[0.08]"
              >
                <SkipBack className="h-3.5 w-3.5" />
              </button>
              <button
                type="button"
                onClick={onTogglePlay}
                aria-label={isPlaying ? "Pausar" : "Reproducir"}
                className="flex h-10 w-10 items-center justify-center rounded-full border border-[#9333EA]/75 bg-[#161C30]/43 text-white transition-colors hover:border-[#BF6BFF]"
              >
                {isPlaying ? <Pause className="h-4 w-4" /> : <Play className="h-4 w-4" />}
              </button>
              <button
                type="button"
                onClick={onNextTrack}
                aria-label="Siguiente pista"
                className="flex h-7 w-7 items-center justify-center rounded-full text-[#C3CCDC] transition-colors hover:bg-white/[0.08]"
              >
                <SkipForward className="h-3.5 w-3.5" />
              </button>
            </div>
          </div>

          {/* Card 9: Controles rápidos Wi-Fi, Bluetooth, Modo avión y No molestar */}
          <div className="relative flex flex-1 min-h-[212px] flex-col justify-between gap-2 overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl p-3">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.16]" />

            {[
              {
                key: "wifi",
                title: "Wi-Fi",
                sub: airplaneOn ? "Modo avión" : wifiConnected ? wifiSsid : "Desactivado",
                active: wifiConnected && !airplaneOn,
                icon: <Wifi className="h-4 w-4 text-[#2E9BFF]" />,
                onToggle: onToggleWifi,
                onLabelClick: () => onOpenTab("wifi"),
              },
              {
                key: "bt",
                title: "Bluetooth",
                sub: btPowered ? btPrimaryName || "Activado" : "Desactivado",
                active: btPowered && !airplaneOn,
                icon: <Bluetooth className="h-4 w-4 text-[#2E9BFF]" />,
                onToggle: onToggleBt,
                onLabelClick: () => onOpenTab("bluetooth"),
              },
              {
                key: "air",
                title: "Modo avión",
                sub: airplaneOn ? "Radios bloqueadas" : "Desactivado",
                active: airplaneOn,
                icon: <Plane className="h-4 w-4 text-[#2E9BFF]" />,
                onToggle: onToggleAirplane,
                onLabelClick: onToggleAirplane,
              },
              {
                key: "dnd",
                title: "No molestar",
                sub: dndOn ? "Activado" : "Desactivado",
                active: dndOn,
                icon: <BellOff className="h-4 w-4 text-[#2E9BFF]" />,
                onToggle: onToggleDnd,
                onLabelClick: onToggleDnd,
              },
            ].map((tile) => (
              <div
                key={tile.key}
                className={`flex flex-1 items-center gap-3 rounded-[var(--radius-sm)] border px-3 py-2 transition-colors ${
                  tile.active
                    ? "border-[#BF6BFF]/45 bg-[#161C30]/44"
                    : "border-white/[0.09] bg-[#0F1424]/58 hover:bg-[#161C30]/42"
                }`}
              >
                <button
                  type="button"
                  onClick={tile.onLabelClick}
                  className="flex min-w-0 flex-1 items-center gap-2.5 text-left"
                >
                  <div
                    className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-[var(--radius-sm)] border ${
                      tile.active
                        ? "border-[#2E9BFF]/45 bg-[#9333EA]/30"
                        : "border-[#2E9BFF]/35 bg-white/[0.06]"
                    }`}
                  >
                    {tile.icon}
                  </div>
                  <div className="min-w-0 flex-1">
                    <div className="text-[13px] font-bold text-[#F4F7FB]">{tile.title}</div>
                    <div
                      className={`truncate text-[12px] ${
                        tile.active ? "text-[#00E5FF]" : "text-[#9AA7BE]"
                      }`}
                    >
                      {tile.sub}
                    </div>
                  </div>
                </button>

                <button
                  type="button"
                  role="switch"
                  aria-checked={tile.active}
                  aria-label={`Alternar ${tile.title}`}
                  onClick={tile.onToggle}
                  className={`relative h-[22px] w-[40px] shrink-0 rounded-full border transition-colors ${
                    tile.active
                      ? "border-[#BF6BFF] bg-[#9333EA] neon-glow"
                      : "border-[#2E9BFF]/46 bg-[#161C30]/43"
                  }`}
                >
                  <span
                    className={`absolute left-0 top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                      tile.active ? "left-[20px]" : "left-[3px]"
                    }`}
                  />
                </button>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
