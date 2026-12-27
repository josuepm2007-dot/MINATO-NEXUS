import {
  BluetoothDevice,
  DockAppItem,
  EqPresetId,
  RawConfigApp,
  TrackItem,
  WeatherState,
  WifiNetwork,
} from "../types";

// BEGIN GENERATED TOKENS — desde design/tokens.json, no editar a mano.
// Imagen de fondo de cada módulo: la ruta vive en design/tokens.json
// (moduleBackgrounds); el archivo es el mismo que usa QML porque Vite
// sirve resources/ como publicDir. Intensidad: --module-bg-opacity.
// MODULE_BG_STYLE: fondo general de módulos ('gradient' por defecto,
// 'image' imagen atenuada, 'pattern' puntos neón); se cambia en
// design/tokens.json (moduleBackgroundStyle.style) y se regenera.
export const MODULE_BG_STYLE: "gradient" | "image" | "pattern" = "gradient";
// Regenerar: python3 scripts/dev/generate-tokens.py (ver docs/SYNC.md).
export const TAB_BACKGROUNDS = {
  overview: `${import.meta.env.BASE_URL}images/fondo.jpg`,
  music: `${import.meta.env.BASE_URL}images/musica.png`,
  brightness: `${import.meta.env.BASE_URL}images/brillo.png`,
  wifi: `${import.meta.env.BASE_URL}images/wifi.png`,
  bluetooth: `${import.meta.env.BASE_URL}images/blutu.png`,
  settings: `${import.meta.env.BASE_URL}images/ajustes.png`,
} as const;
// END GENERATED TOKENS

function deriveCanonicalId(raw: RawConfigApp): string {
  const desktop = (raw.desktopId ?? "").toLowerCase();
  const wm = (raw.wmClass ?? "").toLowerCase();
  const name = raw.name.toLowerCase();
  const cmdFirst = (raw.command[0] ?? "").split("/").pop()?.toLowerCase() ?? "";

  if (desktop.includes("dolphin") || cmdFirst === "dolphin" || name === "dolphin") return "dolphin";
  if (desktop.includes("konsole") || cmdFirst === "konsole" || name === "konsole") return "konsole";
  if (desktop.includes("kate") || cmdFirst === "kate" || name === "kate") return "kate";
  if (desktop.includes("spotify") || cmdFirst === "spotify" || name === "spotify") return "spotify";
  if (desktop === "code" || wm === "code" || cmdFirst === "code" || name.includes("visual studio code")) {
    return "vscode";
  }
  if (
    desktop.includes("systemsettings") ||
    cmdFirst === "systemsettings" ||
    name.includes("system settings") ||
    name.includes("configuración")
  ) {
    return "systemsettings";
  }
  if (desktop.includes("firefox") || cmdFirst === "firefox" || name === "firefox") return "firefox";

  const base = (desktop || cmdFirst || name).replace(/[^a-z0-9._-]+/g, "-");
  return base || "app";
}

function deriveAccent(id: string, index: number): string {
  switch (id) {
    case "spotify":
      return "#BF6BFF";
    case "konsole":
      return "#00E5FF";
    case "vscode":
      return "#2E9BFF";
    case "dolphin":
      return "#2E9BFF";
    case "kate":
      return "#C3CCDC";
    case "systemsettings":
      return "#9333EA";
    case "firefox":
      return "#00E5FF";
    default: {
      const palette = ["#BF6BFF", "#2E9BFF", "#00E5FF", "#C3CCDC"];
      return palette[index % palette.length];
    }
  }
}

function deriveDescription(raw: RawConfigApp, id: string): string {
  if (raw.genericName && raw.genericName.trim().length > 0) {
    return raw.genericName.trim();
  }
  switch (id) {
    case "dolphin":
      return "Gestor de archivos";
    case "konsole":
      return "Terminal del sistema";
    case "spotify":
      return "Reproductor y cola";
    case "vscode":
      return "Editor de código";
    case "kate":
      return "Editor de texto";
    case "systemsettings":
      return "Preferencias KDE";
    case "firefox":
      return "Navegador web";
    default:
      return raw.command.join(" ");
  }
}

export function buildAppKey(raw: Pick<RawConfigApp, "name" | "command">): string {
  return `${raw.name.trim().toLowerCase()}|${raw.command.join(" ")}`;
}

function normalizeApp(raw: RawConfigApp, index: number): DockAppItem {
  const id = deriveCanonicalId(raw);
  const binBase = raw.command[0]?.split("/").pop() || id;
  return {
    id,
    appKey: buildAppKey(raw),
    name: raw.name.trim(),
    genericName: (raw.genericName ?? "").trim(),
    icon: (raw.icon ?? "application-x-executable").trim(),
    command: raw.command,
    desktopId: (raw.desktopId ?? binBase).trim(),
    wmClass: (raw.wmClass ?? binBase).trim(),
    categories: Array.isArray(raw.categories) ? raw.categories : [],
    description: deriveDescription(raw, id),
    accent: deriveAccent(id, index),
  };
}

