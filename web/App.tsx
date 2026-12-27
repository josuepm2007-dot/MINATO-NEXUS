import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { ControlCenter } from "./components/ControlCenter";
import {
  LauncherOverlay,
  MinatoNotification,
  NotificationPanel,
  NotificationPopups,
  OsdOverlay,
  OsdState,
} from "./components/Essentials";
import { DesktopWindows } from "./components/DesktopWindows";
import { Dock } from "./components/Dock";
import { TopBar } from "./components/TopBar";
import { BluetoothTab } from "./components/tabs/BluetoothTab";
import { BrightnessTab } from "./components/tabs/BrightnessTab";
import { MusicTab } from "./components/tabs/MusicTab";
import { OverviewTab } from "./components/tabs/OverviewTab";
import { SettingsTab } from "./components/tabs/SettingsTab";
import { WifiTab } from "./components/tabs/WifiTab";
import {
  APP_CATALOG,
  EQ_PRESETS,
  INITIAL_BT_DEVICES,
  INITIAL_PINNED_APPS,
  INITIAL_TRACKS,
  INITIAL_WIFI_NETWORKS,
} from "./data/minatoData";
import {
  AudioSinkMode,
  AudioSourceMode,
  BluetoothDevice,
  DesktopWindowState,
  DisplayState,
  DockAppItem,
  EqPresetId,
  LoopMode,
  SystemSettingsState,
  TabId,
  WifiNetwork,
} from "./types";

const TAB_ORDER: TabId[] = [
  "overview",
  "music",
  "brightness",
  "wifi",
  "bluetooth",
  "settings",
];

function generateEphemeralKey(length = 12): string {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (b) => alphabet[b % alphabet.length]).join("");
}

const INITIAL_NOTIFICATIONS: MinatoNotification[] = [
  {
    id: "ejemplo-kdeconnect",
    app: "KDE Connect",
    title: "Teléfono conectado",
    body: "Tu teléfono está enlazado y listo para compartir archivos y portapapeles.",
    timeLabel: "hace 5 min",
    urgency: "normal",
    actions: ["Ver dispositivo"],
    read: false,
  },
  {
    id: "ejemplo-discover",
    app: "Discover",
    title: "Actualizaciones disponibles",
    body: "Hay 12 paquetes listos para actualizar en tu sistema.",
    timeLabel: "hace 25 min",
    urgency: "baja",
    actions: ["Actualizar ahora", "Más tarde"],
    read: false,
  },
  {
    id: "ejemplo-bateria",
    app: "Energía",
    title: "Batería baja: 15%",
    body: "Conecta el cargador para seguir trabajando sin interrupciones.",
    timeLabel: "hace 1 h",
    urgency: "critica",
    actions: ["Ahorro de energía"],
    read: false,
  },
];

function loadPinnedApps(): DockAppItem[] {
  try {
    const raw = localStorage.getItem("minato-web-pinned-apps");
    if (!raw) return INITIAL_PINNED_APPS;
    const keys = JSON.parse(raw) as string[];
    if (!Array.isArray(keys) || keys.length === 0) return INITIAL_PINNED_APPS;
    const byKey = new Map<string, DockAppItem>();
    for (const item of INITIAL_PINNED_APPS) byKey.set(item.appKey, item);
    for (const item of APP_CATALOG) {
      if (!byKey.has(item.appKey)) byKey.set(item.appKey, item);
    }
    const resolved = keys
      .map((k) => byKey.get(k))
      .filter((x): x is DockAppItem => Boolean(x));
    return resolved.length > 0 ? resolved : INITIAL_PINNED_APPS;
  } catch {
    return INITIAL_PINNED_APPS;
  }
}

