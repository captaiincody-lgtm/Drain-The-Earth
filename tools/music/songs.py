"""The radio's other nine songs, arranged for sampled instruments (Island Time has its own file).

Each song keeps the game's key, tempo and chord progression and gets a written melody: section A and an
answering section B, eight bars each, played A B A B with the instruments changing each time round. The
beach songs are bright and bouncy; the deep-sea ones (Twilight Drift, Abyssal Groove, Hadal Hymn) are slower,
airier and more mysterious. stems(song) returns one PrettyMIDI per instrument role for render.py.

Melody notation: "NOTE:beats" per note, "r:beats" for a rest, a "~" after the note for tremolo picking.
"""
import random

import pretty_midi

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
ROMAN = {"I": 0, "II": 1, "III": 2, "IV": 3, "V": 4, "VI": 5, "VII": 6}
MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]


def pitch(name):
    n = NOTE[name[0]]
    rest = name[1:]
    while rest and rest[0] in "b#":
        n += -1 if rest[0] == "b" else 1
        rest = rest[1:]
    return n + 12 * (int(rest) + 1)


SONGS = {
    "coconut": {
        "bpm": 120, "root": 48, "minor": False, "swing": 0.12, "prog": "I IV V IV I vi IV V",
        "A": ["G4:.5 C5:.5 E5:.5 G5:.5 r:.5 E5:.5 G5:1", "A5:.5 G5:.5 F5:.5 C5:.5 A4:1 r:1",
              "B4:.5 D5:.5 G5:.5 D5:.5 F5:1 E5:.5 D5:.5", "C5:1.5 A4:.5 F4:1 r:1",
              "E5:.5 G5:.5 C6:1 B5:.5 G5:.5 E5:1", "A5:.5 G5:.5 E5:.5 C5:.5 E5:1 r:1",
              "F5:.5 A5:.5 C6:.5 A5:.5 G5:.5 F5:.5 E5:.5 D5:.5", "D5:1 G5:1 r:2"],
        "B": ["C6:.5 C6:.5 r:.5 G5:.5 A5:.5 G5:.5 E5:1", "F5:.5 F5:.5 r:.5 C5:.5 D5:.5 C5:.5 A4:1",
              "B4:.5 D5:.5 G5:.5 B5:.5 D6:1 B5:1", "A5:1.5 G5:.5 F5:2",
              "E5:.5 E5:.5 G5:.5 E5:.5 C6:1 G5:1", "A5:.5 B5:.5 C6:.5 B5:.5 A5:1 E5:1",
              "F5:.5 E5:.5 D5:.5 C5:.5 A4:.5 C5:.5 F5:1", "G5:1 B4:.5 D5:.5 G5:2"],
        "inst": {"lead": 12, "lead2": 78, "harm": 114, "sparkle": 9, "bass": 32, "comp": 24, "arp": 13, "pad": 48},
        "plan": [("A", ["lead"], 1), ("B", ["lead2"], 2), ("A", ["lead", "lead2"], 2), ("B", ["harm", "sparkle"], 3)],
        "bass": "walk", "comp": "strum", "arp": "arp8", "drums": "shuffle",
    },
    "lagoon": {
        "bpm": 82, "root": 50, "minor": False, "swing": 0.05, "prog": "I iii IV I vi IV V V",
        "A": ["F#5:1 A5:.5 F#5:.5 D5:1 E5:1", "F#5:1.5 E5:.5 C#5:1 A4:1",
              "B4:.5 D5:.5 G5:1 F#5:.5 E5:.5 D5:1", "A4:1 D5:1 F#5:2",
              "F#5:.5 B5:.5 A5:1 F#5:1 D5:1", "E5:.5 G5:.5 B5:1 A5:.5 G5:.5 E5:1",
              "C#5:.5 E5:.5 A5:1 G5:.5 F#5:.5 E5:1", "E5:2 r:2"],
        "B": ["A5:.5 D6:.5 A5:.5 F#5:.5 A5:2", "C#6:.5 A5:.5 F#5:.5 E5:.5 F#5:2",
              "G5:.5 B5:.5 D6:.5 B5:.5 G5:1 A5:1", "F#5:3 r:1",
              "D6:.5 C#6:.5 B5:.5 A5:.5 F#5:1 B5:1", "B5:.5 A5:.5 G5:.5 E5:.5 D5:1 B4:1",
              "C#5:.5 E5:.5 A5:.5 C#6:.5 E6:1 C#6:1", "A5:2 E5:1 C#5:1"],
        "inst": {"lead": 108, "lead2": 8, "harm": 46, "sparkle": 10, "bass": 32, "comp": 46, "arp": 46, "pad": 89},
        "plan": [("A", ["lead"], 1), ("B", ["lead2"], 2), ("A", ["lead", "harm"], 2), ("B", ["lead2", "sparkle"], 3)],
        "bass": "bounce", "comp": "harp", "arp": "arp8", "drums": "breeze",
    },
    "twilight": {
        "bpm": 94, "root": 50, "minor": True, "swing": 0.0, "prog": "i VI III VII i iv VI v",
        "A": ["D5:1 F5:.5 A5:1.5 G5:.5 F5:.5", "D5:2 F5:1 Bb5:1", "A5:1.5 G5:.5 F5:1 C5:1", "E5:2 G5:1 E5:1",
              "F5:.5 E5:.5 D5:1 A4:1 D5:1", "G5:1.5 A5:.5 Bb5:1 D5:1", "F5:1 D5:1 Bb4:1 D5:1", "E5:2 C5:1 A4:1"],
        "B": ["A5:.5 D6:.5 C6:.5 A5:.5 F5:2", "Bb5:.5 A5:.5 F5:.5 D5:.5 F5:2", "C6:1 A5:1 F5:1 A5:1", "G5:3 E5:1",
              "D6:1 A5:1 F5:1.5 E5:.5", "D5:1 G5:1 Bb5:1 A5:1", "F5:2 D5:1 F5:1", "E5:4"],
        "inst": {"lead": 11, "lead2": 52, "harm": 92, "sparkle": 9, "bass": 35, "comp": 89, "arp": 8, "pad": 89},
        "plan": [("A", ["lead"], 1), ("B", ["lead", "lead2"], 2), ("A", ["lead", "sparkle"], 2), ("B", ["lead2", "harm"], 2)],
        "bass": "drift", "comp": "none", "arp": "arp8_soft", "drums": "soft",
    },
    "abyss": {
        "bpm": 100, "root": 45, "minor": True, "swing": 0.04, "prog": "i i VI VII i i iv v",
        "A": ["E5:1 A5:.5 C6:.5 B5:1 A5:1", "G5:.5 A5:.5 E5:1 r:1 C5:1", "F5:1 A5:.5 C6:.5 A5:1 F5:1", "G5:1.5 B5:.5 D6:1 B5:1",
              "C6:.5 B5:.5 A5:1 E5:1 A5:1", "G5:1 E5:1 C5:1 E5:1", "F5:.5 E5:.5 D5:1 A5:1 F5:1", "E5:2 B4:2"],
        "B": ["A5:2 C6:1 E6:1", "D6:1 C6:1 B5:1 A5:1", "C6:2 A5:1 F5:1", "G5:1 B5:1 D6:2",
              "E6:1 D6:.5 C6:.5 B5:1 A5:1", "C6:2 E5:2", "D5:1 F5:1 A5:1 D6:1", "B5:3 G5:1"],
        "inst": {"lead": 10, "lead2": 98, "harm": 94, "sparkle": 14, "bass": 39, "comp": 94, "arp": 11, "pad": 94},
        "plan": [("A", ["lead"], 1), ("B", ["lead2", "lead"], 2), ("A", ["lead", "sparkle"], 2), ("B", ["harm", "lead2"], 2)],
        "bass": "deep", "comp": "none", "arp": "sonar", "drums": "deep",
    },
    "hadal": {
        "bpm": 68, "root": 43, "minor": True, "swing": 0.0, "prog": "i VI iv i III VII i i",
        "A": ["D5:2 Bb4:1 D5:1", "Eb5:2 G5:2", "G5:1 F5:1 Eb5:2", "D5:4", "F5:2 D5:1 F5:1", "A5:2 C6:1 A5:1", "Bb5:2 A5:1 G5:1", "G5:4"],
        "B": ["G5:2 Bb5:2", "Bb5:1 G5:1 Eb5:2", "C6:2 G5:2", "Bb5:3 A5:1", "Bb5:2 F5:2", "C6:1 A5:1 F5:2", "D5:1 G5:1 Bb5:1 A5:1", "G5:4"],
        "inst": {"lead": 52, "lead2": 14, "harm": 19, "sparkle": 14, "bass": 89, "comp": 19, "arp": 8, "pad": 91},
        "plan": [("A", ["lead"], 0), ("B", ["lead", "harm"], 1), ("A", ["lead", "lead2"], 1), ("B", ["harm", "sparkle"], 0)],
        "bass": "drone", "comp": "organ", "arp": "none", "drums": "none",
    },
    "surf": {
        "bpm": 138, "root": 52, "minor": False, "swing": 0.0, "prog": "I IV I V I IV V I",
        "A": ["E5:.5 G#5:.5 B5:.5 G#5:.5 E5:.5 G#5:.5 B5:1", "C#6:.5 B5:.5 A5:.5 E5:.5 C#5:1 E5:1",
              "B4:.5 E5:.5 G#5:.5 B5:.5 E6:1 B5:1", "D#6:.5 C#6:.5 B5:.5 F#5:.5 D#5:1 B4:1",
              "E5:.5 E5:.5 G#5:.5 E5:.5 B5:1 G#5:1", "A5:.5 C#6:.5 E6:.5 C#6:.5 A5:1 E5:1",
              "F#5:.5 A5:.5 B5:.5 D#6:.5 F#6:1 D#6:1", "E6:1 B5:.5 G#5:.5 E5:2"],
        "B": ["B5~:2 G#5~:2", "A5~:2 C#6~:2", "B5~:2 E6~:2", "D#6~:2 F#6~:2",
              "E6~:1 D#6~:1 C#6~:1 B5~:1", "C#6~:2 A5~:2", "B5~:1 A5~:1 G#5~:1 F#5~:1", "E5~:4"],
        "inst": {"lead": 27, "lead2": 26, "harm": 16, "sparkle": 9, "bass": 34, "comp": 16, "arp": 27, "pad": 16},
        "plan": [("A", ["lead"], 2), ("B", ["lead2"], 3), ("A", ["lead", "harm"], 3), ("B", ["lead2", "sparkle"], 3)],
        "bass": "surf", "comp": "organ_stabs", "arp": "none", "drums": "surf",
    },
    "samba": {
        "bpm": 112, "root": 55, "minor": False, "swing": 0.0, "prog": "ii V I vi ii V I I",
        "A": ["E5:.5 A5:.5 C6:.5 A5:.5 B5:.5 A5:.5 E5:1", "F#5:.5 A5:.5 D6:.5 C6:.5 A5:1 F#5:1",
              "G5:.5 B5:.5 D6:1 B5:.5 G5:.5 D5:1", "E5:1.5 G5:.5 B5:1 G5:1",
              "C6:.5 B5:.5 A5:.5 E5:.5 G5:.5 A5:.5 C6:1", "D6:.5 C6:.5 A5:.5 F#5:.5 D5:1 F#5:1",
              "G5:.5 A5:.5 B5:.5 D6:.5 G6:1 D6:1", "B5:1 G5:1 r:2"],
        "B": ["A5:1 C6:.5 E6:1 C6:.5 A5:1", "F#6:1 E6:.5 D6:.5 A5:2", "B5:.5 D6:.5 G6:.5 D6:.5 B5:1 G5:1", "B5:2 E6:1 B5:1",
              "C6:.5 E6:.5 C6:.5 A5:.5 E5:1 A5:1", "D6:1 F#6:1 A6:1 F#6:1", "G6:1 D6:.5 B5:.5 G5:1 B5:1", "G5:2 r:2"],
        "inst": {"lead": 114, "lead2": 73, "harm": 61, "sparkle": 9, "bass": 32, "comp": 24, "arp": 12, "pad": 48},
        "plan": [("A", ["lead"], 2), ("B", ["lead2", "harm"], 3), ("A", ["lead", "lead2"], 3), ("B", ["lead", "harm", "sparkle"], 3)],
        "bass": "samba", "comp": "bossa", "arp": "none", "drums": "samba",
    },
    "bubble": {
        "bpm": 126, "root": 57, "minor": False, "swing": 0.0, "prog": "I vi IV V I vi IV V",
        "A": ["E5:.5 A5:.5 C#6:.5 A5:.5 B5:.5 A5:.5 E5:1", "F#5:.5 A5:.5 C#6:1 B5:.5 A5:.5 F#5:1",
              "D5:.5 F#5:.5 A5:.5 D6:.5 C#6:.5 B5:.5 A5:1", "G#5:.5 B5:.5 E6:1 B5:1 r:1",
              "C#6:.5 C#6:.5 B5:.5 A5:.5 B5:.5 C#6:.5 E6:1", "C#6:.5 A5:.5 F#5:1 A5:.5 B5:.5 C#6:1",
              "D6:.5 C#6:.5 B5:.5 A5:.5 F#5:1 A5:1", "B5:1 G#5:.5 E5:.5 B5:2"],
        "B": ["A5:.5 A5:.5 C#6:.5 A5:.5 E6:1 C#6:1", "F#5:.5 F#5:.5 A5:.5 F#5:.5 C#6:1 A5:1",
              "D6:.5 D6:.5 F#6:.5 D6:.5 A5:1 F#5:1", "E6:.5 D6:.5 C#6:.5 B5:.5 G#5:1 B5:1",
              "A5:.5 A5:.5 C#6:.5 A5:.5 E6:1 C#6:1", "F#5:.5 F#5:.5 A5:.5 F#5:.5 C#6:1 A5:1",
              "D6:.5 E6:.5 F#6:.5 E6:.5 D6:1 B5:1", "E6:2 B5:1 G#5:1"],
        "inst": {"lead": 80, "lead2": 9, "harm": 81, "sparkle": 9, "bass": 38, "comp": 4, "arp": 45, "pad": 89},
        "plan": [("A", ["lead"], 2), ("B", ["lead", "lead2"], 3), ("A", ["lead2", "harm"], 2), ("B", ["lead", "harm", "sparkle"], 3)],
        "bass": "pop", "comp": "stabs", "arp": "arp16", "drums": "pop",
    },
    "party": {
        "bpm": 124, "root": 53, "minor": True, "swing": 0.0, "prog": "i VI III VII i VI III VII",
        "A": ["C5:.5 F5:.5 Ab5:.5 F5:.5 C6:1 Ab5:1", "Db6:.5 C6:.5 Ab5:.5 F5:.5 Ab5:2",
              "Eb5:.5 Ab5:.5 C6:.5 Ab5:.5 Eb6:1 C6:1", "Bb5:.5 G5:.5 Eb5:.5 G5:.5 Bb5:2",
              "F5:.5 F5:.5 Ab5:.5 F5:.5 C6:.5 Bb5:.5 Ab5:1", "F5:.5 Ab5:.5 Db6:1 C6:.5 Bb5:.5 Ab5:1",
              "C6:.5 Eb6:.5 C6:.5 Ab5:.5 Eb5:1 Ab5:1", "G5:1 Bb5:1 Eb6:2"],
        "B": ["F6:1 Eb6:.5 C6:.5 Ab5:1 C6:1", "Db6:1.5 C6:.5 Ab5:2", "C6:1 Eb6:.5 C6:.5 Ab5:1 Eb5:1", "G5:1.5 Bb5:.5 Eb6:2",
              "F6:.5 F6:.5 Eb6:.5 C6:.5 Ab5:.5 C6:.5 F5:1", "Db6:.5 Db6:.5 C6:.5 Ab5:.5 F5:1 Ab5:1",
              "Ab5:.5 C6:.5 Eb6:.5 Ab6:.5 G6:1 Eb6:1", "Bb5:1 G5:1 Eb5:2"],
        "inst": {"lead": 81, "lead2": 80, "harm": 62, "sparkle": 9, "bass": 38, "comp": 17, "arp": 81, "pad": 90},
        "plan": [("A", ["lead"], 2), ("B", ["lead", "harm"], 3), ("A", ["lead2", "lead"], 3), ("B", ["lead", "harm", "sparkle"], 3)],
        "bass": "house", "comp": "house_stabs", "arp": "arp16", "drums": "house",
    },
}