// Demo web autocontenida: apps fijadas y catálogo de ejemplo definidos aquí,
// sin importar la configuración local del shell QML (puede no existir en un
// clon limpio). Comandos por nombre, sin rutas personales.
const EXAMPLE_PINNED_APPS: RawConfigApp[] = [
  { name: "Spotify", genericName: "Música", icon: "spotify-client", command: ["spotify"], desktopId: "spotify", wmClass: "spotify", categories: ["Multimedia"] },
  { name: "Konsole", genericName: "Terminal", icon: "utilities-terminal", command: ["konsole"], desktopId: "org.kde.konsole", wmClass: "konsole", categories: ["Sistema"] },
  { name: "Visual Studio Code", genericName: "Código", icon: "vscode", command: ["code"], desktopId: "code", wmClass: "code", categories: ["Desarrollo"] },
  { name: "Dolphin", genericName: "Archivos", icon: "org.kde.dolphin", command: ["dolphin"], desktopId: "org.kde.dolphin", wmClass: "dolphin", categories: ["Sistema"] },
  { name: "Kate", genericName: "Editor de texto", icon: "kate", command: ["kate"], desktopId: "org.kde.kate", wmClass: "kate", categories: ["Desarrollo"] },
  { name: "Configuración", genericName: "Ajustes del sistema", icon: "preferences-system", command: ["systemsettings"], desktopId: "systemsettings", wmClass: "systemsettings", categories: ["Sistema"] },
  { name: "Firefox", genericName: "Navegador", icon: "firefox", command: ["firefox"], desktopId: "firefox", wmClass: "firefox", categories: ["Internet"] },
];

const EXAMPLE_CATALOG_APPS: RawConfigApp[] = [
  ...EXAMPLE_PINNED_APPS,
  { name: "Discover", genericName: "Tienda de aplicaciones", icon: "plasmadiscover", command: ["plasma-discover"], desktopId: "org.kde.discover", wmClass: "plasma-discover", categories: ["Sistema"] },
  { name: "Elisa", genericName: "Reproductor de música", icon: "elisa", command: ["elisa"], desktopId: "org.kde.elisa", wmClass: "elisa", categories: ["Multimedia"] },
  { name: "Gwenview", genericName: "Visor de imágenes", icon: "gwenview", command: ["gwenview"], desktopId: "org.kde.gwenview", wmClass: "gwenview", categories: ["Gráficos"] },
  { name: "Haruna", genericName: "Reproductor de video", icon: "haruna", command: ["haruna"], desktopId: "org.kde.haruna", wmClass: "haruna", categories: ["Multimedia"] },
  { name: "Ark", genericName: "Archivador", icon: "ark", command: ["ark"], desktopId: "org.kde.ark", wmClass: "ark", categories: ["Utilidades"] },
  { name: "KCalc", genericName: "Calculadora", icon: "kcalc", command: ["kcalc"], desktopId: "org.kde.kcalc", wmClass: "kcalc", categories: ["Utilidades"] },
  { name: "KWrite", genericName: "Editor de texto simple", icon: "kwrite", command: ["kwrite"], desktopId: "org.kde.kwrite", wmClass: "kwrite", categories: ["Utilidades"] },
  { name: "Okular", genericName: "Visor de documentos", icon: "okular", command: ["okular"], desktopId: "org.kde.okular", wmClass: "okular", categories: ["Oficina"] },
  { name: "Spectacle", genericName: "Capturas de pantalla", icon: "spectacle", command: ["spectacle"], desktopId: "org.kde.spectacle", wmClass: "spectacle", categories: ["Utilidades"] },
  { name: "KDE Connect", genericName: "Integración con el teléfono", icon: "kdeconnect", command: ["kdeconnect-app"], desktopId: "org.kde.kdeconnect.app", wmClass: "kdeconnect-app", categories: ["Internet"] },
  { name: "Monitor del sistema", genericName: "Procesos y recursos", icon: "plasma-systemmonitor", command: ["plasma-systemmonitor"], desktopId: "org.kde.plasma-systemmonitor", wmClass: "plasma-systemmonitor", categories: ["Sistema"] },
  { name: "KRunner", genericName: "Lanzador rápido", icon: "krunner", command: ["krunner"], desktopId: "org.kde.krunner", wmClass: "krunner", categories: ["Sistema"] },
  { name: "Krita", genericName: "Pintura digital", icon: "krita", command: ["krita"], desktopId: "org.kde.krita", wmClass: "krita", categories: ["Gráficos"] },
  { name: "KAlgebra", genericName: "Calculadora gráfica", icon: "kalgebra", command: ["kalgebra"], desktopId: "org.kde.kalgebra", wmClass: "kalgebra", categories: ["Ciencia y matemáticas"] },
  { name: "Cantor", genericName: "Matemáticas avanzadas", icon: "cantor", command: ["cantor"], desktopId: "org.kde.cantor", wmClass: "cantor", categories: ["Ciencia y matemáticas"] },
  { name: "KMines", genericName: "Buscaminas", icon: "kmines", command: ["kmines"], desktopId: "org.kde.kmines", wmClass: "kmines", categories: ["Juegos"] },
  { name: "KPatience", genericName: "Solitarios de cartas", icon: "kpat", command: ["kpat"], desktopId: "org.kde.kpat", wmClass: "kpat", categories: ["Juegos"] },
  { name: "LibreOffice Writer", genericName: "Procesador de textos", icon: "libreoffice-writer", command: ["libreoffice", "--writer"], desktopId: "libreoffice-writer", wmClass: "libreoffice-writer", categories: ["Oficina"] },
  { name: "Thunderbird", genericName: "Correo electrónico", icon: "thunderbird", command: ["thunderbird"], desktopId: "thunderbird", wmClass: "thunderbird", categories: ["Internet"] },
  { name: "KDevelop", genericName: "Entorno de desarrollo", icon: "kdevelop", command: ["kdevelop"], desktopId: "org.kde.kdevelop", wmClass: "kdevelop", categories: ["Desarrollo"] },
  { name: "Ayuda de KDE", genericName: "Manuales y ayuda", icon: "help-browser", command: ["khelpcenter"], desktopId: "org.kde.khelpcenter", wmClass: "khelpcenter", categories: ["Ayuda"] },
];

