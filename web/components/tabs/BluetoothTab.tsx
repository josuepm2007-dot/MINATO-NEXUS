import { useMemo, useState } from "react";
import {
  Bluetooth,
  Check,
  Headphones,
  Keyboard,
  Link2,
  Mouse,
  Pause,
  Play,
  RefreshCw,
  Search,
  Settings,
  Smartphone,
  Wifi,
} from "lucide-react";
import { TAB_BACKGROUNDS } from "../../data/minatoData";
import { BluetoothDevice } from "../../types";

interface BluetoothTabProps {
  powered: boolean;
  discoverable: boolean;
  onTogglePower: () => void;
  onToggleDiscoverable: () => void;
  devices: BluetoothDevice[];
  onToggleConnect: (id: string) => void;
  onToggleTrust: (id: string) => void;
  onSetProfile: (id: string, profile: "a2dp" | "hfp") => void;
  onForgetDevice: (id: string) => void;
}

function DeviceKindIcon({
  category,
  className = "h-4 w-4",
}: {
  category: BluetoothDevice["category"];
  className?: string;
}) {
  if (category === "audio") return <Headphones className={className} />;
  if (category === "input") return <Keyboard className={className} />;
  if (category === "phone") return <Smartphone className={className} />;
  return <Mouse className={className} />;
}

