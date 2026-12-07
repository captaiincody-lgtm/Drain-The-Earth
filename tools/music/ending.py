"""The ending theme, "Off to the Stars": scored to the finale (finale.gd) and then the credits.

  0 - 10 s     the button, the rumble, the hatch: low string tremolo over a timpani roll, building
  10 - 15 s    the saucer rises and takes him: a cymbal swell, a harp glissando, the band holds its breath
  15 - 27.5 s  off into the galaxy: Island Time's tune, big (brass, strings, choir, glockenspiel)
  27.5 s on    the credits: the tune again, small and warm (steel drums, celesta, harp), to a last chord

96 bpm, so a bar is 2.5 s. One take, no loop: python3 tools/music/ending.py writes music/ending.ogg.
"""
import os
import random
import subprocess
import sys

import numpy as np
import pretty_midi
import pyloudnorm
import soundfile as sf
from pedalboard import Compressor, Delay, Gain, HighpassFilter, HighShelfFilter, Limiter, LowpassFilter, LowShelfFilter, Pedalboard, Reverb

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import island_time as it  # noqa: E402
from render import SR, render_stem  # noqa: E402

BPM = 96
BEAT = 60.0 / BPM
rnd = random.Random(3)
S = {}


def stem(name, program, drum=False):
    if name not in S:
        pm = pretty_midi.PrettyMIDI(initial_tempo=BPM)
        pm.instruments.append(pretty_midi.Instrument(program=program, is_drum=drum, name=name))
        S[name] = pm
    return S[name].instruments[0]


def add(name, program, beat, dur, p, vel, drum=False, human=0.006):
    ins = stem(name, program, drum)
    s = max(0.0, beat * BEAT + rnd.uniform(-human, human))
    ins.notes.append(pretty_midi.Note(velocity=max(1, min(127, int(vel))), pitch=int(p), start=s, end=s + max(0.05, dur * BEAT)))


def chord(sym, lo):
    return it.chord_pitches(sym, lo)


def melody_bars(bars, start_bar, name, program, vel, octave=0, legato=0.92):
    for k, b in enumerate(bars):
        for at, d, p in it.parse(it.MELODY[b]):
            add(name, program, (start_bar + k) * 4 + at, d * legato, p + 12 * octave, vel)


