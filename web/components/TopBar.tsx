import { useEffect, useState } from "react";
import {
  Activity,
  AppWindow,
  Archive,
  BatteryCharging,
  BatteryMedium,
  Calculator,
  Camera,
  Code2,
  Disc3,
  FileEdit,
  FileText,
  FolderOpen,
  Gamepad2,
  Globe,
  HardDrive,
  HelpCircle,
  Image,
  Info,
  Mail,
  Music2,
  Package,
  PenTool,
  Settings,
  Smartphone,
  Smile,
  Terminal,
  Video,
  Volume2,
  VolumeX,
  Wifi,
  WifiOff,
} from "lucide-react";
import { AppId } from "../types";

interface TopBarProps {
  currentWorkspace: number;
  onSelectWorkspace: (ws: number) => void;
  controlCenterOpen: boolean;
  onToggleControlCenter: () => void;
  volume: number;
  muted: boolean;
  wifiConnected: boolean;
  wifiSsid: string;
  batteryPct: number | null;
  batteryCharging: boolean;
}

export function AppGlyph({
  id,
  iconName,
  className,
}: {
  id?: AppId;
  iconName?: string;
  className?: string;
}) {
  const key = `${id ?? ""} ${iconName ?? ""}`.toLowerCase();

  if (key.includes("spotify")) return <Music2 className={className} />;
  if (key.includes("elisa")) return <Disc3 className={className} />;
  if (key.includes("konsole") || key.includes("terminal") || key.includes("xterm")) {
    return <Terminal className={className} />;
  }
  if (key.includes("vscode") || key.includes("code")) return <Code2 className={className} />;
  if (key.includes("dolphin")) return <FolderOpen className={className} />;
  if (key.includes("kate") || key.includes("kwrite")) return <FileEdit className={className} />;
  if (key.includes("systemsettings") || key.includes("preferences-system") || key.includes("kvantum") || key.includes("driver")) {
    return <Settings className={className} />;
  }
  if (key.includes("firefox") || key.includes("web-browser") || key.includes("whatsapp")) {
    return <Globe className={className} />;
  }
  if (key.includes("ark")) return <Archive className={className} />;
  if (key.includes("discover") || key.includes("synaptic") || key.includes("software")) {
    return <Package className={className} />;
  }
  if (key.includes("gwenview") || key.includes("imagemagick") || key.includes("skanpage")) {
    return <Image className={className} />;
  }
  if (key.includes("haruna")) return <Video className={className} />;
  if (key.includes("inkscape")) return <PenTool className={className} />;
  if (key.includes("spectacle")) return <Camera className={className} />;
  if (key.includes("kcalc")) return <Calculator className={className} />;
  if (key.includes("kdeconnect")) return <Smartphone className={className} />;
  if (key.includes("libreoffice") || key.includes("okular")) return <FileText className={className} />;
  if (key.includes("thunderbird")) return <Mail className={className} />;
  if (key.includes("steam") || key.includes("kmines") || key.includes("kmahjongg") || key.includes("ksudoku") || key.includes("kpat")) {
    return <Gamepad2 className={className} />;
  }
  if (key.includes("system-monitor") || key.includes("ksystemlog")) return <Activity className={className} />;
  if (key.includes("partition") || key.includes("usb-creator")) return <HardDrive className={className} />;
  if (key.includes("infocenter") || key.includes("hwinfo")) return <Info className={className} />;
  if (key.includes("emojier")) return <Smile className={className} />;
  if (key.includes("help")) return <HelpCircle className={className} />;

  return <AppWindow className={className} />;
}

const VIRTUAL_DESKTOPS = [1, 2, 3, 4, 5] as const;

