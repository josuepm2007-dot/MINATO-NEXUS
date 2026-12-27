import { useState } from "react";
import {
  Disc3,
  Heart,
  Pause,
  Play,
  Repeat,
  Shuffle,
  SkipBack,
  SkipForward,
  Speaker,
  Volume2,
} from "lucide-react";
import { EQ_BAND_LABELS, EQ_PRESETS, TAB_BACKGROUNDS } from "../../data/minatoData";
import {
  AudioSinkMode,
  AudioSourceMode,
  EqPresetId,
  LoopMode,
  TrackItem,
} from "../../types";

interface MusicTabProps {
  tracks: TrackItem[];
  currentIndex: number;
  isPlaying: boolean;
  progressSec: number;
  shuffle: boolean;
  loopMode: LoopMode;
  systemVolume: number;
  appVolume: number;
  sourceMode: AudioSourceMode;
  audioSink: AudioSinkMode;
  visualizerMode: "bars" | "wave";
  eqPreset: EqPresetId;
  eqBands: [number, number, number, number, number];
  likedIds: string[];
  historyTitles: string[];
  sleepMinutesLeft: number | null;
  onSelectTrack: (index: number) => void;
  onTogglePlay: () => void;
  onPrev: () => void;
  onNext: () => void;
  onSeek: (sec: number) => void;
  onToggleShuffle: () => void;
  onSetLoopMode: (mode: LoopMode) => void;
  onCycleLoop: () => void;
  onChangeSystemVolume: (val: number) => void;
  onChangeAppVolume: (val: number) => void;
  onChangeSourceMode: (src: AudioSourceMode) => void;
  onChangeAudioSink: (sink: AudioSinkMode) => void;
  onChangeVisualizerMode: (mode: "bars" | "wave") => void;
  onApplyEqPreset: (preset: Exclude<EqPresetId, "custom">) => void;
  onChangeEqBand: (idx: number, gain: number) => void;
  onToggleLike: (id: string) => void;
  onSetSleepTimer: (minutes: number | null) => void;
}

function formatSeconds(total: number) {
  const m = Math.floor(total / 60);
  const s = Math.floor(total % 60);
  return `${m}:${String(s).padStart(2, "0")}`;
}

