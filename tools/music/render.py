"""Renders a song's MIDI stems with a SoundFont, mixes them and writes a seamless OGG loop.

  python3 tools/music/render.py island   (needs fluidsynth, ffmpeg, pedalboard, soundfile, pyloudnorm, and a
                                          SoundFont: GeneralUser GS by S. Christian Collins, at $SF2)

Each stem is played once with a few seconds of silence after it, put through its effects, and everything
past the loop's end (reverb tails, ringing notes) is folded back onto its start, so the loop point is
seamless. (Rendering several passes and cutting one out drifts: FluidSynth's player keeps time in whole
milliseconds.) The master chain runs over two copies and keeps the second, so its compressor is warmed up.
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

# the other songs (songs.py) are mixed by role: each stem is first evened to its role's loudness, then
# put through its effects; the deep-sea songs get longer, wetter reverbs
ROLE_LUFS = {"lead": -19, "lead2": -21, "harm": -27, "sparkle": -30, "bass": -22, "comp": -27, "arp": -29, "pad": -31, "drums": -23}
DEEP = {"twilight", "abyss", "hadal"}


def role_chain(role, song):
    wet = 1.6 if song in DEEP else 1.0
    bpm = __import__("songs").SONGS[song]["bpm"]
    c = {
        "lead": [HighpassFilter(160), Delay(delay_seconds=60 / bpm * 0.75, feedback=0.2, mix=0.12 * wet), Reverb(room_size=0.45 + 0.25 * (wet > 1), wet_level=0.16 * wet, dry_level=0.9)],
        "lead2": [HighpassFilter(200), Reverb(room_size=0.55 + 0.25 * (wet > 1), wet_level=0.22 * wet, dry_level=0.85)],
        "harm": [HighpassFilter(200), Reverb(room_size=0.5, wet_level=0.18 * wet)],
        "sparkle": [HighpassFilter(600), Reverb(room_size=0.7, wet_level=0.3 * wet)],
        "bass": [LowpassFilter(2400), Compressor(threshold_db=-18, ratio=3, attack_ms=10, release_ms=120)],
        "comp": [HighpassFilter(200), Chorus(rate_hz=0.6, depth=0.15, mix=0.2), Reverb(room_size=0.35, wet_level=0.12 * wet)],
        "arp": [HighpassFilter(250), Reverb(room_size=0.45, wet_level=0.16 * wet)],
        "pad": [HighpassFilter(150), LowpassFilter(5500), Reverb(room_size=0.85, wet_level=0.4, dry_level=0.7)],
        "drums": [HighpassFilter(35), Compressor(threshold_db=-16, ratio=2.5, attack_ms=5, release_ms=80), Reverb(room_size=0.3, wet_level=0.1 * wet)],
    }[role]
    if song == "surf" and role in ("lead", "lead2"):  # a drippy spring-reverb surf guitar
        c = [HighpassFilter(150), Chorus(rate_hz=5.5, depth=0.25, mix=0.35), Reverb(room_size=0.75, wet_level=0.35, dry_level=0.85)]
    return c


def render_stem(mid, wav):
    subprocess.run(["fluidsynth", "-ni", "-R", "0", "-C", "0", "-g", "0.5", "-r", str(SR), "-F", wav, SF2, mid],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    a, sr = sf.read(wav, always_2d=True)
    assert sr == SR
    return a.T.astype(np.float32)  # (channels, samples)


def wrap(audio, n):
    """fold everything past the loop's end back onto its start (reverb tails, ringing notes)"""
    out = np.zeros((2, n), np.float32)
    k = 0
    while k < audio.shape[1]:
        c = audio[:, k:k + n]
        out[:, :c.shape[1]] += c
        k += n
    return out


def main(song):
    if song == "island":
        mod = importlib.import_module("island_time")
    else:
        mod = importlib.import_module("songs").Song(song)
    stems = mod.stems(passes=1)
    loop_s = mod.BARS * 4 * mod.BEAT
    out_dir = f"/tmp/music/{song}"
    os.makedirs(out_dir, exist_ok=True)
    meter = pyloudnorm.Meter(SR)
    n_loop = int(round(loop_s * SR))
    tail = np.zeros((2, SR * 8), np.float32)
    mix = np.zeros((2, n_loop), np.float32)
    for nm, pm in stems.items():
        mid = f"{out_dir}/{nm}.mid"
        pm.write(mid)
        audio = np.concatenate([render_stem(mid, f"{out_dir}/{nm}.wav"), tail], axis=1)
        if song == "island":
            db, chain = CHAINS[nm]
        else:
            l = meter.integrated_loudness(wrap(audio, n_loop).T) if np.max(np.abs(audio)) > 1e-4 else -70
            if l < -60:
                continue
            db, chain = ROLE_LUFS[nm] - l, role_chain(nm, song)
        mix += wrap(Pedalboard(chain + [Gain(db)])(audio, SR), n_loop)
    if song != "island":  # into the master chain at a sensible level, so it shapes rather than squashes
        mix = mix * (10 ** ((-18.0 - meter.integrated_loudness(mix.T)) / 20))
    loop = MASTER(np.concatenate([mix, mix], axis=1), SR)[:, n_loop:]  # (the second time round: the compressor's warmed up)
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
    step = float(np.abs(np.diff(loop, axis=1)).mean())
    seam = float(np.abs(loop[:, 0] - loop[:, -1]).mean())
    print(f"{song}: {loop_s:.2f} s loop, {lufs:.1f} -> {meter.integrated_loudness(loop.T):.1f} LUFS, peak {20 * np.log10(np.max(np.abs(loop))):.1f} dBFS, "
          f"seam step {seam:.4f} (typical {step:.4f}), ogg {os.path.getsize(ogg) / 1e6:.2f} MB")


if __name__ == "__main__":
    sys.path.insert(0, HERE)
    for sid in (sys.argv[1:] or ["island"]):
        main(sid)
