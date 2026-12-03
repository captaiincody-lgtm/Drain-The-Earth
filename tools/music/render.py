"""Renders a song's MIDI stems with a SoundFont, mixes them and writes a seamless OGG loop.

  python3 tools/music/render.py island   (needs fluidsynth, ffmpeg, pedalboard, soundfile, pyloudnorm, and a
                                          SoundFont: GeneralUser GS by S. Christian Collins, at $SF2)

Each stem is played twice in a row; the loop is cut from the second pass, so reverb and ringing notes from
the end of the song already spill over its start, and the loop point is seamless.
"""
import importlib
import os
import subprocess
import sys

import numpy as np
import pyloudnorm
import soundfile as sf
from pedalboard import Chorus, Compressor, Delay, Gain, HighShelfFilter, HighpassFilter, Limiter, LowpassFilter, LowShelfFilter, Pedalboard, Reverb

SR = 44100
SF2 = os.environ.get("SF2", "/home/claude/sf/gu/GeneralUser-GS.sf2")
HERE = os.path.dirname(os.path.abspath(__file__))

# per-stem level (dB) and effects
CHAINS = {
    "steel": (1, [HighpassFilter(180), Delay(delay_seconds=60 / 104 * 0.75, feedback=0.18, mix=0.14), Reverb(room_size=0.45, wet_level=0.18, dry_level=0.9)]),
    "flute": (-6, [HighpassFilter(250), Reverb(room_size=0.6, wet_level=0.24, dry_level=0.85)]),
    "marimba_harmony": (-8, [HighpassFilter(200), Reverb(room_size=0.4, wet_level=0.15)]),
    "glock": (-12, [HighpassFilter(600), Reverb(room_size=0.7, wet_level=0.3)]),
    "bass": (-2, [LowpassFilter(2200), Compressor(threshold_db=-18, ratio=3, attack_ms=10, release_ms=120)]),
    "guitar": (-8, [HighpassFilter(220), Chorus(rate_hz=0.6, depth=0.15, mix=0.25), Reverb(room_size=0.35, wet_level=0.12)]),
    "marimba": (-10, [HighpassFilter(250), Reverb(room_size=0.4, wet_level=0.16)]),
    "pad": (-14, [HighpassFilter(150), LowpassFilter(5000), Reverb(room_size=0.85, wet_level=0.4, dry_level=0.7)]),
    "drums": (-3, [HighpassFilter(35), Compressor(threshold_db=-16, ratio=2.5, attack_ms=5, release_ms=80), Reverb(room_size=0.3, wet_level=0.1)]),
}
MASTER = Pedalboard([LowShelfFilter(cutoff_frequency_hz=90, gain_db=1.0), HighShelfFilter(cutoff_frequency_hz=7000, gain_db=3.0),
                     Compressor(threshold_db=-14, ratio=2, attack_ms=20, release_ms=200), Limiter(threshold_db=-1.0)])
TARGET_LUFS = -16.0


def render_stem(mid, wav):
    subprocess.run(["fluidsynth", "-ni", "-R", "0", "-C", "0", "-g", "0.5", "-r", str(SR), "-F", wav, SF2, mid],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    a, sr = sf.read(wav, always_2d=True)
    assert sr == SR
    return a.T.astype(np.float32)  # (channels, samples)


def main(song):
    mod = importlib.import_module(song if song.endswith("_time") or "_" in song else {"island": "island_time"}[song])
    out_dir = f"/tmp/music/{song}"
    os.makedirs(out_dir, exist_ok=True)
    stems = mod.stems(passes=2)
    loop_s = mod.BARS * 4 * mod.BEAT
    n_loop = int(round(loop_s * SR))
    mix = None
    for nm, pm in stems.items():
        mid = f"{out_dir}/{nm}.mid"
        pm.write(mid)
        audio = render_stem(mid, f"{out_dir}/{nm}.wav")
        db, chain = CHAINS[nm]
        audio = Pedalboard(chain + [Gain(db)])(audio, SR)
        if mix is None:
            mix = np.zeros((2, max(audio.shape[1], 2 * n_loop + SR * 4)), np.float32)
        n = min(audio.shape[1], mix.shape[1])
        mix[:, :n] += audio[:, :n]
    mix = MASTER(mix, SR)
    loop = mix[:, n_loop:2 * n_loop]
    meter = pyloudnorm.Meter(SR)
    lufs = meter.integrated_loudness(loop.T)
    loop = loop * (10 ** ((TARGET_LUFS - lufs) / 20))
    peak = float(np.max(np.abs(loop)))
    if peak > 0.95:
        loop = loop * (0.95 / peak)
    wav = f"{out_dir}/{song}_loop.wav"
    sf.write(wav, loop.T, SR, subtype="PCM_16")
    ogg = os.path.join(HERE, "..", "..", "music", f"{song}.ogg")
    os.makedirs(os.path.dirname(ogg), exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", ogg], check=True)
    seam = float(np.mean(np.abs(loop[:, :64] - loop[:, -64:])))
    print(f"{song}: {loop_s:.2f} s loop, {lufs:.1f} -> {meter.integrated_loudness(loop.T):.1f} LUFS, peak {20 * np.log10(np.max(np.abs(loop))):.1f} dBFS, "
          f"seam diff {seam:.4f}, ogg {os.path.getsize(ogg) / 1e6:.2f} MB")


if __name__ == "__main__":
    sys.path.insert(0, HERE)
    main(sys.argv[1] if len(sys.argv) > 1 else "island")
