import { ReactNode, useEffect, useRef, useState } from "react";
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
  const activeIndex = TABS.findIndex((t) => t.id === activeTab);
  const prevIndexRef = useRef(activeIndex);
  const tabDirection = activeIndex >= prevIndexRef.current ? 1 : -1;
  useEffect(() => {
    prevIndexRef.current = activeIndex;
  }, [activeIndex]);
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
        className="relative flex h-[min(620px,calc(100vh-146px))] flex-col gap-3 overflow-hidden rounded-[var(--radius-lg)] border border-[#2E9BFF]/42 bg-[#090B14]/98 p-3 backdrop-blur-2xl neon-glow-soft glass-text"
      >
        {/* Resplandor ambiental superior en acento */}
        <span
          aria-hidden="true"
          className="pointer-events-none absolute inset-x-0 top-0 h-20 bg-gradient-to-b from-[#BF6BFF]/10 to-transparent"
        />
        {/* Top specular hairline */}
        <span
          aria-hidden="true"
          className="pointer-events-none absolute inset-x-5 top-0 h-px bg-white/[0.20]"
        />

        {/* Header: Horizontal segmented capsule tabs + circular Pin / Close buttons */}
        <div className="relative z-10 flex h-11 shrink-0 items-center gap-2.5">
          <div className="relative grid h-full flex-1 grid-cols-6 gap-1 rounded-[var(--radius-md)] border border-[#2E9BFF]/35 bg-[#0F1424]/34 p-1">
            {/* Pastilla neón que se desliza hasta la pestaña activa */}
            <span
              aria-hidden="true"
              className="pointer-events-none absolute top-1 bottom-1 left-1 rounded-[var(--radius-sm)] border border-[#BF6BFF]/65 bg-gradient-to-r from-[#3B1D5E]/55 via-[#161C30]/45 to-[#004D5E]/40 transition-transform duration-[230ms] ease-out"
              style={{
                width: "calc((100% - 8px - 20px) / 6)",
                transform: `translateX(calc(${activeIndex} * (100% + 4px)))`,
              }}
            />
            {TABS.map((tab) => {
              const Icon = tab.icon;
              const active = activeTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => onSelectTab(tab.id)}
                  className={`relative z-10 flex items-center justify-center gap-2 rounded-[var(--radius-sm)] border px-2 text-[13px] transition-all duration-150 whitespace-nowrap ${
                    active
                      ? "border-transparent bg-transparent font-semibold text-[#F4F7FB]"
                      : "border-transparent bg-transparent font-medium text-[#9AA7BE] hover:border-[#2E9BFF]/42 hover:bg-white/[0.06] hover:text-[#C3CCDC]"
                  }`}
                >
                  <Icon className="h-4 w-4 shrink-0" />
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
                  ? "border-[#BF6BFF]/55 bg-[#BF6BFF]/20 text-[#BF6BFF]"
                  : "border-[#2E9BFF]/35 bg-[#0F1424]/40 text-[#9AA7BE] hover:border-white/[0.25] hover:bg-white/[0.10] hover:text-[#F4F7FB]"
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
            className="flex h-[34px] w-[34px] shrink-0 items-center justify-center rounded-full border border-[#2E9BFF]/35 bg-[#0F1424]/40 text-[#9AA7BE] transition-all duration-150 hover:border-[#FF4D7E]/45 hover:bg-[#FF4D7E]/15 hover:text-[#FF4D7E]"
          >
            <X className="h-3.5 w-3.5" />
          </button>
        </div>

        {/* Content Viewport */}
        <div className="relative z-10 min-h-0 flex-1 overflow-hidden">
          <div
            key={activeTab}
            className={`h-full ${tabDirection >= 0 ? "minato-tab-enter-right" : "minato-tab-enter-left"}`}
          >
            {children}
          </div>
        </div>

        {/* Barra inferior integrada: hairline superior y confirmación en dos pasos */}
        <footer className="relative z-10 flex h-9 shrink-0 items-center justify-between gap-2 border-t border-[#2E9BFF]/32 px-2 pt-1.5 text-[12px]">
          <div className="flex items-center gap-2 overflow-x-auto">
            <span className="flex items-center gap-1.5 font-semibold text-[#C3CCDC] whitespace-nowrap">
              <User className="h-3.5 w-3.5 text-[#2E9BFF]" />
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
                  setFooterHint("Cerrando sesión…");
                  onClose();
                }
              }}
              title="Cerrar sesión"
              className={`flex items-center gap-1.5 rounded-[10px] border px-2 py-1 transition-colors whitespace-nowrap ${
                confirmLogout
                  ? "border-[#FF4D7E]/60 bg-[#FF4D7E]/22 font-semibold text-[#FFE4E9]"
                  : "border-transparent text-[#C3CCDC] hover:border-[#2E9BFF]/44 hover:bg-white/[0.08]"
              }`}
            >
              <LogOut className="h-3 w-3 text-[#FF4D7E]" />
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
                  setFooterHint("Reiniciando…");
                }
              }}
              title="Reiniciar el equipo"
              className={`flex items-center gap-1.5 rounded-[10px] border px-2 py-1 transition-colors whitespace-nowrap ${
                confirmReboot
                  ? "border-[#FFCE3A]/60 bg-[#FFCE3A]/22 font-semibold text-[#FEF3C7]"
                  : "border-transparent text-[#C3CCDC] hover:border-[#2E9BFF]/44 hover:bg-white/[0.08]"
              }`}
            >
              <RotateCw className="h-3 w-3 text-[#2E9BFF]" />
              <span>{confirmReboot ? "¿Confirmar?" : "Reiniciar"}</span>
            </button>

            <button
              type="button"
              onClick={onLock}
              className="flex items-center gap-1.5 rounded-[10px] border border-transparent px-2 py-1 text-[#C3CCDC] transition-colors hover:border-[#2E9BFF]/44 hover:bg-white/[0.08] whitespace-nowrap"
            >
              <Lock className="h-3 w-3 text-[#C3CCDC]" />
              <span>Bloquear</span>
            </button>

            {footerHint && (
              <span className="hidden md:inline truncate text-[11px] text-[#BF6BFF]">
                {footerHint}
              </span>
            )}
          </div>

          <span className="hidden sm:inline text-[11px] font-semibold tracking-[0.16em] text-[#2E9BFF] whitespace-nowrap">
            MINATO · CONTROL CENTER
          </span>
        </footer>
      </section>
    </div>
  );
}