export function App() {
  const [currentWorkspace, setCurrentWorkspace] = useState(1);
  const [controlCenterOpen, setControlCenterOpen] = useState(true);
  const [activeTab, setActiveTab] = useState<TabId>("overview");
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [locked, setLocked] = useState(false);
  const [notifications, setNotifications] =
    useState<MinatoNotification[]>(INITIAL_NOTIFICATIONS);
  const [popupIds, setPopupIds] = useState<string[]>([]);
  const [notifPanelOpen, setNotifPanelOpen] = useState(false);
  const [launcherOpen, setLauncherOpen] = useState(false);
  const [osd, setOsd] = useState<OsdState | null>(null);
  const [osdVisible, setOsdVisible] = useState(false);
  const osdTimerRef = useRef<number | null>(null);

  const [pinnedApps, setPinnedApps] = useState<DockAppItem[]>(loadPinnedApps);
  const [windows, setWindows] = useState<DesktopWindowState[]>([]);
  const nextZRef = useRef(20);

  const [volume, setVolume] = useState(65);
  const [appVolume, setAppVolume] = useState(85);
  const [muted, setMuted] = useState(false);
  const [dndOn, setDndOn] = useState(false);

  const [batteryPct, setBatteryPct] = useState<number | null>(null);
  const [batteryCharging, setBatteryCharging] = useState(false);

  const [display, setDisplay] = useState<DisplayState>({
    target: "edp",
    brightness: 88,
    extBrightness: 75,
    extraDim: 0,
    contrastPct: 100,
    nightOn: false,
    nightSchedule: false,
    kelvin: 4200,
    restMode: false,
    preset: "custom",
  });

  const [settings, setSettings] = useState<SystemSettingsState>(() => {
    try {
      const savedWall = localStorage.getItem("minato-web-wallpaper");
      const savedPin = localStorage.getItem("minato-web-pinned");
      const savedHide = localStorage.getItem("minato-web-dock-autohide");
      const savedBarHide = localStorage.getItem("minato-web-bar-autohide");
      const savedNotifications = localStorage.getItem("minato-web-notifications");
      const savedOsd = localStorage.getItem("minato-web-osd");
      return {
        energyProfile: "balanced",
        refreshRateHz: 60,
        kbdLevel: 1,
        touchpadEnabled: true,
        touchpadTap: true,
        caffeineOn: false,
        darkMode: true,
        dockAutoHide: savedHide === "1",
        barAutoHide: savedBarHide === "1",
        panelPinned: savedPin === "1",
        notificationsEnabled: savedNotifications === "1",
        osdEnabled: savedOsd === "1",
        wallpaper: savedWall || "wp_azul.jpg",
      };
    } catch {
      return {
        energyProfile: "balanced",
        refreshRateHz: 60,
        kbdLevel: 1,
        touchpadEnabled: true,
        touchpadTap: true,
        caffeineOn: false,
        darkMode: true,
        dockAutoHide: false,
        barAutoHide: false,
        panelPinned: false,
        notificationsEnabled: false,
        osdEnabled: false,
        wallpaper: "wp_azul.jpg",
      };
    }
  });

  const [airplaneOn, setAirplaneOn] = useState(false);
  const [wifiRadio, setWifiRadio] = useState(true);
  const [wifiAutoConnect, setWifiAutoConnect] = useState(true);
  const [networks, setNetworks] = useState<WifiNetwork[]>(INITIAL_WIFI_NETWORKS);
  const [connectedSsid, setConnectedSsid] = useState<string | null>("MINATO_5G_Lab");
  const [hotspotActive, setHotspotActive] = useState(false);
  const [hotspotPassword, setHotspotPassword] = useState("");

  const [btPowered, setBtPowered] = useState(true);
  const [btDiscoverable, setBtDiscoverable] = useState(false);
  const [btDevices, setBtDevices] = useState<BluetoothDevice[]>(INITIAL_BT_DEVICES);

  const [trackIndex, setTrackIndex] = useState(0);
  const [isPlaying, setIsPlaying] = useState(false);
  const [progressSec, setProgressSec] = useState(0);
  const [shuffle, setShuffle] = useState(false);
  const [loopMode, setLoopMode] = useState<LoopMode>("Playlist");
  const [sourceMode, setSourceMode] = useState<AudioSourceMode>("auto");
  const [audioSink, setAudioSink] = useState<AudioSinkMode>("speakers");
  const [visualizerMode, setVisualizerMode] = useState<"bars" | "wave">("bars");
  const [eqPreset, setEqPreset] = useState<EqPresetId>("flat");
  const [eqBands, setEqBands] = useState<[number, number, number, number, number]>([0, 0, 0, 0, 0]);
  const [sleepMinutesLeft, setSleepMinutesLeft] = useState<number | null>(null);
  const [likedIds, setLikedIds] = useState<string[]>(() => {
    try {
      const raw = localStorage.getItem("minato-web-liked");
      return raw ? (JSON.parse(raw) as string[]) : ["neon-rain"];
    } catch {
      return ["neon-rain"];
    }
  });
  const [historyTitles, setHistoryTitles] = useState<string[]>(() => {
    try {
      const raw = localStorage.getItem("minato-web-history");
      return raw ? (JSON.parse(raw) as string[]) : [];
    } catch {
      return [];
    }
  });

  const audioCtxRef = useRef<AudioContext | null>(null);
  const oscNodesRef = useRef<OscillatorNode[]>([]);
  const gainNodeRef = useRef<GainNode | null>(null);

  const stopSynth = useCallback(() => {
    for (const osc of oscNodesRef.current) {
      try {
        osc.stop();
        osc.disconnect();
      } catch {
        // Ignore already stopped oscillator
      }
    }
    oscNodesRef.current = [];
  }, []);

  const startSynth = useCallback(
    (chordHz: number[], sysVol: number, appVol: number, isMuted: boolean) => {
      stopSynth();
      try {
        const AudioCtx = window.AudioContext;
        if (!AudioCtx) return;
        if (!audioCtxRef.current) {
          audioCtxRef.current = new AudioCtx();
        }
        const ctx = audioCtxRef.current;
        if (ctx.state === "suspended") {
          void ctx.resume();
        }
        const gain = ctx.createGain();
        const level = isMuted ? 0 : (sysVol / 100) * (appVol / 100) * 0.04;
        gain.gain.setValueAtTime(level, ctx.currentTime);
        gain.connect(ctx.destination);
        gainNodeRef.current = gain;

        oscNodesRef.current = chordHz.map((freq) => {
          const osc = ctx.createOscillator();
          osc.type = "sine";
          osc.frequency.setValueAtTime(freq, ctx.currentTime);
          osc.connect(gain);
          osc.start();
          return osc;
        });
      } catch {
        // AudioContext blocked or unavailable
      }
    },
    [stopSynth]
  );

  useEffect(() => {
    if (isPlaying) {
      startSynth(INITIAL_TRACKS[trackIndex].chordHz, volume, appVolume, muted);
    } else {
      stopSynth();
    }
    return () => stopSynth();
  }, [isPlaying, trackIndex, startSynth, stopSynth, volume, appVolume, muted]);

  useEffect(() => {
    if (!isPlaying) return;
    const id = window.setInterval(() => {
      setProgressSec((prev) => {
        const dur = INITIAL_TRACKS[trackIndex].durationSec;
        if (prev + 1 >= dur) {
          if (loopMode === "Track") return 0;
          if (loopMode === "None" && !shuffle && trackIndex === INITIAL_TRACKS.length - 1) {
            setIsPlaying(false);
            return 0;
          }
          setTrackIndex((curr) =>
            shuffle
              ? Math.floor(Math.random() * INITIAL_TRACKS.length)
              : (curr + 1) % INITIAL_TRACKS.length
          );
          return 0;
        }
        return prev + 1;
      });
    }, 1000);
    return () => window.clearInterval(id);
  }, [isPlaying, trackIndex, loopMode, shuffle]);

  useEffect(() => {
    if (sleepMinutesLeft === null) return;
    const id = window.setInterval(() => {
      setSleepMinutesLeft((prev) => {
        if (prev === null) return null;
        if (prev <= 1) {
          setIsPlaying(false);
          return null;
        }
        return prev - 1;
      });
    }, 60000);
    return () => window.clearInterval(id);
  }, [sleepMinutesLeft]);

  useEffect(() => {
    const navWithBattery = navigator as Navigator & {
      getBattery?: () => Promise<{
        level: number;
        charging: boolean;
        addEventListener: (ev: string, cb: () => void) => void;
        removeEventListener: (ev: string, cb: () => void) => void;
      }>;
    };
    if (!navWithBattery.getBattery) return;
    let active = true;
    navWithBattery
      .getBattery()
      .then((bat) => {
        if (!active) return;
        const sync = () => {
          setBatteryPct(Math.round(bat.level * 100));
          setBatteryCharging(bat.charging);
        };
        sync();
        bat.addEventListener("levelchange", sync);
        bat.addEventListener("chargingchange", sync);
      })
      .catch(() => {
        // Battery API unavailable
      });
    return () => {
      active = false;
    };
  }, []);

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.ctrlKey && e.code === "Space") {
        e.preventDefault();
        setLauncherOpen((prev) => !prev);
      } else if (e.key === "Escape") {
        if (launcherOpen) {
          setLauncherOpen(false);
        } else if (notifPanelOpen) {
          setNotifPanelOpen(false);
        } else if (drawerOpen) {
          setDrawerOpen(false);
        } else if (controlCenterOpen && !settings.panelPinned) {
          setControlCenterOpen(false);
        }
      } else if (controlCenterOpen && (e.key === "ArrowLeft" || e.key === "ArrowRight")) {
        const tag = (e.target as HTMLElement | null)?.tagName;
        if (tag === "INPUT" || tag === "TEXTAREA" || tag === "SELECT") return;
        const idx = TAB_ORDER.indexOf(activeTab);
        const nextIdx =
          e.key === "ArrowRight"
            ? Math.min(TAB_ORDER.length - 1, idx + 1)
            : Math.max(0, idx - 1);
        setActiveTab(TAB_ORDER[nextIdx]);
      }
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [drawerOpen, controlCenterOpen, settings.panelPinned, activeTab, launcherOpen, notifPanelOpen]);

  const recordTrackPlay = (idx: number) => {
    const t = INITIAL_TRACKS[idx];
    const entry = `${t.title} — ${t.artist}`;
    setHistoryTitles((prev) => {
      const updated = [entry, ...prev.filter((x) => x !== entry)].slice(0, 12);
      try {
        localStorage.setItem("minato-web-history", JSON.stringify(updated));
      } catch {
        // Ignore storage error
      }
      return updated;
    });
  };

  const persistPinned = (next: DockAppItem[]) => {
    try {
      localStorage.setItem(
        "minato-web-pinned-apps",
        JSON.stringify(next.map((a) => a.appKey))
      );
    } catch {
      // Ignore storage error
    }
  };

  const launchApp = (app: DockAppItem) => {
    if (!settings.panelPinned) {
      setControlCenterOpen(false);
    }
    setWindows((prev) => {
      const existing = prev.find(
        (w) => w.appKey === app.appKey && w.workspace === currentWorkspace
      );
      const nextZ = ++nextZRef.current;
      if (existing) {
        return prev.map((w) =>
          w.appKey === app.appKey && w.workspace === currentWorkspace
            ? { ...w, minimized: false, zIndex: nextZ }
            : w
        );
      }
      const offset = (prev.length % 5) * 28;
      return [
        ...prev,
        {
          id: app.id,
          appKey: app.appKey,
          name: app.name,
          icon: app.icon,
          accent: app.accent,
          command: app.command,
          workspace: currentWorkspace,
          minimized: false,
          x: 64 + offset,
          y: 88 + offset,
          zIndex: nextZ,
        },
      ];
    });
  };

  const closeAppWindow = (appKey: string) => {
    setWindows((prev) =>
      prev.filter((w) => !(w.appKey === appKey && w.workspace === currentWorkspace))
    );
  };

  const handleMovePinned = (fromIdx: number, toIdx: number) => {
    setPinnedApps((prev) => {
      if (
        fromIdx < 0 ||
        toIdx < 0 ||
        fromIdx >= prev.length ||
        toIdx >= prev.length ||
        fromIdx === toIdx
      ) {
        return prev;
      }
      const next = [...prev];
      const [moved] = next.splice(fromIdx, 1);
      next.splice(toIdx, 0, moved);
      persistPinned(next);
      return next;
    });
  };

  const handlePinApp = (app: DockAppItem) => {
    setPinnedApps((prev) => {
      if (prev.some((x) => x.appKey === app.appKey)) return prev;
      const next = [...prev, app];
      persistPinned(next);
      return next;
    });
  };

  const handleUnpinApp = (appKey: string) => {
    setPinnedApps((prev) => {
      const next = prev.filter((x) => x.appKey !== appKey);
      persistPinned(next);
      return next;
    });
  };

  const handleResetPinned = () => {
    setPinnedApps(INITIAL_PINNED_APPS);
    persistPinned(INITIAL_PINNED_APPS);
  };

  const updateSettings = (patch: Partial<SystemSettingsState>) => {
    if (patch.notificationsEnabled === true && !settings.notificationsEnabled) {
      const welcome: MinatoNotification = {
        id: `minato-bienvenida-${Date.now()}`,
        app: "MINATO",
        title: "Notificaciones activadas",
        body: "Así se verán los avisos de MINATO en tu escritorio.",
        timeLabel: "ahora",
        urgency: "normal",
        actions: ["Entendido"],
        read: false,
      };
      setNotifications((prev) => [welcome, ...prev]);
      if (!dndOn) setPopupIds((prev) => [welcome.id, ...prev]);
    } else if (patch.notificationsEnabled === false && settings.notificationsEnabled) {
      setPopupIds([]);
    }
    setSettings((prev) => {
      const next = { ...prev, ...patch };
      try {
        localStorage.setItem("minato-web-wallpaper", next.wallpaper);
        localStorage.setItem("minato-web-pinned", next.panelPinned ? "1" : "0");
        localStorage.setItem("minato-web-dock-autohide", next.dockAutoHide ? "1" : "0");
        localStorage.setItem("minato-web-bar-autohide", next.barAutoHide ? "1" : "0");
        localStorage.setItem("minato-web-notifications", next.notificationsEnabled ? "1" : "0");
        localStorage.setItem("minato-web-osd", next.osdEnabled ? "1" : "0");
      } catch {
        // Ignore storage error
      }
      return next;
    });
  };

  const updateDisplay = (patch: Partial<DisplayState>) => {
    setDisplay((prev) => ({ ...prev, ...patch }));
  };

  const toggleAirplane = () => {
    setAirplaneOn((prev) => {
      const next = !prev;
      if (next) {
        setWifiRadio(false);
        setConnectedSsid(null);
        setHotspotActive(false);
        setBtPowered(false);
      } else {
        setWifiRadio(true);
        setConnectedSsid("MINATO_5G_Lab");
        setBtPowered(true);
      }
      return next;
    });
  };

  /* --- Esenciales: notificaciones, lanzador y OSD --- */
  const dismissPopup = useCallback((id: string) => {
    setPopupIds((prev) => prev.filter((x) => x !== id));
    setNotifications((prev) => prev.map((n) => (n.id === id ? { ...n, read: true } : n)));
  }, []);

  const handleNotificationAction = useCallback((id: string) => {
    setPopupIds((prev) => prev.filter((x) => x !== id));
    setNotifications((prev) => prev.filter((n) => n.id !== id));
  }, []);

  const removeNotification = useCallback((id: string) => {
    setPopupIds((prev) => prev.filter((x) => x !== id));
    setNotifications((prev) => prev.filter((n) => n.id !== id));
  }, []);

  const toggleDnd = () => {
    if (!dndOn) setPopupIds([]);
    setDndOn((d) => !d);
  };

  const openNotificationPanel = () => {
    setNotifPanelOpen((prev) => {
      if (!prev) {
        setPopupIds([]);
        setNotifications((items) => items.map((n) => ({ ...n, read: true })));
      }
      return !prev;
    });
  };

  const unreadNotifications = notifications.filter((n) => !n.read).length;
  const popupNotifications =
    settings.notificationsEnabled && !dndOn
      ? notifications.filter((n) => popupIds.includes(n.id))
      : [];

  // Si las notificaciones ya estaban activadas al cargar, muestra un aviso de ejemplo.
  const mountPopupShownRef = useRef(false);
  useEffect(() => {
    if (mountPopupShownRef.current) return;
    mountPopupShownRef.current = true;
    if (settings.notificationsEnabled && INITIAL_NOTIFICATIONS.length > 0) {
      setPopupIds([INITIAL_NOTIFICATIONS[0].id]);
    }
    // Solo al montar: settings inicial ya trae lo persistido.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // OSD: detecta cambios de volumen/brillo comparando con el valor previo
  // (nunca al montar ni al encender el toggle).
  const osdBrightness = display.target === "hdmi" ? display.extBrightness : display.brightness;
  const osdPrevRef = useRef<{ volume: number; muted: boolean; brightness: number } | null>(null);
  useEffect(() => {
    const prev = osdPrevRef.current;
    osdPrevRef.current = { volume, muted, brightness: osdBrightness };
    if (!prev || !settings.osdEnabled) return;
    let next: OsdState | null = null;
    if (prev.volume !== volume || prev.muted !== muted) {
      next = { kind: "volume", value: volume, muted };
    } else if (prev.brightness !== osdBrightness) {
      next = { kind: "brightness", value: osdBrightness };
    }
    if (!next) return;
    setOsd(next);
    setOsdVisible(true);
    if (osdTimerRef.current !== null) window.clearTimeout(osdTimerRef.current);
    osdTimerRef.current = window.setTimeout(() => setOsdVisible(false), 1400);
  }, [volume, muted, osdBrightness, settings.osdEnabled]);

  useEffect(
    () => () => {
      if (osdTimerRef.current !== null) window.clearTimeout(osdTimerRef.current);
    },
    []
  );

  const dolphinApp = useMemo(
    () =>
      INITIAL_PINNED_APPS.find((a) => a.id === "dolphin") ??
      APP_CATALOG.find((a) => a.id === "dolphin") ??
      INITIAL_PINNED_APPS[0],
    []
  );

  const systemSettingsApp = useMemo(
    () =>
      INITIAL_PINNED_APPS.find((a) => a.id === "systemsettings") ??
      APP_CATALOG.find((a) => a.id === "systemsettings") ??
      INITIAL_PINNED_APPS[INITIAL_PINNED_APPS.length - 1],
    []
  );

  const btPrimaryName = useMemo(() => {
    if (!btPowered) return null;
    const active = btDevices.find((d) => d.paired && d.connected);
    return active?.name ?? null;
  }, [btPowered, btDevices]);

  const effectiveBrightness = Math.max(
    18,
    Math.round(
      (display.target === "hdmi" ? display.extBrightness : display.brightness) *
        (1 - display.extraDim * 0.008)
    )
  );
  const nightOpacity = display.nightOn
    ? Math.max(0, Math.min(0.42, ((6500 - display.kelvin) / 3800) * 0.36))
    : 0;

  return (
    <div
      className={`relative h-screen w-screen overflow-hidden select-none ${
        settings.darkMode ? "bg-[#090B14]" : "bg-[#161C30]/43"
      }`}
      style={{
        filter: `brightness(${effectiveBrightness / 100}) contrast(${display.contrastPct / 100})`,
      }}
    >
      <img
        src={`${import.meta.env.BASE_URL}wallpapers/${settings.wallpaper}`}
        alt={`Fondo de pantalla ${settings.wallpaper}`}
        referrerPolicy="no-referrer"
        className="pointer-events-none absolute inset-0 h-full w-full object-cover transition-opacity duration-300"
      />
      <div
        className={`pointer-events-none absolute inset-0 bg-gradient-to-b ${
          settings.darkMode
            ? "from-[#090B14]/46 via-[#090B14]/15 to-[#090B14]/75"
            : "from-[#161C30]/28 via-transparent to-[#090B14]/34"
        }`}
        aria-hidden="true"
      />

      {nightOpacity > 0 && (
        <div
          aria-hidden="true"
          style={{ backgroundColor: `rgba(255, 138, 43, ${nightOpacity})` }}
          className="pointer-events-none fixed inset-0 z-50 transition-colors duration-200"
        />
      )}

      <TopBar
        autoHide={settings.barAutoHide}
        currentWorkspace={currentWorkspace}
        onSelectWorkspace={setCurrentWorkspace}
        controlCenterOpen={controlCenterOpen}
        onToggleControlCenter={() => setControlCenterOpen((prev) => !prev)}
        volume={volume}
        muted={muted}
        wifiConnected={wifiRadio && !airplaneOn && connectedSsid !== null}
        wifiSsid={airplaneOn ? "Modo avión" : (connectedSsid ?? "Desconectado")}
        batteryPct={batteryPct}
        batteryCharging={batteryCharging}
        notificationsEnabled={settings.notificationsEnabled}
        unreadNotifications={unreadNotifications}
        dndOn={dndOn}
        onOpenNotifications={openNotificationPanel}
        onOpenLauncher={() => setLauncherOpen(true)}
      />

      <ControlCenter
        open={controlCenterOpen}
        activeTab={activeTab}
        onSelectTab={setActiveTab}
        panelPinned={settings.panelPinned}
        onTogglePin={() => updateSettings({ panelPinned: !settings.panelPinned })}
        onClose={() => setControlCenterOpen(false)}
        onLock={() => setLocked(true)}
        onResetSession={() => {
          setWindows([]);
          setCurrentWorkspace(1);
          setActiveTab("overview");
          setControlCenterOpen(true);
        }}
      >
        {activeTab === "overview" && (
          <OverviewTab
            volume={volume}
            muted={muted}
            onChangeVolume={(v) => {
              setVolume(v);
              if (v > 0 && muted) setMuted(false);
            }}
            onToggleMute={() => setMuted((m) => !m)}
            display={display}
            onChangeBrightness={(val) => updateDisplay({ brightness: val, preset: "custom" })}
            currentTrack={INITIAL_TRACKS[trackIndex]}
            isPlaying={isPlaying}
            progressSec={progressSec}
            onSeekTrack={setProgressSec}
            onTogglePlay={() => {
              const next = !isPlaying;
              setIsPlaying(next);
              if (next) recordTrackPlay(trackIndex);
            }}
            onPrevTrack={() => {
              const prevIdx =
                (trackIndex - 1 + INITIAL_TRACKS.length) % INITIAL_TRACKS.length;
              setTrackIndex(prevIdx);
              setProgressSec(0);
              if (isPlaying) recordTrackPlay(prevIdx);
            }}
            onNextTrack={() => {
              const nextIdx = (trackIndex + 1) % INITIAL_TRACKS.length;
              setTrackIndex(nextIdx);
              setProgressSec(0);
              if (isPlaying) recordTrackPlay(nextIdx);
            }}
            onOpenTab={(t) => setActiveTab(t)}
            onLaunchDolphin={() => {
              if (dolphinApp) launchApp(dolphinApp);
            }}
            wifiConnected={wifiRadio && !airplaneOn && connectedSsid !== null}
            wifiSsid={airplaneOn ? "Modo avión" : (connectedSsid ?? "Desconectado")}
            onToggleWifi={() => {
              if (airplaneOn) setAirplaneOn(false);
              setWifiRadio((r) => {
                const next = !r;
                if (!next) setConnectedSsid(null);
                else if (!connectedSsid) setConnectedSsid("MINATO_5G_Lab");
                return next;
              });
            }}
            btPowered={btPowered && !airplaneOn}
            btPrimaryName={btPrimaryName}
            onToggleBt={() => {
              if (airplaneOn) setAirplaneOn(false);
              setBtPowered((p) => !p);
            }}
            airplaneOn={airplaneOn}
            onToggleAirplane={toggleAirplane}
            dndOn={dndOn}
            onToggleDnd={toggleDnd}
            batteryPct={batteryPct}
            batteryCharging={batteryCharging}
          />
        )}

        {activeTab === "music" && (
          <MusicTab
            tracks={INITIAL_TRACKS}
            currentIndex={trackIndex}
            isPlaying={isPlaying}
            progressSec={progressSec}
            shuffle={shuffle}
            loopMode={loopMode}
            systemVolume={volume}
            appVolume={appVolume}
            sourceMode={sourceMode}
            audioSink={audioSink}
            visualizerMode={visualizerMode}
            eqPreset={eqPreset}
            eqBands={eqBands}
            likedIds={likedIds}
            historyTitles={historyTitles}
            sleepMinutesLeft={sleepMinutesLeft}
            onSelectTrack={(idx) => {
              setTrackIndex(idx);
              setProgressSec(0);
              setIsPlaying(true);
              recordTrackPlay(idx);
            }}
            onTogglePlay={() => {
              const next = !isPlaying;
              setIsPlaying(next);
              if (next) recordTrackPlay(trackIndex);
            }}
            onPrev={() => {
              const prevIdx =
                (trackIndex - 1 + INITIAL_TRACKS.length) % INITIAL_TRACKS.length;
              setTrackIndex(prevIdx);
              setProgressSec(0);
              if (isPlaying) recordTrackPlay(prevIdx);
            }}
            onNext={() => {
              const nextIdx = shuffle
                ? Math.floor(Math.random() * INITIAL_TRACKS.length)
                : (trackIndex + 1) % INITIAL_TRACKS.length;
              setTrackIndex(nextIdx);
              setProgressSec(0);
              if (isPlaying) recordTrackPlay(nextIdx);
            }}
            onSeek={setProgressSec}
            onToggleShuffle={() => setShuffle((s) => !s)}
            onSetLoopMode={setLoopMode}
            onCycleLoop={() =>
              setLoopMode((m) =>
                m === "None" ? "Playlist" : m === "Playlist" ? "Track" : "None"
              )
            }
            onChangeSystemVolume={(v) => {
              setVolume(v);
              if (v > 0 && muted) setMuted(false);
            }}
            onChangeAppVolume={setAppVolume}
            onChangeSourceMode={setSourceMode}
            onChangeAudioSink={setAudioSink}
            onChangeVisualizerMode={setVisualizerMode}
            onApplyEqPreset={(preset) => {
              setEqPreset(preset);
              setEqBands([...EQ_PRESETS[preset].bands]);
            }}
            onChangeEqBand={(idx, gain) => {
              setEqPreset("custom");
              setEqBands((prev) => {
                const next = [...prev] as [number, number, number, number, number];
                next[idx] = Math.max(-6, Math.min(6, gain));
                return next;
              });
            }}
            onToggleLike={(id) => {
              setLikedIds((prev) => {
                const next = prev.includes(id)
                  ? prev.filter((x) => x !== id)
                  : [...prev, id];
                try {
                  localStorage.setItem("minato-web-liked", JSON.stringify(next));
                } catch {
                  // Ignore storage error
                }
                return next;
              });
            }}
            onSetSleepTimer={setSleepMinutesLeft}
          />
        )}

        {activeTab === "brightness" && (
          <BrightnessTab
            display={display}
            refreshRateHz={settings.refreshRateHz}
            onUpdate={updateDisplay}
            onApplyPreset={(preset) => {
              if (preset === "study") {
                updateDisplay({
                  preset,
                  restMode: false,
                  extraDim: 0,
                  brightness: 88,
                  nightOn: false,
                  kelvin: 6000,
                });
              } else if (preset === "reading") {
                updateDisplay({
                  preset,
                  restMode: false,
                  extraDim: 0,
                  brightness: 56,
                  nightOn: true,
                  kelvin: 4100,
                });
              } else if (preset === "cinema") {
                updateDisplay({
                  preset,
                  restMode: false,
                  extraDim: 10,
                  brightness: 42,
                  nightOn: false,
                  kelvin: 5200,
                });
              } else {
                updateDisplay({
                  preset,
                  restMode: true,
                  extraDim: 18,
                  brightness: 20,
                  nightOn: true,
                  kelvin: 3200,
                });
              }
            }}
            onToggleRestMode={() => {
              if (!display.restMode) {
                updateDisplay({
                  restMode: true,
                  preset: "night",
                  extraDim: 15,
                  brightness: 20,
                  nightOn: true,
                  kelvin: 3500,
                });
              } else {
                updateDisplay({
                  restMode: false,
                  preset: "custom",
                  extraDim: 0,
                  brightness: 80,
                  nightOn: false,
                  kelvin: 4200,
                });
              }
            }}
            onReset={() =>
              updateDisplay({
                restMode: false,
                preset: "custom",
                extraDim: 0,
                contrastPct: 100,
                brightness: 88,
                extBrightness: 75,
                nightOn: false,
                nightSchedule: false,
                kelvin: 4200,
              })
            }
          />
        )}

        {activeTab === "wifi" && (
          <WifiTab
            radioOn={wifiRadio}
            airplaneOn={airplaneOn}
            autoConnectOn={wifiAutoConnect}
            onToggleRadio={() => {
              if (airplaneOn) setAirplaneOn(false);
              setWifiRadio((r) => {
                const next = !r;
                if (!next) setConnectedSsid(null);
                else if (!connectedSsid) setConnectedSsid("MINATO_5G_Lab");
                return next;
              });
            }}
            onToggleAirplane={toggleAirplane}
            onToggleAutoConnect={() => setWifiAutoConnect((a) => !a)}
            networks={networks}
            connectedSsid={connectedSsid}
            onConnect={(ssid, pass) => {
              if (pass !== undefined && pass.length < 8) {
                return "Error de autenticación: la clave requiere al menos 8 caracteres.";
              }
              setNetworks((prev) => {
                const exists = prev.some((n) => n.ssid === ssid);
                if (!exists) {
                  return [
                    {
                      ssid,
                      band: "5 GHz",
                      signal: 84,
                      security: pass ? "WPA2" : "Abierta",
                      saved: true,
                      password: pass,
                      dnsPreset: "auto",
                    },
                    ...prev,
                  ];
                }
                if (pass !== undefined) {
                  return prev.map((n) =>
                    n.ssid === ssid ? { ...n, saved: true, password: pass } : n
                  );
                }
                return prev;
              });
              setConnectedSsid(ssid);
              return null;
            }}
            onDisconnect={() => setConnectedSsid(null)}
            onForgetNetwork={(ssid) => {
              setNetworks((prev) =>
                prev.map((n) =>
                  n.ssid === ssid ? { ...n, saved: false, password: "" } : n
                )
              );
              if (connectedSsid === ssid) setConnectedSsid(null);
            }}
            onSetDnsPreset={(ssid, preset) => {
              setNetworks((prev) =>
                prev.map((n) => (n.ssid === ssid ? { ...n, dnsPreset: preset } : n))
              );
            }}
            hotspotActive={hotspotActive}
            hotspotPassword={hotspotPassword}
            onToggleHotspot={() => {
              if (hotspotActive) {
                setHotspotActive(false);
                setHotspotPassword("");
              } else {
                setHotspotPassword(generateEphemeralKey(12));
                setHotspotActive(true);
              }
            }}
          />
        )}

        {activeTab === "bluetooth" && (
          <BluetoothTab
            powered={btPowered && !airplaneOn}
            discoverable={btDiscoverable}
            onTogglePower={() => {
              if (airplaneOn) setAirplaneOn(false);
              setBtPowered((p) => !p);
            }}
            onToggleDiscoverable={() => setBtDiscoverable((d) => !d)}
            devices={btDevices}
            onToggleConnect={(id) =>
              setBtDevices((prev) =>
                prev.map((d) =>
                  d.id === id ? { ...d, paired: true, connected: !d.connected } : d
                )
              )
            }
            onToggleTrust={(id) =>
              setBtDevices((prev) =>
                prev.map((d) => (d.id === id ? { ...d, trusted: !d.trusted } : d))
              )
            }
            onSetProfile={(id, profile) =>
              setBtDevices((prev) =>
                prev.map((d) => (d.id === id ? { ...d, profile } : d))
              )
            }
            onForgetDevice={(id) =>
              setBtDevices((prev) =>
                prev.map((d) =>
                  d.id === id
                    ? { ...d, paired: false, connected: false, trusted: false }
                    : d
                )
              )
            }
          />
        )}

        {activeTab === "settings" && (
          <SettingsTab
            settings={settings}
            onUpdate={updateSettings}
            onReloadPreview={() => {
              setWindows([]);
              setCurrentWorkspace(1);
              setActiveTab("overview");
              setControlCenterOpen(true);
            }}
            onLaunchSystemSettings={() => {
              if (systemSettingsApp) launchApp(systemSettingsApp);
            }}
          />
        )}
      </ControlCenter>

      <DesktopWindows
        windows={windows}
        pinnedApps={pinnedApps}
        catalogApps={APP_CATALOG}
        currentWorkspace={currentWorkspace}
        onFocus={(appKey) =>
          setWindows((prev) =>
            prev.map((w) =>
              w.appKey === appKey && w.workspace === currentWorkspace
                ? { ...w, zIndex: ++nextZRef.current }
                : w
            )
          )
        }
        onMinimize={(appKey) =>
          setWindows((prev) =>
            prev.map((w) =>
              w.appKey === appKey && w.workspace === currentWorkspace
                ? { ...w, minimized: true }
                : w
            )
          )
        }
        onClose={closeAppWindow}
        onOpenSettingsTab={(tab) => {
          setActiveTab(tab);
          setControlCenterOpen(true);
        }}
        drawerOpen={drawerOpen}
        onCloseDrawer={() => setDrawerOpen(false)}
        onLaunchApp={launchApp}
        onPinApp={handlePinApp}
        onUnpinApp={handleUnpinApp}
        onResetPinned={handleResetPinned}
        locked={locked}
        onUnlock={() => setLocked(false)}
      />

      <Dock
        pinnedApps={pinnedApps}
        allApps={APP_CATALOG}
        windows={windows}
        currentWorkspace={currentWorkspace}
        autoHide={settings.dockAutoHide}
        drawerOpen={drawerOpen}
        onLaunchApp={launchApp}
        onCloseApp={closeAppWindow}
        onToggleDrawer={() => setDrawerOpen((prev) => !prev)}
        onMovePinned={handleMovePinned}
        onPinApp={handlePinApp}
        onUnpinApp={handleUnpinApp}
      />

      <NotificationPopups
        items={popupNotifications}
        onDismiss={dismissPopup}
        onAction={handleNotificationAction}
      />
      <NotificationPanel
        open={notifPanelOpen}
        enabled={settings.notificationsEnabled}
        items={notifications}
        dndOn={dndOn}
        onToggleDnd={toggleDnd}
        onClearAll={() => {
          setNotifications([]);
          setPopupIds([]);
        }}
        onRemove={removeNotification}
        onAction={handleNotificationAction}
        onClose={() => setNotifPanelOpen(false)}
      />
      <LauncherOverlay
        open={launcherOpen}
        apps={APP_CATALOG}
        onClose={() => setLauncherOpen(false)}
        onLaunch={(app) => {
          setLauncherOpen(false);
          launchApp(app);
        }}
      />
      <OsdOverlay osd={osd} visible={osdVisible} />
    </div>
  );
}

export default App;
