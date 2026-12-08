class_name Audio
extends Node
## A tiny procedural island band + synthesized sound effects, as in the web version.
## Each note or effect is synthesized once into a sample (on a worker thread) and then played from a pool.

const SR := 22050
var active := true
var players_music: Array = []
var players_sfx: Array = []
var pm_i := 0
var ps_i := 0
var cache := {}
var pending := {}
var queue: Array = []
var mutex := Mutex.new()
var worker_busy := false
var noise := PackedFloat32Array()
var bus_music := 0
var bus_wet := 0
var bus_sfx := 0
var lowpass: AudioEffectLowPassFilter
var hum: AudioStreamPlayer
var hum_gain := 0.0
var step_i := 0
var next_t := 0.0
var mel_note := 72
var mel_plan := {}
var clock := 0.0

const CHD := {"I": [0, 4, 7], "ii": [2, 5, 9], "iii": [4, 7, 11], "IV": [5, 9, 12], "V": [7, 11, 14], "vi": [9, 12, 16], "i": [0, 3, 7], "iv": [5, 8, 12], "v": [7, 10, 14], "VI": [8, 12, 15], "VII": [10, 14, 17], "III": [3, 7, 10]}
var SONGS := [
	{"id": "island", "n": "Island Time", "bpm": 104, "root": 53, "prog": "I V vi IV I V IV V IV V I vi ii V I I I V vi IV I iii IV V IV V iii vi ii V I I", "lead": "steel", "drums": "island", "bass": "island", "arp": "marimba"},
	{"id": "coconut", "n": "Coconut Shuffle", "bpm": 120, "root": 48, "prog": "I IV V IV I vi IV V", "lead": "marimba", "drums": "shuffle", "bass": "walk", "arp": "pluck", "swing": .16},
	{"id": "lagoon", "n": "Lagoon Lullaby", "bpm": 82, "root": 50, "prog": "I iii IV I vi IV V V", "lead": "bell", "drums": "soft", "bass": "drone", "arp": "pad"},
	{"id": "twilight", "n": "Twilight Drift", "bpm": 94, "root": 50, "minor": 1, "prog": "i VI III VII i iv VI v", "lead": "steel", "drums": "soft", "bass": "island", "arp": "pad", "unlock": {"depth": 1000}},
	{"id": "abyss", "n": "Abyssal Groove", "bpm": 100, "root": 45, "minor": 1, "prog": "i i VI VII i i iv v", "lead": "pluck", "drums": "deep", "bass": "walk", "arp": "sonar", "unlock": {"depth": 4000}},
	{"id": "hadal", "n": "Hadal Hymn", "bpm": 68, "root": 43, "minor": 1, "prog": "i VI iv i III VII i i", "lead": "bell", "drums": "none", "bass": "drone", "arp": "pad", "unlock": {"depth": 8000}},
	{"id": "surf", "n": "Robo Surf", "bpm": 138, "root": 52, "prog": "I IV I V I IV V I", "lead": "pluck", "drums": "surf", "bass": "walk", "arp": "marimba", "unlock": {"tape": 0}},
	{"id": "samba", "n": "Salt Shack Samba", "bpm": 112, "root": 55, "prog": "ii V I vi ii V I I", "lead": "steel", "drums": "samba", "bass": "samba", "arp": "pluck", "unlock": {"tape": 1}},
	{"id": "bubble", "n": "Bubble Pop", "bpm": 126, "root": 57, "prog": "I vi IV V I vi IV V", "lead": "bell", "drums": "island", "bass": "island", "arp": "marimba", "unlock": {"tape": 2}},
	{"id": "party", "n": "Woofer's Block Party", "bpm": 124, "root": 53, "minor": 1, "prog": "i VI III VII i VI III VII", "lead": "pluck", "drums": "party", "bass": "party", "arp": "marimba", "unlock": {"party": 1}},
]

func _ready() -> void:
	G.sfx = self
	print(audio_status(), " · devices ", AudioServer.get_output_device_list()) # (in the log, for when there's no sound)
	for s in SONGS: s.ch = String(s.prog).split(" ")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	noise.resize(SR)
	for i in SR: noise[i] = rng.randf() * 2 - 1
	bus_music = _bus("Music")
	bus_wet = _bus("MusicVerb", "Music")
	track = AudioStreamPlayer.new()
	track.bus = "Music"
	track.volume_db = -3.0
	add_child(track)
	var rv := AudioEffectReverb.new()
	rv.room_size = .55
	rv.damping = .5
	rv.wet = .35
	rv.dry = 1.0
	AudioServer.add_bus_effect(bus_wet, rv)
	bus_sfx = _bus("SFX")
	lowpass = AudioEffectLowPassFilter.new()
	lowpass.cutoff_hz = 18000
	AudioServer.add_bus_effect(0, lowpass)
	for i in 40:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players_music.append(p)
	for i in 28:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players_sfx.append(p)
	hum = AudioStreamPlayer.new()
	hum.bus = "SFX"
	hum.volume_db = -80
	add_child(hum)
	if not ResourceLoader.exists("res://sfx/loop_hum.ogg"): _queue("hum", func(): return _r_hum())
	_prewarm_sfx()
	apply_vol()

## a line about the sound system: driver, output device, mix rate
func audio_status() -> String:
	var drv := AudioServer.get_driver_name()
	var t := "Sound: %s · %s · %d Hz" % [drv, AudioServer.get_output_device(), int(AudioServer.get_mix_rate())]
	if drv == "Dummy": t += "\nThe computer's audio didn't start, so the game is silent. Try Restart sound, or check the log."
	return t

## re-open the output device (if the system's default output changed, or audio started badly)
func restart_output() -> void:
	var list := AudioServer.get_output_device_list()
	print("Audio: devices ", list)
	AudioServer.output_device = list[0] if list.size() else "Default"
	AudioServer.output_device = "Default"
	print(audio_status())

func _bus(n: String, send := "Master") -> int:
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, n)
	AudioServer.set_bus_send(i, send)
	return i

func apply_vol() -> void:
	var S: Dictionary = G.S
	if S.is_empty(): return
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(.0001, S.vol.master)))
	AudioServer.set_bus_volume_db(bus_music, linear_to_db(maxf(.0001, S.vol.music * .55 if S.music else .0001)))
	AudioServer.set_bus_volume_db(bus_sfx, linear_to_db(maxf(.0001, S.vol.sfx * .9 if S.sfx else .0001)))

static func mtof(m: float) -> float: return 440.0 * pow(2, (m - 69) / 12.0)

# ---------------------------------------------------------------- synthesis (runs on a worker thread)
class Buf:
	var d: PackedFloat32Array
	func _init(secs: float) -> void:
		d = PackedFloat32Array()
		d.resize(int(secs * SR) + 1)

## an oscillator with a quick attack and an exponential decay (and an optional exponential pitch glide)
static func osc(b: Buf, type: String, f: float, t0: float, dur: float, peak: float, a := .005, glide := 0.0) -> void:
	var i0 := int(t0 * SR)
	var n := int((a + dur) * SR)
	var ph := 0.0
	var tail := .0001 / maxf(peak, .0002)
	for i in n:
		if i0 + i >= b.d.size(): break
		var t := float(i) / SR
		var fr := f * pow(glide / f, t / dur) if glide > 0 else f
		ph += fr / SR
		var p := ph - floorf(ph)
		var v := 0.0
		match type:
			"sine": v = sin(p * TAU)
			"triangle": v = 1 - 4 * absf(p - .5)
			"square": v = 1.0 if p < .5 else -1.0
		var e := peak * (t / a) if t < a else peak * pow(tail, (t - a) / dur)
		b.d[i0 + i] += v * e