class Song:
    def __init__(self, sid):
        self.id = sid
        self.s = SONGS[sid]
        self.BPM = self.s["bpm"]
        self.BEAT = 60.0 / self.BPM
        self.prog = self.s["prog"].split()
        self.BARS = len(self.prog) * len(self.s["plan"])
        self.scale = MINOR if self.s["minor"] else MAJOR
        self.rnd = random.Random(sum(map(ord, sid)))

    # -- chords
    def chord_pcs(self, sym):
        d = ROMAN[sym.upper()]
        return [(self.s["root"] + self.scale[(d + k) % 7]) % 12 for k in (0, 2, 4)]

    def voiced(self, sym, lo):
        out = []
        for pc in self.chord_pcs(sym):
            out.append(lo + ((pc - lo) % 12))
        return sorted(out)

    def root(self, sym, lo):
        return lo + ((self.chord_pcs(sym)[0] - lo) % 12)

    # -- notes
    def t(self, bar, beat, human):
        sw = self.s["swing"]
        if sw and abs(beat * 2 - round(beat * 2)) < 1e-6 and round(beat * 2) % 2 == 1:
            beat += sw
        return (bar * 4 + beat) * self.BEAT + self.rnd.uniform(-human, human)

    def add(self, inst, bar, beat, dur, p, vel, human=0.008):
        s = max(0.0, self.t(bar, beat, human))
        e = (bar * 4 + beat + dur) * self.BEAT
        v = max(1, min(127, int(vel + self.rnd.uniform(-6, 6))))
        inst.notes.append(pretty_midi.Note(velocity=v, pitch=int(p), start=s, end=max(s + 0.03, e)))

    def parse(self, bar_str):
        out = []
        at = 0.0
        for tok in bar_str.split():
            nm, d = tok.split(":")
            d = float(d)
            if nm != "r":
                trem = nm.endswith("~")
                out.append((at, d, pitch(nm.rstrip("~")), trem))
            at += d
        assert abs(at - 4) < 1e-6, (self.id, bar_str)
        return out

    # -- the arrangement
    def stems(self, passes=2):
        S = {}
        I = {}
        inst = self.s["inst"]
        for role in ("lead", "lead2", "harm", "sparkle", "bass", "comp", "arp", "pad", "drums"):
            pm = pretty_midi.PrettyMIDI(initial_tempo=self.BPM)
            ins = pretty_midi.Instrument(program=0 if role == "drums" else inst[role], is_drum=role == "drums", name=role)
            pm.instruments.append(ins)
            S[role] = pm
            I[role] = ins
        n = len(self.prog)
        for ps in range(passes):
            self.rnd.seed(sum(map(ord, self.id)))  # every pass is played exactly alike, so the loop point is seamless
            for si, (sec, leads, dens) in enumerate(self.s["plan"]):
                for b in range(n):
                    bar = ps * self.BARS + si * n + b
                    sym = self.prog[b]
                    self.melody(I, bar, self.s[sec][b], leads, si, b)
                    self.bass(I["bass"], bar, sym, self.prog[(b + 1) % n], dens)
                    self.comp(I["comp"], bar, sym, dens, b)
                    self.arp(I["arp"], bar, sym, dens, b)
                    if dens >= 1 or self.s["comp"] in ("none", "organ"):
                        for p in self.voiced(sym, 57):
                            self.add(I["pad"], bar, 0, 4.0, p, 34 + 6 * dens, 0.0)
                    self.drums(I["drums"], bar, dens, b, si)
        return S

    def melody(self, I, bar, bar_str, leads, si, b):
        for at, d, p, trem in self.parse(bar_str):
            for k, role in enumerate(leads):
                q = p
                if role == "harm":  # a third below in the scale, on the harmony instrument
                    pcs = [(self.s["root"] + x) % 12 for x in self.scale]
                    q = max(x for x in range(p - 5, p - 2) if x % 12 in pcs)
                if role == "sparkle":
                    if d < 1:
                        continue
                    q = p + 12
                if role == "lead2" and "lead" in leads and self.s["inst"]["lead2"] not in (52, 98):
                    q = p + 12 if p < 76 else p  # doubled an octave up
                vel = {"lead": 92, "lead2": 82, "harm": 64, "sparkle": 56}[role]
                if trem:
                    step = 0.125
                    for i in range(int(d / step)):
                        self.add(I[role], bar, at + i * step, step * 0.9, q, vel - 8 + (8 if i % 2 == 0 else 0), 0.003)
                else:
                    legato = 0.98 if self.s["bpm"] < 90 or self.s["inst"][role] in (52, 73, 78, 19, 89, 91, 94, 98) else 0.88
                    self.add(I[role], bar, at, d * legato, q, vel)

    def bass(self, ins, bar, sym, nxt, dens):
        st = self.s["bass"]
        r = self.root(sym, 36)
        n = self.root(nxt, 36)
        f = r + 7
        app = n + (1 if n < r else -1) if n != r else r + 7
        third = self.voiced(sym, r)[1] if self.voiced(sym, r)[0] == r else r + 4
        A = lambda at, d, p, v: self.add(ins, bar, at, d, p, v, 0.004)
        if st == "walk":
            for i, p in enumerate((r, third, f, app)):
                A(i, 0.85, p, 96 - 8 * (i % 2))
        elif st == "bounce":
            A(0, 0.8, r, 96); A(1.5, 0.45, f, 80); A(2, 0.9, r + 12 if dens >= 2 else r, 86); A(3, 0.45, f, 78); A(3.5, 0.45, app, 74)
        elif st == "drift":
            A(0, 1.8, r, 88); A(2, 1.4, f, 70); A(3.5, 0.45, r + 12, 66)
        elif st == "deep":
            A(0, 1.4, r - 12 if r - 12 >= 28 else r, 100); A(1.5, 0.4, r, 70); A(2.5, 0.9, r, 84); A(3.5, 0.4, f, 66)
        elif st == "drone":
            A(0, 4.0, r, 70); A(0, 4.0, f, 46)
        elif st == "surf":
            for i in range(8):
                A(i * 0.5, 0.4, (r, r, f, r, r + 12, r, f, app)[i], 92 if i % 2 == 0 else 76)
        elif st == "samba":
            A(0, 0.9, r, 96); A(1.5, 0.45, f, 80); A(2, 0.9, f, 86); A(3.5, 0.45, r, 76)
        elif st == "pop":
            for i in range(8):
                A(i * 0.5, 0.35, r + (12 if i % 4 == 3 else 0), 96 if i % 2 == 0 else 80)
        elif st == "house":
            for i in range(4):
                A(i + 0.5, 0.4, r + (12 if i % 2 else 0), 96)
            A(0, 0.3, r, 70)

    def comp(self, ins, bar, sym, dens, b):
        st = self.s["comp"]
        A = lambda at, d, p, v: self.add(ins, bar, at, d, p, v, 0.003)
        ch = self.voiced(sym, 60)
        if st == "strum":  # a shuffle strum: down, down-up, up-down
            for at, v in ((0, 70), (1, 56), (1.5, 50), (2.5, 54), (3, 62), (3.5, 48)):
                for i, p in enumerate(ch + [ch[0] + 12]):
                    A(at + i * 0.014, 0.35, p, v)
        elif st == "harp":
            notes = self.voiced(sym, 55) + [x + 12 for x in self.voiced(sym, 55)]
            for i, p in enumerate(notes):
                A(i * 0.25, 1.5, p, 46)
        elif st == "organ":
            for p in self.voiced(sym, 55):
                A(0, 4.0, p, 54)
        elif st == "organ_stabs":
            for at in (0.5, 1.5, 2.5, 3.5):
                for p in ch:
                    A(at, 0.3, p, 64)
        elif st == "bossa":
            bassn = self.root(sym, 43)
            A(0, 0.9, bassn, 64); A(2, 0.9, bassn + 7, 58)
            for at in (0.5, 1.5, 2.5, 3.0) if b % 2 == 0 else (0.5, 1.0, 2.0, 3.5):
                for p in ch + [ch[0] + 12]:
                    A(at, 0.4, p, 56)
        elif st == "stabs":
            for at in (0, 1.5, 3) if dens < 3 else (0, 0.75, 1.5, 2.5, 3):
                for p in ch:
                    A(at, 0.35, p + 12, 60)
        elif st == "house_stabs":
            for at in (0.5, 1.5, 2.5, 3.25, 3.75):
                for p in self.voiced(sym, 62) + [self.voiced(sym, 62)[0] + 12]:
                    A(at, 0.22, p, 70)

    def arp(self, ins, bar, sym, dens, b):
        st = self.s["arp"]
        if st == "none" or dens < 1:
            return
        tones = self.voiced(sym, 67) + [self.voiced(sym, 67)[0] + 12]
        A = lambda at, d, p, v: self.add(ins, bar, at, d, p, v, 0.003)
        if st in ("arp8", "arp8_soft"):
            order = [0, 1, 2, 3, 2, 1, 2, 3] if b % 2 == 0 else [3, 2, 1, 2, 0, 1, 2, 1]
            for i, k in enumerate(order):
                A(i * 0.5, 0.35, tones[k], (40 if st == "arp8_soft" else 52) + (6 if i % 2 == 0 else 0))
        elif st == "arp16":
            order = [0, 1, 2, 3, 2, 1, 0, 1] * 2
            for i, k in enumerate(order):
                A(i * 0.25, 0.18, tones[k] + 12, 46 + (10 if i % 4 == 0 else 0))
        elif st == "sonar":  # a slow ping, high, now and then
            A(0, 2.0, tones[2] + 12, 58)
            if b % 2:
                A(2.5, 1.2, tones[0] + 12, 44)

    def drums(self, ins, bar, dens, b, si):
        st = self.s["drums"]
        A = lambda at, p, v, d=0.1: self.add(ins, bar, at, d, p, v, 0.005)
        if st == "none":
            if b % 4 == 0:
                A(0, 52, 40, 2.0)  # a soft cymbal swell
            return
        if b == 0:
            A(0, 49 if dens >= 2 else 55, 60 if si else 44, 1.0)
        if st == "shuffle":
            A(0, 36, 96); A(2, 36, 84); A(2.5, 36, 60)
            A(1, 38, 76); A(3, 38, 80)
            for i in range(8):
                A(i * 0.5, 42, 58 if i % 2 == 0 else 44)
            if dens >= 2:
                A(3.5, 69, 50); A(1.5, 69, 44)
            if b % 8 == 7:
                A(3.5, 38, 70); A(3.75, 38, 60)
        elif st == "breeze":
            A(0, 36, 70); A(2.5, 36, 50)
            A(1, 39 if dens < 2 else 37, 52); A(3, 39 if dens < 2 else 37, 56)
            for i in range(8):
                A(i * 0.5, 70, 40 if i % 2 else 30)
            if b % 2 == 0:
                A(0, 81, 42, 0.5)
        elif st == "soft":
            A(0, 36, 64); A(2.5, 36, 44)
            for i in range(8):
                A(i * 0.5, 70, 34 if i % 2 else 26)
            if dens >= 1:
                A(1.5, 64, 44); A(3, 63, 40)
            if b % 4 == 0:
                A(0, 53, 36, 1.0)
        elif st == "deep":
            A(0, 35, 96); A(1.75, 35, 60); A(2.5, 35, 82)
            A(1, 37, 52); A(3, 37, 56)
            for i in range(16):
                A(i * 0.25, 70, 30 if i % 2 else 40)
            if dens >= 2:
                A(2, 54, 40)
            if b % 4 == 3:
                A(3.5, 47, 50); A(3.75, 45, 54)
        elif st == "surf":
            A(0, 36, 100); A(1.5, 36, 70); A(2, 36, 90); A(2.5, 36, 64)
            A(1, 38, 92); A(3, 38, 96)
            for i in range(8):
                A(i * 0.5, 51 if dens >= 3 else 42, 70 if i % 2 == 0 else 56)
            if b % 4 == 3:
                for i, p in enumerate((50, 50, 48, 48, 45, 45, 43, 43)):
                    A(2 + i * 0.25, p, 76 + i * 2)
        elif st == "samba":
            A(0, 41, 70); A(1, 41, 96); A(2, 41, 70); A(3, 41, 100)  # surdo: the accent on two
            for i in range(16):
                A(i * 0.25, 69, 50 if i % 4 == 2 else 34)  # shaker
            for at in (0, 0.75, 1.5, 2.0, 2.75, 3.5) if b % 2 == 0 else (0.5, 1.0, 1.75, 2.5, 3.25):
                A(at, 65, 70)  # tamborim
            if dens >= 2:
                for at, p in ((0, 67), (0.5, 68), (1.5, 68), (2, 67), (3, 68)):
                    A(at, p, 60)  # agogo
            if dens >= 3 and b % 4 == 3:
                A(3, 79, 60, 0.5); A(3.5, 78, 64, 0.5)  # a cuica wail
            if b == 0:
                A(0, 72, 60, 0.6)  # the whistle
        elif st == "pop":
            for at in (0, 1, 2, 3):
                A(at, 36, 100)
            A(1, 39, 84); A(3, 39, 88)
            if dens >= 3:
                A(1, 38, 60); A(3, 38, 64)
            for i in range(8):
                A(i * 0.5 + 0.5 * 0, 42 if i % 2 == 0 else 46, 44 if i % 2 == 0 else 60)
            if b % 8 == 7:
                for i in range(4):
                    A(2 + i * 0.5, 39, 70 + 6 * i)
        elif st == "house":
            for at in (0, 1, 2, 3):
                A(at, 36, 110)
            A(1, 39, 90); A(3, 39, 90)
            for i in range(4):
                A(i + 0.5, 46, 70)  # open hats on the off-beat
            if dens >= 3:
                for i in range(16):
                    A(i * 0.25, 42, 36 if i % 2 else 48)
                A(0, 51, 50); A(2, 51, 46)
            if b % 8 == 7:
                for i in range(8):
                    A(2 + i * 0.25, 38, 50 + 7 * i)


def stems(sid, passes=2):
    return Song(sid).stems(passes)
