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
    setBanner("Buscando dispositivos cercanos…");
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
        className="pointer-events-none absolute inset-0 h-full w-full object-cover module-bg-img"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 module-bg-veil"
      />

      <div className="relative z-10 flex h-full flex-col gap-2.5 overflow-y-auto p-1.5 lg:flex-row lg:overflow-hidden">
        {/* LEFT PANEL (274px): Power Ring + Discoverable + Active Primary + Actions */}
        <aside className="flex w-full shrink-0 flex-col justify-between gap-2.5 rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl p-3.5 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)] lg:w-[274px]">
          {/* Power Ring + Status Header */}
          <div className="flex flex-col items-center gap-1.5">
            <button
              type="button"
              onClick={() => {
                onTogglePower();
                setBanner(powered ? "Bluetooth apagado" : "Bluetooth encendido");
              }}
              aria-label={powered ? "Apagar Bluetooth" : "Encender Bluetooth"}
              className={`relative mx-auto flex h-[84px] w-[84px] shrink-0 items-center justify-center rounded-full border transition ${
                powered
                  ? "border-white/25 bg-[#161C30]/42"
                  : "border-white/15 bg-[#0F1424]/58"
              }`}
            >
              {powered && (
                <svg
                  viewBox="0 0 84 84"
                  className="pointer-events-none absolute inset-0 h-full w-full"
                >
                  <defs>
                    <linearGradient id="btRingGrad" x1="0" y1="0" x2="1" y2="1">
                      <stop offset="0%" stopColor="#BF6BFF" />
                      <stop offset="100%" stopColor="#00E5FF" />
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
                className={`h-8 w-8 ${powered ? "text-[#2E9BFF]" : "text-[#9AA7BE]"}`}
              />
            </button>

            <div className="text-[18px] font-bold leading-tight text-[#F4F7FB]">Bluetooth</div>

            <div className="flex items-center gap-1.5">
              <span
                className={`h-2 w-2 rounded-full ${
                  powered ? "bg-[#2EE6A8]" : "bg-[#9333EA]"
                }`}
              />
              <span
                className={`text-[12px] font-bold ${
                  powered ? "text-[#2EE6A8]" : "text-[#C3CCDC]"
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
                    : "Equipo visible por 2 minutos"
                );
              }}
              className={`mt-1 h-7 rounded-full border px-4 text-[11px] font-bold transition disabled:opacity-45 ${
                discoverable && powered
                  ? "border-[#BF6BFF]/55 bg-[#BF6BFF]/15 text-[#BF6BFF]"
                  : "border-white/15 bg-[#161C30]/35 text-[#C3CCDC] hover:border-white/30"
              }`}
            >
              {discoverable && powered ? "Equipo visible (2m)" : "Hacer equipo visible"}
            </button>
          </div>

          {/* Active Primary Device Card */}
          <div
            className={`flex h-[68px] items-center gap-2.5 rounded-[16px] border bg-[#161C30]/34 px-3 ${
              primary ? "border-[#BF6BFF]/45" : "border-[#2E9BFF]/38"
            }`}
          >
            <div
              className={`flex h-[34px] w-[34px] shrink-0 items-center justify-center rounded-[10px] border ${
                primary
                  ? "border-[#2E9BFF]/45 bg-[#BF6BFF]/15 text-[#BF6BFF]"
                  : "border-white/20 bg-[#9333EA]/15 text-[#C3CCDC]"
              }`}
            >
              <DeviceKindIcon category={primary?.category ?? "audio"} />
            </div>

            <div className="min-w-0 flex-1">
              <div className="text-[11px] text-[#C3CCDC]">Principal activo:</div>
              <div className="truncate text-[13px] font-bold text-[#F4F7FB]">
                {primary ? primary.name : "Ninguno"}
              </div>
              <div className={`truncate text-[11px] ${primary ? "text-[#00E5FF]" : "text-[#9AA7BE]"}`}>
                {primary ? "Conectado · Multipunto" : "Multipunto listo"}
              </div>
            </div>

            {primary && primary.battery !== undefined && (
              <div className="flex shrink-0 flex-col items-center gap-0.5">
                <div className="h-[13px] w-[30px] rounded-[3px] border border-[#2EE6A8] p-[2px]">
                  <div
                    className="h-full rounded-[1px] bg-[#2EE6A8]"
                    style={{ width: `${Math.max(8, primary.battery)}%` }}
                  />
                </div>
                <span className="font-mono-tabular text-[11px] font-bold text-[#00E5FF]">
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
              className="h-9 rounded-[10px] border border-white/25 bg-gradient-to-r from-[#9333EA] to-[#00E5FF] text-[12px] font-bold text-white transition hover:brightness-110"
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
              className="h-9 rounded-[10px] border border-white/15 bg-[#161C30]/35 text-[12px] font-bold text-[#F4F7FB] transition enabled:hover:border-white/30 disabled:opacity-45"
            >
              {scanning ? "Buscando…" : "Buscar dispositivos"}
            </button>

            <div className="h-4 truncate text-center text-[11px] text-[#2E9BFF]">
              {statusMsg ?? (powered ? "Listo para emparejar" : "Bluetooth apagado")}
            </div>
          </div>
        </aside>

        {/* RIGHT COLUMN: Dispositivos emparejados + Disponibles */}
        <div className="flex min-w-0 flex-1 flex-col gap-2.5">
          {/* Top Card: Dispositivos emparejados */}
          <section className="flex min-h-0 flex-1 flex-col gap-2 rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center gap-2">
              <Link2 className="h-4 w-4 text-[#2E9BFF]" />
              <span className="text-[13px] font-bold text-[#F4F7FB]">
                Dispositivos emparejados
              </span>
              <span className="rounded-[6px] border border-[#2E9BFF]/45 bg-white/10 px-1.5 py-0.5 text-[11px] font-bold text-[#BF6BFF]">
                {connectedPaired.length}/{pairedDevices.length}
              </span>
              <div className="flex-1" />
              <button
                type="button"
                onClick={() =>
                  setBanner("Gestiona emparejados y disponibles desde esta pestaña")
                }
                className="rounded-[7px] px-2 py-1 text-[11px] font-bold text-[#2E9BFF] hover:bg-[#2E9BFF]/15"
              >
                Gestionar ›
              </button>
            </div>

            {pairedDevices.length === 0 ? (
              <div className="flex flex-1 flex-col items-center justify-center gap-2 px-4 text-center">
                <Bluetooth className="h-7 w-7 text-[#9AA7BE]" aria-hidden="true" />
                <p className="text-[13px] font-semibold text-[#C3CCDC]">
                  Sin dispositivos emparejados
                </p>
                <p className="text-[12px] text-[#9AA7BE]">
                  Empareja un dispositivo desde la lista de disponibles.
                </p>
              </div>
            ) : (
              <div className="flex flex-1 flex-col gap-1.5 overflow-y-auto pr-0.5">
                {pairedDevices.map((dev) => {
                  const isConn = powered && dev.connected;
                  const expanded = expandedId === dev.id;
                  return (
                    <div
                      key={dev.id}
                      className={`rounded-[16px] border p-2 transition ${
                        isConn
                          ? "border-[#BF6BFF]/45 bg-[#BF6BFF]/14"
                          : "border-[#2E9BFF]/32 bg-[#161C30]/34"
                      }`}
                    >
                      <div className="flex items-center gap-2">
                        <DeviceKindIcon
                          category={dev.category}
                          className={`h-5 w-5 shrink-0 ${
                            isConn ? "text-[#BF6BFF]" : "text-[#C3CCDC]"
                          }`}
                        />
                        <span
                          className={`h-[7px] w-[7px] shrink-0 rounded-full ${
                            isConn ? "bg-[#2EE6A8]" : "bg-[#9333EA]"
                          }`}
                        />

                        <div className="min-w-0 flex-1">
                          <div className="flex items-center gap-1.5">
                            <span className="truncate text-[12px] font-bold text-[#F4F7FB]">
                              {dev.name}
                            </span>
                            {dev.trusted && (
                              <span
                                title="Dispositivo confiable"
                                className="flex h-4 w-4 shrink-0 items-center justify-center rounded-[5px] border border-[#2EE6A8]/55 bg-[#2EE6A8]/16 text-[#2EE6A8]"
                              >
                                <Check className="h-2.5 w-2.5 stroke-[2.7]" />
                              </span>
                            )}
                          </div>
                          <div
                            className={`truncate text-[11px] ${
                              isConn ? "text-[#00E5FF]" : "text-[#C3CCDC]"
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
                              ? "border-[#BF6BFF]/60 bg-[#BF6BFF]/20 text-[#BF6BFF]"
                              : "border-white/15 bg-[#161C30]/35 text-[#C3CCDC]"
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
                              ? "border-[#BF6BFF]/60 bg-[#BF6BFF]/20 text-[#BF6BFF]"
                              : "border-white/15 bg-[#161C30]/35 text-[#C3CCDC]"
                          }`}
                        >
                          <Settings className="h-3.5 w-3.5" />
                        </button>
                      </div>

                      {expanded && (
                        <div className="mt-2 flex flex-wrap items-center gap-1.5 border-t border-white/10 pt-2">
                          <span className="mr-auto font-mono text-[11px] text-[#9AA7BE]">
                            {dev.mac}
                          </span>
                          <button
                            type="button"
                            onClick={() => {
                              onSetProfile(dev.id, "a2dp");
                              setBanner("Perfil A2DP HD aplicado");
                            }}
                            className={`h-6 rounded-[7px] border px-2 text-[11px] font-bold ${
                              dev.profile === "a2dp"
                                ? "border-[#BF6BFF] bg-[#BF6BFF]/15 text-[#BF6BFF]"
                                : "border-white/15 bg-[#090B14] text-[#9AA7BE]"
                            }`}
                          >
                            A2DP HD
                          </button>
                          <button
                            type="button"
                            onClick={() => {
                              onSetProfile(dev.id, "hfp");
                              setBanner("Perfil HFP Mic aplicado");
                            }}
                            className={`h-6 rounded-[7px] border px-2 text-[11px] font-bold ${
                              dev.profile === "hfp"
                                ? "border-[#9333EA] bg-[#9333EA]/20 text-white"
                                : "border-white/15 bg-[#090B14] text-[#9AA7BE]"
                            }`}
                          >
                            HFP Mic
                          </button>
                          <button
                            type="button"
                            onClick={() => onToggleTrust(dev.id)}
                            className="h-6 rounded-[7px] border border-[#2EE6A8] bg-[#090B14] px-2 text-[11px] font-bold text-[#2EE6A8]"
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
                            className="h-6 rounded-[7px] border border-[#FF4D7E] bg-[#FF4D7E]/20 px-2 text-[11px] font-bold text-[#FDA4AF]"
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
          <section className="flex h-[176px] shrink-0 flex-col gap-2 rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl p-3 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center gap-2">
              <Wifi className="h-3.5 w-3.5 text-[#2E9BFF]" />
              <span className="text-[13px] font-bold text-[#F4F7FB]">Disponibles</span>

              <div className="relative flex-1">
                <Search className="pointer-events-none absolute left-2 top-1.5 h-3 w-3 text-[#9AA7BE]" />
                <input
                  type="text"
                  value={searchTerm}
                  onChange={(e) => setSearchTerm(e.target.value)}
                  placeholder="Filtrar…"
                  className="h-6 w-full rounded-[7px] border border-white/15 bg-[#090B14]/43 pl-6 pr-2 text-[11px] text-white placeholder-[#9AA7BE] outline-none focus:border-[#BF6BFF]"
                />
              </div>

              <button
                type="button"
                disabled={!powered}
                onClick={handleScan}
                className="flex h-6 items-center gap-1 rounded-[7px] border border-[#2E9BFF]/55 bg-[#161C30]/38 px-2.5 text-[11px] font-bold text-[#2E9BFF] transition enabled:hover:bg-[#2E9BFF]/15 disabled:opacity-45"
              >
                <RefreshCw className={`h-3 w-3 ${scanning ? "animate-spin" : ""}`} />
                <span>{scanning ? "Buscando…" : "Actualizar"}</span>
              </button>
            </div>

            {!powered ? (
              <div className="flex flex-1 flex-col items-center justify-center gap-2 px-4 text-center">
                <Bluetooth className="h-7 w-7 text-[#9AA7BE]" aria-hidden="true" />
                <p className="text-[13px] font-semibold text-[#C3CCDC]">Bluetooth apagado</p>
                <button
                  type="button"
                  onClick={onTogglePower}
                  className="mt-1 h-8 rounded-[var(--radius-sm)] border border-[#BF6BFF]/45 bg-[#BF6BFF]/15 px-3.5 text-[12px] font-bold text-[#BF6BFF] transition-colors hover:bg-[#BF6BFF]/25"
                >
                  Encender Bluetooth
                </button>
              </div>
            ) : availableDevices.length === 0 ? (
              <div className="flex flex-1 flex-col items-center justify-center gap-2 px-4 text-center">
                <Bluetooth className="h-7 w-7 text-[#9AA7BE]" aria-hidden="true" />
                <p className="text-[13px] font-semibold text-[#C3CCDC]">
                  {scanning ? "Buscando dispositivos cercanos…" : "Sin dispositivos disponibles"}
                </p>
                {!scanning && (
                  <>
                    <p className="text-[12px] text-[#9AA7BE]">
                      Acerca el dispositivo y vuelve a buscar.
                    </p>
                    <button
                      type="button"
                      onClick={handleScan}
                      className="mt-1 flex h-8 items-center gap-1.5 rounded-[var(--radius-sm)] border border-[#BF6BFF]/45 bg-[#BF6BFF]/15 px-3.5 text-[12px] font-bold text-[#BF6BFF] transition-colors hover:bg-[#BF6BFF]/25"
                    >
                      <RefreshCw className="h-3.5 w-3.5" />
                      Buscar de nuevo
                    </button>
                  </>
                )}
              </div>
            ) : (
              <div className="flex flex-1 flex-col gap-1.5 overflow-y-auto pr-0.5">
                {availableDevices.map((dev) => (
                  <div
                    key={dev.id}
                    className="flex h-[42px] shrink-0 items-center gap-2 rounded-[10px] border border-[#2E9BFF]/32 bg-[#161C30]/34 px-2.5"
                  >
                    <DeviceKindIcon
                      category={dev.category}
                      className="h-4 w-4 shrink-0 text-[#C3CCDC]"
                    />
                    <div className="min-w-0 flex-1">
                      <div className="truncate text-[12px] font-bold text-[#F4F7FB]">
                        {dev.name}
                      </div>
                      <div className="truncate font-mono text-[11px] text-[#9AA7BE]">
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
                      className="h-[27px] rounded-[10px] border border-white/25 bg-gradient-to-r from-[#9333EA] to-[#00E5FF] px-3 text-[11px] font-bold text-white transition hover:brightness-110"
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