## RBJ biquad, coefficients recomputed as the frequency sweeps
static func _bq(type: String, f: float, q: float) -> Array:
	var w := TAU * clampf(f, 20, SR * .45) / SR
	var al := sin(w) / (2 * q)
	var c := cos(w)
	var b0: float; var b1: float; var b2: float
	match type:
		"lowpass": b0 = (1 - c) / 2; b1 = 1 - c; b2 = (1 - c) / 2
		"highpass": b0 = (1 + c) / 2; b1 = -(1 + c); b2 = (1 + c) / 2
		_: b0 = al; b1 = 0; b2 = -al
	var a0 := 1 + al
	return [b0 / a0, b1 / a0, b2 / a0, -2 * c / a0, (1 - al) / a0]

static func noise_hit(b: Buf, nz: PackedFloat32Array, t0: float, dur: float, peak: float, type: String, freq: float, q := 1.0, sweep := 0.0, off := 0) -> void:
	var i0 := int(t0 * SR)
	var n := int((.003 + dur) * SR)
	var co := _bq(type, freq, q)
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	var tail := .0001 / maxf(peak, .0002)
	for i in n:
		if i0 + i >= b.d.size(): break
		var t := float(i) / SR
		if sweep > 0 and i % 32 == 0: co = _bq(type, freq * pow(sweep / freq, t / dur), q)
		var x := nz[(i + off) % nz.size()]
		var y: float = co[0] * x + co[1] * x1 + co[2] * x2 - co[3] * y1 - co[4] * y2
		x2 = x1; x1 = x; y2 = y1; y1 = y
		var e := peak * (t / .003) if t < .003 else peak * pow(tail, (t - .003) / dur)
		b.d[i0 + i] += y * e

static func lowpass_buf(b: Buf, f: float) -> void:
	var co := _bq("lowpass", f, .707)
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	for i in b.d.size():
		var x := b.d[i]
		var y: float = co[0] * x + co[1] * x1 + co[2] * x2 - co[3] * y1 - co[4] * y2
		x2 = x1; x1 = x; y2 = y1; y1 = y
		b.d[i] = y

func _r_steel(m: int) -> Buf:
	var b := Buf.new(1.25)
	var f := mtof(m)
	var parts := [[1, .5], [2, .32], [3.01, .12], [4.2, .06]]
	for i in parts.size(): osc(b, "sine", f * parts[i][0], 0, 1.1 if i == 0 else .5, parts[i][1] * .55, .004)
	return b
func _r_marimba(m: int) -> Buf:
	var b := Buf.new(.5)
	var f := mtof(m)
	osc(b, "sine", f, 0, .45, .3, .003)
	osc(b, "sine", f * 4, 0, .12, .06, .002)
	return b
func _r_bell(m: int) -> Buf:
	var b := Buf.new(1.7)
	var f := mtof(m)
	osc(b, "sine", f, 0, 1.6, .22, .004)
	osc(b, "sine", f * 3, 0, .5, .04, .003)
	return b
