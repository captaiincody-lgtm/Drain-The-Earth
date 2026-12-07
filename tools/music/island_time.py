"""Island Time, arranged for sampled instruments: writes one MIDI file per stem.

The song keeps the game's chord progression (32 bars in F major, 104 bpm) and adds a written melody:
steel drums (A), a flute answer (B), steel drums with a marimba harmony (A'), and both together with a
glockenspiel (C). Underneath: an island bass, an offbeat nylon-guitar skank, marimba arpeggios, a soft
string pad and hand percussion. render.py turns the stems into a mixed, seamlessly looping OGG.
"""
import random

import pretty_midi

BPM = 104
BEAT = 60.0 / BPM
BARS = 32
random.seed(7)

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def pitch(name):
    """'Bb5' -> MIDI number"""
    n = NOTE[name[0]]
    rest = name[1:]
    if rest.startswith("b"):
        n -= 1
        rest = rest[1:]
    elif rest.startswith("#"):
        n += 1
        rest = rest[1:]
    return n + 12 * (int(rest) + 1)


# the game's progression: one chord a bar
PROG = "I V vi IV I V IV V IV V I vi ii V I I I V vi IV I iii IV V IV V iii vi ii V I I".split()
CHORDS = {"I": ["F", "A", "C"], "ii": ["G", "Bb", "D"], "iii": ["A", "C", "E"], "IV": ["Bb", "D", "F"],
          "V": ["C", "E", "G"], "vi": ["D", "F", "A"]}

MELODY = [
    # A: steel drums
    "A4:.5 C5:.5 F5:1 r:.5 E5:.5 D5:.5 C5:.5", "E5:1.5 D5:.5 C5:.5 D5:.5 E5:1",
    "F5:.5 E5:.5 D5:.5 A4:1 r:.5 D5:.5 E5:.5", "F5:1.5 G5:.5 F5:.5 D5:.5 r:1",
    "A4:.5 C5:.5 F5:1 r:.5 G5:.5 A5:.5 G5:.5", "E5:1.5 C5:.5 G5:1 E5:1",
    "D5:.5 F5:.5 Bb5:1 A5:.5 G5:.5 F5:.5 D5:.5", "E5:1 G5:1 C5:2",
    # B: flute
    "D5:2 F5:1 Bb5:1", "A5:1.5 G5:.5 E5:2", "F5:1 A5:1 C6:1.5 A5:.5", "G5:2 F5:1 D5:1",
    "Bb4:1 D5:1 G5:1.5 F5:.5", "E5:1 F5:.5 G5:.5 C6:2", "A5:3 G5:.5 F5:.5", "F5:2 r:2",
    # A': steel drums, varied, with a marimba harmony
    "C5:.5 F5:.5 A5:1 r:.5 G5:.5 F5:.5 E5:.5", "G5:1.5 E5:.5 C5:.5 D5:.5 E5:1",
    "D5:.5 F5:.5 A5:.5 D6:1 r:.5 C6:.5 A5:.5", "Bb5:1.5 A5:.5 G5:.5 F5:.5 D5:1",
    "C5:.5 F5:.5 A5:1 r:.5 G5:.5 A5:.5 C6:.5", "C6:1.5 A5:.5 E5:1 A5:1",
    "Bb5:.5 A5:.5 G5:.5 F5:.5 D5:1 F5:1", "E5:1 G5:1.5 r:1.5",
    # C: steel drums and flute together, a glockenspiel on the long notes
    "D6:1 C6:.5 Bb5:.5 F5:1 D5:1", "E5:.5 G5:.5 C6:1 Bb5:.5 A5:.5 G5:1", "A5:1 E5:1 C5:1 E5:1",
    "F5:1.5 E5:.5 D5:1 A5:1", "G5:1 Bb5:1 D6:1.5 C6:.5", "Bb5:1 A5:.5 G5:.5 E5:1 C5:1",
    "F5:.5 G5:.5 A5:.5 C6:.5 A5:1 G5:1", "F5:2 r:2",
]

SWING = 0.07  # off-beat eighths land a touch late


def t_of(bar, beat, human=0.008):
    if abs(beat * 2 - round(beat * 2)) < 1e-6 and round(beat * 2) % 2 == 1:
        beat += SWING
    return (bar * 4 + beat) * BEAT + random.uniform(-human, human)


def add(inst, bar, beat, dur, p, vel, human=0.008):
    s = max(0.0, t_of(bar, beat, human))
    e = (bar * 4 + beat + dur) * BEAT
    v = max(1, min(127, int(vel + random.uniform(-6, 6))))
    inst.notes.append(pretty_midi.Note(velocity=v, pitch=p, start=s, end=max(s + 0.03, e)))


def parse(bar_str):
    out = []
    at = 0.0
    for tok in bar_str.split():
        nm, d = tok.split(":")
        d = float(d)
        if nm != "r":
            out.append((at, d, pitch(nm)))
        at += d
    assert abs(at - 4) < 1e-6, bar_str
    return out


def chord_pitches(sym, lo):
    """the chord's notes voiced upward from MIDI note lo"""
    out = []
    for nm in CHORDS[sym]:
        p = NOTE[nm[0]] - (1 if "b" in nm else 0)
        while p < lo:
            p += 12
        out.append(p)
    return sorted(out)


def root_of(sym, lo):
    """the chord's root as the first MIDI note at or above lo"""
    nm = CHORDS[sym][0]
    pc = NOTE[nm[0]] - (1 if "b" in nm else 0)
    return lo + ((pc - lo) % 12)


