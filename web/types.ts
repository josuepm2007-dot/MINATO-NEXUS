export type TabId =
  | "overview"
  | "music"
  | "brightness"
  | "wifi"
  | "bluetooth"
  | "settings";

export type AppId =
  | "spotify"
  | "konsole"
  | "vscode"
  | "dolphin"
  | "kate"
  | "systemsettings"
  | "firefox"
  | string;

export interface RawConfigApp {
  name: string;
  genericName?: string;
  icon: string;
  command: string[];
  desktopId?: string;
  wmClass?: string;
  categories?: string[];
}

export interface DockAppItem {
  id: AppId;
  appKey: string;
  name: string;
  genericName: string;
  icon: string;
  command: string[];
  desktopId: string;
  wmClass: string;
  categories: string[];
  description: string;
  accent: string;
}

export interface DesktopWindowState {
  id: AppId;
  appKey: string;
  name: string;
  icon: string;
  accent: string;
  command: string[];
  workspace: number;
  minimized: boolean;
  x: number;
  y: number;
  zIndex: number;
}

export type AudioSourceMode = "auto" | "spotify" | "firefox" | "elisa";
export type AudioSinkMode = "speakers" | "bluetooth" | "hdmi";
export type LoopMode = "None" | "Playlist" | "Track";
export type EqPresetId = "flat" | "bass" | "vocal" | "night" | "custom";

export interface TrackItem {
  id: string;
  title: string;
  artist: string;
  album: string;
  durationSec: number;
  freqHz: number;
  chordHz: number[];
  lyrics: string[];
}

export interface WifiNetwork {
  ssid: string;
  band: "2.4 GHz" | "5 GHz";
  signal: number;
  security: string;
  saved: boolean;
  password?: string;
  dnsPreset?: "auto" | "cloudflare" | "google";
}

export interface BluetoothDevice {
  id: string;
  mac: string;
  name: string;
  category: "audio" | "input" | "phone";
  battery?: number;
  rssi?: number;
  paired: boolean;
  connected: boolean;
  trusted: boolean;
  profile: "a2dp" | "hfp";
}

export interface DisplayState {
  target: "edp" | "hdmi" | "sync";
  brightness: number;
  extBrightness: number;
  extraDim: number;
  contrastPct: number;
  nightOn: boolean;
  nightSchedule: boolean;
  kelvin: number;
  restMode: boolean;
  preset: "custom" | "study" | "reading" | "cinema" | "night";
}

export interface SystemSettingsState {
  energyProfile: "power-saver" | "balanced" | "performance";
  refreshRateHz: 60 | 48;
  kbdLevel: 0 | 1 | 2;
  touchpadEnabled: boolean;
  touchpadTap: boolean;
  caffeineOn: boolean;
  darkMode: boolean;
  dockAutoHide: boolean;
  barAutoHide: boolean;
  panelPinned: boolean;
  osdEnabled: boolean;
  clipboardHistoryEnabled: boolean;
  wallpaper: string;
}

export interface WeatherState {
  tempC: number;
  description: string;
  condition: "clear" | "partly-cloudy" | "cloudy" | "rain" | "storm";
  forecast: { day: string; condition: "clear" | "partly-cloudy" | "cloudy" | "rain" | "storm"; tempLabel: string }[];
  sourceLabel: "Ejemplo local";
  loading: boolean;
}