export const INITIAL_PINNED_APPS: DockAppItem[] = EXAMPLE_PINNED_APPS.map((item, idx) =>
  normalizeApp(item, idx)
);

export const APP_CATALOG: DockAppItem[] = EXAMPLE_CATALOG_APPS.map((item, idx) =>
  normalizeApp(item, idx)
);

export const WALLPAPERS = [
  { file: "wp_azul.jpg", label: "Azul Koi" },
  { file: "wp_luna_roja.jpg", label: "Luna Roja" },
  { file: "wp_sakura.jpg", label: "Sakura" },
  { file: "wp_lluvia.jpg", label: "Calle Lluvia" },
  { file: "wp_torii.jpg", label: "Torii Ocaso" },
  { file: "wp_cyber.jpg", label: "Neón Oscuro" },
  { file: "wp_estacion.jpg", label: "Estación Pixel" },
  { file: "wp_paraguas.jpg", label: "Shibuya" },
  { file: "wp_ramen.jpg", label: "Local Pixel" },
  { file: "wp_fuji.jpg", label: "Fuji Nieve" },
  { file: "wp_pueblo.jpg", label: "Día Japón" },
] as const;

export const EQ_PRESETS: Record<Exclude<EqPresetId, "custom">, { label: string; bands: [number, number, number, number, number] }> = {
  flat: { label: "Plano", bands: [0, 0, 0, 0, 0] },
  bass: { label: "Graves+", bands: [5, 3, 0, 1, 2] },
  vocal: { label: "Vocal", bands: [-2, 0, 4, 3, 1] },
  night: { label: "Noche", bands: [-3, -1, 1, 2, -2] },
};

export const EQ_BAND_LABELS = ["60Hz", "230Hz", "910Hz", "3.6k", "14k"] as const;

export const INITIAL_TRACKS: TrackItem[] = [
  {
    id: "neon-rain",
    title: "Shibuya Midnight Signal",
    artist: "MINATO Synth",
    album: "Wayland Sessions",
    durationSec: 184,
    freqHz: 220,
    chordHz: [220, 277.18, 329.63, 440],
    lyrics: [
      "Luces sobre el cristal húmedo de la ciudad",
      "Cada escritorio respira en calma y precisión",
      "Frecuencias suaves cruzan la noche eléctrica",
      "Sin ruido de fondo, solo pulso y dirección",
      "Reflejos en obsidiana bajo la lluvia nocturna",
    ],
  },
  {
    id: "fuji-horizon",
    title: "Dawn Over Fuji",
    artist: "Kaito Waves",
    album: "Ambient Horizon",
    durationSec: 212,
    freqHz: 196,
    chordHz: [196, 246.94, 293.66, 392],
    lyrics: [
      "Bruma clara cubriendo la ladera azul",
      "Silencio limpio antes de empezar el día",
      "Un compás estable acompaña el teclado",
      "Claridad visual en cada ventana abierta",
    ],
  },
  {
    id: "torii-echo",
    title: "Torii Echoes",
    artist: "Sakura Lo-Fi",
    album: "Kyoto Glass",
    durationSec: 165,
    freqHz: 261.63,
    chordHz: [261.63, 329.63, 392, 523.25],
    lyrics: [
      "Hojas en movimiento frente al portal rojo",
      "Notas cálidas filtradas a baja temperatura",
      "Ritmo constante para leer y programar",
      "Cierre suave hasta el próximo ciclo",
    ],
  },
];