export function BluetoothTab({
  powered,
  discoverable,
  onTogglePower,
  onToggleDiscoverable,
  devices,
  onToggleConnect,
  onToggleTrust,
  onSetProfile,
  onForgetDevice,
}: BluetoothTabProps) {
  const [expandedId, setExpandedId] = useState<string | null>(null);
  const [scanning, setScanning] = useState(false);
  const [searchTerm, setSearchTerm] = useState("");
  const [statusMsg, setStatusMsg] = useState<string | null>(null);

  const pairedDevices = useMemo(
    () =>
      devices
        .filter((d) => d.paired)
        .sort((a, b) => Number(b.connected) - Number(a.connected)),
    [devices]
  );

  const availableDevices = useMemo(() => {
    const q = searchTerm.trim().toLowerCase();
    return devices.filter(
      (d) =>
        !d.paired &&
        (!q || d.name.toLowerCase().includes(q) || d.mac.toLowerCase().includes(q))
    );
  }, [devices, searchTerm]);

  const connectedPaired = pairedDevices.filter((d) => powered && d.connected);
  const primary = connectedPaired[0] ?? null;

  const setBanner = (msg: string) => {
    setStatusMsg(msg);
    window.setTimeout(() => {
      setStatusMsg((cur) => (cur === msg ? null : cur));
    }, 3200);
  };

  const handleScan = () => {
    if (!powered || scanning) return;
    setScanning(true);
    setBanner("Escaneo demo en navegador (QML usa bluetoothctl)");
    window.setTimeout(() => {
      setScanning(false);
      setBanner("Escaneo completado");
    }, 900);
  };

  return (
    <div className="relative h-full overflow-hidden rounded-[16px]">
      <img
        src={TAB_BACKGROUNDS.bluetooth}
        alt=""
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 h-full w-full object-cover opacity-[0.14]"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 bg-gradient-to-b from-[#090C16]/78 via-[#090C16]/88 to-[#090C16]/94"
      />

      <div className="relative z-10 flex h-full flex-col gap-2.5 overflow-y-auto p-1.5 lg:flex-row lg:overflow-hidden">
        {/* LEFT PANEL (274px): Power Ring + Discoverable + Active Primary + Actions */}
        <aside className="flex w-full shrink-0 flex-col justify-between gap-2.5 rounded-[18px] border border-white/[0.11] bg-[#0F1426]/86 p-3.5 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)] lg:w-[274px]">
          {/* Power Ring + Status Header */}
          <div className="flex flex-col items-center gap-1.5">
            <button
              type="button"
              onClick={() => {
                onTogglePower();
                setBanner(powered ? "Bluetooth demo apagado" : "Bluetooth demo encendido");
              }}
              aria-label={powered ? "Apagar Bluetooth" : "Encender Bluetooth"}
              className={`relative flex h-[84px] w-[84px] items-center justify-center rounded-full border transition ${
                powered
                  ? "border-white/25 bg-[#121933]/80"
                  : "border-white/15 bg-[#101424]/70"
              }`}
            >
              {powered && (
                <svg
                  viewBox="0 0 84 84"
                  className="pointer-events-none absolute inset-0 h-full w-full"
                >
                  <defs>
                    <linearGradient id="btRingGrad" x1="0" y1="0" x2="1" y2="1">
                      <stop offset="0%" stopColor="#00BFFF" />
                      <stop offset="100%" stopColor="#B84DFF" />
                    </linearGradient>
                  </defs>
                  <path
                    d="M 19 13 A 37 37 0 1 1 73 61"
                    fill="none"
                    stroke="url(#btRingGrad)"
                    strokeWidth="3.8"
                    strokeLinecap="round"
                  />
                </svg>
              )}
              <Bluetooth
                className={`h-8 w-8 ${powered ? "text-[#00BFFF]" : "text-[#7870A8]"}`}
              />
            </button>

            <div className="text-[20px] font-bold leading-tight text-[#F4F0FF]">Bluetooth</div>

            <div className="flex items-center gap-1.5">
              <span
                className={`h-2 w-2 rounded-full ${
                  powered ? "bg-[#34D399]" : "bg-[#B84DFF]"
                }`}
              />
              <span
                className={`text-[12px] font-bold ${
                  powered ? "text-[#34D399]" : "text-[#C4B5FD]"
                }`}
              >
                {powered
                  ? connectedPaired.length > 0
                    ? `${connectedPaired.length} conectado${connectedPaired.length > 1 ? "s" : ""}`
                    : "Activado"
                  : "Desactivado"}
              </span>
            </div>

            <button
              type="button"
              disabled={!powered}
              onClick={() => {
                onToggleDiscoverable();
                setBanner(
                  discoverable
                    ? "Visibilidad oculta"
                    : "Equipo visible por 2 minutos (demo)"
                );
              }}
              className={`mt-1 h-7 rounded-full border px-4 text-[11px] font-bold transition disabled:opacity-45 ${
                discoverable && powered
                  ? "border-[#00BFFF]/55 bg-[#00BFFF]/15 text-[#00BFFF]"
                  : "border-white/15 bg-[#141A30]/70 text-[#CBD5F0] hover:border-white/30"
              }`}
            >
              {discoverable && powered ? "Equipo visible (2m)" : "Hacer equipo visible"}
            </button>
          </div>

          {/* Active Primary Device Card */}
          <div
            className={`flex h-[68px] items-center gap-2.5 rounded-[14px] border bg-[#11162B]/65 px-3 ${
              primary ? "border-[#00BFFF]/45" : "border-white/[0.12]"
            }`}
          >
            <div
              className={`flex h-[34px] w-[34px] shrink-0 items-center justify-center rounded-[10px] border ${
                primary
                  ? "border-[#00BFFF]/35 bg-[#00BFFF]/15 text-[#00BFFF]"
                  : "border-white/20 bg-[#B84DFF]/15 text-[#C4B5FD]"
              }`}
            >
              <DeviceKindIcon category={primary?.category ?? "audio"} />
            </div>

            <div className="min-w-0 flex-1">
              <div className="text-[10px] text-[#B4AADF]">Principal activo:</div>
              <div className="truncate text-[13px] font-bold text-[#F4F0FF]">
                {primary ? primary.name : "Ninguno"}
              </div>
              <div className={`truncate text-[10px] ${primary ? "text-[#00BFFF]" : "text-[#968EC4]"}`}>
                {primary ? "Conectado · Multipunto" : "Multipunto listo"}
              </div>
            </div>

            {primary && primary.battery !== undefined && (
              <div className="flex shrink-0 flex-col items-center gap-0.5">
                <div className="h-[13px] w-[30px] rounded-[3px] border border-[#34D399] p-[2px]">
                  <div
                    className="h-full rounded-[1px] bg-[#34D399]"
                    style={{ width: `${Math.max(8, primary.battery)}%` }}
                  />
                </div>
                <span className="text-[10px] font-bold text-[#F4F0FF]">
                  {primary.battery}%
                </span>
              </div>
            )}
          </div>

          {/* Primary Action + Scan Buttons */}
          <div className="flex flex-col gap-1.5">
            <button
              type="button"
              onClick={() => {
                if (primary) {
                  onToggleConnect(primary.id);
                  setBanner(`Desconectado de ${primary.name}`);
                } else {
                  onTogglePower();
                }
              }}
              className="h-9 rounded-[11px] border border-white/25 bg-gradient-to-r from-[#7D3CFF] to-[#9C4DFF] text-[12px] font-bold text-white transition hover:brightness-110"
            >
              {primary
                ? `Desconectar ${primary.name.split(" ")[0]}`
                : powered
                  ? "Apagar Bluetooth"
                  : "Encender Bluetooth"}
            </button>

            <button
              type="button"
              disabled={!powered}
              onClick={handleScan}
              className="h-9 rounded-[11px] border border-white/15 bg-[#13182E]/70 text-[12px] font-bold text-[#F4F6FF] transition enabled:hover:border-white/30 disabled:opacity-45"
            >
              {scanning ? "Buscando…" : "Buscar dispositivos"}
            </button>

            <div className="h-4 truncate text-center text-[10px] text-[#00BFFF]">
              {statusMsg ?? "Modo demo · QML usa bluetoothctl y pactl"}
            </div>
          </div>
        </aside>

        {/* RIGHT COLUMN: Dispositivos emparejados + Disponibles */}
        <div className="flex min-w-0 flex-1 flex-col gap-2.5">
          {/* Top Card: Dispositivos emparejados */}
          <section className="flex min-h-0 flex-1 flex-col gap-2 rounded-[18px] border border-white/[0.11] bg-[#0F1426]/86 p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center gap-2">
              <Link2 className="h-4 w-4 text-[#00BFFF]" />
              <span className="text-[13px] font-bold text-[#F4F0FF]">
                Dispositivos emparejados
              </span>
              <span className="rounded-[6px] border border-[#00BFFF]/35 bg-white/10 px-1.5 py-0.5 text-[10px] font-bold text-[#00BFFF]">
                {connectedPaired.length}/{pairedDevices.length}
              </span>
              <div className="flex-1" />
              <button
                type="button"
                onClick={() =>
                  setBanner("Ajustes de KDE Bluetooth disponibles solo en sesión Plasma 6")
                }
                className="rounded-[7px] px-2 py-1 text-[11px] font-bold text-[#00BFFF] hover:bg-[#00BFFF]/15"
              >
                Gestionar ›
              </button>
            </div>

            {pairedDevices.length === 0 ? (
              <div className="flex flex-1 items-center justify-center text-[12px] text-[#B4AADF]">
                No hay dispositivos emparejados
              </div>
            ) : (
              <div className="flex flex-1 flex-col gap-1.5 overflow-y-auto pr-0.5">
                {pairedDevices.map((dev) => {
                  const isConn = powered && dev.connected;
                  const expanded = expandedId === dev.id;
                  return (
                    <div
                      key={dev.id}
                      className={`rounded-[13px] border p-2 transition ${
                        isConn
                          ? "border-[#00BFFF]/45 bg-[#00BFFF]/14"
                          : "border-white/[0.10] bg-[#11162B]/65"
                      }`}
                    >
                      <div className="flex items-center gap-2">
                        <DeviceKindIcon
                          category={dev.category}
                          className={`h-5 w-5 shrink-0 ${
                            isConn ? "text-[#00BFFF]" : "text-[#D8CFFF]"
                          }`}
                        />
                        <span
                          className={`h-[7px] w-[7px] shrink-0 rounded-full ${
                            isConn ? "bg-[#34D399]" : "bg-[#B84DFF]"
                          }`}
                        />

                        <div className="min-w-0 flex-1">
                          <div className="flex items-center gap-1.5">
                            <span className="truncate text-[12px] font-bold text-[#F4F0FF]">
                              {dev.name}
                            </span>
                            {dev.trusted && (
                              <span
                                title="Dispositivo confiable"
                                className="flex h-4 w-4 shrink-0 items-center justify-center rounded-[5px] border border-[#34D399]/55 bg-[#34D399]/16 text-[#34D399]"
                              >
                                <Check className="h-2.5 w-2.5 stroke-[2.7]" />
                              </span>
                            )}
                          </div>
                          <div
                            className={`truncate text-[10px] ${
                              isConn ? "text-[#8EF6FF]" : "text-[#B4AADF]"
                            }`}
                          >
                            {isConn ? "Conectado" : "Emparejado"}
                            {dev.battery !== undefined ? ` · ${dev.battery}%` : ""}
                            {dev.trusted ? " · Confiable" : ""}
                          </div>
                        </div>

                        <button
                          type="button"
                          disabled={!powered}
                          onClick={() => {
                            onToggleConnect(dev.id);
                            setBanner(isConn ? `Desconectando ${dev.name}…` : `Conectando ${dev.name}…`);
                          }}
                          title={isConn ? "Desconectar" : "Conectar"}
                          className={`flex h-[30px] w-[30px] shrink-0 items-center justify-center rounded-full border transition disabled:opacity-45 ${
                            isConn
                              ? "border-[#00BFFF]/60 bg-[#00BFFF]/20 text-[#00BFFF]"
                              : "border-white/15 bg-[#141A30]/70 text-[#E6DFFF]"
                          }`}
                        >
                          {isConn ? (
                            <Pause className="h-3.5 w-3.5 fill-current" />
                          ) : (
                            <Play className="ml-0.5 h-3.5 w-3.5 fill-current" />
                          )}
                        </button>

                        <button
                          type="button"
                          onClick={() => setExpandedId(expanded ? null : dev.id)}
                          title="Opciones del dispositivo"
                          className={`flex h-[30px] w-[30px] shrink-0 items-center justify-center rounded-full border transition ${
                            expanded
                              ? "border-[#00BFFF]/60 bg-[#00BFFF]/20 text-[#00BFFF]"
                              : "border-white/15 bg-[#141A30]/70 text-[#CBD5F0]"
                          }`}
                        >
                          <Settings className="h-3.5 w-3.5" />
                        </button>
                      </div>

                      {expanded && (
                        <div className="mt-2 flex flex-wrap items-center gap-1.5 border-t border-white/10 pt-2">
                          <span className="mr-auto font-mono text-[10px] text-[#968EC4]">
                            {dev.mac}
                          </span>
                          <button
                            type="button"
                            onClick={() => {
                              onSetProfile(dev.id, "a2dp");
                              setBanner("Perfil A2DP HD aplicado (demo)");
                            }}
                            className={`h-6 rounded-[7px] border px-2 text-[10px] font-bold ${
                              dev.profile === "a2dp"
                                ? "border-[#00BFFF] bg-[#00BFFF]/15 text-[#00BFFF]"
                                : "border-white/15 bg-[#090B14] text-[#98A4C8]"
                            }`}
                          >
                            A2DP HD
                          </button>
                          <button
                            type="button"
                            onClick={() => {
                              onSetProfile(dev.id, "hfp");
                              setBanner("Perfil HFP Mic aplicado (demo)");
                            }}
                            className={`h-6 rounded-[7px] border px-2 text-[10px] font-bold ${
                              dev.profile === "hfp"
                                ? "border-[#B84DFF] bg-[#B84DFF]/20 text-white"
                                : "border-white/15 bg-[#090B14] text-[#98A4C8]"
                            }`}
                          >
                            HFP Mic
                          </button>
                          <button
                            type="button"
                            onClick={() => onToggleTrust(dev.id)}
                            className="h-6 rounded-[7px] border border-[#34D399] bg-[#090B14] px-2 text-[10px] font-bold text-[#34D399]"
                          >
                            {dev.trusted ? "Confiable" : "Confiar"}
                          </button>
                          <button
                            type="button"
                            onClick={() => {
                              onForgetDevice(dev.id);
                              setExpandedId(null);
                              setBanner(`Dispositivo olvidado: ${dev.name}`);
                            }}
                            className="h-6 rounded-[7px] border border-[#FB7185] bg-[#FB7185]/20 px-2 text-[10px] font-bold text-[#FDA4AF]"
                          >
                            Olvidar
                          </button>
                        </div>
                      )}
                    </div>
                  );
                })}
              </div>
            )}
          </section>

          {/* Bottom Card: Disponibles */}
          <section className="flex h-[176px] shrink-0 flex-col gap-2 rounded-[18px] border border-white/[0.11] bg-[#0F1426]/86 p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center gap-2">
              <Wifi className="h-3.5 w-3.5 text-[#00BFFF]" />
              <span className="text-[13px] font-bold text-[#F4F0FF]">Disponibles</span>

              <div className="relative flex-1">
                <Search className="pointer-events-none absolute left-2 top-1.5 h-3 w-3 text-[#8F88B8]" />
                <input
                  type="text"
                  value={searchTerm}
                  onChange={(e) => setSearchTerm(e.target.value)}
                  placeholder="Filtrar…"
                  className="h-6 w-full rounded-[7px] border border-white/15 bg-[#090B14]/88 pl-6 pr-2 text-[11px] text-white placeholder-[#8F88B8] outline-none focus:border-[#00BFFF]"
                />
              </div>

              <button
                type="button"
                disabled={!powered}
                onClick={handleScan}
                className="flex h-6 items-center gap-1 rounded-[7px] border border-[#00BFFF]/55 bg-[#141A30]/75 px-2.5 text-[10px] font-bold text-[#00BFFF] transition enabled:hover:bg-[#00BFFF]/15 disabled:opacity-45"
              >
                <RefreshCw className={`h-3 w-3 ${scanning ? "animate-spin" : ""}`} />
                <span>{scanning ? "Buscando…" : "Actualizar"}</span>
              </button>
            </div>

            {!powered ? (
              <div className="flex flex-1 items-center justify-center text-[12px] text-[#B4AADF]">
                Activa el Bluetooth para buscar
              </div>
            ) : availableDevices.length === 0 ? (
              <div className="flex flex-1 items-center justify-center text-[12px] text-[#B4AADF]">
                {scanning
                  ? "Buscando dispositivos cercanos…"
                  : "Sin dispositivos disponibles · Pulsa Actualizar"}
              </div>
            ) : (
              <div className="flex flex-1 flex-col gap-1.5 overflow-y-auto pr-0.5">
                {availableDevices.map((dev) => (
                  <div
                    key={dev.id}
                    className="flex h-[42px] shrink-0 items-center gap-2 rounded-[12px] border border-white/[0.10] bg-[#11162B]/65 px-2.5"
                  >
                    <DeviceKindIcon
                      category={dev.category}
                      className="h-4 w-4 shrink-0 text-[#CBD5F0]"
                    />
                    <div className="min-w-0 flex-1">
                      <div className="truncate text-[12px] font-bold text-[#F4F6FF]">
                        {dev.name}
                      </div>
                      <div className="truncate font-mono text-[10px] text-[#8F9BBF]">
                        {dev.rssi !== undefined ? `${dev.rssi} dBm · ` : ""}
                        {dev.mac}
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => {
                        onToggleConnect(dev.id);
                        setBanner(`Emparejando y conectando ${dev.name}…`);
                      }}
                      className="h-[27px] rounded-[9px] border border-white/25 bg-gradient-to-r from-[#7D3CFF] to-[#9C4DFF] px-3 text-[11px] font-bold text-white transition hover:brightness-110"
                    >
                      Conectar
                    </button>
                  </div>
                ))}
              </div>
            )}
          </section>
        </div>
      </div>
    </div>
  );
}