def build():
    # 0-4 bars (0-10 s): suspense on a C pedal, building
    for b in range(4):
        for i in range(32):  # string tremolo, swelling
            add("strings", 48, b * 4 + i * 0.125, 0.12, 36 + (0 if b < 2 else 7), 40 + b * 12 + i // 4)
            add("strings", 48, b * 4 + i * 0.125, 0.12, 48, 34 + b * 12 + i // 4)
        for i in range(16):  # the timpani roll
            add("timp", 47, b * 4 + i * 0.25, 0.25, 36, 40 + b * 15 + i)
    for b, ch in enumerate((["C", "F", "G"], ["C", "E", "G"], ["C", "F", "A"], ["C", "E", "G", "Bb"])):
        for nm in ch:  # a rising horn line over the pedal
            p = it.NOTE[nm[0]] - (1 if "b" in nm else 0) + 60
            add("brass", 61, b * 4, 3.8, p, 50 + b * 12)
    add("perc", 0, 0, 0.5, 36, 90, True)  # the button: a thump
    # 4-6 bars (10-15 s): the saucer rises: a cymbal swell, a harp glissando up, then a breath
    add("perc", 0, 16, 7, 49, 70, True)
    for i in range(22):
        add("harp", 46, 16 + i * 0.25, 1.5, [60, 62, 64, 65, 67, 69, 71][i % 7] + 12 * (i // 7), 60 + i)
    add("strings", 48, 16, 7.5, 43, 70)
    add("strings", 48, 16, 7.5, 55, 70)
    add("strings", 48, 16, 7.5, 67, 64)
    add("choir", 52, 18, 5.5, 67, 60)
    add("choir", 52, 18, 5.5, 72, 60)
    # 6-11 bars (15-27.5 s): off into the galaxy, the tune big
    big = [0, 1, 2, 3, 15]
    for k, b in enumerate(big):
        bar = 6 + k
        sym = it.PROG[b]
        for at, d, p in it.parse(it.MELODY[b] if b != 15 else "A5:4"):
            add("brass", 61, bar * 4 + at, d * 0.95, p, 100)
            add("strings_hi", 48, bar * 4 + at, d, p + 12, 72)
            if d >= 1:
                add("glock", 9, bar * 4 + at, 0.6, p + 24, 70)
        for p in chord(sym, 55):
            add("choir", 52, bar * 4, 3.9, p, 70)
            add("strings", 48, bar * 4, 3.9, p - 12, 74)
        root = it.root_of(sym, 36)
        for at in (0, 1.5, 2, 3):
            add("bass", 32, bar * 4 + at, 0.9, root + (12 if at == 2 else 0), 100)
        for at, p, v in ((0, 36, 110), (2, 36, 90), (1, 38, 80), (3, 38, 90)):
            add("perc", 0, bar * 4 + at, 0.2, p, v, True)
        if k == 0:
            add("perc", 0, bar * 4, 2, 49, 110, True)
        add("timp", 47, bar * 4, 0.6, 41 if sym in ("I", "vi") else 43, 100)
    add("perc", 0, 10 * 4, 4, 57, 100, True)
    # 11-31 bars (27.5 s on): the credits: the whole first half of the tune, small and warm
    for k in range(16):
        bar = 11 + k
        sym = it.PROG[k]
        for at, d, p in it.parse(it.MELODY[k]):
            add("steel" if k < 8 else "celesta", 114 if k < 8 else 8, bar * 4 + at, d * 0.92, p, 84)
        for i, p in enumerate(chord(sym, 55) + [chord(sym, 55)[0] + 12]):
            add("harp", 46, bar * 4 + i * 0.5, 2.0, p, 52)
            add("harp", 46, bar * 4 + 2 + i * 0.5, 2.0, p, 46)
        for p in chord(sym, 57):
            add("pad", 89, bar * 4, 4.0, p, 40)
        root = it.root_of(sym, 36)
        add("bass", 32, bar * 4, 1.8, root, 80)
        add("bass", 32, bar * 4 + 2, 1.8, root + 7, 70)
        for i in range(8):
            add("perc", 0, bar * 4 + i * 0.5, 0.1, 70, 30 if i % 2 else 40, True)
    # the last chord, long, with a glockenspiel sparkle
    end = 27 * 4
    for p in chord("I", 53) + [65 + 12]:
        add("strings", 48, end, 10, p, 70)
        add("choir", 52, end, 10, p + 12, 56)
    for i, p in enumerate((77, 81, 84, 89)):
        add("glock", 9, end + i * 0.25, 2, p + 12, 70)
    add("bass", 32, end, 8, 41, 80)
    add("perc", 0, end, 4, 49, 60, True)
    return end * BEAT + 9


CHAIN = {
    "strings": (-4, [HighpassFilter(60), Reverb(room_size=0.8, wet_level=0.3, dry_level=0.8)]),
    "strings_hi": (-10, [HighpassFilter(300), Reverb(room_size=0.8, wet_level=0.3, dry_level=0.8)]),
    "timp": (-4, [Reverb(room_size=0.7, wet_level=0.25)]),
    "brass": (-4, [HighpassFilter(120), Reverb(room_size=0.7, wet_level=0.25, dry_level=0.9)]),
    "harp": (-8, [Reverb(room_size=0.7, wet_level=0.3)]),
    "choir": (-9, [HighpassFilter(150), Reverb(room_size=0.9, wet_level=0.4, dry_level=0.7)]),
    "glock": (-12, [HighpassFilter(500), Reverb(room_size=0.8, wet_level=0.35)]),
    "bass": (-6, [LowpassFilter(2000), Compressor(threshold_db=-18, ratio=3)]),
    "perc": (-6, [Reverb(room_size=0.6, wet_level=0.2)]),
    "steel": (-3, [HighpassFilter(160), Delay(delay_seconds=BEAT * 0.75, feedback=0.2, mix=0.12), Reverb(room_size=0.5, wet_level=0.2)]),
    "celesta": (-4, [HighpassFilter(200), Reverb(room_size=0.6, wet_level=0.25)]),
    "pad": (-14, [HighpassFilter(150), LowpassFilter(5000), Reverb(room_size=0.85, wet_level=0.4, dry_level=0.7)]),
}


def main():
    length = build()
    out = "/tmp/music/ending"
    os.makedirs(out, exist_ok=True)
    n = int((length + 2) * SR)
    mix = np.zeros((2, n), np.float32)
    for nm, pm in S.items():
        pm.write(f"{out}/{nm}.mid")
        a = render_stem(f"{out}/{nm}.mid", f"{out}/{nm}.wav")
        db, chain = CHAIN[nm]
        a = Pedalboard(chain + [Gain(db)])(a, SR)
        k = min(n, a.shape[1])
        mix[:, :k] += a[:, :k]
    meter = pyloudnorm.Meter(SR)
    mix *= 10 ** ((-18 - meter.integrated_loudness(mix.T)) / 20)
    mix = Pedalboard([LowShelfFilter(cutoff_frequency_hz=90, gain_db=1.0), HighShelfFilter(cutoff_frequency_hz=7000, gain_db=2.0),
                      Compressor(threshold_db=-14, ratio=2, attack_ms=20, release_ms=200), Limiter(threshold_db=-1.0)])(mix, SR)
    mix *= 10 ** ((-16 - meter.integrated_loudness(mix.T)) / 20)
    pk = np.max(np.abs(mix))
    if pk > 0.95:
        mix *= 0.95 / pk
    f = int(3 * SR)
    mix[:, -f:] *= np.linspace(1, 0, f)
    sf.write(f"{out}/ending.wav", mix.T, SR, subtype="PCM_16")
    ogg = os.path.join(HERE, "..", "..", "music", "ending.ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f"{out}/ending.wav", "-c:a", "libvorbis", "-q:a", "5", ogg], check=True)
    print(f"ending: {mix.shape[1] / SR:.1f} s, ogg {os.path.getsize(ogg) / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