export const INITIAL_WIFI_NETWORKS: WifiNetwork[] = [
  {
    ssid: "MINATO_5G_Lab",
    band: "5 GHz",
    signal: 92,
    security: "WPA3",
    saved: true,
    password: "clave-ejemplo-5ghz",
    dnsPreset: "auto",
  },
  {
    ssid: "Studio:Fiber_2.4",
    band: "2.4 GHz",
    signal: 78,
    security: "WPA2",
    saved: true,
    password: "fiber-24-escaped",
    dnsPreset: "cloudflare",
  },
  {
    ssid: "Cafe_Akihabara",
    band: "5 GHz",
    signal: 64,
    security: "WPA2",
    saved: false,
  },
  {
    ssid: "Guest_Public",
    band: "2.4 GHz",
    signal: 41,
    security: "Abierta",
    saved: false,
  },
];

export const INITIAL_BT_DEVICES: BluetoothDevice[] = [
  {
    id: "sony-xm5",
    mac: "E4:22:A5:91:0C:4B",
    name: "WH-1000XM5 Studio",
    category: "audio",
    battery: 84,
    rssi: -46,
    paired: true,
    connected: true,
    trusted: true,
    profile: "a2dp",
  },
  {
    id: "keychron-k3",
    mac: "DC:2C:26:48:B7:12",
    name: "Keychron K3 Pro",
    category: "input",
    battery: 68,
    rssi: -58,
    paired: true,
    connected: false,
    trusted: true,
    profile: "a2dp",
  },
  {
    id: "pixel-audio",
    mac: "A8:51:AB:30:7F:D9",
    name: "Minato Phone",
    category: "phone",
    battery: 91,
    rssi: -64,
    paired: false,
    connected: false,
    trusted: false,
    profile: "hfp",
  },
  {
    id: "logi-mx3s",
    mac: "C7:90:1E:73:22:8A",
    name: "MX Master 3S",
    category: "input",
    battery: 76,
    rssi: -61,
    paired: false,
    connected: false,
    trusted: false,
    profile: "a2dp",
  },
];

// Clima de ejemplo local de la demo (sin fetch a ninguna ubicación real).
export const FALLBACK_WEATHER: WeatherState = {
  tempC: 22,
  description: "Parcialmente nublado",
  condition: "partly-cloudy",
  forecast: [
    { day: "Hoy", condition: "partly-cloudy", tempLabel: "24°" },
    { day: "Mañ", condition: "rain", tempLabel: "21°" },
    { day: "Pas", condition: "clear", tempLabel: "23°" },
  ],
  sourceLabel: "Ejemplo local",
  loading: false,
};

/**
 * Deterministic compact 21x21 visual QR matrix matching QML WifiTab.qml makeQrMatrix.
 */
export function makeQrMatrix(payload: string): number[][] {
  const n = 21;
  const mat: number[][] = Array.from({ length: n }, () => Array(n).fill(0));
  const finder = (ox: number, oy: number) => {
    for (let y = 0; y < 7; y++) {
      for (let x = 0; x < 7; x++) {
        const edge = y === 0 || y === 6 || x === 0 || x === 6;
        const inner = y >= 2 && y <= 4 && x >= 2 && x <= 4;
        mat[oy + y][ox + x] = edge || inner ? 1 : 0;
      }
    }
  };
  finder(0, 0);
  finder(n - 7, 0);
  finder(0, n - 7);

  for (let i = 8; i < n - 8; i++) {
    mat[6][i] = i % 2 === 0 ? 1 : 0;
    mat[i][6] = i % 2 === 0 ? 1 : 0;
  }

  let h = 2166136261;
  for (let i = 0; i < payload.length; i++) {
    h ^= payload.charCodeAt(i);
    h = Math.imul(h, 16777619) >>> 0;
  }

  for (let y = 0; y < n; y++) {
    for (let x = 0; x < n; x++) {
      const inFinder =
        (x < 8 && y < 8) || (x >= n - 8 && y < 8) || (x < 8 && y >= n - 8);
      if (inFinder || x === 6 || y === 6) continue;
      h = (Math.imul(h ^ (x * 31 + y * 17), 1664525) + 1013904223) >>> 0;
      mat[y][x] = (h & 3) !== 0 ? 1 : 0;
    }
  }
  return mat;
}