export function MusicTab({
  tracks,
  currentIndex,
  isPlaying,
  progressSec,
  shuffle,
  loopMode,
  systemVolume,
  appVolume,
  sourceMode,
  audioSink,
  visualizerMode,
  eqPreset,
  eqBands,
  likedIds,
  historyTitles,
  sleepMinutesLeft,
  onSelectTrack,
  onTogglePlay,
  onPrev,
  onNext,
  onSeek,
  onToggleShuffle,
  onSetLoopMode,
  onCycleLoop,
  onChangeSystemVolume,
  onChangeAppVolume,
  onChangeSourceMode,
  onChangeAudioSink,
  onChangeVisualizerMode,
  onApplyEqPreset,
  onChangeEqBand,
  onToggleLike,
  onSetSleepTimer,
}: MusicTabProps) {
  const [rightPane, setRightPane] = useState<"list" | "lyrics" | "eq">("list");
  const [lyricsOnCover, setLyricsOnCover] = useState(false);

  const track = tracks[currentIndex] ?? tracks[0];
  const isLiked = likedIds.includes(track.id);
  const activeLyricIdx = Math.min(
    track.lyrics.length - 1,
    Math.floor((progressSec / Math.max(1, track.durationSec)) * track.lyrics.length)
  );

  const dotColor = (src: AudioSourceMode) =>
    src === "spotify" || src === "elisa" ? "#9333EA" : "#BF6BFF";

  return (
    <div className="relative h-full overflow-hidden rounded-[16px]">
      <img
        src={TAB_BACKGROUNDS.music}
        alt=""
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 h-full w-full object-cover module-bg-img"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 module-bg-veil"
      />

      <div className="relative z-10 flex h-full flex-col gap-2.5 overflow-y-auto p-1.5 lg:overflow-hidden">
        {/* 1. Compact Top Control Strip (Fuente | Barras/Onda | Sleep Timer) */}
        <div className="flex flex-wrap items-center justify-between gap-2 rounded-[16px] border border-[#2E9BFF]/38 bg-[#0F1424]/35 backdrop-blur-xl px-3 py-1.5">
          <div className="flex flex-wrap items-center gap-1.5">
            <span className="mr-1 text-[11px] font-bold tracking-[0.1em] text-[#2E9BFF]">FUENTE</span>
            {(
              [
                { id: "auto", label: "Auto" },
                { id: "spotify", label: "Spotify" },
                { id: "firefox", label: "Firefox" },
                { id: "elisa", label: "Elisa" },
              ] as const
            ).map((src) => {
              const active = sourceMode === src.id;
              return (
                <button
                  key={src.id}
                  type="button"
                  onClick={() => onChangeSourceMode(src.id)}
                  className={`flex h-[25px] items-center gap-1.5 rounded-[10px] border px-2.5 text-[11px] transition-colors ${
                    active
                      ? "border-[#BF6BFF]/45 bg-[#9333EA]/20 font-bold text-[#F4F7FB]"
                      : "border-white/[0.09] bg-[#161C30]/38 text-[#9AA7BE] hover:text-[#F4F7FB]"
                  }`}
                >
                  <span
                    className="h-1.5 w-1.5 rounded-full"
                    style={{ backgroundColor: dotColor(src.id) }}
                  />
                  <span>{src.label}</span>
                </button>
              );
            })}
            <span className="hidden xl:inline pl-1 text-[11px] text-[#9AA7BE]">
              · Fuente de audio del sistema
            </span>
          </div>

          <div className="flex items-center gap-2">
            <div className="flex rounded-[10px] border border-[#2E9BFF]/32 bg-[#090B14]/43 p-0.5">
              {(
                [
                  { id: "bars", label: "Barras" },
                  { id: "wave", label: "Onda" },
                ] as const
              ).map((v) => (
                <button
                  key={v.id}
                  type="button"
                  onClick={() => onChangeVisualizerMode(v.id)}
                  className={`rounded-[6px] px-2.5 py-0.5 text-[11px] font-bold transition-colors ${
                    visualizerMode === v.id
                      ? "bg-[#9333EA]/22 text-[#F4F7FB]"
                      : "text-[#9AA7BE] hover:text-[#C3CCDC]"
                  }`}
                >
                  {v.label}
                </button>
              ))}
            </div>

            <span className="h-4 w-px bg-white/[0.14]" aria-hidden="true" />

            <div className="flex items-center gap-1">
              {sleepMinutesLeft ? (
                <button
                  type="button"
                  onClick={() => onSetSleepTimer(null)}
                  className="font-mono-tabular h-[25px] rounded-[10px] border border-[#BF6BFF]/45 bg-[#BF6BFF]/18 px-2.5 text-[11px] font-bold text-[#BF6BFF]"
                >
                  {sleepMinutesLeft} min ×
                </button>
              ) : (
                [15, 30, 60].map((mins) => (
                  <button
                    key={mins}
                    type="button"
                    onClick={() => onSetSleepTimer(mins)}
                    className="font-mono-tabular h-[25px] rounded-[10px] border border-[#2E9BFF]/32 bg-[#161C30]/32 px-2 text-[11px] text-[#C3CCDC] hover:border-[#BF6BFF]/40 hover:text-[#BF6BFF]"
                  >
                    {mins}m
                  </button>
                ))
              )}
            </div>
          </div>
        </div>

        {/* 2. Zona central en 3 columnas */}
        <div className="grid min-h-0 flex-1 grid-cols-1 gap-3 lg:grid-cols-12">
          {/* Column A (Left): Cover Art Card with Karaoke + Favorite Overlay */}
          <div className="relative flex min-h-[210px] flex-col items-center justify-center overflow-hidden rounded-[22px] border border-[#2E9BFF]/46 bg-gradient-to-br from-[#9333EA] via-[#161C30] to-[#BF6BFF] p-4 text-center lg:col-span-3">
            <div className="pointer-events-none absolute inset-0 bg-gradient-to-b from-black/35 via-black/15 to-black/55" />

            <button
              type="button"
              onClick={() => setLyricsOnCover((v) => !v)}
              className={`absolute top-2.5 left-2.5 z-10 rounded-[7px] border px-2.5 py-1 text-[11px] font-bold transition-colors ${
                lyricsOnCover
                  ? "border-[#BF6BFF] bg-[#BF6BFF]/25 text-white"
                  : "border-white/25 bg-black/45 text-white hover:border-[#BF6BFF]"
              }`}
            >
              Karaoke
            </button>

            <button
              type="button"
              onClick={() => onToggleLike(track.id)}
              aria-label={isLiked ? "Quitar de favoritos" : "Marcar favorito"}
              className={`absolute top-2.5 right-2.5 z-10 flex h-6 w-6 items-center justify-center rounded-[7px] border transition-colors ${
                isLiked
                  ? "border-[#FF4D7E] bg-[#FF4D7E]/30 text-[#FFE4E9]"
                  : "border-white/25 bg-black/45 text-white"
              }`}
            >
              <Heart className="h-3.5 w-3.5" fill={isLiked ? "currentColor" : "none"} />
            </button>

            {lyricsOnCover ? (
              <div className="relative z-10 flex flex-col items-center gap-2 px-2">
                {activeLyricIdx > 0 && (
                  <p className="text-[11px] text-white/50">{track.lyrics[activeLyricIdx - 1]}</p>
                )}
                <p className="text-xs font-bold leading-snug text-white">
                  {track.lyrics[activeLyricIdx]}
                </p>
                {activeLyricIdx + 1 < track.lyrics.length && (
                  <p className="text-[11px] text-[#2E9BFF]/90">{track.lyrics[activeLyricIdx + 1]}</p>
                )}
              </div>
            ) : (
              <div className="relative z-10 flex flex-col items-center gap-2">
                <Disc3 className={`h-14 w-14 text-white/90 ${isPlaying ? "animate-spin" : ""}`} />
                <div className="max-w-[160px] truncate text-[11px] font-bold tracking-[0.08em] text-white/90 uppercase">
                  {track.album}
                </div>
              </div>
            )}
          </div>

          {/* Column B (Center): Track Metadata + 28-Bar/Wave Visualizer + Seek + 5 Transport Controls */}
          <div className="flex flex-col justify-between gap-2.5 rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl p-3.5 lg:col-span-5">
            <div>
              <div className="flex items-center justify-between gap-2">
                <span className={`flex items-center gap-1.5 text-[11px] font-bold ${isPlaying ? "text-[#00E5FF]" : "text-[#BF6BFF]"}`}>
                  <span
                    className="h-2.5 w-2.5 rounded-full"
                    style={{ backgroundColor: dotColor(sourceMode) }}
                  />
                  {isPlaying ? "Reproduciendo" : "En pausa"}
                </span>
                {eqPreset !== "flat" && (
                  <span className="rounded-md border border-[#9333EA]/55 bg-[#9333EA]/20 px-2 py-0.5 text-[11px] font-bold text-[#C3CCDC]">
                    EQ {eqPreset}
                  </span>
                )}
              </div>
              <h3 className="mt-1 truncate text-lg font-bold text-[#F4F7FB]">{track.title}</h3>
              <p className="truncate text-xs text-[#C3CCDC]">
                {track.artist} · {track.album}
              </p>
            </div>

            {/* Visualizer Container */}
            <div className="flex h-14 items-end justify-center gap-1 rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-3 py-2">
              {visualizerMode === "bars" ? (
                Array.from({ length: 24 }).map((_, i) => {
                  const amp = isPlaying
                    ? Math.round(
                        8 +
                          Math.abs(Math.sin((progressSec + 1) * 0.8 + i * 0.52)) * 28
                      )
                     : 6 + Math.abs(Math.sin(i * 0.52)) * 10;
                  return (
                    <div
                      key={i}
                      style={{ height: `${amp}px` }}
                      className="w-1.5 rounded-t bg-gradient-to-t from-[#9333EA] via-[#BF6BFF] to-[#00E5FF] shadow-[0_0_8px_rgba(0,229,255,0.55)] transition-all duration-150"
                    />
                  );
                })
              ) : (
                <svg viewBox="0 0 240 40" className="h-full w-full" aria-hidden="true">
                  <path
                    d={Array.from({ length: 25 })
                      .map((_, idx) => {
                        const x = idx * 10;
                        const y =
                          20 +
                          (isPlaying ? Math.sin(progressSec * 0.9 + idx * 0.45) * 14 : Math.sin(idx * 0.45) * 3);
                        return `${idx === 0 ? "M" : "L"} ${x} ${y.toFixed(1)}`;
                      })
                      .join(" ")}
                    fill="none"
                    stroke="#00E5FF"
                    strokeWidth="2.2"
                    strokeLinecap="round"
                  />
                  <path
                    d={Array.from({ length: 25 })
                      .map((_, idx) => {
                        const x = idx * 10;
                        const y =
                          20 -
                          (isPlaying ? Math.cos(progressSec * 0.7 + idx * 0.4) * 10 : Math.cos(idx * 0.4) * 2);
                        return `${idx === 0 ? "M" : "L"} ${x} ${y.toFixed(1)}`;
                      })
                      .join(" ")}
                    fill="none"
                    stroke="#2E9BFF"
                    strokeOpacity="0.65"
                    strokeWidth="1.8"
                    strokeLinecap="round"
                  />
                </svg>
              )}
            </div>

            {/* Seek bar */}
            <div>
              <input
                type="range"
                min={0}
                max={track.durationSec}
                value={Math.min(progressSec, track.durationSec)}
                onChange={(e) => onSeek(Number(e.target.value))}
                aria-label="Posición de pista"
                className="h-1.5 w-full cursor-pointer accent-[#00E5FF]"
              />
              <div className="font-mono-tabular mt-1 flex justify-between text-[11px] text-[#00E5FF]">
                <span>{formatSeconds(progressSec)}</span>
                <span>{formatSeconds(track.durationSec)}</span>
              </div>
            </div>

            {/* 5 Transport Controls */}
            <div className="flex items-center justify-center gap-3.5">
              <button
                type="button"
                onClick={onToggleShuffle}
                aria-label="Modo aleatorio"
                className={`rounded-full p-2 transition-colors ${
                  shuffle ? "text-[#BF6BFF]" : "text-[#C3CCDC] hover:text-white"
                }`}
              >
                <Shuffle className="h-4 w-4" />
              </button>
              <button
                type="button"
                onClick={onPrev}
                aria-label="Anterior"
                className="flex h-9 w-9 items-center justify-center rounded-full border border-[#2E9BFF]/44 bg-[#161C30]/44 text-white hover:border-[#BF6BFF]/55"
              >
                <SkipBack className="h-4 w-4" />
              </button>
              <button
                type="button"
                onClick={onTogglePlay}
                aria-label={isPlaying ? "Pausar" : "Reproducir"}
                className="flex h-12 w-12 items-center justify-center rounded-full border border-[#BF6BFF]/65 bg-[#9333EA]/25 text-white hover:bg-[#9333EA]/40"
              >
                {isPlaying ? <Pause className="h-5 w-5" /> : <Play className="h-5 w-5" />}
              </button>
              <button
                type="button"
                onClick={onNext}
                aria-label="Siguiente"
                className="flex h-9 w-9 items-center justify-center rounded-full border border-[#2E9BFF]/44 bg-[#161C30]/44 text-white hover:border-[#BF6BFF]/55"
              >
                <SkipForward className="h-4 w-4" />
              </button>
              <button
                type="button"
                onClick={onCycleLoop}
                aria-label="Ciclo repetición"
                className={`relative rounded-full p-2 transition-colors ${
                  loopMode !== "None" ? "text-[#BF6BFF]" : "text-[#C3CCDC] hover:text-white"
                }`}
              >
                <Repeat className="h-4 w-4" />
                {loopMode === "Track" && (
                  <span className="absolute right-1 bottom-0.5 text-[11px] font-bold text-[#BF6BFF]">
                    1
                  </span>
                )}
              </button>
            </div>
          </div>

          {/* Column C (Right): 3 Sub-Tabs Lista | Letras | EQ */}
          <div className="relative flex min-h-[210px] flex-col gap-2 overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl p-3 lg:col-span-4">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />

            <div className="grid grid-cols-3 gap-1 rounded-[10px] border border-[#2E9BFF]/32 bg-[#090B14]/43 p-0.5">
              {(
                [
                  { id: "list", label: "Lista" },
                  { id: "lyrics", label: "Letras" },
                  { id: "eq", label: "EQ" },
                ] as const
              ).map((tab) => (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setRightPane(tab.id)}
                  className={`rounded-[6px] py-1 text-[11px] font-bold transition-colors ${
                    rightPane === tab.id
                      ? "bg-[#161C30]/43 text-[#BF6BFF]"
                      : "text-[#9AA7BE] hover:text-[#F4F7FB]"
                  }`}
                >
                  {tab.label}
                </button>
              ))}
            </div>

            <div className="min-h-0 flex-1 space-y-1.5 overflow-y-auto pr-1">
              {rightPane === "list" && tracks.length === 0 && (
                <div className="flex h-full flex-col items-center justify-center gap-2 px-4 text-center">
                  <Disc3 className="h-7 w-7 text-[#9AA7BE]" aria-hidden="true" />
                  <p className="text-[13px] font-semibold text-[#C3CCDC]">Sin música en la cola</p>
                  <p className="text-[12px] text-[#9AA7BE]">
                    Cuando reproduzcas algo, aparecerá aquí.
                  </p>
                </div>
              )}

              {rightPane === "list" && tracks.length > 0 && (
                <>
                  {tracks.map((item, idx) => {
                    const active = idx === currentIndex;
                    const liked = likedIds.includes(item.id);
                    return (
                      <div
                        key={item.id}
                        className={`flex items-center gap-2 rounded-[10px] border px-2.5 py-2 transition-colors ${
                          active
                            ? "border-[#BF6BFF]/55 bg-[#161C30]/44"
                            : "border-white/[0.08] bg-[#161C30]/34 hover:border-white/[0.18]"
                        }`}
                      >
                        <button
                          type="button"
                          onClick={() => onSelectTrack(idx)}
                          className="flex min-w-0 flex-1 items-center gap-2 text-left"
                        >
                          <div className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full border border-[#BF6BFF]/45 bg-gradient-to-br from-[#9333EA] to-[#00E5FF] text-xs font-bold text-white">
                            ♪
                          </div>
                          <div className="min-w-0 flex-1">
                            <div className="truncate text-[11px] font-bold text-white">{item.title}</div>
                            <div className="truncate text-[11px] text-[#C3CCDC]">{item.artist}</div>
                          </div>
                        </button>
                        <button
                          type="button"
                          onClick={() => onToggleLike(item.id)}
                          aria-label={`Favorito ${item.title}`}
                          className={`p-1 ${liked ? "text-[#FF4D7E]" : "text-[#9AA7BE]"}`}
                        >
                          <Heart className="h-3.5 w-3.5" fill={liked ? "currentColor" : "none"} />
                        </button>
                      </div>
                    );
                  })}
                  {historyTitles.length > 0 && (
                    <div className="pt-1 text-[11px] text-[#9AA7BE]">
                      Historial reciente: {historyTitles.slice(0, 3).join(" · ")}
                    </div>
                  )}
                </>
              )}

              {rightPane === "lyrics" && (
                <div className="space-y-1.5">
                  {track.lyrics.map((line, idx) => {
                    const active = idx === activeLyricIdx;
                    return (
                      <button
                        key={idx}
                        type="button"
                        onClick={() =>
                          onSeek(Math.floor((idx / track.lyrics.length) * track.durationSec))
                        }
                        className={`block w-full rounded-[7px] border px-2.5 py-1.5 text-left text-[11px] transition-colors ${
                          active
                            ? "border-[#BF6BFF]/50 bg-[#BF6BFF]/15 font-bold text-white"
                            : "border-transparent text-[#9AA7BE] hover:bg-white/[0.04]"
                        }`}
                      >
                        {line}
                      </button>
                    );
                  })}
                </div>
              )}

              {rightPane === "eq" && (
                <div className="flex h-full flex-col justify-between gap-2">
                  <div className="grid grid-cols-4 gap-1">
                    {(Object.keys(EQ_PRESETS) as Exclude<EqPresetId, "custom">[]).map((id) => (
                      <button
                        key={id}
                        type="button"
                        onClick={() => onApplyEqPreset(id)}
                        className={`h-6 rounded-[6px] border text-[11px] font-bold transition-colors ${
                          eqPreset === id
                            ? "border-[#BF6BFF] bg-[#9333EA] text-white"
                            : "border-[#2E9BFF]/38 bg-[#161C30]/32 text-[#C3CCDC]"
                        }`}
                      >
                        {EQ_PRESETS[id].label}
                      </button>
                    ))}
                  </div>
                  <div className="text-[11px] text-[#9AA7BE]">
                    Ecualizador de 5 bandas
                  </div>
                  <div className="grid flex-1 grid-cols-5 gap-1.5 pt-1">
                    {eqBands.map((gain, idx) => (
                      <div key={EQ_BAND_LABELS[idx]} className="flex flex-col items-center gap-1">
                        <span className="font-mono-tabular text-[11px] font-bold text-[#00E5FF]">
                          {gain > 0 ? `+${gain}` : gain}
                        </span>
                        <input
                          type="range"
                          min={-6}
                          max={6}
                          step={1}
                          value={gain}
                          onChange={(e) => onChangeEqBand(idx, Number(e.target.value))}
                          aria-label={`Banda ${EQ_BAND_LABELS[idx]}`}
                          className="h-16 w-2 cursor-pointer accent-[#00E5FF] [writing-mode:vertical-lr] [direction:rtl]"
                        />
                        <span className="font-mono-tabular text-[11px] text-[#9AA7BE]">
                          {EQ_BAND_LABELS[idx]}
                        </span>
                      </div>
                    ))}
                  </div>
                </div>
              )}
            </div>
          </div>
        </div>

        {/* 3. Bottom Row: 3 Balanced Compact Cards (Dual Mixer | Playback Modes | Audio Output) */}
        <div className="grid grid-cols-1 gap-2.5 lg:grid-cols-12">
          {/* Card 1: Dual Mixer (System + App Volume) */}
          <div className="relative flex flex-col justify-between gap-1.5 overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-3 py-2 lg:col-span-5">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
            <div className="flex items-center justify-between text-[11px]">
              <span className="flex items-center gap-1.5 font-bold text-white">
                <Volume2 className="h-3.5 w-3.5 text-[#2E9BFF]" />
                Mezclador
              </span>
              <span className="font-mono-tabular text-[11px] text-[#9AA7BE]">
                Sys {systemVolume}% · App {appVolume}%
              </span>
            </div>

            <div className="flex items-center gap-2 text-[11px]">
              <span className="w-12 text-[#C3CCDC]">Sistema</span>
              <input
                type="range"
                min={0}
                max={100}
                value={systemVolume}
                onChange={(e) => onChangeSystemVolume(Number(e.target.value))}
                aria-label="Volumen sistema"
                className="h-1.5 flex-1 cursor-pointer accent-[#00E5FF]"
              />
              <span className="font-mono-tabular w-8 text-right font-bold text-[#00E5FF]">
                {systemVolume}%
              </span>
            </div>

            <div className="flex items-center gap-2 text-[11px]">
              <span className="w-12 truncate text-[#C3CCDC]">
                {sourceMode === "auto" ? "App" : sourceMode}
              </span>
              <input
                type="range"
                min={0}
                max={100}
                value={appVolume}
                onChange={(e) => onChangeAppVolume(Number(e.target.value))}
                aria-label="Volumen app"
                className="h-1.5 flex-1 cursor-pointer accent-[#00E5FF]"
              />
              <span className="font-mono-tabular w-8 text-right font-bold text-[#00E5FF]">
                {appVolume}%
              </span>
            </div>
          </div>

          {/* Card 2: Playback Modes */}
          <div className="relative flex flex-col justify-between gap-1.5 overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-3 py-2 lg:col-span-4">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
            <div className="flex items-center justify-between text-[11px]">
              <span className="font-bold text-white">Modo de reproducción</span>
              <span className="font-mono-tabular text-[11px] font-bold text-[#FF4D7E]">
                ♥ {likedIds.length}/{tracks.length}
              </span>
            </div>
            <div className="grid grid-cols-3 gap-1.5">
              <button
                type="button"
                onClick={onToggleShuffle}
                className={`h-7 rounded-[10px] border text-[11px] font-bold transition-colors ${
                  shuffle
                    ? "border-[#BF6BFF]/55 bg-[#9333EA]/25 text-white"
                    : "border-[#2E9BFF]/35 bg-[#161C30]/32 text-[#C3CCDC]"
                }`}
              >
                Aleatorio
              </button>
              <button
                type="button"
                onClick={() => onSetLoopMode(loopMode === "Playlist" ? "None" : "Playlist")}
                className={`h-7 rounded-[10px] border text-[11px] font-bold transition-colors ${
                  loopMode === "Playlist"
                    ? "border-[#BF6BFF]/55 bg-[#9333EA]/25 text-white"
                    : "border-[#2E9BFF]/35 bg-[#161C30]/32 text-[#C3CCDC]"
                }`}
              >
                Lista
              </button>
              <button
                type="button"
                onClick={() => onSetLoopMode(loopMode === "Track" ? "None" : "Track")}
                className={`h-7 rounded-[10px] border text-[11px] font-bold transition-colors ${
                  loopMode === "Track"
                    ? "border-[#BF6BFF]/55 bg-[#9333EA]/25 text-white"
                    : "border-[#2E9BFF]/35 bg-[#161C30]/32 text-[#C3CCDC]"
                }`}
              >
                Pista
              </button>
            </div>
          </div>

          {/* Card 3: Audio Output Sink */}
          <div className="relative flex flex-col justify-between gap-1.5 overflow-hidden rounded-[16px] border border-[#2E9BFF]/35 bg-[#0F1424]/35 backdrop-blur-xl px-3 py-2 lg:col-span-3">
            <span aria-hidden="true" className="pointer-events-none absolute inset-x-4 top-0 h-px bg-white/[0.14]" />
            <div className="flex items-center justify-between text-[11px]">
              <span className="flex items-center gap-1.5 truncate font-bold text-white">
                <Speaker className="h-3.5 w-3.5 text-[#2E9BFF]" />
                {audioSink === "bluetooth"
                  ? "Bluetooth"
                  : audioSink === "hdmi"
                    ? "Salida HDMI"
                    : "Altavoces"}
              </span>
              <span className="text-[11px] text-[#9AA7BE]">Salida activa</span>
            </div>
            <div className="grid grid-cols-3 gap-1.5">
              {(
                [
                  { id: "speakers", label: "PC" },
                  { id: "bluetooth", label: "BT" },
                  { id: "hdmi", label: "HDMI" },
                ] as const
              ).map((s) => (
                <button
                  key={s.id}
                  type="button"
                  onClick={() => onChangeAudioSink(s.id)}
                  className={`h-7 rounded-[10px] border text-[11px] font-bold transition-colors ${
                    audioSink === s.id
                      ? "border-[#BF6BFF]/55 bg-[#9333EA]/25 text-white"
                      : "border-[#2E9BFF]/35 bg-[#161C30]/32 text-[#C3CCDC]"
                  }`}
                >
                  {s.label}
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