export function TopBar({
  currentWorkspace,
  onSelectWorkspace,
  controlCenterOpen,
  onToggleControlCenter,
  volume,
  muted,
  wifiConnected,
  wifiSsid,
  batteryPct,
  batteryCharging,
}: TopBarProps) {
  const [clock, setClock] = useState(() => new Date());

  useEffect(() => {
    const id = window.setInterval(() => setClock(new Date()), 1000);
    return () => window.clearInterval(id);
  }, []);

  const days = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"];
  const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
  const pad2 = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  const formattedClock = `${days[clock.getDay()]}, ${clock.getDate()} ${months[clock.getMonth()]} · ${pad2(clock.getHours())}:${pad2(clock.getMinutes())}`;

  return (
    <header className="relative z-40 mx-4 mt-2 flex h-[42px] items-center justify-between gap-4 overflow-hidden rounded-[14px] border border-white/[0.13] bg-[#090C16]/88 px-3.5 backdrop-blur-xl shadow-lg">
      {/* Reflejo especular superior discreto (Tahoe + Bar.qml) */}
      <span
        aria-hidden="true"
        className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.19]"
      />
      {/* Resplandor ambiental sutil morado-cian */}
      <span
        aria-hidden="true"
        className="pointer-events-none absolute left-1/2 top-[1px] h-px w-[min(340px,42%)] -translate-x-1/2 bg-gradient-to-r from-[#B84DFF]/0 via-[#00BFFF]/40 to-[#00BFFF]/0"
      />

      {/* ZONA IZQUIERDA: 5 escritorios virtuales con criterio uniforme QML */}
      <nav
        aria-label="Escritorios virtuales"
        className="flex flex-1 items-center gap-1 min-w-0"
        onWheel={(e) => {
          if (e.deltaY < 0 && currentWorkspace > 1) {
            onSelectWorkspace(currentWorkspace - 1);
          } else if (e.deltaY > 0 && currentWorkspace < 5) {
            onSelectWorkspace(currentWorkspace + 1);
          }
        }}
      >
        <div className="flex items-center gap-1 rounded-[10px] border border-white/[0.10] bg-[#14192D]/35 px-1 py-0.5">
          {VIRTUAL_DESKTOPS.map((ws) => {
            const active = currentWorkspace === ws;
            return (
              <button
                key={ws}
                type="button"
                onClick={() => onSelectWorkspace(ws)}
                aria-label={`Escritorio ${ws}`}
                aria-pressed={active}
                className={`font-mono-tabular relative flex h-[22px] w-6 items-center justify-center rounded-[7px] border text-[11px] transition-all duration-150 ${
                  active
                    ? "border-[#00BFFF]/50 bg-[#26335A]/65 font-semibold text-[#F4F6FF]"
                    : "border-transparent bg-transparent font-medium text-[#8F9BBF] hover:border-[#B84DFF]/25 hover:bg-white/[0.12] hover:text-[#CBD5F0]"
                }`}
              >
                {ws}
                {active && (
                  <span
                    aria-hidden="true"
                    className="absolute bottom-[1.5px] h-[2px] w-2 rounded-full bg-[#00BFFF]"
                  />
                )}
              </button>
            );
          })}
        </div>
      </nav>

      {/* ZONA CENTRAL: Cápsula MINATO con punto lila/cian */}
      <button
        type="button"
        onClick={onToggleControlCenter}
        aria-expanded={controlCenterOpen}
        className={`group relative flex h-7 shrink-0 items-center justify-center gap-1.5 rounded-[14px] border px-4 text-[11px] font-bold tracking-[0.20em] transition-all duration-150 whitespace-nowrap focus-visible:outline-2 focus-visible:outline-[#00BFFF] ${
          controlCenterOpen
            ? "border-[#00BFFF]/60 bg-gradient-to-b from-[#242C52]/80 to-[#191F3E]/70 text-[#F4F6FF]"
            : "border-[#C4B5FD]/25 bg-gradient-to-b from-[#161C34]/70 to-[#11162B]/60 text-[#DCE6FF] hover:border-[#00BFFF]/60 hover:from-[#242C52]/80 hover:to-[#191F3E]/70 hover:text-[#F4F6FF]"
        }`}
      >
        <span
          aria-hidden="true"
          className={`h-1.5 w-1.5 rounded-full transition-colors duration-150 ${
            controlCenterOpen
              ? "bg-[#00BFFF]"
              : "bg-[#B84DFF] group-hover:bg-[#00BFFF]"
          }`}
        />
        <span>MINATO</span>
      </button>

      {/* ZONA DERECHA: Wi-Fi, Volumen, Batería condicional, Fecha y hora */}
      <div className="flex flex-1 items-center justify-end gap-2.5 text-[12px] text-[#DCEBFF] min-w-0">
        <div className="hidden sm:flex items-center gap-2.5">
          <span
            className="flex items-center gap-1.5 whitespace-nowrap"
            title={wifiConnected ? wifiSsid : "Sin red"}
          >
            {wifiConnected ? (
              <Wifi className="h-3.5 w-3.5 text-[#00BFFF]" />
            ) : (
              <WifiOff className="h-3.5 w-3.5 text-[#FB7185]" />
            )}
            <span className="max-w-[120px] truncate text-[#DCEBFF]">
              {wifiConnected ? wifiSsid : "Sin red"}
            </span>
          </span>

          <span className="h-3.5 w-px bg-[#7C82A0]/35" aria-hidden="true" />

          <span className="font-mono-tabular flex items-center gap-1.5 whitespace-nowrap">
            {muted || volume === 0 ? (
              <VolumeX className="h-3.5 w-3.5 text-[#FB7185]" />
            ) : (
              <Volume2 className="h-3.5 w-3.5 text-[#00BFFF]" />
            )}
            <span>{muted ? "Mute" : `${volume}%`}</span>
          </span>

          {batteryPct !== null && (
            <>
              <span className="h-3.5 w-px bg-[#7C82A0]/35" aria-hidden="true" />
              <span
                className={`font-mono-tabular flex items-center gap-1.5 whitespace-nowrap ${
                  batteryCharging ? "text-[#34D399]" : "text-[#DCEBFF]"
                }`}
              >
                {batteryCharging ? (
                  <BatteryCharging className="h-3.5 w-3.5 text-[#34D399]" />
                ) : (
                  <BatteryMedium className="h-3.5 w-3.5 text-[#00BFFF]" />
                )}
                <span>{batteryPct}%</span>
              </span>
            </>
          )}
        </div>

        <span className="hidden sm:block h-3.5 w-px bg-[#7C82A0]/35" aria-hidden="true" />

        <time className="font-mono-tabular whitespace-nowrap text-[12px] font-semibold text-[#F4F6FF]">
          {formattedClock}
        </time>
      </div>
    </header>
  );
}
