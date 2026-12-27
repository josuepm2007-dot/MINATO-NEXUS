import { useMemo, useState } from "react";
import {
  Check,
  Copy,
  Eye,
  EyeOff,
  KeyRound,
  Lock,
  Plane,
  Plus,
  Radio,
  RefreshCw,
  Settings2,
  Trash2,
  Wifi,
  WifiOff,
  X,
} from "lucide-react";
import { TAB_BACKGROUNDS, makeQrMatrix } from "../../data/minatoData";
import { WifiNetwork } from "../../types";

interface WifiTabProps {
  radioOn: boolean;
  airplaneOn: boolean;
  autoConnectOn: boolean;
  onToggleRadio: () => void;
  onToggleAirplane: () => void;
  onToggleAutoConnect: () => void;
  networks: WifiNetwork[];
  connectedSsid: string | null;
  onConnect: (ssid: string, password?: string, hidden?: boolean) => string | null;
  onDisconnect: () => void;
  onForgetNetwork: (ssid: string) => void;
  onSetDnsPreset: (ssid: string, preset: "auto" | "cloudflare" | "google") => void;
  hotspotActive: boolean;
  hotspotPassword: string;
  onToggleHotspot: () => void;
}

export function WifiTab({
  radioOn,
  airplaneOn,
  autoConnectOn,
  onToggleRadio,
  onToggleAirplane,
  onToggleAutoConnect,
  networks,
  connectedSsid,
  onConnect,
  onDisconnect,
  onForgetNetwork,
  onSetDnsPreset,
  hotspotActive,
  hotspotPassword,
  onToggleHotspot,
}: WifiTabProps) {
  const [viewMode, setViewMode] = useState<"networks" | "vault">("networks");
  const [filterMode, setFilterMode] = useState<"all" | "5g" | "24g" | "saved">("all");
  const [scanning, setScanning] = useState(false);
  const [banner, setBanner] = useState<{ text: string; kind: "info" | "ok" | "err" } | null>(null);

  const [pwdTargetSsid, setPwdTargetSsid] = useState<string | null>(null);
  const [pwdInput, setPwdInput] = useState("");
  const [showPwdInput, setShowPwdInput] = useState(false);

  const [hiddenOpen, setHiddenOpen] = useState(false);
  const [hiddenSsid, setHiddenSsid] = useState("");
  const [hiddenPwd, setHiddenPwd] = useState("");

  const [vaultSsid, setVaultSsid] = useState<string>(connectedSsid ?? "MINATO_5G_Lab");
  const [revealSavedPwd, setRevealSavedPwd] = useState(false);
  const [copiedBadge, setCopiedBadge] = useState(false);
  const [pingMs, setPingMs] = useState<string>("18 ms");

  const effectiveOn = radioOn && !airplaneOn;
  const activeNet = effectiveOn && connectedSsid
    ? networks.find((n) => n.ssid === connectedSsid) ?? null
    : null;
  const savedNetworks = useMemo(() => networks.filter((n) => n.saved), [networks]);

  const filteredNetworks = useMemo(() => {
    return networks.filter((n) => {
      if (filterMode === "5g") return n.band === "5 GHz";
      if (filterMode === "24g") return n.band === "2.4 GHz";
      if (filterMode === "saved") return n.saved;
      return true;
    });
  }, [networks, filterMode]);

  const showBanner = (text: string, kind: "info" | "ok" | "err" = "info") => {
    setBanner({ text, kind });
    window.setTimeout(() => {
      setBanner((cur) => (cur?.text === text ? null : cur));
    }, 3200);
  };

  const inspectVault = (ssid?: string | null) => {
    const target =
      (ssid && ssid.length > 0 ? ssid : null) ??
      activeNet?.ssid ??
      savedNetworks[0]?.ssid ??
      "MINATO_5G_Lab";
    setVaultSsid(target);
    setRevealSavedPwd(false);
    setViewMode("vault");
  };

  const vaultNet =
    networks.find((n) => n.ssid === vaultSsid) ??
    activeNet ??
    savedNetworks[0] ??
    null;

  const vaultPassword =
    hotspotActive && vaultSsid === "MINATO-Hotspot"
      ? hotspotPassword
      : (vaultNet?.password ?? "");

  const qrPayload = useMemo(() => {
    const ssidVal = vaultNet?.ssid ?? activeNet?.ssid ?? "MINATO_5G_Lab";
    return `WIFI:T:${vaultPassword ? "WPA" : "nopass"};S:${ssidVal};P:${vaultPassword};;`;
  }, [vaultNet, activeNet, vaultPassword]);

  const qrMatrix = useMemo(() => makeQrMatrix(qrPayload), [qrPayload]);

  const signalDbm = activeNet ? Math.round(activeNet.signal / 2 - 100) : null;
  const signalBars = activeNet
    ? activeNet.signal >= 75
      ? 4
      : activeNet.signal >= 50
        ? 3
        : activeNet.signal >= 25
          ? 2
          : 1
    : 0;

  const handleRescan = () => {
    if (!effectiveOn || scanning) return;
    setScanning(true);
    showBanner("Escaneando redes demo en navegador (QML usa nmcli)…", "info");
    window.setTimeout(() => {
      setScanning(false);
      showBanner("Lista Wi-Fi actualizada", "ok");
    }, 800);
  };

  const handleMeasurePing = () => {
    if (!activeNet) return;
    const simulated = 12 + Math.round(((100 - activeNet.signal) / 100) * 28);
    setPingMs(`${simulated} ms`);
    showBanner(`Latencia demo medida: ${simulated} ms`, "ok");
  };

  const handleCopyPassword = async () => {
    if (!vaultPassword) return;
    try {
      await navigator.clipboard.writeText(vaultPassword);
      setCopiedBadge(true);
      window.setTimeout(() => setCopiedBadge(false), 1800);
    } catch {
      showBanner("Portapapeles no disponible en este contexto", "err");
    }
  };

  return (
    <div className="relative h-full overflow-hidden rounded-[16px]">
      <img
        src={TAB_BACKGROUNDS.wifi}
        alt=""
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 h-full w-full object-cover opacity-[0.14]"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 bg-gradient-to-b from-[#090C16]/78 via-[#090C16]/88 to-[#090C16]/94"
      />

      <div className="relative z-10 flex h-full flex-col gap-2.5 overflow-y-auto p-1.5 lg:flex-row lg:overflow-hidden">
        {/* LEFT COLUMN (244px): Wi-Fi Switch + Circular Emblem + Active SSID + Telemetry */}
        <aside className="flex w-full shrink-0 flex-col justify-between gap-2 rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 p-2.5 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)] lg:w-[244px]">
          <div className="flex flex-col gap-3">
            {/* Top Switch Box */}
            <div className="flex h-[38px] items-center justify-between rounded-[11px] border border-white/[0.12] bg-[#13182E]/60 px-2.5">
              <span className="text-[12px] font-bold text-[#F4F6FF]">Interruptor Wi-Fi</span>
              <button
                type="button"
                role="switch"
                aria-checked={effectiveOn}
                onClick={onToggleRadio}
                className={`relative h-[22px] w-[44px] rounded-full border transition-colors ${
                  effectiveOn
                    ? "border-white/75 bg-[#00BFFF]"
                    : "border-white/15 bg-[#1E243E]"
                }`}
              >
                <span
                  className={`absolute top-[2px] h-4 w-4 rounded-full bg-white transition-transform ${
                    effectiveOn ? "translate-x-[22px]" : "translate-x-[3px]"
                  }`}
                />
              </button>
            </div>

            {/* Center Circular Wi-Fi Ring */}
            <div className="mt-2 flex flex-col items-center gap-1.5">
              <div
                className={`flex h-16 w-16 items-center justify-center rounded-full border-2 transition-colors ${
                  airplaneOn
                    ? "border-[#B84DFF] bg-[#B84DFF]/15 text-[#B84DFF]"
                    : !effectiveOn
                      ? "border-[#8F9BBF]/60 bg-[#0A0D18]/70 text-[#8F9BBF]"
                      : activeNet
                        ? "border-[#00BFFF] bg-[#00BFFF]/14 text-[#00BFFF]"
                        : "border-[#FB7185] bg-[#FB7185]/12 text-[#FB7185]"
                }`}
              >
                {effectiveOn ? <Wifi className="h-7 w-7" /> : <WifiOff className="h-7 w-7" />}
              </div>
              <div className="text-[15px] font-bold text-white">Wi-Fi</div>
              <div className="flex items-center gap-1.5">
                <span
                  className={`h-[7px] w-[7px] rounded-full ${
                    airplaneOn
                      ? "bg-[#B84DFF]"
                      : !effectiveOn
                        ? "bg-[#8F9BBF]"
                        : activeNet
                          ? "bg-[#34D399]"
                          : "bg-[#FB7185]"
                  }`}
                />
                <span
                  className={`text-[11px] font-bold ${
                    airplaneOn
                      ? "text-[#B84DFF]"
                      : !effectiveOn
                        ? "text-[#8F9BBF]"
                        : activeNet
                          ? "text-[#34D399]"
                          : "text-[#FB7185]"
                  }`}
                >
                  {airplaneOn
                    ? "Modo avión"
                    : !effectiveOn
                      ? "Apagado"
                      : activeNet
                        ? "Conectado"
                        : "Desconectado"}
                </span>
              </div>
              <span className="text-[9.5px] text-[#8F9BBF]">
                Vista demo (QML usa nmcli / iw)
              </span>
            </div>
          </div>

          {/* Lower Connected Info + Actions + Telemetry */}
          <div className="flex flex-col gap-2">
            {activeNet && (
              <div className="flex items-center gap-1.5 px-0.5">
                <Wifi className="h-3.5 w-3.5 shrink-0 text-[#00BFFF]" />
                <span className="min-w-0 flex-1 truncate text-[12px] font-bold text-white">
                  {activeNet.ssid}
                </span>
                <span className="rounded-[5px] border border-[#00BFFF] bg-[#00BFFF]/18 px-1.5 py-0.5 text-[9px] font-bold text-[#00BFFF]">
                  {activeNet.band}
                </span>
              </div>
            )}

            <div className="grid grid-cols-2 gap-1.5">
              <button
                type="button"
                disabled={!activeNet}
                onClick={onDisconnect}
                className="h-7 rounded-[8px] border border-white/15 bg-[#141A30]/70 text-[11px] font-bold text-[#F4F6FF] transition enabled:hover:border-white/30 disabled:opacity-45"
              >
                Desconectar
              </button>
              <button
                type="button"
                onClick={() => inspectVault(activeNet?.ssid)}
                className="flex h-7 items-center justify-center gap-1 rounded-[8px] border border-[#00BFFF]/35 bg-[#00BFFF]/15 text-[11px] font-bold text-[#F4F6FF] transition hover:bg-[#00BFFF]/22"
              >
                <KeyRound className="h-3 w-3 text-[#00BFFF]" />
                <span>Ver clave</span>
              </button>
            </div>

            {/* Telemetry Box */}
            <div className="flex flex-col gap-1.5 rounded-[13px] border border-white/[0.12] bg-[#0D1224]/75 p-2.5">
              <div className="flex items-center justify-between text-[11px]">
                <div className="flex items-center gap-1.5">
                  <div className="flex items-end gap-[2px]">
                    {[0, 1, 2, 3].map((i) => (
                      <span
                        key={i}
                        style={{ height: `${4 + i * 3}px` }}
                        className={`w-[3px] rounded-[1px] bg-[#00BFFF] ${
                          activeNet && i < signalBars ? "opacity-100" : "opacity-25"
                        }`}
                      />
                    ))}
                  </div>
                  <span className="text-[#C4B5FD]">Señal</span>
                </div>
                <span className="font-bold text-white">
                  {signalDbm !== null ? `${signalDbm} dBm` : "—"}
                </span>
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div>
                  <div className="text-[9px] text-[#C4B5FD]">↓ Descarga</div>
                  <div className="text-[11px] font-bold text-white">
                    {activeNet ? "14.2 MB/s" : "—"}
                  </div>
                </div>
                <div>
                  <div className="text-[9px] text-[#C4B5FD]">↑ Subida</div>
                  <div className="text-[11px] font-bold text-white">
                    {activeNet ? "3.8 MB/s" : "—"}
                  </div>
                </div>
              </div>

              <div className="h-px bg-white/10" />

              <div className="flex items-center justify-between">
                <span className="text-[11px] font-bold text-[#34D399]">
                  Ping {activeNet ? pingMs : "—"}
                </span>
                <button
                  type="button"
                  disabled={!activeNet}
                  onClick={handleMeasurePing}
                  className="rounded-[6px] border border-[#00BFFF]/55 bg-[#141A30]/75 px-2.5 py-0.5 text-[10px] font-bold text-[#00BFFF] transition enabled:hover:bg-[#00BFFF]/15 disabled:opacity-45"
                >
                  Medir
                </button>
              </div>
            </div>
          </div>
        </aside>

        {/* RIGHT COLUMN: Networks/QR Vault + Opciones Avanzadas */}
        <div className="flex min-w-0 flex-1 flex-col gap-2.5">
          {/* Top Card */}
          <section className="flex min-h-0 flex-1 flex-col gap-2 rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 p-2.5 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            {/* Header Row */}
            <div className="flex flex-wrap items-center gap-1.5">
              <div className="grid h-[30px] w-[196px] grid-cols-2 rounded-[10px] border border-white/10 bg-[#0B0F1D]/85 p-0.5">
                <button
                  type="button"
                  onClick={() => {
                    setViewMode("networks");
                    setPwdTargetSsid(null);
                    setHiddenOpen(false);
                  }}
                  className={`rounded-[8px] text-[11px] font-bold transition ${
                    viewMode === "networks"
                      ? "bg-[#B84DFF]/25 text-[#F4F6FF]"
                      : "text-[#8F9BBF] hover:text-white"
                  }`}
                >
                  Redes
                </button>
                <button
                  type="button"
                  onClick={() => inspectVault(vaultSsid)}
                  className={`rounded-[8px] text-[11px] font-bold transition ${
                    viewMode === "vault"
                      ? "bg-[#B84DFF]/25 text-[#F4F6FF]"
                      : "text-[#8F9BBF] hover:text-white"
                  }`}
                >
                  Claves y QR
                </button>
              </div>

              <div className="min-w-0 flex-1 truncate px-1 text-[10px]">
                {banner && (
                  <span
                    className={
                      banner.kind === "ok"
                        ? "text-[#34D399]"
                        : banner.kind === "err"
                          ? "text-[#FB7185]"
                          : "text-[#CBD5F0]"
                    }
                  >
                    {banner.text}
                  </span>
                )}
              </div>

              <button
                type="button"
                onClick={() => {
                  setHiddenOpen(true);
                  setPwdTargetSsid(null);
                }}
                className="flex h-7 items-center gap-1 rounded-[8px] border border-white/15 bg-[#141A30]/75 px-2.5 text-[10px] font-bold text-[#F4F6FF] hover:border-white/30"
              >
                <Plus className="h-3 w-3" />
                <span>Oculta</span>
              </button>

              <button
                type="button"
                onClick={handleRescan}
                className="flex h-7 items-center gap-1 rounded-[8px] border border-[#00BFFF]/35 bg-[#00BFFF]/15 px-2.5 text-[10px] font-bold text-[#F4F6FF] hover:bg-[#00BFFF]/22"
              >
                <RefreshCw className={`h-3 w-3 text-[#00BFFF] ${scanning ? "animate-spin" : ""}`} />
                <span>{scanning ? "Buscando…" : "Actualizar"}</span>
              </button>
            </div>

            {/* Password Prompt Overlay */}
            {pwdTargetSsid !== null && (
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  const err = onConnect(pwdTargetSsid, pwdInput, false);
                  if (err) {
                    showBanner(err, "err");
                    return;
                  }
                  setPwdTargetSsid(null);
                  setPwdInput("");
                  showBanner(`Conectado a ${pwdTargetSsid}`, "ok");
                }}
                className="flex flex-1 flex-col items-center justify-center gap-3 rounded-[12px] border border-white/10 bg-[#0B0F1D]/70 p-4"
              >
                <div className="text-[13px] font-bold text-white">
                  Contraseña de &ldquo;{pwdTargetSsid}&rdquo;
                </div>
                <div className="relative w-full max-w-[290px]">
                  <input
                    type={showPwdInput ? "text" : "password"}
                    value={pwdInput}
                    onChange={(e) => setPwdInput(e.target.value)}
                    placeholder="Mínimo 8 caracteres…"
                    autoFocus
                    className="h-9 w-full rounded-[8px] border border-[#00BFFF]/60 bg-[#090B14] px-3 pr-9 text-[12px] text-white outline-none"
                  />
                  <button
                    type="button"
                    onClick={() => setShowPwdInput((s) => !s)}
                    aria-label="Mostrar contraseña"
                    className="absolute right-2.5 top-2 text-[#8F9BBF] hover:text-white"
                  >
                    {showPwdInput ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                  </button>
                </div>
                <div className="flex gap-2">
                  <button
                    type="button"
                    onClick={() => {
                      setPwdTargetSsid(null);
                      setPwdInput("");
                    }}
                    className="h-7.5 rounded-[8px] border border-[#B84DFF]/60 bg-[#141A30] px-5 text-[11px] font-semibold text-white"
                  >
                    Cancelar
                  </button>
                  <button
                    type="submit"
                    className="h-7.5 rounded-[8px] border border-[#00BFFF]/60 bg-[#B84DFF] px-5 text-[11px] font-bold text-white"
                  >
                    Conectar
                  </button>
                </div>
              </form>
            )}

            {/* Hidden Network Form */}
            {hiddenOpen && (
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  const ssid = hiddenSsid.trim();
                  if (!ssid) {
                    showBanner("Ingresa un nombre de red (SSID) válido", "err");
                    return;
                  }
                  const err = onConnect(ssid, hiddenPwd || undefined, true);
                  if (err) {
                    showBanner(err, "err");
                    return;
                  }
                  setHiddenOpen(false);
                  setHiddenSsid("");
                  setHiddenPwd("");
                  showBanner(`Conectado a red oculta ${ssid}`, "ok");
                }}
                className="flex flex-1 flex-col items-center justify-center gap-2.5 rounded-[12px] border border-white/10 bg-[#0B0F1D]/70 p-4"
              >
                <div className="text-[13px] font-bold text-white">Conectar a red oculta</div>
                <input
                  type="text"
                  value={hiddenSsid}
                  onChange={(e) => setHiddenSsid(e.target.value)}
                  placeholder="Nombre de la red (SSID)"
                  autoFocus
                  className="h-8.5 w-full max-w-[290px] rounded-[8px] border border-[#00BFFF]/60 bg-[#090B14] px-3 text-[12px] text-white outline-none"
                />
                <input
                  type="password"
                  value={hiddenPwd}
                  onChange={(e) => setHiddenPwd(e.target.value)}
                  placeholder="Contraseña (opcional)"
                  className="h-8.5 w-full max-w-[290px] rounded-[8px] border border-[#B84DFF]/60 bg-[#090B14] px-3 text-[12px] text-white outline-none"
                />
                <div className="flex gap-2">
                  <button
                    type="button"
                    onClick={() => setHiddenOpen(false)}
                    className="h-7 rounded-[8px] border border-[#B84DFF]/60 bg-[#141A30] px-5 text-[11px] font-semibold text-white"
                  >
                    Cancelar
                  </button>
                  <button
                    type="submit"
                    className="h-7 rounded-[8px] border border-[#00BFFF]/60 bg-[#B84DFF] px-5 text-[11px] font-bold text-white"
                  >
                    Conectar
                  </button>
                </div>
              </form>
            )}

            {/* Redes List View */}
            {pwdTargetSsid === null && !hiddenOpen && viewMode === "networks" && (
              <>
                <div className="flex flex-wrap items-center gap-1.5">
                  {(
                    [
                      { id: "all", label: "Todas" },
                      { id: "5g", label: "5 GHz" },
                      { id: "24g", label: "2.4 GHz" },
                      { id: "saved", label: `Guardadas (${savedNetworks.length})` },
                    ] as const
                  ).map((flt) => {
                    const active = filterMode === flt.id;
                    return (
                      <button
                        key={flt.id}
                        type="button"
                        onClick={() => setFilterMode(flt.id)}
                        className={`h-[23px] rounded-[7px] border px-2.5 text-[10px] font-bold transition ${
                          active
                            ? "border-[#00BFFF] bg-[#00BFFF]/20 text-[#00BFFF]"
                            : "border-white/[0.12] bg-[#141A30]/60 text-[#C4B5FD] hover:text-white"
                        }`}
                      >
                        {flt.label}
                      </button>
                    );
                  })}
                </div>

                {!effectiveOn ? (
                  <div className="flex flex-1 items-center justify-center text-center text-[12px] text-[#8F9BBF]">
                    {airplaneOn
                      ? "Modo avión activo · radios desconectados"
                      : "Wi-Fi apagado · activa el interruptor para buscar redes"}
                  </div>
                ) : (
                  <div className="flex flex-1 flex-col gap-1 overflow-y-auto pr-0.5">
                    {filteredNetworks.map((net) => {
                      const inUse = net.ssid === connectedSsid;
                      const bars =
                        net.signal >= 75 ? 4 : net.signal >= 50 ? 3 : net.signal >= 25 ? 2 : 1;
                      return (
                        <div
                          key={net.ssid}
                          onClick={() => {
                            if (inUse) return;
                            if (net.saved || net.security === "Abierta") {
                              onConnect(net.ssid);
                              showBanner(`Conectado a ${net.ssid}`, "ok");
                            } else {
                              setPwdTargetSsid(net.ssid);
                              setPwdInput("");
                            }
                          }}
                          className={`flex h-[43px] shrink-0 cursor-pointer items-center gap-2 rounded-[11px] border px-2.5 transition ${
                            inUse
                              ? "border-[#00BFFF]/55 bg-[#00BFFF]/15"
                              : "border-white/[0.10] bg-[#11162B]/65 hover:border-white/25"
                          }`}
                        >
                          <Wifi
                            className={`h-4 w-4 shrink-0 ${
                              inUse ? "text-[#00BFFF]" : "text-[#CBD5F0]"
                            }`}
                          />
                          <span
                            className={`min-w-0 flex-1 truncate text-[12px] text-white ${
                              inUse ? "font-bold" : "font-medium"
                            }`}
                          >
                            {net.ssid}
                          </span>
                          <span className="shrink-0 text-[10px] text-[#98A4C8]">
                            {net.saved ? "Guardada · " : ""}
                            {net.band}
                          </span>

                          {net.saved && (
                            <>
                              <button
                                type="button"
                                title="Ver clave y QR"
                                onClick={(e) => {
                                  e.stopPropagation();
                                  inspectVault(net.ssid);
                                }}
                                className="flex h-6 w-6 items-center justify-center rounded-[7px] border border-[#00BFFF]/30 bg-white/[0.05] text-[#00BFFF] hover:bg-[#00BFFF]/15"
                              >
                                <KeyRound className="h-3 w-3" />
                              </button>
                              <button
                                type="button"
                                title="Olvidar red"
                                onClick={(e) => {
                                  e.stopPropagation();
                                  onForgetNetwork(net.ssid);
                                  showBanner(`Red olvidada: ${net.ssid}`, "info");
                                }}
                                className="flex h-6 w-6 items-center justify-center rounded-[7px] border border-[#FB7185]/40 bg-white/[0.05] text-[#FB7185] hover:bg-[#FB7185]/15"
                              >
                                <X className="h-3 w-3" />
                              </button>
                            </>
                          )}

                          {net.security !== "Abierta" && !inUse && !net.saved && (
                            <Lock className="h-3 w-3 shrink-0 text-[#C4B5FD]" />
                          )}

                          {inUse ? (
                            <span className="flex h-[22px] w-[22px] shrink-0 items-center justify-center rounded-full bg-[#00BFFF] text-[#06121F]">
                              <Check className="h-3 w-3 stroke-[2.7]" />
                            </span>
                          ) : (
                            <div className="flex shrink-0 items-end gap-[2px]">
                              {[0, 1, 2, 3].map((i) => (
                                <span
                                  key={i}
                                  style={{ height: `${4 + i * 3}px` }}
                                  className={`w-[3px] rounded-[1px] bg-[#00BFFF] ${
                                    i < bars ? "opacity-100" : "opacity-25"
                                  }`}
                                />
                              ))}
                            </div>
                          )}
                        </div>
                      );
                    })}
                  </div>
                )}
              </>
            )}

            {/* Claves y QR Vault View */}
            {pwdTargetSsid === null && !hiddenOpen && viewMode === "vault" && (
              <div className="flex min-h-0 flex-1 flex-col gap-2">
                {/* Saved SSID Chips */}
                <div className="flex flex-wrap gap-1.5">
                  {savedNetworks.map((s) => {
                    const sel = (vaultNet?.ssid ?? "") === s.ssid;
                    return (
                      <button
                        key={s.ssid}
                        type="button"
                        onClick={() => inspectVault(s.ssid)}
                        className={`h-[23px] rounded-[7px] border px-2.5 text-[10px] transition ${
                          sel
                            ? "border-[#00BFFF] bg-[#00BFFF]/20 font-bold text-white"
                            : "border-white/[0.12] bg-[#141A30]/60 text-[#C4B5FD]"
                        }`}
                      >
                        {s.ssid === connectedSsid ? "● " : ""}
                        {s.ssid}
                      </button>
                    );
                  })}
                  {hotspotActive && (
                    <button
                      type="button"
                      onClick={() => inspectVault("MINATO-Hotspot")}
                      className={`h-[23px] rounded-[7px] border px-2.5 text-[10px] transition ${
                        vaultSsid === "MINATO-Hotspot"
                          ? "border-[#34D399] bg-[#34D399]/20 font-bold text-white"
                          : "border-[#34D399]/35 bg-[#34D399]/10 text-[#34D399]"
                      }`}
                    >
                      ● MINATO-Hotspot
                    </button>
                  )}
                </div>

                <div className="grid min-h-0 flex-1 grid-cols-1 gap-2 sm:grid-cols-[1fr_162px]">
                  {/* Left Vault Details */}
                  <div className="flex flex-col justify-between gap-2 rounded-[11px] border border-[#00BFFF]/40 bg-[#0B0F1D]/85 p-2.5">
                    <div className="flex flex-col gap-1.5">
                      <div className="flex items-center gap-1 text-[11px] font-bold text-[#00BFFF]">
                        <KeyRound className="h-3 w-3" />
                        <span className="truncate">
                          Contraseña guardada ({vaultSsid || "—"})
                        </span>
                      </div>

                      <div className="flex items-center gap-1.5">
                        <div className="flex h-[30px] min-w-0 flex-1 items-center rounded-[7px] border border-white/15 bg-[#120F28]/85 px-2 text-[11px] text-white">
                          <span className="truncate">
                            {vaultPassword
                              ? revealSavedPwd
                                ? vaultPassword
                                : "••••••••••••"
                              : "Sin clave"}
                          </span>
                        </div>
                        <button
                          type="button"
                          onClick={() => setRevealSavedPwd((r) => !r)}
                          className="h-[30px] rounded-[7px] border border-[#00BFFF] bg-[#141A30] px-2.5 text-[10px] font-bold text-[#00BFFF]"
                        >
                          {revealSavedPwd ? "Ocultar" : "Ver"}
                        </button>
                        <button
                          type="button"
                          onClick={handleCopyPassword}
                          className="flex h-[30px] items-center gap-1 rounded-[7px] border border-[#B84DFF] bg-[#141A30] px-2.5 text-[10px] font-bold text-white"
                        >
                          {copiedBadge ? (
                            <Check className="h-3 w-3 text-[#34D399]" />
                          ) : (
                            <Copy className="h-3 w-3" />
                          )}
                          <span>{copiedBadge ? "Lista" : "Copiar"}</span>
                        </button>
                      </div>

                      <div className="grid grid-cols-2 gap-1.5 pt-0.5">
                        <div className="flex h-[36px] flex-col items-center justify-center rounded-[7px] bg-white/[0.05]">
                          <span className="text-[9px] text-[#98A4C8]">IP Local</span>
                          <span className="text-[10px] font-bold text-white">
                            {activeNet ? "192.168.1.48" : "—"}
                          </span>
                        </div>
                        <div className="flex h-[36px] flex-col items-center justify-center rounded-[7px] bg-white/[0.05]">
                          <span className="text-[9px] text-[#98A4C8]">Puerta enlace</span>
                          <span className="text-[10px] font-bold text-white">
                            {activeNet ? "192.168.1.1" : "—"}
                          </span>
                        </div>
                      </div>
                    </div>

                    <div className="flex flex-wrap items-center justify-between gap-1.5">
                      <div className="flex items-center gap-1">
                        <span className="text-[10px] text-[#C4B5FD]">DNS:</span>
                        {(
                          [
                            { id: "auto", label: "Auto" },
                            { id: "cloudflare", label: "1.1.1.1" },
                            { id: "google", label: "8.8.8.8" },
                          ] as const
                        ).map((d) => {
                          const curDns = vaultNet?.dnsPreset ?? "auto";
                          return (
                            <button
                              key={d.id}
                              type="button"
                              disabled={!vaultNet}
                              onClick={() => {
                                if (!vaultNet) return;
                                onSetDnsPreset(vaultNet.ssid, d.id);
                                showBanner(`DNS demo ajustado a ${d.label}`, "ok");
                              }}
                              className={`h-[22px] rounded-[5px] border px-2 text-[9px] font-bold ${
                                curDns === d.id
                                  ? "border-[#00BFFF] bg-[#B84DFF] text-white"
                                  : "border-white/15 bg-white/[0.06] text-white"
                              }`}
                            >
                              {d.label}
                            </button>
                          );
                        })}
                      </div>

                      {vaultNet && (
                        <button
                          type="button"
                          onClick={() => {
                            onForgetNetwork(vaultNet.ssid);
                            setViewMode("networks");
                          }}
                          className="flex h-[22px] items-center gap-1 rounded-[5px] border border-[#FB7185] bg-[#FB7185]/18 px-2 text-[9px] font-bold text-[#FDA4AF]"
                        >
                          <Trash2 className="h-2.5 w-2.5" />
                          <span>Olvidar</span>
                        </button>
                      )}
                    </div>
                  </div>

                  {/* Right QR Share Card */}
                  <div className="flex flex-col items-center justify-between rounded-[11px] border border-[#B84DFF]/55 bg-[#0B0F1D]/85 p-2">
                    <span className="text-[10px] font-bold text-white">Compartir Wi-Fi (QR)</span>
                    <div className="flex h-[98px] w-[98px] items-center justify-center rounded-[9px] bg-white p-1.5">
                      <svg
                        viewBox={`0 0 ${qrMatrix.length} ${qrMatrix.length}`}
                        className="h-full w-full"
                        role="img"
                        aria-label={`Código QR Wi-Fi para ${vaultSsid}`}
                      >
                        {qrMatrix.map((row, y) =>
                          row.map((cell, x) =>
                            cell ? (
                              <rect
                                key={`${x}-${y}`}
                                x={x}
                                y={y}
                                width={1}
                                height={1}
                                fill="#0B0617"
                              />
                            ) : null
                          )
                        )}
                      </svg>
                    </div>
                    <div className="w-full text-center">
                      <div className="truncate text-[10px] font-bold text-[#00BFFF]">
                        {vaultSsid || "—"}
                      </div>
                      <div className="text-[9px] text-[#98A4C8]">Escanea con tu celular</div>
                    </div>
                  </div>
                </div>
              </div>
            )}
          </section>

          {/* Bottom Card: Opciones Avanzadas (3 equal toggles matching QML) */}
          <section className="flex flex-col gap-1.5 rounded-[16px] border border-white/[0.11] bg-[#0F1426]/86 px-3 py-2 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <div className="flex items-center gap-1.5 text-[11px] font-bold text-white">
              <Settings2 className="h-3.5 w-3.5 text-[#00BFFF]" />
              <span>Opciones Avanzadas</span>
            </div>

            <div className="grid grid-cols-1 gap-2 sm:grid-cols-3">
              {/* 1. Modo Avión */}
              <div className="flex items-center gap-2 rounded-[10px] bg-white/[0.03] px-2 py-1.5">
                <Plane
                  className={`h-4 w-4 shrink-0 ${
                    airplaneOn ? "text-[#C4B5FD]" : "text-[#98A4C8]"
                  }`}
                />
                <div className="min-w-0 flex-1">
                  <div className="truncate text-[11px] font-bold text-white">Modo Avión</div>
                  <div className="truncate text-[9px] text-[#C4B5FD]">Cortar radios</div>
                </div>
                <button
                  type="button"
                  role="switch"
                  aria-checked={airplaneOn}
                  onClick={onToggleAirplane}
                  className={`relative h-5 w-[38px] shrink-0 rounded-full border transition-colors ${
                    airplaneOn
                      ? "border-white/75 bg-[#B84DFF]"
                      : "border-white/15 bg-[#1E243E]"
                  }`}
                >
                  <span
                    className={`absolute top-[2px] h-3.5 w-3.5 rounded-full bg-white transition-transform ${
                      airplaneOn ? "translate-x-[19px]" : "translate-x-[2px]"
                    }`}
                  />
                </button>
              </div>

              {/* 2. Autoconexión */}
              <div
                className={`flex items-center gap-2 rounded-[10px] bg-white/[0.03] px-2 py-1.5 ${
                  activeNet ? "opacity-100" : "opacity-45"
                }`}
              >
                <RefreshCw className="h-4 w-4 shrink-0 text-[#00BFFF]" />
                <div className="min-w-0 flex-1">
                  <div className="truncate text-[11px] font-bold text-white">Autoconexión</div>
                  <div className="truncate text-[9px] text-[#C4B5FD]">
                    {activeNet ? "Activa en esta red" : "Sin red activa"}
                  </div>
                </div>
                <button
                  type="button"
                  role="switch"
                  aria-checked={autoConnectOn && !!activeNet}
                  disabled={!activeNet}
                  onClick={onToggleAutoConnect}
                  className={`relative h-5 w-[38px] shrink-0 rounded-full border transition-colors ${
                    autoConnectOn && activeNet
                      ? "border-white/75 bg-[#00BFFF]"
                      : "border-white/15 bg-[#1E243E]"
                  }`}
                >
                  <span
                    className={`absolute top-[2px] h-3.5 w-3.5 rounded-full bg-white transition-transform ${
                      autoConnectOn && activeNet ? "translate-x-[19px]" : "translate-x-[2px]"
                    }`}
                  />
                </button>
              </div>

              {/* 3. Zona Wi-Fi */}
              <div
                className={`flex items-center gap-2 rounded-[10px] bg-white/[0.03] px-2 py-1.5 ${
                  airplaneOn ? "opacity-45" : "opacity-100"
                }`}
              >
                <Radio
                  className={`h-4 w-4 shrink-0 ${
                    hotspotActive ? "text-[#34D399]" : "text-[#98A4C8]"
                  }`}
                />
                <div className="min-w-0 flex-1">
                  <div className="truncate text-[11px] font-bold text-white">Zona Wi-Fi</div>
                  <div className="truncate text-[9px] text-[#C4B5FD]">
                    {hotspotActive ? "MINATO-Hotspot activa" : "Compartir red"}
                  </div>
                </div>
                <button
                  type="button"
                  role="switch"
                  aria-checked={hotspotActive}
                  disabled={airplaneOn}
                  onClick={() => {
                    onToggleHotspot();
                    showBanner(
                      hotspotActive
                        ? "Zona Wi-Fi desactivada"
                        : "Zona Wi-Fi demo activa (clave efímera en Claves y QR)",
                      hotspotActive ? "info" : "ok"
                    );
                  }}
                  className={`relative h-5 w-[38px] shrink-0 rounded-full border transition-colors ${
                    hotspotActive
                      ? "border-white/75 bg-[#34D399]"
                      : "border-white/15 bg-[#1E243E]"
                  }`}
                >
                  <span
                    className={`absolute top-[2px] h-3.5 w-3.5 rounded-full bg-white transition-transform ${
                      hotspotActive ? "translate-x-[19px]" : "translate-x-[2px]"
                    }`}
                  />
                </button>
              </div>
            </div>
          </section>
        </div>
      </div>
    </div>
  );
}
