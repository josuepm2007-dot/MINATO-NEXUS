import { useEffect, useState } from "react";
import {
  Activity,
  AppWindow,
  Archive,
  BatteryCharging,
  BatteryMedium,
  Bell,
  BellOff,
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
  Search,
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
  autoHide?: boolean;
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
  notificationsEnabled: boolean;
  unreadNotifications: number;
  dndOn: boolean;
  onOpenNotifications: () => void;
  onOpenLauncher: () => void;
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
  autoHide = false,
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
  notificationsEnabled,
  unreadNotifications,
  dndOn,
  onOpenNotifications,
  onOpenLauncher,
}: TopBarProps) {
  const [clock, setClock] = useState(() => new Date());
  const [barHovered, setBarHovered] = useState(false);
  const barHidden = autoHide && !barHovered && !controlCenterOpen;

  useEffect(() => {
    const id = window.setInterval(() => setClock(new Date()), 1000);
    return () => window.clearInterval(id);
  }, []);

  const days = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"];
  const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
  const pad2 = (n: number) => (n < 10 ? `0${n}` : `${n}`);
  const formattedDate = `${days[clock.getDay()]}, ${clock.getDate()} ${months[clock.getMonth()]}`;
  const formattedTime = `${pad2(clock.getHours())}:${pad2(clock.getMinutes())}`;

  return (
    <>
      {/* Zona sensible del borde superior para revelar la barra */}
      {autoHide && (
        <div
          aria-hidden="true"
          className="fixed inset-x-0 top-0 z-40 h-1.5"
          onMouseEnter={() => setBarHovered(true)}
        />
      )}
    <header
      onMouseEnter={() => setBarHovered(true)}
      onMouseLeave={() => setBarHovered(false)}
      className={`relative z-40 mx-4 mt-2 flex h-[42px] items-center justify-between gap-4 overflow-hidden rounded-[var(--radius-md)] border border-[#2E9BFF]/40 bg-[#090B14]/97 px-4 backdrop-blur-xl neon-glow-soft glass-text transition-transform duration-200 ${barHidden ? "-translate-y-[54px]" : "translate-y-0"}`}
    >
      {/* Reflejo especular superior discreto */}
      <span
        aria-hidden="true"
        className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.19]"
      />
      {/* Resplandor ambiental sutil en acento */}
      <span
        aria-hidden="true"
        className="pointer-events-none absolute left-1/2 top-[1px] h-px w-[min(340px,42%)] -translate-x-1/2 bg-gradient-to-r from-[#9333EA]/0 via-[#BF6BFF]/40 to-[#BF6BFF]/0"
      />

      {/* ZONA IZQUIERDA: 5 escritorios virtuales */}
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
        <div className="flex items-center gap-1 rounded-[var(--radius-sm)] border border-[#2E9BFF]/32 bg-[#161C30]/28 px-1 py-0.5">
          {VIRTUAL_DESKTOPS.map((ws) => {
            const active = currentWorkspace === ws;
            return (
              <button
                key={ws}
                type="button"
                onClick={() => onSelectWorkspace(ws)}
                aria-label={`Escritorio ${ws}`}
                aria-pressed={active}
                className={`font-mono-tabular relative flex h-6 w-7 items-center justify-center rounded-[7px] border text-[12px] transition-all duration-150 ${
                  active
                    ? "border-[#BF6BFF]/50 bg-[#161C30]/34 font-semibold text-[#F4F7FB]"
                    : "border-transparent bg-transparent font-medium text-[#9AA7BE] hover:border-[#9333EA]/25 hover:bg-white/[0.12] hover:text-[#C3CCDC]"
                }`}
              >
                {ws}
                {active && (
                  <span
                    aria-hidden="true"
                    className="absolute bottom-[1.5px] h-[2px] w-2 rounded-full bg-[#BF6BFF]"
                  />
                )}
              </button>
            );
          })}
        </div>
      </nav>

      {/* ZONA CENTRAL: cápsula MINATO con punto de acento */}
      <button
        type="button"
        onClick={onToggleControlCenter}
        aria-expanded={controlCenterOpen}
        className={`group relative flex h-8 shrink-0 items-center justify-center gap-2 rounded-[var(--radius-md)] border px-4 text-[12px] font-bold tracking-[0.18em] transition-all duration-150 whitespace-nowrap focus-visible:outline-2 focus-visible:outline-[#BF6BFF] ${
          controlCenterOpen
            ? "border-[#BF6BFF]/60 bg-gradient-to-b from-[#161C30]/42 to-[#161C30]/35 text-[#F4F7FB]"
            : "border-[#C3CCDC]/25 bg-gradient-to-b from-[#161C30]/35 to-[#161C30]/32 text-[#C3CCDC] hover:border-[#BF6BFF]/60 hover:from-[#161C30]/42 hover:to-[#161C30]/35 hover:text-[#F4F7FB]"
        }`}
      >
        <span
          aria-hidden="true"
          className={`h-1.5 w-1.5 rounded-full transition-colors duration-150 ${
            controlCenterOpen
              ? "bg-[#BF6BFF]"
              : "bg-[#9333EA] group-hover:bg-[#BF6BFF]"
          }`}
        />
        <span>MINATO</span>
      </button>

      {/* ZONA DERECHA: Wi-Fi, Volumen, Batería condicional, Fecha y hora */}
      <div className="flex flex-1 items-center justify-end gap-3 text-[13px] text-[#C3CCDC] min-w-0">
        <div className="hidden sm:flex items-center gap-2.5">
          <span
            className="flex items-center gap-1.5 whitespace-nowrap"
            title={wifiConnected ? wifiSsid : "Sin red"}
          >
            {wifiConnected ? (
              <Wifi className="h-4 w-4 text-[#2E9BFF]" />
            ) : (
              <WifiOff className="h-4 w-4 text-[#FF4D7E]" />
            )}
            <span className="max-w-[160px] truncate text-[#C3CCDC]">
              {wifiConnected ? wifiSsid : "Sin red"}
            </span>
          </span>

          <span className="h-3.5 w-px bg-[#9AA7BE]/35" aria-hidden="true" />

          <span className="font-mono-tabular flex items-center gap-1.5 whitespace-nowrap">
            {muted || volume === 0 ? (
              <VolumeX className="h-4 w-4 text-[#FF4D7E]" />
            ) : (
              <Volume2 className="h-4 w-4 text-[#2E9BFF]" />
            )}
            <span className={muted ? "text-[#FF4D7E]" : "text-[#00E5FF]"}>{muted ? "Mute" : `${volume}%`}</span>
          </span>

          {batteryPct !== null && (
            <>
              <span className="h-3.5 w-px bg-[#9AA7BE]/35" aria-hidden="true" />
              <span
                className={`font-mono-tabular flex items-center gap-1.5 whitespace-nowrap ${
                  batteryCharging ? "text-[#2EE6A8]" : "text-[#C3CCDC]"
                }`}
              >
                {batteryCharging ? (
                  <BatteryCharging className="h-4 w-4 text-[#2EE6A8]" />
                ) : (
                  <BatteryMedium className="h-4 w-4 text-[#2E9BFF]" />
                )}
                <span>{batteryPct}%</span>
              </span>
            </>
          )}
        </div>

        <span className="hidden sm:block h-3.5 w-px bg-[#9AA7BE]/35" aria-hidden="true" />

        <button
          type="button"
          onClick={onOpenLauncher}
          aria-label="Buscar aplicaciones (Ctrl+Espacio)"
          title="Buscar aplicaciones (Ctrl+Espacio)"
          className="flex h-7 w-7 shrink-0 items-center justify-center rounded-[8px] border border-white/12 bg-[#161C30]/40 text-[#C3CCDC] transition hover:border-[#00E5FF]/60 hover:text-[#00E5FF]"
        >
          <Search className="h-4 w-4" />
        </button>

        <button
          type="button"
          onClick={onOpenNotifications}
          aria-label={
            notificationsEnabled
              ? `Notificaciones${unreadNotifications > 0 ? `, ${unreadNotifications} sin leer` : ""}`
              : "Notificaciones desactivadas"
          }
          title={
            notificationsEnabled
              ? dndOn
                ? "Notificaciones (No molestar activo)"
                : "Notificaciones"
              : "Notificaciones desactivadas (actívalas en Ajustes)"
          }
          className={`relative flex h-7 w-7 shrink-0 items-center justify-center rounded-[8px] border bg-[#161C30]/40 transition ${
            notificationsEnabled
              ? "border-white/12 text-[#C3CCDC] hover:border-[#BF6BFF]/60 hover:text-[#BF6BFF]"
              : "border-white/8 text-[#9AA7BE] hover:border-[#BF6BFF]/40 hover:text-[#C3CCDC]"
          }`}
        >
          {notificationsEnabled && !dndOn ? (
            <Bell className="h-4 w-4" />
          ) : (
            <BellOff className="h-4 w-4" />
          )}
          {unreadNotifications > 0 && (
            <span className="font-mono-tabular absolute -right-1 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-[#FF4D7E] px-0.5 text-[10px] font-bold leading-none text-white">
              {unreadNotifications > 9 ? "9+" : unreadNotifications}
            </span>
          )}
        </button>

        <time className="font-mono-tabular whitespace-nowrap text-[13px] font-semibold text-[#F4F7FB]">
          {formattedDate} · <span className="neon-text-electric">{formattedTime}</span>
        </time>
      </div>
    </header>
    </>
  );
}