def stems(passes=2):
    """every stem as its own PrettyMIDI (the whole song, played `passes` times in a row)"""
    S = {}

    def stem(name, program, drum=False):
        pm = pretty_midi.PrettyMIDI(initial_tempo=BPM)
        inst = pretty_midi.Instrument(program=program, is_drum=drum, name=name)
        pm.instruments.append(inst)
        S[name] = pm
        return inst

    steel = stem("steel", 114)
    flute = stem("flute", 73)
    mar_lead = stem("marimba_harmony", 12)
    glock = stem("glock", 9)
    bass = stem("bass", 32)
    gtr = stem("guitar", 24)
    arp = stem("marimba", 12)
    pad = stem("pad", 49)
    drums = stem("drums", 0, drum=True)

    for ps in range(passes):
        random.seed(7)  # every pass is played exactly alike, so the loop point is seamless
        for b in range(BARS):
            bar = ps * BARS + b
            sym = PROG[b]
            sec = b // 8  # 0 A, 1 B, 2 A', 3 C
            mel = parse(MELODY[b])
            ch_low = chord_pitches(sym, 53)
            # the tune
            for at, d, p in mel:
                if sec in (0, 2, 3):
                    add(steel, bar, at, d * 0.9, p, 92 if sec != 3 else 86)
                if sec in (1, 3):
                    add(flute, bar, at, d * 0.97, p + (12 if sec == 3 and p < 74 else 0), 80, 0.004)
                if sec == 2:  # a harmony a third (diatonic) below, on the marimba
                    below = [q for q in range(p - 5, p - 2) if (q - 5) % 12 in (0, 2, 4, 5, 7, 9, 10)]
                    add(mar_lead, bar, at, d * 0.8, below[-1] if below else p - 4, 62)
                if sec == 3 and d >= 1:
                    add(glock, bar, at, 0.5, p + 12, 58)
            # the bass: root, a bounce to the fifth, the octave, and a step toward the next bar
            root = root_of(sym, 38)
            fifth = root + 7
            nxt = root_of(PROG[(b + 1) % BARS], 38)
            add(bass, bar, 0, 0.8, root, 100, 0.004)
            add(bass, bar, 1.5, 0.45, fifth, 82, 0.004)
            add(bass, bar, 2, 0.9, root + 12 if sec in (1, 3) else root, 90, 0.004)
            add(bass, bar, 3, 0.45, fifth, 80, 0.004)
            add(bass, bar, 3.5, 0.45, nxt + (1 if nxt < root else -1) if nxt != root else root + 7, 76, 0.004)
            # the nylon-guitar skank on the off-beats (a strum on the one in B and C)
            for at in (0.5, 1.5, 2.5, 3.5):
                for i, p in enumerate(chord_pitches(sym, 60)):
                    add(gtr, bar, at + i * 0.012, 0.22, p, 66 if at != 2.5 else 72, 0.003)
            if sec in (1, 3):
                for i, p in enumerate(chord_pitches(sym, 55) + [chord_pitches(sym, 55)[0] + 12]):
                    add(gtr, bar, i * 0.02, 1.2, p, 60, 0.003)
            # marimba arpeggios (sparse in A, running eighths from B on)
            tones = chord_pitches(sym, 65) + [chord_pitches(sym, 65)[0] + 12]
            if sec == 0:
                for at, k in ((0, 0), (1.5, 1), (3, 2)):
                    add(arp, bar, at, 0.4, tones[k] + 12, 54)
            else:
                order = [0, 1, 2, 3, 2, 1, 2, 3] if b % 2 == 0 else [3, 2, 1, 2, 0, 1, 2, 1]
                for i, k in enumerate(order):
                    add(arp, bar, i * 0.5, 0.35, tones[k], 50 if i % 2 else 60)
            # a soft string pad under B, A' and C
            if sec >= 1:
                for p in chord_pitches(sym, 57):
                    add(pad, bar, 0, 4.0, p, 40 if sec != 3 else 50, 0.0)
            # hand percussion
            add(drums, bar, 0, 0.1, 36, 96)  # kick
            add(drums, bar, 2.5, 0.1, 36, 70)
            if sec >= 1:
                add(drums, bar, 1.5, 0.1, 36, 58)
            for at in (1, 3):
                add(drums, bar, at, 0.1, 37, 74)  # rim
            for i in range(16):  # shaker sixteenths, leaning on the off-beats
                add(drums, bar, i * 0.25, 0.05, 70, 52 if i % 2 else 34, 0.004)
            for at, p in ((0.75, 63), (1.5, 64), (2.0, 62), (3.25, 63), (3.5, 64)):  # congas
                add(drums, bar, at, 0.1, p, 66 if sec else 54)
            if sec == 3:  # 3-2 son clave
                for at in ((0, 1.5, 3) if b % 2 == 0 else (1, 2)):
                    add(drums, bar, at, 0.05, 75, 70)
            if sec == 1 and b % 2 == 0:
                add(drums, bar, 0, 0.5, 81, 60)  # triangle
            if b % 8 == 0:
                add(drums, bar, 0, 1.0, 55, 64 if b else 40)  # a splash to start each section
    return S


if __name__ == "__main__":
    import os
    os.makedirs("/tmp/music/island", exist_ok=True)
    for nm, pm in stems().items():
        pm.write(f"/tmp/music/island/{nm}.mid")
    print("wrote", len(stems()), "stems,", BARS * 4 * BEAT, "s per pass")