func _r_pluck(m: int) -> Buf:
	var f := mtof(m)
	var b := Buf.new(.4)
	var p := maxi(2, roundi(SR / f))
	var r := PackedFloat32Array()
	r.resize(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = m
	for i in p: r[i] = rng.randf() * 2 - 1
	var ix := 0
	for i in b.d.size():
		var a := r[ix]
		var c := r[(ix + 1) % p]
		var t := float(i) / SR
		b.d[i] = a * .2 * pow(.0005, t / .35)
		r[ix] = (a + c) * .5 * .994
		ix = (ix + 1) % p
	lowpass_buf(b, 3200)
	return b
func _r_bass(m: int, dur: float) -> Buf:
	var b := Buf.new(dur + .1)
	osc(b, "triangle", mtof(m), 0, dur, .38, .008)
	lowpass_buf(b, 600)
	return b
func _r_pad(notes: Array, dur: float) -> Buf:
	var b := Buf.new(dur + .05)
	for m in notes:
		var f := mtof(m)
		var ph := 0.0
		for i in b.d.size():
			var t := float(i) / SR
			ph += f / SR
			var e := .05 * (t / (dur * .3) if t < dur * .3 else maxf(0, 1 - (t - dur * .3) / (dur * .7)))
			b.d[i] += (1 - 4 * absf(ph - floorf(ph) - .5)) * e
	lowpass_buf(b, 900)
	return b
func _r_hum() -> Buf:
	var b := Buf.new(2.0)
	for i in b.d.size(): b.d[i] = noise[i % noise.size()]
	lowpass_buf(b, 170)
	lowpass_buf(b, 170)
	# loop seam: fade the ends together
	var n := 2000
	for i in n:
		var t := float(i) / n
		b.d[i] = b.d[i] * t + b.d[b.d.size() - n + i] * (1 - t)
	b.d.resize(b.d.size() - n)
	for i in b.d.size(): b.d[i] *= 2.2
	return b

## effects (a few variants each, picked at random when played)
func _r_sfx(name: String, v: int) -> Buf:
	var b: Buf
	var r := RandomNumberGenerator.new()
	r.seed = hash(name) + v * 7919
	match name:
		"scoop": b = Buf.new(.12); osc(b, "sine", 300 + v * 50, 0, .09, .12, .004, 700 + v * 80)
		"pour":
			b = Buf.new(.75); noise_hit(b, noise, 0, .7, .25, "bandpass", 1800, 2, 400, v * 3000)
			for i in 6: osc(b, "sine", 400 + r.randf() * 500, i * .08, .06, .06, .003, 900)
		"coin": b = Buf.new(.3); osc(b, "square", 1320, 0, .06, .06); osc(b, "square", 1760, .06, .18, .06)
		"jump": b = Buf.new(.2); osc(b, "sine", 240, 0, .16, .2, .004, 720); osc(b, "triangle", 480, .02, .1, .06, .003, 1100); noise_hit(b, noise, 0, .14, .05, "bandpass", 1800, 1, 4200, v * 1000)
		"flip": b = Buf.new(.3); osc(b, "sine", 420, 0, .18, .15, .005, 900); noise_hit(b, noise, 0, .25, .08, "bandpass", 2500, 1, 5000)
		"dive": b = Buf.new(.4); noise_hit(b, noise, 0, .35, .2, "bandpass", 600, 1.5, 3000); osc(b, "sine", 500, 0, .2, .12, .005, 240)
		"slide": b = Buf.new(.14); noise_hit(b, noise, 0, .12, .05, "bandpass", 900, .8, 0, v * 2000)
		"boing": b = Buf.new(.35); osc(b, "sine", 200, 0, .3, .2, .003, 80); osc(b, "triangle", 600, 0, .25, .06, .003, 200)
		"secret":
			b = Buf.new(1.5)
			var ms := [72, 76, 79, 84]
			for i in 4:
				var f := mtof(ms[i])
				var parts := [[1, .5], [2, .32], [3.01, .12], [4.2, .06]]
				for k in parts.size(): osc(b, "sine", f * parts[k][0], i * .08, 1.1 if k == 0 else .5, parts[k][1] * .55, .004)
		"buy": b = Buf.new(.35); osc(b, "triangle", 990, 0, .08, .12); osc(b, "triangle", 1480, .07, .22, .12); noise_hit(b, noise, .07, .15, .08, "highpass", 5000)
		"level":
			b = Buf.new(1.7)
			var ms := [65, 69, 72, 77, 81]
			for i in 5:
				var f := mtof(ms[i])
				var parts := [[1, .5], [2, .32], [3.01, .12], [4.2, .06]]
				for k in parts.size(): osc(b, "sine", f * parts[k][0], i * .1, 1.1 if k == 0 else .5, parts[k][1] * .55 * 1.1, .004)
			for i in 8: noise_hit(b, noise, i * .05, .05, .06, "highpass", 7000, 1, 0, i * 900)
		"trapped": b = Buf.new(1.7); osc(b, "sine", 98, 0, 1.4, .25, .01); osc(b, "sine", 147, .25, 1.2, .18, .01)
		"click": b = Buf.new(.06); osc(b, "sine", 900, 0, .04, .07, .002)
		"grab": b = Buf.new(.1); noise_hit(b, noise, 0, .07, .1, "bandpass", 1800, 1.2); osc(b, "sine", 240, 0, .06, .08, .002, 160)
		"jet": b = Buf.new(.09); noise_hit(b, noise, 0, .07, .06, "lowpass", 380, 1.4, 0, v * 1500); osc(b, "sine", 70, 0, .06, .1, .003, 55)
		"crouch": b = Buf.new(.11); osc(b, "triangle", 520, 0, .09, .08, .004, 300)
		"pump": b = Buf.new(.25); osc(b, "square", 160, 0, .12, .08, .004, 90); noise_hit(b, noise, 0, .2, .08, "lowpass", 900)
		"step_sand_1", "step_sand_-1":
			var p := 1.0 if name.ends_with("_1") else .9
			b = Buf.new(.1); noise_hit(b, noise, 0, .09, .11, "bandpass", 1500 * p, .7, 700, v * 1200); osc(b, "sine", 95 * p, 0, .06, .08, .002, 60)
		"step_wood_1", "step_wood_-1":
			var p := 1.0 if name.ends_with("_1") else .9
			b = Buf.new(.09); osc(b, "triangle", 230 * p, 0, .07, .13, .002, 150); noise_hit(b, noise, 0, .04, .06, "bandpass", 2600, 2, 0, v * 1200)
		"step_water_1", "step_water_-1":
			var p := 1.0 if name.ends_with("_1") else .9
			b = Buf.new(.2); noise_hit(b, noise, 0, .16, .13, "lowpass", 1700 * p, 1, 500, v * 1200); osc(b, "sine", 420 * p, .02, .07, .04, .003, 900)
		"step_rock_1", "step_rock_-1":
			var p := 1.0 if name.ends_with("_1") else .9
			b = Buf.new(.07); noise_hit(b, noise, 0, .05, .1, "highpass", 2400 * p, 1.2, 0, v * 1200); osc(b, "square", 140 * p, 0, .03, .04, .001, 90)
		"splash_0", "splash_1", "splash_2", "splash_3":
			var sv := (int(name.substr(7)) + 1) / 4.0
			b = Buf.new(1.0)
			noise_hit(b, noise, 0, .35 + sv * .5, .18 + sv * .2, "lowpass", 2800, 1, 420, v * 2000)
			noise_hit(b, noise, .05, .25, .06 + sv * .06, "highpass", 4000, 1, 0, v * 3000 + 500)
			osc(b, "sine", 380, .04, .14, .08 * sv + .03, .003, 1300)
			for i in roundi(3 + sv * 5): osc(b, "sine", 600 + r.randf() * 900, .1 + r.randf() * .4, .05, .025, .003, 1400 + r.randf() * 800)
		"land_0", "land_1", "land_2", "land_3":
			var lv = [6.0, 14.0, 25.0, 45.0][int(name.substr(5))]
			b = Buf.new(.2); osc(b, "sine", 120, 0, .15, clampf(lv / 20, .1, .35), .002, 60); noise_hit(b, noise, 0, .12, clampf(lv / 40, .05, .2), "lowpass", 500, 1, 0, v * 1000)
		"quack":
			# a rubber-duck squeak: a buzzy tone that bends down, through a nasal filter
			b = Buf.new(.22)
			var f0 := 520.0 + v * 60
			osc(b, "square", f0, 0, .16, .09, .006, f0 * .62)
			osc(b, "triangle", f0 * 2, 0, .12, .05, .006, f0 * 1.3)
			var co := _bq("bandpass", 1300 + v * 150, 2.0)
			var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
			for i in b.d.size():
				var x := b.d[i]
				var y: float = co[0] * x + co[1] * x1 + co[2] * x2 - co[3] * y1 - co[4] * y2
				x2 = x1; x1 = x; y2 = y1; y1 = y
				b.d[i] = x * .4 + y * 2.2
		"bubble":
			b = Buf.new(.6)
			osc(b, "sine", 420, 0, .12, .22, .003, 1400)
			for i in 5: osc(b, "sine", mtof([79, 83, 86, 91, 95][i]), .06 + i * .05, .35, .09, .003)
		"frenzy":
			b = Buf.new(1.4)
			for i in 8: osc(b, "triangle", mtof([60, 64, 67, 72, 76, 79, 84, 88][i]), i * .07, .45, .1, .003)
			noise_hit(b, noise, 0, .8, .08, "highpass", 6000, 1, 0, 0)
		"sonar": # a sonar ping: a bright tone with a long tail and an echo
			b = Buf.new(2.2)
			osc(b, "sine", 1450, 0, 1.2, .3, .002)
			osc(b, "sine", 2900, 0, .3, .05, .002)
			osc(b, "sine", 1450, .55, 1.0, .1, .002)
			osc(b, "sine", 1450, 1.1, .8, .04, .002)
		"gull": # a seagull: a nasal, falling cry, twice
			b = Buf.new(.9)
			for k in 2:
				var t0 := k * .32
				osc(b, "square", 1500 + v * 120, t0, .22, .05, .01, 900)
				osc(b, "triangle", 1520 + v * 120, t0, .22, .12, .01, 880)
			_filt(b, "bandpass", 1600, 1.2)
			for i in b.d.size(): b.d[i] *= 2.2
		"whale": # a whale, far off: a long moaning glide with a hollow overtone
			b = Buf.new(3.2)
			osc(b, "sine", 180 + v * 30, 0, 2.8, .35, .6, 120 + v * 20)
			osc(b, "sine", 360 + v * 60, .2, 2.4, .12, .6, 260)
			osc(b, "sine", 540 + v * 40, .5, 1.6, .05, .4, 700)
		"pop": b = Buf.new(.25); osc(b, "sine", 600 + v * 80, 0, .2, .2, .002, 200); noise_hit(b, noise, 0, .05, .2, "highpass", 3000, .7)
		"whoosh": b = Buf.new(.7); noise_hit(b, noise, 0, .6, .3, "bandpass", 800, 1.2, 2500)
		"boom": b = Buf.new(1.2); noise_hit(b, noise, 0, 1.0, .5, "lowpass", 900, .7, -600); osc(b, "sine", 90, 0, .6, .4, .003, 40)
		"creak":
			# a metal hull groaning: a slow, wavering low tone through a resonant filter, plus a few ticks
			b = Buf.new(1.6)
			var f0 := 62.0 + v * 14
			var ph := 0.0
			for i in b.d.size():
				var t := float(i) / SR
				var f := f0 * (1 + .18 * sin(t * 3.1 + v) + .06 * sin(t * 17.0))
				ph += f / SR
				var p := ph - floorf(ph)
				var saw := 2 * p - 1
				var e := minf(1, t / .25) * maxf(0, 1 - (t - .25) / 1.3)
				b.d[i] = saw * e * .22
			var co := _bq("bandpass", 420 + v * 90, 6.0)
			var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
			for i in b.d.size():
				var x := b.d[i]
				var y: float = co[0] * x + co[1] * x1 + co[2] * x2 - co[3] * y1 - co[4] * y2
				x2 = x1; x1 = x; y2 = y1; y1 = y
				b.d[i] = x * .35 + y * 2.0
			for k in 4: noise_hit(b, noise, .15 + r.randf() * 1.1, .04, .08, "bandpass", 2600 + r.randf() * 1500, 4.0, 0, k * 777)
		"pinch": b = Buf.new(.12); noise_hit(b, noise, 0, .03, .25, "bandpass", 3200 + v * 400, 3.0, 0, v * 900); noise_hit(b, noise, .05, .03, .2, "bandpass", 3600 + v * 300, 3.0, 0, v * 900 + 300)
		"squish":
			b = Buf.new(.3)
			osc(b, "sine", 210 + v * 30, 0, .22, .25, .02, 120 + v * 20)
			noise_hit(b, noise, 0, .2, .08, "lowpass", 700, 1.5, 300, v * 700)
		"thunder":
			b = Buf.new(3.2)
			noise_hit(b, noise, 0, 2.8, .7, "lowpass", 900, .8, 60, v * 4000)
			noise_hit(b, noise, .05, .4, .3, "lowpass", 2500, .8, 300, v * 4000 + 2000)
			osc(b, "sine", 48, 0, 2.2, .3, .02, 30)
		"blip": b = Buf.new(.15); osc(b, "sine", 500 + v * 100, 0, .12, .025, .01, 1100 + v * 120)
		_: b = Buf.new(.01)
	return b

# ---------------------------------------------------------------- caching + playback
func _to_wav(b: Buf, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(b.d.size() * 2)
	for i in b.d.size(): bytes.encode_s16(i * 2, int(clampf(b.d[i], -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = b.d.size()
	return w

func _queue(key: String, fn: Callable) -> void:
	mutex.lock()
	if not cache.has(key) and not pending.has(key):
		pending[key] = true
		queue.append([key, fn])
	mutex.unlock()

## (on quit the worker is told to stop and waited for, so it never touches the audio node after it's
## gone: the brief's "_to_wav on a freed object" warning on a quick exit)
var stopping := false
var task_id := -1
func _exit_tree() -> void:
	mutex.lock()
	stopping = true
	queue.clear()
	mutex.unlock()
	if task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(task_id)
		task_id = -1

func _work() -> void:
	while true:
		mutex.lock()
		if queue.is_empty() or stopping:
			worker_busy = false
			mutex.unlock()
			return
		var job: Array = queue.pop_front()
		mutex.unlock()
		var b: Buf = job[1].call()
		if stopping:
			mutex.lock()
			worker_busy = false
			mutex.unlock()
			return
		var w := _to_wav(b, job[0] == "hum" or String(job[0]).begins_with("loop_"))
		mutex.lock()
		cache[job[0]] = w
		pending.erase(job[0])
		mutex.unlock()

func _kick_worker() -> void:
	mutex.lock()
	var go := not worker_busy and not queue.is_empty() and not stopping
	if go: worker_busy = true
	mutex.unlock()
	if go:
		if task_id >= 0: WorkerThreadPool.wait_for_task_completion(task_id) # (already finished: just reap it)
		task_id = WorkerThreadPool.add_task(_work)

func _cached(key: String, fn: Callable) -> AudioStreamWAV:
	mutex.lock()
	var w = cache.get(key)
	mutex.unlock()
	if w == null: _queue(key, fn)
	return w

func _play(w: AudioStream, gain: float, bus: String, pitch := 1.0) -> void:
	if w == null or gain <= 0: return
	var p: AudioStreamPlayer
	if bus == "SFX":
		p = players_sfx[ps_i]; ps_i = (ps_i + 1) % players_sfx.size()
	else:
		p = players_music[pm_i]; pm_i = (pm_i + 1) % players_music.size()
	p.bus = bus
	p.stream = w
	p.volume_db = linear_to_db(gain)
	p.pitch_scale = pitch
	p.play()

const SFX_VARIANTS := {"gull": 3, "whale": 3, "change": 4, "spout": 2, "dolphin": 3, "leviathan": 2, "pop": 3, "pinch": 3, "squish": 3, "creak": 3, "thunder": 2, "scoop": 6, "jet": 3, "slide": 3, "jump": 2, "pour": 2, "blip": 6, "quack": 3}
func _prewarm_sfx() -> void:
	if ResourceLoader.exists("res://sfx/click_0.ogg"): return # (the designed files are there: nothing to synthesize)
	for n in ["pour", "coin", "jump", "flip", "dive", "slide", "boing", "secret", "buy", "level", "trapped", "click", "grab", "jet", "crouch", "pump", "scoop", "blip", "quack", "bubble", "frenzy", "thunder", "creak", "pinch", "squish", "gull", "whale", "pop", "whoosh", "boom", "sonar"]:
		for v in SFX_VARIANTS.get(n, 1):
			var nn: String = n
			var vv: int = v
			_queue(n + "#" + str(v), func(): return _r_sfx(nn, vv))
	for k in ["sand", "wood", "water", "rock"]:
		for s in ["1", "-1"]:
			for v in 2:
				var nn := "step_%s_%s" % [k, s]
				var vv: int = v
				_queue(nn + "#" + str(v), func(): return _r_sfx(nn, vv))
	for i in 4:
		for v in 2:
			var a := "splash_" + str(i)
			var b := "land_" + str(i)
			var vv: int = v
			_queue(a + "#" + str(v), func(): return _r_sfx(a, vv))
			_queue(b + "#" + str(v), func(): return _r_sfx(b, vv))
	_kick_worker()

## designed sound files (tools/sfx/make_sfx.py) take the place of the synthesized ones when they exist
var files := {}
func _file(name: String, loop := false) -> AudioStream:
	if not files.has(name):
		var path := "res://sfx/%s.ogg" % name
		var st: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if st is AudioStreamOggVorbis and loop: (st as AudioStreamOggVorbis).loop = true
		files[name] = st
	return files[name]

## robot babble: a burst of syllables for a line of speech, from the speaker (voices: uncle, grandma, prof,
## dj, mail, squad; tools/sfx/make_sfx.py), its length following the line's
var voices := {}
func babble(voice: String, text: String, at: Node3D) -> void:
	if not active or not G.S.sfx or at == null or not is_instance_valid(at) or _file("voice_%s_0" % voice) == null: return
	var p: AudioStreamPlayer3D = voices.get(at)
	if p == null or not is_instance_valid(p):
		p = AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 6.0
		p.max_distance = 60.0
		p.position = Vector3(0, 2.0, 0)
		at.add_child(p)
		voices[at] = p
	var n := clampi(text.length() / 5, 3, 14)
	var gap: float = {"prof": .085, "mail": .08, "squad": .08, "dj": .1, "grandma": .13, "uncle": .12}.get(voice, .1)
	for i in n:
		var k := (hash(text) + i * 7) % 8
		get_tree().create_timer(i * gap + (.08 if text.substr(mini(i * 5, text.length() - 1), 1) in [",", " "] and i % 4 == 3 else 0.0)).timeout.connect(func():
			if not is_instance_valid(p): return
			p.stream = _file("voice_%s_%d" % [voice, absi(k)])
			p.pitch_scale = randf_range(.94, 1.08) * (1.12 if i == n - 1 and text.ends_with("?") else 1.0)
			p.play())

func play(name: String) -> void:
	if not active or not G.S.sfx: return
	var v = randi() % SFX_VARIANTS.get(name, 1)
	var f := _file("%s_%d" % [name, v])
	if f:
		_play(f, 1.0, "SFX")
		return
	var key := name + "#" + str(v)
	var nn := name
	_play(_cached(key, func(): return _r_sfx(nn, v)), 1.0, "SFX")
	_kick_worker()

## a one-shot at a given loudness and pitch (coins climb a scale; the depot brightens as it fills)
func play_at(name: String, gain := 1.0, pitch := 1.0) -> void:
	if not active or not G.S.sfx: return
	var v = randi() % SFX_VARIANTS.get(name, 1)
	var f := _file("%s_%d" % [name, v])
	if f:
		_play(f, gain, "SFX", pitch)
		return
	var key := name + "#" + str(v)
	var nn := name
	_play(_cached(key, func(): return _r_sfx(nn, v)), gain, "SFX", pitch)
	_kick_worker()

## coins picked up in quick succession climb a major scale
var coin_step := 0
var coin_t := 0.0
const SCALE := [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24]
func coin() -> void:
	coin_step = coin_step + 1 if clock - coin_t < .9 else 0
	coin_t = clock
	play_at("coin", .9, pow(2, SCALE[mini(coin_step, SCALE.size() - 1)] / 12.0))

## a short fanfare on the music bus (depot upgrades, relics)
func fanfare(big := false) -> void:
	if not active or not G.S.music: return
	var ff := _file("fanfare_big_0" if big else "fanfare_0")
	if ff:
		_play(ff, .9, "Music")
		return
	var ms := [72, 76, 79, 84] if not big else [67, 72, 76, 79, 84, 88]
	for i in ms.size():
		var m: int = ms[i]
		get_tree().create_timer(i * .09).timeout.connect(func(): _play(_note_cached("bell", m), .9, "MusicVerb"))
	get_tree().create_timer(ms.size() * .09 + .05).timeout.connect(func():
		_play(_note_cached("marimba", ms[0] - 12), .8, "MusicVerb")
		_play(_note_cached("marimba", ms[2] - 12), .7, "MusicVerb"))

func step(kind: String, side: int) -> void: play("step_%s_%d" % [kind, 1 if side > 0 else -1])
func splash(v: float) -> void: play("splash_" + str(clampi(int(v * 4), 0, 3)))
func land(v: float) -> void: play("land_" + str(0 if v < 10 else (1 if v < 20 else (2 if v < 35 else 3))))

# ---------------------------------------------------------------- music
func song_unlocked(i: int) -> bool:
	var u = SONGS[i].get("unlock")
	if u == null: return true
	if u.has("depth"): return G.S.maxDepth >= u.depth
	if u.has("tape"): return G.S.tapes.has(int(u.tape)) or G.S.tapes.has(float(u.tape))
	if u.has("party"): return bool(G.S.get("partied", false))
	return true

func unlock_hint(i: int) -> String:
	var u = SONGS[i].get("unlock")
	if u == null: return ""
	if u.has("depth"): return "Reach %s m deep" % G.fmt_int(u.depth)
	if u.has("party"): return "Party with DJ Woofer"
	return "Find a hidden mixtape"

func song_for_tape(tp: int) -> String:
	for s in SONGS:
		if s.has("unlock") and s.unlock.has("tape") and int(s.unlock.tape) == tp: return s.n
	return "?"

## a new depth record unlocks that depth's song, and it starts playing there and then (the deepest
## one, if you passed more than one at once), so the music changes as you go down
func depth_unlocks(old: float, now: float) -> void:
	var pick := -1
	for i in SONGS.size():
		var s: Dictionary = SONGS[i]
		if s.has("unlock") and s.unlock.has("depth") and old < s.unlock.depth and now >= s.unlock.depth:
			pick = i
	if pick < 0: return
	var sp: Dictionary = SONGS[pick]
	G.say("%s m deep! Now playing: %s" % [G.fmt_int(sp.unlock.depth), sp.n], 6)
	set_song(pick, false)
## the same for a song you unlock another way (a mixtape)
func song_index_for_tape(tp: int) -> int:
	for i in SONGS.size():
		var s: Dictionary = SONGS[i]
		if s.has("unlock") and s.unlock.has("tape") and int(s.unlock.tape) == tp: return i
	return -1

func set_song(i: int, announce: bool) -> void:
	G.S.song = i
	step_i = 0
	next_t = clock + .08
	mel_note = int(SONGS[i].root) + 19
	if announce: G.say("Now playing: " + String(SONGS[i].n), 4)
	_prewarm_song(SONGS[i])

## DJ Woofer's party takes over the radio while it lasts
var party_on := false
func cur_song_i() -> int:
	if party_on:
		for i in SONGS.size():
			if SONGS[i].id == "party": return i
	return G.S.song if int(G.S.song) < SONGS.size() else 0
func party(on: bool) -> void:
	if on == party_on: return
	party_on = on
	step_i = 0
	next_t = clock + .05
	if on:
		G.S.partied = true
		_prewarm_song(SONGS[cur_song_i()])
	mel_note = int(SONGS[cur_song_i()].root) + 19

func next_song() -> void:
	var i: int = G.S.song
	for q in SONGS.size():
		i = (i + 1) % SONGS.size()
		if song_unlocked(i): break
	set_song(i, true)

func _prewarm_song(song: Dictionary) -> void:
	var lo: int = song.root + 12
	var hi: int = song.root + 29
	for m in range(lo - 1, hi + 1):
		_note_cached(song.lead, m)
	for c in song.ch:
		var ch := chord_notes(song, c)
		for n in ch:
			_note_cached("pluck", n + 12); _note_cached("pluck", n + 24)
			_note_cached("marimba", n + 24)
	_kick_worker()

func _note_cached(inst: String, m: int) -> AudioStreamWAV:
	var mm := m
	match inst:
		"steel": return _cached("steel%d" % m, func(): return _r_steel(mm))
		"marimba": return _cached("mar%d" % m, func(): return _r_marimba(mm))
		"pluck": return _cached("pl%d" % m, func(): return _r_pluck(mm))
		_: return _cached("bell%d" % m, func(): return _r_bell(mm))

func chord_notes(song: Dictionary, sym: String) -> Array:
	var r: int = song.root
	var ch: Array = []
	for n in CHD[sym]: ch.append(n + r)
	if ch[0] - r >= 2:
		for i in ch.size(): ch[i] -= 12
	return ch

const RHY_A := [[0, 3, 6, 8, 10, 12], [0, 4, 6, 10, 12, 14], [0, 2, 4, 7, 10], [0, 6, 8, 11, 14], [2, 4, 6, 8, 12], [0, 3, 6, 10]]
const RHY_S := [[0, 8], [0, 6, 12], [0, 4, 8, 12], [0, 10], [4, 8, 12]]
func plan_bar(song: Dictionary, bi: int, cycle: int) -> Dictionary:
	var s: int = (bi * 9301 + cycle * 49297 + int(song.bpm) * 7) % 233280
	var r := func() -> float:
		s = (s * 9301 + 49297) % 233280
		return s / 233280.0
	var root: int = song.root
	var ch := chord_notes(song, song.ch[bi])
	var sc := [0, 3, 5, 7, 10] if song.get("minor", 0) else [0, 2, 4, 7, 9]
	var lo := root + 12
	var hi := root + 29
	var pent: Array = []
	for o in 3:
		for n in sc:
			var m: int = root + 12 * o + n
			if m >= lo and m <= hi: pent.append(m)
	var rset: Array = RHY_S if song.bpm < 90 else RHY_A
	var rh: Array = rset[int(r.call() * rset.size())]
	var out := {}
	if mel_note < lo or mel_note > hi: mel_note = pent[pent.size() / 2]
	for st in rh:
		var target: int
		if st % 8 == 0:
			var tones: Array = []
			for n in ch:
				for o in [0, 12, 24, 36]:
					var m: int = n + o
					if m >= lo and m <= hi: tones.append(m)
			target = mel_note
			if tones.size():
				target = tones[0]
				for n in tones:
					if absi(n - mel_note) < absi(target - mel_note): target = n
		else:
			var i := pent.size() - 1
			for k in pent.size():
				if pent[k] >= mel_note:
					i = k
					break
			i = clampi(i + int(r.call() * 5) - 2, 0, pent.size() - 1)
			target = pent[i]
		if r.call() < .12: continue
		mel_note = target
		out[st] = target
	return out

func _lead(song: Dictionary, m: int) -> void:
	match song.lead:
		"steel": _play(_note_cached("steel", m), .9, "MusicVerb")
		"marimba": _play(_note_cached("marimba", m), 1.2, "Music")
		"pluck": _play(_note_cached("pluck", m), 1.4, "Music")
		_: _play(_note_cached("bell", m), 1.0, "MusicVerb")

func _bass(m: int, dur: float) -> void:
	var d := snappedf(dur, .05)
	_play(_cached("bass%d_%.2f" % [m, d], func(): return _r_bass(m, d)), 1, "Music")

func _noise(dur: float, peak: float, type: String, f: float, q := 1.0, sweep := 0.0) -> void:
	var key := "nz%s%.3f%.0f%.1f%.0f" % [type, dur, f, q, sweep]
	var v := randi() % 2
	key += "#" + str(v)
	_play(_cached(key, func():
		var b := Buf.new(dur + .01)
		noise_hit(b, noise, 0, dur, 1.0, type, f, q, sweep, v * 5000)
		return b), peak, "Music")

func _tone(type: String, f: float, dur: float, peak: float, a := .005, glide := 0.0, bus := "Music") -> void:
	var key := "t%s%.0f%.3f%.3f%.0f" % [type, f, dur, a, glide]
	_play(_cached(key, func():
		var b := Buf.new(a + dur + .02)
		osc(b, type, f, 0, dur, 1.0, a, glide)
		return b), peak, bus)

func _kick(v := 1.0) -> void: _tone("sine", 130, .28, .5 * v, .002, 45)
func _snare(v := 1.0) -> void: _noise(.14, .16 * v, "bandpass", 1900, .9); _tone("triangle", 190, .07, .08 * v, .002, 140)
func _hat(v := 1.0) -> void: _noise(.035, .05 * v, "highpass", 8000)
func _conga(hi: bool) -> void: _tone("sine", 340.0 if hi else 220.0, .18, .32, .002, 240.0 if hi else 150.0)

func _pad(notes: Array, dur: float, v: float) -> void:
	var key := "pad" + str(notes) + "%.2f" % dur
	var nn := notes.duplicate()
	_play(_cached(key, func(): return _r_pad(nn, dur)), v, "MusicVerb")

var track: AudioStreamPlayer
var track_id := ""
## the ending theme takes over from the radio (from the button press through the credits)
var ending_on := false
var ending_player: AudioStreamPlayer
func ending_theme(on: bool) -> void:
	if on == ending_on: return
	ending_on = on
	if ending_player == null:
		ending_player = AudioStreamPlayer.new()
		ending_player.bus = "Music"
		ending_player.volume_db = -3.0
		add_child(ending_player)
	if on:
		track.stop()
		track_id = ""
		var st := _recorded("ending")
		if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = false
		if st:
			ending_player.stream = st
			ending_player.play()
	else:
		var tw := create_tween()
		tw.tween_property(ending_player, "volume_db", -60.0, 2.0)
		tw.tween_callback(func(): ending_player.stop(); ending_player.volume_db = -3.0)
var recorded := {}
func _recorded(id: String) -> AudioStream:
	if not recorded.has(id):
		var path := "res://music/%s.ogg" % id
		var st: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = true
		recorded[id] = st
	return recorded[id]

func _step_music(t_off: float) -> void:
	var S: Dictionary = G.S
	var song: Dictionary = SONGS[cur_song_i()]
	var sp = 60.0 / song.bpm / 4
	var st := step_i % 16
	var bar := step_i / 16
	var nb: int = song.ch.size()
	var cycle := bar / nb
	var bi := bar % nb
	var ch := chord_notes(song, song.ch[bi])
	if not (S.music and S.vol.music > .01): return
	if ending_on: return # (the ending theme is playing)
	# a recorded arrangement (tools/music: sampled instruments, mixed, a seamless loop) plays in place of
	# the note-by-note one; the sprint/dive shaker still rides on top, in time with it
	var rec := _recorded(String(song.id))
	if rec:
		if track_id != String(song.id):
			track_id = String(song.id)
			track.stream = rec
			track.play()
		var pos := track.get_playback_position() + AudioServer.get_time_since_last_mix()
		var rst := int(pos / sp) % 16
		if energy > .3 and rst % 2 == 1: _noise(.03, .045 * energy * (1 - .6 * G.night), "highpass", 9000)
		if energy > .6 and (rst == 4 or rst == 12): _tone("sine", 160, .12, .12 * energy, .002, 90)
		return
	elif track_id != "":
		track.stop()
		track_id = ""
	# an extra shaker layer while you're sprinting, sliding or diving (fades in and out)
	if energy > .3 and st % 2 == 1: _noise(.03, .045 * energy * (1 - .6 * G.night), "highpass", 9000)
	if energy > .6 and (st == 4 or st == 12): _tone("sine", 160, .12, .12 * energy, .002, 90)
	if st == 0: mel_plan = plan_bar(song, bi, cycle % 3) if bar >= 2 else {}
	match song.bass:
		"island":
			if st == 0: _bass(ch[0] - 12, sp * 5)
			if st == 6: _bass(ch[2] - 12, sp * 2)
			if st == 8: _bass(ch[0] - 12, sp * 4)
			if st == 14: _bass(ch[1] - 12, sp * 2)
		"walk":
			if st % 4 == 0: _bass([ch[0], ch[1], ch[2], ch[1] + 1][st / 4] - 12, sp * 3)
		"drone":
			if st == 0: _bass(ch[0] - 12, sp * 15)
		"party": # an octave-bouncing house bass on the eighths
			if st % 2 == 0: _bass(ch[0] - (12 if st % 4 == 0 else 0), sp * 1.6)
		"samba":
			if st == 0 or st == 8: _bass(ch[0] - 12, sp * 3)
			if st == 6 or st == 14: _bass(ch[2] - 12, sp * 2)
	match song.drums:
		"island":
			if st % 2 == 0 or randf() < .3: _noise(.05, .07 if st % 4 == 2 else .035, "highpass", 7000)
			if st == 7 or st == 14: _conga(true)
			if st == 15 or (st == 3 and bar % 2): _conga(false)
			if bar >= 2 and (st == 0 or st == 6 or st == 12) and bi % 4 < 2: _tone("square", 1800, .03, .05, .001)
		"shuffle":
			if st % 2 == 0: _hat(1.2 if st % 4 == 2 else .7)
			if st == 0 or st == 8: _kick(.7)
			if st == 4 or st == 12: _snare(.6)
		"soft":
			if st % 4 == 2: _noise(.06, .03, "highpass", 6000)
			if st == 14 and bar % 2: _conga(false)
		"deep":
			if st == 0 or st == 10: _kick(.9)
			if st == 8: _snare(.35)
			if st % 4 == 2: _hat(.5)
		"surf":
			if st == 0 or st == 8 or st == 10: _kick(.8)
			if st == 4 or st == 12: _snare(.9)
			if st % 2 == 0: _hat()
		"party": # four on the floor, offbeat open hats, claps, and a riser every fourth bar
			if st % 4 == 0: _kick(1.0)
			if st % 4 == 2: _noise(.12, .07, "highpass", 6500)
			if st == 4 or st == 12: _noise(.09, .14, "bandpass", 1500, .7); _noise(.05, .08, "bandpass", 2400, .9)
			if st % 2 == 1: _hat(.45)
			if bi % 4 == 3 and st >= 8: _noise(.07, .02 + .012 * (st - 8), "highpass", 3000 + 600 * (st - 8))
			if st in [0, 3, 6, 10] and bar >= 1: _pad(ch.map(func(n): return n + 12), sp * 1.2, .55)
		"samba":
			if st == 4 or st == 12: _tone("sine", 85, .35, .4, .003, 60)
			if st in [0, 3, 6, 8, 10, 13]: _tone("square", 900, .04, .04, .001)
			_noise(.04, .06 if st % 4 == 0 else .03, "highpass", 7000)
	var a: String = song.arp
	if a == "marimba" and st % 2 == 0 and (song.id != "island" or (bi >= 8 and bi < 16)): _play(_note_cached("marimba", ch[(st / 2) % 3] + 24), .55 * 1.2 / 1.2, "Music")
	if (a == "pluck" or song.id == "island") and st % 4 == 2:
		var notes: Array = ch.duplicate()
		notes.append(ch[0] + 12)
		for n in notes: _play(_note_cached("pluck", n + 12), 1.0 if st == 10 else .8, "Music")
	if a == "pad" and st == 0: _pad(ch.map(func(n): return n + 12), sp * 16, 1)
	if a == "sonar":
		if st == 0: _pad(ch.map(func(n): return n + 12), sp * 16, .6)
		if st == 0 and bar % 2 == 0: _tone("sine", 1320, 1.8, .07, .002, 0, "MusicVerb")
	if mel_plan.has(st): _lead(song, mel_plan[st])

var energy := 0.0   # 0..1: how fast and exciting your movement is right now
var mood_gain := 1.0
func _process(dt: float) -> void:
	clock += dt
	var P = G.player
	if P:
		var hs := Vector2(P.vx, P.vz).length()
		var e := clampf((hs / maxf(G.base_speed(), 1) - .9) * 2.5, 0, 1) if (P.slide or P.dive or hs > G.base_speed() * 1.1) else 0.0
		energy = G.damp(energy, e, 2.0 if e > energy else .7, dt)
	# at night the music settles down: quieter, and the underwater-style low-pass softens it a touch
	var mg := 1.0 - .35 * G.night
	if absf(mg - mood_gain) > .005:
		mood_gain = G.damp(mood_gain, mg, 1.0, dt)
		if not G.S.is_empty() and G.S.music: AudioServer.set_bus_volume_db(bus_music, linear_to_db(maxf(.0001, G.S.vol.music * .55 * mood_gain)))
	if G.S.is_empty(): return
	var guard := 0
	while next_t <= clock and guard < 8:
		guard += 1
		var song: Dictionary = SONGS[cur_song_i()]
		var sp = 60.0 / song.bpm / 4
		_step_music(0)
		step_i += 1
		next_t += sp + ((song.get("swing", 0.0) * sp * 2) * (1 if step_i % 2 == 1 else -1) if song.has("swing") else 0.0)
	if next_t < clock - 1: next_t = clock
	_kick_worker()
	# underwater hum
	if hum.stream == null and _file("loop_hum", true):
		hum.stream = _file("loop_hum", true)
		hum.play()
	if hum.stream == null:
		mutex.lock()
		var w = cache.get("hum")
		mutex.unlock()
		if w:
			hum.stream = w
			hum.play()

## looping ambience (rain); gain 0 = off
var loops := {}
func set_loop(name: String, gain: float) -> void:
	if not loops.has(name):
		if gain <= .001: return
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		loops[name] = p
		var nn := name
		if not ResourceLoader.exists("res://sfx/loop_%s.ogg" % name):
			_queue("loop_" + name, func(): return _r_loop(nn))
			_kick_worker()
	var pl: AudioStreamPlayer = loops[name]
	if pl.stream == null and _file("loop_" + name, true): pl.stream = _file("loop_" + name, true)
	if pl.stream == null:
		mutex.lock()
		var w = cache.get("loop_" + name)
		mutex.unlock()
		if w: pl.stream = w
	if pl.stream and gain > .001 and G.S.sfx:
		if not pl.playing: pl.play()
		pl.volume_db = linear_to_db(gain)
	elif pl.playing: pl.stop()

## loops that change pitch with speed (the boat's motor, the zip line's whir)
func set_loop_pitch(name: String, p: float) -> void:
	if loops.has(name): loops[name].pitch_scale = clampf(p, .3, 3.5)

func _r_loop(name: String) -> Buf:
	match name:
		"engine": return _loop_engine()
		"zip": return _loop_zip()
		"rush": return _loop_rush()
		"surf": return _loop_surf()
		"wind": return _loop_wind()
		"crickets": return _loop_crickets()
		"fire": return _loop_fire()
	var b := Buf.new(3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in b.d.size(): b.d[i] = rng.randf() * 2 - 1
	var hp := _bq("highpass", 900, .7)
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	for i in b.d.size():
		var x := b.d[i]
		var y: float = hp[0] * x + hp[1] * x1 + hp[2] * x2 - hp[3] * y1 - hp[4] * y2
		x2 = x1; x1 = x; y2 = y1; y1 = y
		b.d[i] = y * .35
	lowpass_buf(b, 6000)
	for i in 60: # heavier drops pattering
		var at := rng.randf() * 2.8
		osc(b, "sine", 1800 + rng.randf() * 2500, at, .03, .05, .001, 900)
	var n := 3000
	for i in n:
		var t := float(i) / n
		b.d[i] = b.d[i] * t + b.d[b.d.size() - n + i] * (1 - t)
	b.d.resize(b.d.size() - n)
	return b

## filtered noise of a given length, made seamless by crossfading its end into its start
func _noise_buf(secs: float, seed: int) -> Buf:
	var b := Buf.new(secs + .3)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in b.d.size(): b.d[i] = rng.randf() * 2 - 1
	return b
static func _filt(b: Buf, type: String, f: float, q: float) -> void:
	var co := _bq(type, f, q)
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	for i in b.d.size():
		var x := b.d[i]
		var y: float = co[0] * x + co[1] * x1 + co[2] * x2 - co[3] * y1 - co[4] * y2
		x2 = x1; x1 = x; y2 = y1; y1 = y
		b.d[i] = y
static func _seam(b: Buf) -> void:
	var n := int(.3 * SR)
	var L := b.d.size() - n
	for i in n:
		var t := float(i) / n
		b.d[i] = b.d[i] * t + b.d[L + i] * (1 - t)
	b.d.resize(L)

## the surf: low rumbling noise that swells and crashes every few seconds, with a hiss as it washes up
func _loop_surf() -> Buf:
	var L := 12.0
	var b := _noise_buf(L, 31)
	var hi := _noise_buf(L, 32)
	_filt(b, "lowpass", 380, .7)
	_filt(hi, "bandpass", 2600, .6)
	for i in b.d.size():
		var t := fmod(float(i) / SR, L)
		# three waves per loop, at uneven spacing
		var w := 0.0
		for c in [[0.6, 1.0], [4.7, .8], [8.4, .9]]:
			var dtc: float = t - c[0]
			if dtc < 0: dtc += L
			w += c[1] * (minf(1, dtc / .6) * exp(-dtc / 1.8))
		var wash := 0.0
		for c in [[1.4, 1.0], [5.5, .8], [9.2, .9]]:
			var dtc: float = t - c[0]
			if dtc < 0: dtc += L
			wash += c[1] * minf(1, dtc / .4) * exp(-dtc / 1.3)
		b.d[i] = b.d[i] * (.35 + .9 * w) * .9 + hi.d[i] * wash * .12
	_seam(b)
	return b

## wind: a breathy band of noise that gusts slowly
## an outboard motor: a buzzy low saw with a firing-rate wobble and a little noise
func _loop_engine() -> Buf:
	var L := 2.0
	var b := Buf.new(L + .3)
	var nz := _noise_buf(L, 61)
	_filt(nz, "bandpass", 900, .8)
	var ph := 0.0
	var ph2 := 0.0
	for i in b.d.size():
		var t := float(i) / SR
		var f := 62.0 * (1 + .04 * sin(t * TAU * 7))
		ph = fmod(ph + f / SR, 1.0)
		ph2 = fmod(ph2 + f * 2.01 / SR, 1.0)
		var saw := ph * 2 - 1
		var pulse := 1.0 if ph2 < .3 else -.4
		var fire := .6 + .4 * pow(maxf(0, sin(t * TAU * 31)), 6)
		b.d[i] = (saw * .32 + pulse * .14) * fire + nz.d[i] * .22
	_filt(b, "lowpass", 2400, .7)
	_seam(b)
	return b

## the zip line: a metal trolley whirring along the cable (a hum with harmonics and rattle)
func _loop_zip() -> Buf:
	var L := 2.0
	var b := _noise_buf(L, 71)
	_filt(b, "bandpass", 3200, 1.5)
	var ph := 0.0
	for i in b.d.size():
		var t := float(i) / SR
		ph = fmod(ph + 340.0 / SR, 1.0)
		var hum := sin(ph * TAU) * .25 + sin(ph * TAU * 2.02) * .12 + sin(ph * TAU * 3.1) * .06
		var rattle := .6 + .4 * pow(maxf(0, sin(t * TAU * 19)), 8)
		b.d[i] = b.d[i] * .5 * rattle + hum
	_seam(b)
	return b

## rushing water down a slide chute
func _loop_rush() -> Buf:
	var L := 4.0
	var b := _noise_buf(L, 81)
	_filt(b, "lowpass", 1600, .6)
	var hi := _noise_buf(L, 82)
	_filt(hi, "highpass", 4000, .7)
	for i in b.d.size():
		var t := float(i) / SR
		b.d[i] = b.d[i] * (.8 + .2 * sin(t * TAU * 3.3)) + hi.d[i] * .25 * (.5 + .5 * sin(t * TAU * 5.1 + 1))
	_seam(b)
	return b

func _loop_wind() -> Buf:
	var L := 10.0
	var b := _noise_buf(L, 41)
	_filt(b, "bandpass", 500, .5)
	var b2 := _noise_buf(L, 42)
	_filt(b2, "bandpass", 1400, 3.0)
	for i in b.d.size():
		var t := float(i) / SR
		var g := .55 + .3 * sin(t / L * TAU) + .15 * sin(t / L * TAU * 3 + 1)
		b.d[i] = b.d[i] * g * .9 + b2.d[i] * maxf(0, g - .6) * .25
	_seam(b)
	return b

## crickets: little trilled chirps at a few pitches
func _loop_crickets() -> Buf:
	var L := 6.0
	var b := Buf.new(L + .3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	for k in 3:
		var f := 4200.0 + k * 450
		var t := rng.randf() * .5
		while t < L:
			for p in 3: osc(b, "sine", f, t + p * .045, .03, .06, .003)
			t += .45 + rng.randf() * .5 + k * .1
	_seam(b)
	return b

## a crackling fire: low roar, and pops
func _loop_fire() -> Buf:
	# a soft roar, a little hiss, and wood crackling now and then: a few sharp ticks in little
	# clusters plus the odd deeper pop (it used to be a steady 14 clicks a second, like a broken motor)
	var L := 8.0
	var b := _noise_buf(L, 61)
	_filt(b, "lowpass", 380, .6)
	var hiss := _noise_buf(L, 63)
	_filt(hiss, "highpass", 5000, .7)
	for i in b.d.size():
		var sw := .75 + .25 * sin(i / float(SR) * TAU * .37) * sin(i / float(SR) * TAU * .13) # the flames breathe
		b.d[i] = b.d[i] * .55 * sw + hiss.d[i] * .035
	var rng := RandomNumberGenerator.new()
	rng.seed = 62
	var t := .2
	while t < L - .3:
		var n := 1 + rng.randi() % 4
		for q in n: # a little cluster of crackles
			noise_hit(b, noise, t + q * (.015 + rng.randf() * .05), .006 + rng.randf() * .014, .06 + rng.randf() * .14, "bandpass", 1800 + rng.randf() * 2600, 2.0, 0, rng.randi() % 10000)
		if rng.randf() < .3: # the odd deeper pop of a knot in the wood
			noise_hit(b, noise, t + .02, .03 + rng.randf() * .03, .18 + rng.randf() * .12, "bandpass", 500 + rng.randf() * 500, 1.2, 0, rng.randi() % 10000)
		t += .25 + rng.randf() * .65
	_seam(b)
	return b

func set_underwater(uw: bool, dt: float) -> void:
	lowpass.cutoff_hz = G.damp(lowpass.cutoff_hz, 650.0 if uw else 18000.0, 7, dt)
	hum_gain = G.damp(hum_gain, .22 if uw and G.S.sfx else 0.0, 2.5, dt)
	hum.volume_db = linear_to_db(maxf(hum_gain, .0001))
	if uw and G.S.sfx and randf() < dt * .6: play("blip")
