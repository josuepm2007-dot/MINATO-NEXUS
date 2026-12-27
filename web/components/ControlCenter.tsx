import { ReactNode, useEffect, useState } from "react";
import {
  Bluetooth,
  Home,
  Lock,
  LogOut,
  Music2,
  Pin,
  RotateCw,
  Settings,
  Sun,
  User,
  Wifi,
  X,
} from "lucide-react";
import { TabId } from "../types";

interface ControlCenterProps {
  open: boolean;
  activeTab: TabId;
  onSelectTab: (tab: TabId) => void;
  panelPinned?: boolean;
  onTogglePin?: () => void;
  onClose: () => void;
  onLock: () => void;
  onResetSession: () => void;
  children: ReactNode;
}

const TABS: { id: TabId; label: string; icon: typeof Home }[] = [
  { id: "overview", label: "Inicio", icon: Home },
  { id: "music", label: "Música", icon: Music2 },
  { id: "brightness", label: "Brillo", icon: Sun },
  { id: "wifi", label: "Wi-Fi", icon: Wifi },
  { id: "bluetooth", label: "Bluetooth", icon: Bluetooth },
  { id: "settings", label: "Ajustes", icon: Settings },
];

export function ControlCenter({
  open,
  activeTab,
  onSelectTab,
  panelPinned = false,
  onTogglePin,
  onClose,
  onLock,
  onResetSession,
  children,
}: ControlCenterProps) {
  const [confirmLogout, setConfirmLogout] = useState(false);
  const [confirmReboot, setConfirmReboot] = useState(false);
  const [footerHint, setFooterHint] = useState<string | null>(null);

  useEffect(() => {
    if (!confirmLogout) return;
    const t = window.setTimeout(() => setConfirmLogout(false), 3200);
    return () => window.clearTimeout(t);
  }, [confirmLogout]);

  useEffect(() => {
    if (!confirmReboot) return;
    const t = window.setTimeout(() => setConfirmReboot(false), 3200);
    return () => window.clearTimeout(t);
  }, [confirmReboot]);

  useEffect(() => {
    if (!footerHint) return;
    const t = window.setTimeout(() => setFooterHint(null), 3200);
    return () => window.clearTimeout(t);
  }, [footerHint]);

  if (!open) return null;

  return (
    <div className="fixed inset-x-0 top-[56px] z-30 mx-auto w-[min(936px,calc(100vw-1.5rem))] px-0">
      <section
        aria-label="Centro de Control MINATO"
        className="relative flex h-[min(620px,calc(100vh-146px))] flex-col gap-2.5 overflow-hidden rounded-[22px] border border-white/[0.14] bg-[#0A0D18]/93 p-2.5 backdrop-blur-2xl shadow-2xl"
      >
        {/* Subtle violet top ambient wash matching MainDashboard.qml */}
        <span
          aria-hidden="true"
          className="pointer-events-none absolute inset-x-0 top-0 h-20 bg-gradient-to-b from-[#7C3AED]/10 to-transparent"
        />
        {/* Top specular hairline */}
        <span
          aria-hidden="true"
          className="pointer-events-none absolute inset-x-5 top-0 h-px bg-white/[0.20]"
        />

        {/* Header: Horizontal segmented capsule tabs + circular Pin / Close buttons */}
        <div className="relative z-10 flex h-[42px] shrink-0 items-center gap-2">
          <div className="grid h-full flex-1 grid-cols-6 gap-1 rounded-[14px] border border-white/[0.11] bg-[#0F1426]/72 p-1">
            {TABS.map((tab) => {
              const Icon = tab.icon;
              const active = activeTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => onSelectTab(tab.id)}
                  className={`flex items-center justify-center gap-1.5 rounded-[10px] border px-2 text-[11px] transition-all duration-150 whitespace-nowrap ${
                    active
                      ? "border-[#00BFFF]/45 bg-gradient-to-b from-[#252E52]/85 to-[#1B213D]/65 font-semibold text-[#F4F6FF]"
                      : "border-transparent bg-transparent font-medium text-[#8F9BBF] hover:border-white/[0.14] hover:bg-white/[0.06] hover:text-[#CBD5F0]"
                  }`}
                >
                  <Icon className="h-3.5 w-3.5 shrink-0" />
                  <span className="hidden sm:inline">{tab.label}</span>
                </button>
              );
            })}
          </div>

          {onTogglePin && (
            <button
              type="button"
              onClick={onTogglePin}
              aria-pressed={panelPinned}
              title={panelPinned ? "Desfijar panel" : "Mantener panel fijo"}
              aria-label={panelPinned ? "Desfijar panel" : "Mantener panel fijo"}
              className={`flex h-[34px] w-[34px] shrink-0 items-center justify-center rounded-full border transition-all duration-150 ${
                panelPinned
                  ? "border-[#00BFFF]/55 bg-[#00BFFF]/20 text-[#00BFFF]"
                  : "border-white/[0.11] bg-[#0F1426]/75 text-[#8F9BBF] hover:border-white/[0.25] hover:bg-white/[0.10] hover:text-[#F4F6FF]"
              }`}
            >
              <Pin className="h-3.5 w-3.5" />
            </button>
          )}

          <button
            type="button"
            onClick={onClose}
            title="Cerrar panel"
            aria-label="Cerrar panel"
            className="flex h-[34px] w-[34px] shrink-0 items-center justify-center rounded-full border border-white/[0.11] bg-[#0F1426]/75 text-[#8F9BBF] transition-all duration-150 hover:border-[#FB7185]/45 hover:bg-[#FB7185]/15 hover:text-[#FB7185]"
          >
            <X className="h-3.5 w-3.5" />
          </button>
        </div>

        {/* Content Viewport */}
        <div className="relative z-10 min-h-0 flex-1 overflow-hidden">{children}</div>

        {/* Integrated QML Footer Bar (1px top hairline, 2-step confirmation, no detached neon pill) */}
        <footer className="relative z-10 flex h-[34px] shrink-0 items-center justify-between gap-2 border-t border-white/[0.10] px-2 pt-1 text-[11px]">
          <div className="flex items-center gap-2 overflow-x-auto">
            <span className="flex items-center gap-1.5 font-semibold text-[#CBD5F0] whitespace-nowrap">
              <User className="h-3.5 w-3.5 text-[#00BFFF]" />
              <span>minato</span>
            </span>

            <span className="h-3.5 w-px bg-white/[0.14]" aria-hidden="true" />

            <button
              type="button"
              onClick={() => {
                if (!confirmLogout) {
                  setConfirmLogout(true);
                  setConfirmReboot(false);
                } else {
                  setConfirmLogout(false);
                  setFooterHint("Cerrar sesión KDE solo ejecuta en QML; vista web cerrada.");
                  onClose();
                }
              }}
              title="En Plasma 6 cierra sesión; en vista web cierra el panel"
              className={`flex items-center gap-1.5 rounded-[8px] border px-2 py-1 transition-colors whitespace-nowrap ${
                confirmLogout
                  ? "border-[#FB7185]/60 bg-[#FB7185]/22 font-semibold text-[#FFE4E9]"
                  : "border-transparent text-[#CBD5F0] hover:border-white/[0.15] hover:bg-white/[0.08]"
              }`}
            >
              <LogOut className="h-3 w-3 text-[#FB7185]" />
              <span>{confirmLogout ? "¿Confirmar?" : "Cerrar sesión"}</span>
            </button>

            <button
              type="button"
              onClick={() => {
                if (!confirmReboot) {
                  setConfirmReboot(true);
                  setConfirmLogout(false);
                } else {
                  setConfirmReboot(false);
                  onResetSession();
                  setFooterHint("Reinicio del equipo solo ejecuta en Linux; vista previa restablecida.");
                }
              }}
              title="En Linux reinicia el sistema; en vista web reinicia el estado de ventanas"
              className={`flex items-center gap-1.5 rounded-[8px] border px-2 py-1 transition-colors whitespace-nowrap ${
                confirmReboot
                  ? "border-[#FBBF24]/60 bg-[#FBBF24]/22 font-semibold text-[#FEF3C7]"
                  : "border-transparent text-[#CBD5F0] hover:border-white/[0.15] hover:bg-white/[0.08]"
              }`}
            >
              <RotateCw className="h-3 w-3 text-[#00BFFF]" />
              <span>{confirmReboot ? "¿Confirmar?" : "Reiniciar"}</span>
            </button>

            <button
              type="button"
              onClick={onLock}
              className="flex items-center gap-1.5 rounded-[8px] border border-transparent px-2 py-1 text-[#CBD5F0] transition-colors hover:border-white/[0.15] hover:bg-white/[0.08] whitespace-nowrap"
            >
              <Lock className="h-3 w-3 text-[#C4B5FD]" />
              <span>Bloquear</span>
            </button>

            {footerHint && (
              <span className="hidden md:inline truncate text-[10px] text-[#00BFFF]">
                {footerHint}
              </span>
            )}
          </div>

          <span className="hidden sm:inline text-[10px] font-semibold tracking-[0.16em] text-[#8F9BBF] whitespace-nowrap">
            MINATO · CONTROL CENTER
          </span>
        </footer>
      </section>
    </div>
  );
}
