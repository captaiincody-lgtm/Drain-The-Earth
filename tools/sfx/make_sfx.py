"""Makes the game's sound effects, ambience loops and jingles as sfx/<name>_<variant>.ogg.

Everything is designed here rather than recorded: layered, shaped noise and tones (numpy), real instrument
samples where a sound is musical (coins, secrets, level-ups, fanfares: the same GeneralUser GS SoundFont as
the music, played by FluidSynth), and Pedalboard for filtering, saturation and room. audio.gd plays these
files when they exist and falls back to its own synthesis when they don't.

  python3 tools/sfx/make_sfx.py [name ...]      (needs numpy, pedalboard, soundfile, pretty_midi, fluidsynth, ffmpeg)
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
import pretty_midi
import soundfile as sf
from pedalboard import (Chorus, Compressor, Delay, Distortion, Gain, HighpassFilter, HighShelfFilter, LadderFilter,
                        Limiter, LowpassFilter, Pedalboard, PeakFilter, Reverb)

SR = 44100
SF2 = os.environ.get("SF2", "/home/claude/sf/gu/GeneralUser-GS.sf2")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "sfx")


# ------------------------------------------------------------------ building blocks
def t_(dur):
    return np.arange(int(dur * SR)) / SR


def env(n, a=0.005, d=0.1, s=0.0, r=0.05, hold=0.0):
    """attack, decay to sustain, hold, release (seconds) over n samples"""
    t = np.arange(n) / SR
    e = np.zeros(n)
    e = np.where(t < a, t / max(a, 1e-6), e)
    td = t - a
    e = np.where((t >= a) & (td < d), 1 - (1 - s) * (td / max(d, 1e-6)), e)
    th = td - d
    e = np.where((t >= a + d) & (th < hold), s, e)
    tr = th - hold
    e = np.where(t >= a + d + hold, s * np.clip(1 - tr / max(r, 1e-6), 0, 1), e)
    return e


def expdec(n, tau, a=0.002):
    t = np.arange(n) / SR
    return np.minimum(1, t / a) * np.exp(-t / tau)


def tone(f0, dur, f1=None, kind="sine", curve=1.0):
    """a tone gliding from f0 to f1 (exponentially), as a numpy array"""
    n = int(dur * SR)
    if f1 is None:
        f1 = f0
    u = (np.arange(n) / max(1, n - 1)) ** curve
    f = f0 * (f1 / f0) ** u
    ph = np.cumsum(f) / SR
    if kind == "sine":
        return np.sin(2 * np.pi * ph)
    if kind == "tri":
        return 2 * np.abs(2 * (ph % 1) - 1) - 1
    if kind == "saw":
        return 2 * (ph % 1) - 1
    if kind == "square":
        return np.sign(np.sin(2 * np.pi * ph))
    raise ValueError(kind)


def noise(dur, rng, color="white"):
    n = int(dur * SR)
    x = rng.standard_normal(n)
    if color == "pink":  # Voss-McCartney-ish via filtering
        X = np.fft.rfft(x)
        f = np.fft.rfftfreq(n, 1 / SR)
        X[1:] /= np.sqrt(f[1:])
        x = np.fft.irfft(X, n)
    elif color == "brown":
        x = np.cumsum(x)
        x -= np.convolve(x, np.ones(2000) / 2000, mode="same")
    return x / (np.max(np.abs(x)) + 1e-9)


def fx(x, *chain):
    x = np.asarray(x, np.float32)
    if x.ndim == 1:
        x = x[None, :]
    return Pedalboard(list(chain))(x, SR)


def bp(x, f, res=0.5):
    return fx(x, LadderFilter(mode=LadderFilter.Mode.BPF12, cutoff_hz=f, resonance=res))


def lp(x, f):
    return fx(x, LowpassFilter(f))


def hp(x, f):
    return fx(x, HighpassFilter(f))


def mix(length, *parts):
    """place (signal, start seconds, gain) parts into a stereo buffer"""
    out = np.zeros((2, int(length * SR)), np.float32)
    for sig, at, g, *pan in parts:
        s = np.asarray(sig, np.float32)
        if s.ndim == 1:
            s = np.stack([s, s])
        if s.shape[0] == 1:
            s = np.concatenate([s, s])
        if pan:
            p = pan[0]
            s = s * np.array([[np.sqrt(0.5 - p / 2)], [np.sqrt(0.5 + p / 2)]]) * np.sqrt(2)
        i = int(at * SR)
        n = min(s.shape[1], out.shape[1] - i)
        if n > 0:
            out[:, i:i + n] += s[:, :n] * g
    return out


def sf_notes(notes, program=0, drum=False, tail=1.5):
    """render [(start, pitch, velocity, duration)] with the SoundFont"""
    pm = pretty_midi.PrettyMIDI(initial_tempo=120)
    ins = pretty_midi.Instrument(program=program, is_drum=drum)
    end = 0.0
    for st, p, v, d in notes:
        ins.notes.append(pretty_midi.Note(velocity=int(v), pitch=int(p), start=st, end=st + d))
        end = max(end, st + d)
    pm.instruments.append(ins)
    with tempfile.TemporaryDirectory() as td:
        mid, wav = os.path.join(td, "a.mid"), os.path.join(td, "a.wav")
        pm.write(mid)
        subprocess.run(["fluidsynth", "-ni", "-R", "0", "-C", "0", "-g", "0.6", "-r", str(SR), "-F", wav, SF2, mid],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        a, _ = sf.read(wav, always_2d=True)
    a = a.T.astype(np.float32)
    n = int((end + tail) * SR)
    if a.shape[1] < n:
        a = np.pad(a, ((0, 0), (0, n - a.shape[1])))
    return a[:, :n]


def mixa(*items):
    """sum (array, gain) pairs of stereo arrays, padding them to the longest"""
    L = max(a.shape[1] for a, g in items)
    return sum(np.pad(a, ((0, 0), (0, L - a.shape[1]))) * g for a, g in items)


def room(x, size=0.25, wet=0.12):
    return fx(x, Reverb(room_size=size, wet_level=wet, dry_level=1.0, width=0.8))


def finish(x, peak_db=-3.0, fade_out=0.01):
    x = np.asarray(x, np.float32)
    if x.ndim == 1:
        x = np.stack([x, x])
    n = x.shape[1]
    # trim trailing silence
    a = np.max(np.abs(x), axis=0)
    idx = np.nonzero(a > 10 ** (-60 / 20) * (a.max() + 1e-9))[0]
    if idx.size:
        x = x[:, :min(n, idx[-1] + int(0.02 * SR))]
    f = min(x.shape[1], int(fade_out * SR))
    if f > 1:
        x[:, -f:] *= np.linspace(1, 0, f)
    pk = np.max(np.abs(x)) + 1e-9
    return x * (10 ** (peak_db / 20) / pk)


def seamless(x, fade=1.0):
    """make a loop: crossfade the last `fade` seconds into the start"""
    n = int(fade * SR)
    x = np.asarray(x, np.float32)
    head, body, tail = x[:, :n], x[:, n:-n] if x.shape[1] > 2 * n else x[:, n:], x[:, -n:]
    w = np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    joined = tail * (1 - w) + head * w
    return np.concatenate([joined, body], axis=1)


def save(name, x):
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        wav = os.path.join(td, "a.wav")
        sf.write(wav, np.asarray(x).T, SR, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name + ".ogg")], check=True)


# ------------------------------------------------------------------ the sounds (each returns a list of variants)
def s_click(n=1):  # a soft wooden UI tick
    out = []
    for v in range(n):
        a = sf_notes([(0, 76, 70, 0.05)], drum=True, tail=0.15)
        b = mix(0.12, (tone(1900, 0.03) * expdec(int(0.03 * SR), 0.006), 0, 0.12))
        out.append(finish(hp(mixa((a, 1), (b, 1)), 300), -8))
    return out


def s_coin(n=1):  # a bright two-note pickup: celesta over a little bell
    a = sf_notes([(0, 88, 100, 0.08), (0.06, 93, 110, 0.4)], program=8, tail=0.6)
    b = sf_notes([(0.06, 105, 60, 0.3)], program=9, tail=0.5)
    return [finish(room(mixa((a, 1), (b, 0.5)), 0.3, 0.15), -4)]


def s_buy(n=1):  # ka-ching: a kalimba chord and a shaker shimmer
    a = sf_notes([(0, 84, 100, 0.2), (0.07, 88, 100, 0.2), (0.14, 91, 105, 0.5)], program=108, tail=0.6)
    sh = sf_notes([(0.12, 70, 90, 0.1), (0.2, 70, 70, 0.1)], drum=True, tail=0.3)
    return [finish(room(mixa((a, 1), (sh, 0.6)), 0.3, 0.12), -4)]


def s_secret(n=1):  # a sparkling glockenspiel arpeggio with a harp underneath
    a = sf_notes([(i * 0.07, p, 100, 0.6) for i, p in enumerate((84, 88, 91, 96, 100))], program=9, tail=1.2)
    b = sf_notes([(i * 0.07, p, 80, 0.8) for i, p in enumerate((60, 64, 67, 72, 76))], program=46, tail=1.2)
    return [finish(fx(mixa((a, 0.8), (b, 0.6)), Reverb(room_size=0.6, wet_level=0.3)), -3)]


def s_level(n=1):  # a marimba run up into a chime, with a glitter of shaker
    m = sf_notes([(i * 0.08, p, 105, 0.3) for i, p in enumerate((65, 69, 72, 77, 81))], program=12, tail=1.0)
    c = sf_notes([(0.4, 89, 90, 1.2), (0.4, 93, 70, 1.2)], program=14, tail=1.2)
    g = sf_notes([(0.4 + i * 0.05, 70, 60 - i * 5, 0.05) for i in range(8)], drum=True, tail=0.6)
    L = max(m.shape[1], c.shape[1], g.shape[1])
    pad = lambda a: np.pad(a, ((0, 0), (0, L - a.shape[1])))
    return [finish(fx(pad(m) + pad(c) * 0.55 + pad(g) * 0.4, Reverb(room_size=0.55, wet_level=0.25)), -3)]


def s_fanfare(big):  # depot upgrades (and relics): brass and marimba, with a cymbal for the big one
    notes = [(0, 72, 100, 0.15), (0.12, 76, 100, 0.15), (0.24, 79, 105, 0.15), (0.36, 84, 115, 0.9)]
    if big:
        notes = [(0, 67, 100, 0.12), (0.1, 72, 100, 0.12), (0.2, 76, 105, 0.12), (0.3, 79, 110, 0.12), (0.42, 84, 118, 0.25), (0.62, 88, 120, 1.2)]
    br = sf_notes(notes, program=61, tail=1.5)
    end = notes[-1][0]
    ma = sf_notes([(end, notes[-1][1] - 24, 100, 1.0), (end, notes[-1][1] - 17, 90, 1.0), (end, notes[-1][1] - 12, 90, 1.0)], program=12, tail=1.5)
    parts = [br, ma * 0.7]
    if big:
        parts.append(sf_notes([(end, 49, 90, 1.5), (0, 36, 100, 0.2), (end, 36, 110, 0.2)], drum=True, tail=1.5) * 0.6)
    L = max(p.shape[1] for p in parts)
    tot = sum(np.pad(p, ((0, 0), (0, L - p.shape[1]))) for p in parts)
    return [finish(fx(tot, Reverb(room_size=0.6, wet_level=0.25)), -2)]


def s_jump(n=2):  # a springy hop: a rising whistle, a puff of air
    out = []
    for v in range(n):
        rng = np.random.default_rng(10 + v)
        d = 0.22
        w = tone(260 + v * 30, d, 780 + v * 60, "sine", 0.6) * env(int(d * SR), 0.004, 0.18, 0, 0.03)
        w2 = tone(520 + v * 60, d, 1500, "tri", 0.6) * env(int(d * SR), 0.004, 0.1, 0, 0.02) * 0.25
        air = bp(noise(0.15, rng) * expdec(int(0.15 * SR), 0.05), 2400, 0.3)[0] * 0.5
        out.append(finish(room(mix(0.3, (w, 0, 0.8), (w2, 0, 1), (air, 0, 0.6)), 0.2, 0.08), -5))
    return out


def s_flip(n=1):  # a cartoon somersault: a whooshing spin
    rng = np.random.default_rng(3)
    d = 0.35
    nz = noise(d, rng) * env(int(d * SR), 0.05, 0.25, 0, 0.05)
    sweep = np.concatenate([bp(nz[i:i + 512], 900 + 2600 * np.sin(np.pi * i / len(nz)) ** 2, 0.5)[0] for i in range(0, len(nz), 512)])
    t = tone(420, d, 900, "sine") * env(int(d * SR), 0.005, 0.2, 0, 0.1) * 0.3
    return [finish(room(mix(0.45, (sweep, 0, 1), (t, 0, 1)), 0.25, 0.1), -6)]


def splashy(size, rng, length=1.2):
    """a water splash: a hollow plop, a broad white crash, then droplets falling back"""
    L = length
    plop = tone(380 + 200 * (1 - size), 0.12, 1400, "sine", 0.5) * env(int(0.12 * SR), 0.002, 0.1, 0, 0.02)
    crash = noise(0.25 + 0.6 * size, rng) * env(int((0.25 + 0.6 * size) * SR), 0.004, 0.05, 0.4, 0.2 + 0.5 * size)
    crash = lp(crash, 3500 + 3000 * size)[0]
    hiss = hp(noise(0.3 + 0.3 * size, rng) * expdec(int((0.3 + 0.3 * size) * SR), 0.12), 5000)[0]
    parts = [(plop, 0, 0.5), (crash, 0.01, 0.9), (hiss, 0.02, 0.25)]
    for i in range(int(5 + 14 * size)):
        f = rng.uniform(900, 2400)
        dr = tone(f, 0.05, f * rng.uniform(1.4, 2.0), "sine", 0.5) * env(int(0.05 * SR), 0.001, 0.04, 0, 0.01)
        parts.append((dr, rng.uniform(0.08, 0.3 + 0.6 * size), rng.uniform(0.06, 0.16), rng.uniform(-0.6, 0.6)))
    if size > 0.5:  # a low thump for the big ones
        parts.append((tone(90, 0.3, 50) * expdec(int(0.3 * SR), 0.08), 0, 0.6))
    return mix(L, *parts)


def s_splash(i, n=2):
    sz = (i + 1) / 4
    return [finish(room(splashy(sz, np.random.default_rng(40 + i * 7 + v), 0.6 + sz), 0.3, 0.1), -3 - (3 - i) * 1.5) for v in range(n)]


def s_dive(n=1):  # head first into the water: a swoosh and a plunge
    rng = np.random.default_rng(5)
    sw = bp(noise(0.25, rng) * env(int(0.25 * SR), 0.15, 0.08, 0, 0.02), 1200, 0.3)[0]
    pl = splashy(0.55, rng, 0.9)
    under = lp(noise(0.5, rng) * env(int(0.5 * SR), 0.01, 0.4, 0, 0.1), 500)[0]
    return [finish(mix(1.1, (sw, 0, 0.5), (pl, 0.18, 1), (under, 0.25, 0.4)), -4)]


def s_slide(n=3):  # a slippery belly slide, short scuffs
    out = []
    for v in range(n):
        rng = np.random.default_rng(60 + v)
        d = 0.16
        x = bp(noise(d, rng) * env(int(d * SR), 0.01, 0.12, 0, 0.03), 700 + v * 120, 0.4)[0]
        out.append(finish(x, -10))
    return out


def s_boing(n=1):  # a spring: a twangy tone that wobbles down
    d = 0.5
    t = t_(d)
    f = 180 * (1 + 0.35 * np.exp(-t * 9) * np.sin(2 * np.pi * 18 * t))
    ph = np.cumsum(f) / SR
    x = (np.sin(2 * np.pi * ph) + 0.3 * np.sin(4 * np.pi * ph) + 0.15 * np.sin(6 * np.pi * ph)) * expdec(len(t), 0.14)
    return [finish(room(fx(x, PeakFilter(900, 6, 1.5)), 0.2, 0.08), -5)]


def s_trapped(n=1):  # a low, ominous swell (a lake cut off from the sea)
    a = sf_notes([(0, 43, 90, 1.4), (0.2, 50, 80, 1.2), (0.0, 31, 100, 1.6)], program=48, tail=1.5)
    t = sf_notes([(0, 47, 90, 0.5)], program=47, tail=1.5)  # timpani
    return [finish(fx(mixa((a, 1), (t, 0.5)), LowpassFilter(3000), Reverb(room_size=0.7, wet_level=0.3)), -3)]


def s_grab(n=1):  # a quick grab: a cloth snatch and a knock
    rng = np.random.default_rng(8)
    s = bp(noise(0.08, rng) * expdec(int(0.08 * SR), 0.025), 2000, 0.4)[0]
    k = tone(240, 0.08, 150) * expdec(int(0.08 * SR), 0.02)
    return [finish(mix(0.12, (s, 0, 0.6), (k, 0, 0.6)), -8)]


def s_jet(n=3):  # a puff of the jetpack
    out = []
    for v in range(n):
        rng = np.random.default_rng(80 + v)
        d = 0.14
        x = lp(noise(d, rng, "pink") * env(int(d * SR), 0.005, 0.1, 0, 0.03), 900)[0]
        th = tone(75, d, 55) * expdec(int(d * SR), 0.05) * 0.5
        out.append(finish(fx(mix(0.16, (x, 0, 1), (th, 0, 1)), Distortion(6)), -8))
    return out


def s_crouch(n=1):
    d = 0.12
    return [finish(tone(520, d, 300, "tri") * env(int(d * SR), 0.004, 0.1, 0, 0.02), -12)]


def s_pump(n=1):  # a hand pump stroke: a rubbery squeak and a gulp of water
    rng = np.random.default_rng(9)
    sq = fx(tone(170, 0.14, 95, "saw") * env(int(0.14 * SR), 0.005, 0.12, 0, 0.02), LowpassFilter(1200))[0]
    gl = lp(noise(0.2, rng) * env(int(0.2 * SR), 0.01, 0.15, 0, 0.04), 700)[0]
    bub = tone(300, 0.08, 700) * env(int(0.08 * SR), 0.002, 0.06, 0, 0.02)
    return [finish(mix(0.3, (sq, 0, 0.6), (gl, 0.04, 0.8), (bub, 0.1, 0.3)), -7)]


def s_scoop(n=6):  # dipping the bottle: a quick watery bloop, a little different each time
    out = []
    for v in range(n):
        rng = np.random.default_rng(100 + v)
        f0 = 260 + v * 45
        b = tone(f0, 0.11, f0 * 2.6, "sine", 0.4) * env(int(0.11 * SR), 0.003, 0.09, 0, 0.02)
        sp = lp(noise(0.09, rng) * expdec(int(0.09 * SR), 0.03), 2600)[0] * 0.35
        out.append(finish(mix(0.15, (b, 0, 0.8), (sp, 0, 1)), -9))
    return out


def s_pour(n=2):  # pouring into the depot: a gurgling stream
    out = []
    for v in range(n):
        rng = np.random.default_rng(120 + v)
        d = 0.8
        st = bp(noise(d, rng) * env(int(d * SR), 0.04, 0.1, 0.7, 0.25, 0.3), 1400, 0.3)[0]
        parts = [(st, 0, 0.6)]
        for i in range(9):
            f = rng.uniform(350, 900)
            parts.append((tone(f, 0.07, f * 1.8) * env(int(0.07 * SR), 0.002, 0.05, 0, 0.02), rng.uniform(0.02, 0.6), 0.25))
        out.append(finish(room(mix(0.9, *parts), 0.3, 0.1), -6))
    return out


def s_blip(n=6):  # a tiny UI/notebook blip, a little up the scale each variant
    out = []
    for v in range(n):
        p = (72, 74, 76, 79, 81, 84)[v]
        out.append(finish(sf_notes([(0, p, 80, 0.1)], program=11, tail=0.3), -10))
    return out


def s_quack(n=3):  # the rubber duck: a squeezed squeak
    out = []
    for v in range(n):
        d = 0.22
        f0 = 520 + v * 60
        x = tone(f0, d, f0 * 0.62, "saw", 0.7) * env(int(d * SR), 0.006, 0.16, 0.3, 0.04)
        x = fx(x, LadderFilter(mode=LadderFilter.Mode.BPF12, cutoff_hz=1300 + v * 150, resonance=0.7), Gain(6))[0]
        out.append(finish(x, -7))
    return out


def s_bubble(n=1):  # a lucky bubble: a bubbly rise into bell sparkles
    rng = np.random.default_rng(12)
    parts = []
    for i in range(6):
        f = 300 + i * 120
        parts.append((tone(f, 0.08, f * 2.4) * env(int(0.08 * SR), 0.002, 0.07, 0, 0.01), i * 0.035, 0.4))
    s = sf_notes([(0.15 + i * 0.05, p, 80, 0.4) for i, p in enumerate((79, 83, 86, 91, 95))], program=8, tail=0.8)
    b = mix(s.shape[1] / SR, *parts)
    return [finish(room(mixa((b, 1), (s, 1)), 0.4, 0.2), -4)]


def s_frenzy(n=1):  # Lucky Gulp frenzy: a rising triangle run and a sparkle
    a = sf_notes([(i * 0.06, p, 100, 0.25) for i, p in enumerate((60, 64, 67, 72, 76, 79, 84, 88))], program=12, tail=1.0)
    g = sf_notes([(0.5, 96, 80, 0.8), (0.55, 100, 70, 0.8)], program=9, tail=1.0)
    return [finish(fx(mixa((a, 1), (g, 0.6)), Reverb(room_size=0.5, wet_level=0.2)), -3)]


def s_sonar(n=1):  # a sonar ping with a long, echoing tail
    d = 2.4
    x = tone(1450, d) * expdec(int(d * SR), 0.35) + tone(2900, d) * expdec(int(d * SR), 0.08) * 0.2
    return [finish(fx(x, Delay(0.55, 0.35, 0.5), Reverb(room_size=0.8, wet_level=0.35)), -5)]


def s_gull(n=3):  # a seagull: two nasal, falling cries
    out = []
    for v in range(n):
        parts = []
        for k in range(2):
            d = 0.24
            f0 = 1500 + v * 120 + k * 60
            c = tone(f0, d, f0 * 0.6, "saw", 0.6) * env(int(d * SR), 0.015, 0.18, 0.2, 0.04)
            c = fx(c, LadderFilter(mode=LadderFilter.Mode.BPF12, cutoff_hz=1700, resonance=0.5), Gain(8))[0]
            parts.append((c, k * 0.3, 0.7))
        out.append(finish(room(mix(0.8, *parts), 0.5, 0.15), -8))
    return out


def s_whale(n=3):  # a whale far off: a long moaning glide, hollow, with a cavernous echo
    out = []
    for v in range(n):
        d = 3.0
        t = t_(d)
        f = (170 + v * 30) * (1 + 0.25 * np.sin(np.pi * t / d)) * (0.85 + 0.15 * np.sin(2 * np.pi * 0.7 * t))
        ph = np.cumsum(f) / SR
        x = (np.sin(2 * np.pi * ph) + 0.35 * np.sin(4 * np.pi * ph + 0.3) + 0.12 * np.sin(6 * np.pi * ph)) * env(len(t), 0.6, 0.4, 0.8, 0.9, d - 1.9)
        out.append(finish(fx(x, LowpassFilter(1600), Reverb(room_size=0.95, wet_level=0.5, dry_level=0.6)), -6))
    return out


def s_pop(n=3):  # a bubble popping
    out = []
    for v in range(n):
        rng = np.random.default_rng(140 + v)
        b = tone(650 + v * 90, 0.06, 1800 + v * 200, "sine", 0.4) * env(int(0.06 * SR), 0.001, 0.05, 0, 0.01)
        c = hp(noise(0.03, rng) * expdec(int(0.03 * SR), 0.006), 3000)[0]
        out.append(finish(mix(0.1, (b, 0, 0.8), (c, 0, 0.4)), -8))
    return out


def s_whoosh(n=1):
    rng = np.random.default_rng(14)
    d = 0.7
    nz = noise(d, rng, "pink") * env(int(d * SR), 0.25, 0.35, 0, 0.1)
    out = np.concatenate([bp(nz[i:i + 512], 500 + 1800 * np.sin(np.pi * i / len(nz)), 0.3)[0] for i in range(0, len(nz), 512)])
    return [finish(room(out, 0.3, 0.1), -6)]


def s_boom(n=1):  # a deep, round boom
    rng = np.random.default_rng(15)
    d = 1.6
    body = tone(80, d, 32, "sine", 0.4) * expdec(int(d * SR), 0.35)
    rum = lp(noise(d, rng, "brown") * expdec(int(d * SR), 0.5), 400)[0]
    crack = lp(noise(0.08, rng) * expdec(int(0.08 * SR), 0.02), 2500)[0]
    return [finish(fx(mix(d, (body, 0, 1), (rum, 0, 0.7), (crack, 0, 0.4)), Distortion(4), LowpassFilter(3000), Reverb(room_size=0.7, wet_level=0.25)), -2)]


def s_thunder(n=2):  # thunder: a crack and a long rolling rumble
    out = []
    for v in range(n):
        rng = np.random.default_rng(160 + v)
        d = 4.0
        rum = lp(noise(d, rng, "brown"), 300)[0]
        e = np.zeros(int(d * SR))
        for k in range(6):
            at = rng.uniform(0.1, 2.5)
            i0 = int(at * SR)
            e[i0:] += rng.uniform(0.4, 1.0) * expdec(len(e) - i0, rng.uniform(0.4, 0.9), 0.08)
        crack = hp(noise(0.3, rng) * expdec(int(0.3 * SR), 0.06), 800)[0]
        out.append(finish(fx(mix(d, (rum * e, 0, 1), (crack, 0, 0.5)), Reverb(room_size=0.9, wet_level=0.35)), -3))
    return out


def s_creak(n=3):  # a ship's hull groaning
    out = []
    for v in range(n):
        rng = np.random.default_rng(180 + v)
        d = 1.6
        t = t_(d)
        f = (62 + v * 14) * (1 + 0.18 * np.sin(t * 3.1 + v) + 0.06 * np.sin(t * 17))
        ph = np.cumsum(f) / SR
        saw = (2 * (ph % 1) - 1) * np.minimum(1, t / 0.25) * np.maximum(0, 1 - (t - 0.25) / 1.3)
        x = fx(saw, LadderFilter(mode=LadderFilter.Mode.BPF12, cutoff_hz=420 + v * 90, resonance=0.8), Gain(10))[0]
        parts = [(x, 0, 0.7)]
        for k in range(4):
            parts.append((bp(noise(0.04, rng) * expdec(int(0.04 * SR), 0.01), 2600 + rng.uniform(0, 1500), 0.7)[0], 0.15 + rng.uniform(0, 1.1), 0.3))
        out.append(finish(room(mix(d, *parts), 0.8, 0.3), -6))
    return out


def s_pinch(n=3):  # a crab's pinch: two clicky snaps
    out = []
    for v in range(n):
        rng = np.random.default_rng(200 + v)
        a = bp(noise(0.03, rng) * expdec(int(0.03 * SR), 0.006), 3200 + v * 400, 0.7)[0]
        b = bp(noise(0.03, rng) * expdec(int(0.03 * SR), 0.006), 3600 + v * 300, 0.7)[0]
        out.append(finish(mix(0.12, (a, 0, 1), (b, 0.05, 0.8)), -9))
    return out


def s_squish(n=3):  # a slug's squish
    out = []
    for v in range(n):
        rng = np.random.default_rng(220 + v)
        d = 0.3
        g = tone(210 + v * 30, d, 120, "sine") * env(int(d * SR), 0.02, 0.2, 0, 0.06)
        w = lp(noise(d, rng) * env(int(d * SR), 0.01, 0.2, 0, 0.05), 900)[0]
        out.append(finish(mix(0.35, (g, 0, 0.7), (w, 0, 0.5)), -9))
    return out


def s_step(kind, side, n=2):
    out = []
    p = 1.0 if side > 0 else 0.9
    for v in range(n):
        rng = np.random.default_rng(sum(map(ord, kind)) * 10 + (side + 1) * 3 + v)
        if kind == "sand":  # a soft crunch
            x = bp(noise(0.1, rng) * expdec(int(0.1 * SR), 0.03), 1500 * p, 0.2)[0]
            th = tone(95 * p, 0.06, 60) * expdec(int(0.06 * SR), 0.02) * 0.6
            out.append(finish(mix(0.12, (x, 0, 0.8), (th, 0, 0.6)), -14))
        elif kind == "wood":  # a hollow board knock
            k = tone(210 * p, 0.09, 160) * expdec(int(0.09 * SR), 0.025)
            k2 = tone(520 * p, 0.05) * expdec(int(0.05 * SR), 0.01)
            c = bp(noise(0.03, rng) * expdec(int(0.03 * SR), 0.008), 2600, 0.5)[0]
            out.append(finish(room(mix(0.12, (k, 0, 0.9), (k2, 0, 0.36), (c, 0, 0.3)), 0.15, 0.08), -12))
        elif kind == "water":  # a little slosh
            out.append(finish(splashy(0.12, rng, 0.3), -14))
        else:  # rock: a hard click
            x = hp(noise(0.05, rng) * expdec(int(0.05 * SR), 0.01), 2400 * p)[0]
            t = tone(140 * p, 0.03, 90, "square") * expdec(int(0.03 * SR), 0.008) * 0.3
            out.append(finish(mix(0.07, (x, 0, 0.8), (t, 0, 1)), -14))
    return out


def s_land(i, n=2):
    lv = [0.15, 0.35, 0.6, 1.0][i]
    out = []
    for v in range(n):
        rng = np.random.default_rng(240 + i * 5 + v)
        d = 0.2 + 0.3 * lv
        th = tone(120, d, 50) * expdec(int(d * SR), 0.05 + 0.08 * lv)
        du = lp(noise(d, rng) * expdec(int(d * SR), 0.04 + 0.1 * lv), 500 + 800 * lv)[0]
        out.append(finish(fx(mix(d + 0.1, (th, 0, 1), (du, 0, 0.5 + 0.4 * lv)), Distortion(2 + 6 * lv), LowpassFilter(3000)), -10 + 7 * lv))
    return out


# ------------------------------------------------------------------ loops (seamless)
def l_surf():  # waves breaking on the beach: slow swells and foamy hiss
    rng = np.random.default_rng(300)
    d = 12.0
    base = lp(noise(d + 1, rng, "pink"), 1800)[0]
    hiss = hp(noise(d + 1, rng), 3500)[0]
    t = t_(d + 1)
    sw = np.zeros_like(t)
    for at in (0.3, 4.4, 7.9):
        sw += np.exp(-((t - at - 1.0) ** 2) / 0.9) * 0.9 + np.exp(-((t - at - 2.2) ** 2) / 2.5) * 0.5
    x = mix(d + 1, (base * (0.25 + sw), 0, 0.8, -0.2), (hiss * (0.1 + 0.6 * sw), 0, 0.35, 0.25))
    return seamless(room(x, 0.6, 0.15), 1.0)


def l_wind():
    rng = np.random.default_rng(301)
    d = 10.0
    t = t_(d + 1)
    g = 0.5 + 0.3 * np.sin(2 * np.pi * t / 5.5) + 0.2 * np.sin(2 * np.pi * t / 2.3 + 1)
    x = noise(d + 1, rng, "pink")
    out = np.concatenate([bp(x[i:i + 2048] * g[i:i + 2048], 500 + 500 * g[i], 0.35)[0] for i in range(0, len(x), 2048)])
    return seamless(mix(d + 1, (out, 0, 1, -0.1), (np.roll(out, 9000), 0, 0.6, 0.3)), 1.0)


def l_rain():
    rng = np.random.default_rng(302)
    d = 8.0
    bed = hp(lp(noise(d + 1, rng, "pink"), 7000), 600)[0]
    parts = [(bed, 0, 0.5)]
    for i in range(500):
        f = rng.uniform(1500, 4500)
        parts.append((tone(f, 0.02, f * 0.6) * expdec(int(0.02 * SR), 0.004), rng.uniform(0, d), rng.uniform(0.02, 0.08), rng.uniform(-0.8, 0.8)))
    return seamless(mix(d + 1, *parts), 1.0)


def l_crickets():
    rng = np.random.default_rng(303)
    d = 8.0
    parts = []
    for c in range(4):
        f = rng.uniform(4200, 5200)
        per = rng.uniform(0.6, 1.1)
        pan = rng.uniform(-0.7, 0.7)
        at = rng.uniform(0, per)
        while at < d:
            ch = np.concatenate([tone(f, 0.012) * np.hanning(int(0.012 * SR)), np.zeros(int(0.008 * SR))] * 4)
            parts.append((ch, at, rng.uniform(0.05, 0.12), pan))
            at += per * rng.uniform(0.9, 1.1)
    return seamless(room(mix(d + 1, *parts), 0.5, 0.2), 1.0)


def l_fire():  # a soft roar with clustered crackles
    rng = np.random.default_rng(304)
    d = 6.0
    roar = lp(noise(d + 1, rng, "brown"), 600)[0]
    parts = [(roar, 0, 0.5)]
    at = 0.0
    while at < d:
        for k in range(rng.integers(1, 5)):
            c = bp(noise(0.012, rng) * expdec(int(0.012 * SR), 0.003), rng.uniform(1500, 5000), 0.3)[0]
            parts.append((c, at + k * rng.uniform(0.01, 0.04), rng.uniform(0.2, 0.6), rng.uniform(-0.5, 0.5)))
        at += rng.exponential(0.25)
    return seamless(mix(d + 1, *parts), 1.0)


def l_engine():  # the boat's outboard: a pulsing putter (its pitch rises with speed in the game)
    rng = np.random.default_rng(305)
    d = 4.0
    t = t_(d + 1)
    f = 32.0
    pulse = (np.sin(2 * np.pi * f * t) > 0.6).astype(float)
    pulse = lp(pulse, 900)[0]
    rum = lp(noise(d + 1, rng), 400)[0] * 0.4
    tone_ = tone(64, d + 1, kind="saw") * 0.25
    x = fx(pulse + rum + lp(tone_, 600)[0], Distortion(8), LowpassFilter(2200))[0]
    return seamless(mix(d + 1, (x, 0, 1)), 0.5)


def l_zip():  # the zip line's whir
    rng = np.random.default_rng(306)
    d = 3.0
    t = t_(d + 1)
    wh = tone(180, d + 1, kind="saw") * 0.3 + tone(360.5, d + 1) * 0.2
    x = bp(wh + noise(d + 1, rng) * 0.4, 900, 0.5)[0] * (0.8 + 0.2 * np.sin(2 * np.pi * 7 * t))
    return seamless(mix(d + 1, (x, 0, 1)), 0.5)


def l_rush():  # air rushing past (falling, gliding)
    rng = np.random.default_rng(307)
    d = 4.0
    x = noise(d + 1, rng, "pink")
    t = t_(d + 1)
    g = 0.7 + 0.3 * np.sin(2 * np.pi * t / 1.7)
    out = np.concatenate([bp(x[i:i + 2048] * g[i:i + 2048], 700 + 400 * g[i], 0.25)[0] for i in range(0, len(x), 2048)])
    return seamless(mix(d + 1, (out, 0, 1, -0.2), (np.roll(out, 5000), 0, 0.7, 0.2)), 0.8)


def l_hum():  # under the water: a deep, muffled drone with distant bubbles
    rng = np.random.default_rng(308)
    d = 8.0
    dr = lp(noise(d + 1, rng, "brown"), 250)[0]
    parts = [(dr, 0, 0.8), (tone(55, d + 1) * 0.15, 0, 1)]
    for i in range(14):
        f = rng.uniform(200, 600)
        parts.append((tone(f, 0.1, f * 2.2) * env(int(0.1 * SR), 0.003, 0.08, 0, 0.02), rng.uniform(0, d), 0.06, rng.uniform(-0.6, 0.6)))
    return seamless(fx(mix(d + 1, *parts), Reverb(room_size=0.9, wet_level=0.4)), 1.0)


# ------------------------------------------------------------------ voices: robot babble, one syllable per file
VOWELS = {"a": (800, 1200), "e": (500, 1900), "i": (330, 2300), "o": (500, 900), "u": (350, 800)}
VOICES = {  # base pitch, formant scale, wobble (Hz of vibrato), robot ring-mod depth, syllable length
    "uncle": (110, 0.85, 4.5, 0.25, 0.11),
    "grandma": (240, 1.15, 6.5, 0.15, 0.12),
    "prof": (190, 1.0, 0.0, 0.3, 0.075),
    "dj": (120, 0.9, 0.0, 0.35, 0.09),
    "mail": (300, 1.2, 0.0, 0.3, 0.07),
    "squad": (210, 1.05, 0.0, 0.5, 0.07),
    "mermaid": (330, 1.25, 5.0, 0.0, 0.11),  # (no robot in her: a soft, sing-song voice)
}


def syllable(voice, k):
    f0, fs, wob, ring, dur = VOICES[voice]
    rng = np.random.default_rng(sum(map(ord, voice)) * 31 + k)
    vw = "aeiou"[k % 5]
    f1, f2 = VOWELS[vw]
    t = t_(dur)
    up = 1 + 0.08 * (rng.random() - 0.5)
    f = f0 * up * (1 + 0.12 * np.sin(np.pi * t / dur) * (1 if k % 2 else -1)) * (1 + (0.03 * np.sin(2 * np.pi * wob * t) if wob else 0))
    ph = np.cumsum(f) / SR
    src = 2 * (ph % 1) - 1  # a buzzy source
    x = fx(src, LadderFilter(mode=LadderFilter.Mode.BPF12, cutoff_hz=f1 * fs, resonance=0.6))[0] + \
        0.6 * fx(src, LadderFilter(mode=LadderFilter.Mode.BPF12, cutoff_hz=f2 * fs, resonance=0.6))[0]
    if ring:  # the robot in them
        x = x * (1 - ring + ring * np.sin(2 * np.pi * 60 * fs * t))
    if k % 3 == 0:  # a consonant tick at the front
        c = hp(noise(0.012, rng) * expdec(int(0.012 * SR), 0.003), 3000)[0]
        x[:len(c)] += c * 0.5
    x = x * env(len(t), 0.008, dur * 0.6, 0.5, dur * 0.3, 0.0)
    return finish(fx(x, HighpassFilter(120), PeakFilter(2500, 3, 1.0)), -9)


def clink(rng, f, dur=0.22):
    """one small coin striking another: a few inharmonic metal partials, a bright tick at the front"""
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k, (m, g, tau) in enumerate([(1.0, 1.0, 0.09), (2.76, 0.6, 0.05), (5.4, 0.35, 0.03), (8.93, 0.2, 0.018)]):
        x += g * np.sin(2 * np.pi * f * m * (1 + 0.003 * rng.standard_normal()) * t + rng.random() * 6) * np.exp(-t / (tau * (0.7 + 0.6 * rng.random())))
    tick = hp(noise(0.006, rng) * expdec(int(0.006 * SR), 0.0015), 4000)[0]
    x[:len(tick)] += tick * 0.6
    return x


def s_change(n=4):  # loose change: a handful of coins clinking and settling (a trinket sold)
    out = []
    for v in range(n):
        rng = np.random.default_rng(700 + v)
        parts = []
        tt = 0.0
        for k in range(7 + v):
            tt += 0.025 + rng.random() * 0.06 * (1 + k * 0.15)
            f = rng.choice([2350, 2780, 3120, 3460, 3900, 4400]) * (0.97 + 0.06 * rng.random())
            parts.append((clink(rng, f), tt, 0.35 + 0.65 * rng.random() * (1 - k * 0.06), rng.random() * 1.2 - 0.6))
        jing = hp(noise(tt + 0.1, rng, "pink") * env(int((tt + 0.1) * SR), 0.01, 0.1, 0.3, 0.1, tt - 0.2), 5000)[0] * 0.08
        parts.append((jing, 0.0, 1.0))
        out.append(finish(room(mix(tt + 0.35, *parts), 0.18, 0.1), -5))
    return out


def s_spout(n=2):  # a whale blowing at the surface: a big breathy whoosh and a spray of droplets
    out = []
    for v in range(n):
        rng = np.random.default_rng(810 + v)
        d = 1.6
        x = noise(d, rng, "pink") * env(int(d * SR), 0.04, 0.3, 0.6, 0.9, 0.3)
        x = fx(x, LowpassFilter(1800 + v * 300), HighpassFilter(120))[0]
        sp = hp(noise(d, rng) * env(int(d * SR), 0.3, 0.2, 0.3, 0.8, 0.2), 3500)[0] * 0.25
        out.append(finish(room(mix(d + 0.2, (x, 0, 1.0), (sp, 0.15, 1.0)), 0.6, 0.25), -5))
    return out


def s_dolphin(n=3):  # dolphin chatter: quick whistles gliding up and down, and a burst of clicks
    out = []
    for v in range(n):
        rng = np.random.default_rng(830 + v)
        parts = []
        tt = 0.0
        for k in range(3 + v):
            d = 0.12 + rng.random() * 0.2
            f0 = 5200 + rng.random() * 3000
            f1 = f0 * (1.5 if rng.random() < .5 else 0.65)
            w = tone(f0, d, f1, "sine", 0.7 + rng.random()) * env(int(d * SR), 0.01, 0.05, 0.8, 0.04, d - 0.1)
            parts.append((w * 0.5, tt, 1.0))
            tt += d + 0.03 + rng.random() * 0.08
        for k in range(18):  # clicks
            c = hp(noise(0.003, rng) * expdec(int(0.003 * SR), 0.0008), 2500)[0]
            parts.append((c, tt + k * (0.018 + 0.004 * np.sin(k)), 0.6))
        out.append(finish(room(mix(tt + 0.5, *parts), 0.5, 0.2), -9))
    return out


def s_leviathan(n=2):  # far below: an enormous, slow groan, a rumble under it, the dark ringing with it
    out = []
    for v in range(n):
        rng = np.random.default_rng(850 + v)
        d = 7.0
        t = t_(d)
        f = (42 + v * 7) * (1 + 0.35 * np.sin(np.pi * t / d) ** 2) * (1 + 0.04 * np.sin(2 * np.pi * 0.3 * t))
        ph = np.cumsum(f) / SR
        x = (np.sin(2 * np.pi * ph) + 0.6 * np.sin(4 * np.pi * ph + 0.4) + 0.35 * np.sin(6 * np.pi * ph + 1.1) + 0.2 * np.sin(9 * np.pi * ph)) * env(len(t), 1.5, 0.5, 0.9, 2.5, d - 4.5)
        rum = lp(noise(d, rng, "brown") * env(len(t), 1.0, 0.5, 0.8, 2.0, d - 3.5), 120)[0] * 0.8
        out.append(finish(fx(mix(d + 1.0, (x, 0, 1.0), (rum, 0, 1.0)), LowpassFilter(900), Reverb(room_size=1.0, wet_level=0.55, dry_level=0.6, damping=0.3)), -4))
    return out


SFX = {
    "click": s_click, "coin": s_coin, "buy": s_buy, "secret": s_secret, "level": s_level, "jump": s_jump, "flip": s_flip,
    "dive": s_dive, "slide": s_slide, "boing": s_boing, "trapped": s_trapped, "grab": s_grab, "jet": s_jet, "crouch": s_crouch,
    "pump": s_pump, "scoop": s_scoop, "pour": s_pour, "blip": s_blip, "quack": s_quack, "bubble": s_bubble, "frenzy": s_frenzy,
    "sonar": s_sonar, "gull": s_gull, "whale": s_whale, "pop": s_pop, "whoosh": s_whoosh, "boom": s_boom, "thunder": s_thunder,
    "creak": s_creak, "pinch": s_pinch, "squish": s_squish, "change": s_change, "spout": s_spout, "dolphin": s_dolphin, "leviathan": s_leviathan,
    "fanfare": lambda: s_fanfare(False), "fanfare_big": lambda: s_fanfare(True),
}
for _i in range(4):
    SFX["splash_%d" % _i] = (lambda i: lambda: s_splash(i))(_i)
    SFX["land_%d" % _i] = (lambda i: lambda: s_land(i))(_i)
for _k in ("sand", "wood", "water", "rock"):
    for _s in (1, -1):
        SFX["step_%s_%d" % (_k, _s)] = (lambda k, s: lambda: s_step(k, s))(_k, _s)
for _v in VOICES:
    SFX["voice_" + _v] = (lambda v: lambda: [syllable(v, k) for k in range(8)])(_v)
LOOPS = {"surf": l_surf, "wind": l_wind, "rain": l_rain, "crickets": l_crickets, "fire": l_fire, "engine": l_engine, "zip": l_zip, "rush": l_rush, "hum": l_hum}


def main(names):
    for nm in names or (list(SFX) + ["loop_" + k for k in LOOPS]):
        if nm.startswith("loop_"):
            x = LOOPS[nm[5:]]()
            pk = np.max(np.abs(x)) + 1e-9
            save(nm, x * (10 ** (-6 / 20) / pk))
            print(nm, f"{x.shape[1] / SR:.1f} s")
            continue
        vs = SFX[nm]()
        for v, x in enumerate(vs):
            save(f"{nm}_{v}", x)
        print(nm, len(vs), "variants", f"{max(x.shape[1] for x in vs) / SR:.2f} s")


if __name__ == "__main__":
    main(sys.argv[1:])
