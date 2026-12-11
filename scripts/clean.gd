class_name Clean
extends Node3D
## Clean the Earth: the second game mode. The sea never goes anywhere; the trash does.
##
## The world starts filthy. Litter on the beach, bottles and bags in the shallows, fishing line
## snagged on the reef, a garbage patch floating far out to sea, and bags, drums and nets all the way
## down to the bottom of the trench. Every piece is a real thing at a real weight, and there's a fixed
## amount of it in each zone (this isn't an idle game: a zone you've cleaned stays clean).
##
## Swim or walk over a piece and your robot picks it up into his tank (by weight: kilograms, not
## liters). Carry it home and tip it into the depot, which recycles it for Robo-Dollars. Big things
## (a tyre, a ghost net, a steel drum) are too heavy until your tank is bigger.
##
## Each zone has a health: how much of its harm you've taken out (a ghost net counts for far more
## than a sweet wrapper). Health drives what you see there: murky brown water and bleached, browned
## plants when it's filthy, clear blue water and colour when it's clean, and the fish come back as
## it recovers. Real facts turn up as you go, each with its source.
##
## The trash lives in 48 m cells (128 × 128 of them tile the wrapping world exactly), worked out
## from a seed per cell; what you've picked up is a bitmask per cell in the save (S.cleanGot).

const TC := 48.0
const NC := 128 # cells across the world (128 × 48 m = 6144 m, the wrap)
const TR := 3 # cells shown each way around you
const RESTORED := .9 # a zone this clean counts as restored

## per kind: name, kilograms, base pay, harm (how much it counts toward a zone's health), how many
## pieces it counts as, whether it floats, display scale
const INFO := {
	"butt": {"n": "Cigarette butts", "kg": .006, "pay": .05, "harm": 1.0, "pcs": 6, "float": false, "sc": 3.0},
	"wrapper": {"n": "A crisp packet", "kg": .005, "pay": .06, "harm": 1.0, "pcs": 1, "float": true, "sc": 2.6},
	"bottle": {"n": "A plastic bottle", "kg": .025, "pay": .25, "harm": 2.0, "pcs": 1, "float": true, "sc": 2.4},
	"cup": {"n": "A plastic cup and straw", "kg": .02, "pay": .1, "harm": 1.5, "pcs": 3, "float": true, "sc": 2.4},
	"can": {"n": "A drinks can", "kg": .015, "pay": .4, "harm": 1.5, "pcs": 1, "float": false, "sc": 2.6},
	"bag": {"n": "A plastic bag", "kg": .008, "pay": .1, "harm": 3.0, "pcs": 1, "float": true, "sc": 2.2},
	"foam": {"n": "A foam take-out box", "kg": .03, "pay": .1, "harm": 2.0, "pcs": 1, "float": true, "sc": 2.0},
	"flipflop": {"n": "A lost flip-flop", "kg": .15, "pay": .2, "harm": 1.5, "pcs": 1, "float": true, "sc": 2.0},
	"rings": {"n": "Six-pack rings", "kg": .005, "pay": .1, "harm": 3.0, "pcs": 1, "float": true, "sc": 2.6},
	"line": {"n": "Tangled fishing line", "kg": .1, "pay": .5, "harm": 5.0, "pcs": 1, "float": false, "sc": 2.2},
	"crate": {"n": "A broken fish crate", "kg": 1.5, "pay": 3.0, "harm": 6.0, "pcs": 1, "float": true, "sc": 1.3},
	"tyre": {"n": "A car tyre", "kg": 9.0, "pay": 6.0, "harm": 10.0, "pcs": 1, "float": false, "sc": 1.0},
	"drum": {"n": "A rusting steel drum", "kg": 25.0, "pay": 12.0, "harm": 25.0, "pcs": 1, "float": false, "sc": 1.0},
	"net": {"n": "A ghost net", "kg": 40.0, "pay": 25.0, "harm": 40.0, "pcs": 1, "float": true, "sc": 1.0},
}
const KINDS := ["butt", "wrapper", "bottle", "cup", "can", "bag", "foam", "flipflop", "rings", "line", "crate", "tyre", "drum", "net"]

## the zones, in the order the Notebook suggests them. d: floor depth range (m); dens: pieces per cell
## (on average); pool: what turns up there, weighted
const ZONES := [
	{"id": "beach", "n": "the Beach", "dens": 14.0, "pool": {"butt": 5, "wrapper": 4, "bottle": 3, "cup": 2, "can": 2, "bag": 2, "foam": 1, "flipflop": 1.2, "rings": 1, "line": .6, "crate": .3, "tyre": .25, "net": .12}},
	{"id": "shallows", "n": "the Shallows", "d": [0.0, 12.0], "dens": 10.0, "pool": {"bottle": 4, "can": 3, "bag": 3, "wrapper": 2, "cup": 2, "rings": 2, "flipflop": 1, "line": 1, "tyre": .5}},
	{"id": "reef", "n": "the Reef", "d": [12.0, 40.0], "dens": 8.0, "pool": {"line": 4, "bag": 3, "bottle": 2, "can": 2, "rings": 1, "net": .35, "tyre": .5}},
	{"id": "patch", "n": "the Garbage Patch", "dens": 9.0, "float": true, "pool": {"bottle": 4, "foam": 3, "bag": 2, "crate": 1.5, "line": 2, "flipflop": 1, "net": .7, "cup": 1}},
	{"id": "shelf", "n": "the Shelf", "d": [40.0, 200.0], "dens": 1.6, "pool": {"bottle": 2, "bag": 3, "can": 2, "tyre": 1, "net": .5, "crate": .8, "line": 1}},
	{"id": "twilight", "n": "the Twilight Zone", "d": [200.0, 1000.0], "dens": .6, "pool": {"bag": 3, "bottle": 2, "can": 1, "net": .4, "crate": .5}},
	{"id": "midnight", "n": "the Midnight Zone", "d": [1000.0, 4000.0], "dens": .2, "pool": {"bag": 3, "bottle": 1, "can": 1, "drum": .5, "net": .2}},
	{"id": "abyss", "n": "the Abyss", "d": [4000.0, 6000.0], "dens": .25, "pool": {"bag": 3, "can": 1, "drum": 1}},
	{"id": "hadal", "n": "the Trench", "d": [6000.0, 12000.0], "dens": 1.5, "pool": {"bag": 4, "bottle": 1, "can": 1, "drum": .6}},
]
const PATCH_R := 380.0
## more trash, per zone: on top of each cell's first draw (which old saves already count), a second
## draw from its own seed, this many times as dense again. Appending keeps every old piece where it
## was and under the same bit, so a save from before still matches
const MORE := [2.0, 2.0, 1.6, 1.6, 2.5, 2.5, 3.0, 3.0, 1.2]
const CELL_MAX := 50 # (pieces in a cell: the saved bitmask must stay exact in JSON's doubles)

## real facts, each with its source. "kind:" ones come up the first time you pick that kind up,
## "zone:" ones when you restore a zone, the rest at milestones.
const FACTS := {
	"start": ["About 11 million metric tons of plastic waste enter the ocean every year. Without action, that could nearly triple to 29 million tons a year by 2040.", "Pew Charitable Trusts & SYSTEMIQ, Breaking the Plastic Wave (2020)"],
	"recycle": ["Of all the plastic ever made, only about 9% has been recycled. About 12% was burned; the other 79% is in landfills or loose in the environment.", "Geyer, Jambeck & Law, Science Advances (2017)"],
	"kind:butt": ["Cigarette butts have been the most-collected item at Ocean Conservancy's International Coastal Cleanup almost every year since 1986. The filters are plastic (cellulose acetate), not cotton.", "Ocean Conservancy; NOAA Marine Debris Program"],
	"kind:wrapper": ["In 2019, food wrappers overtook cigarette butts as the top item at the International Coastal Cleanup for the first time: nearly 5 million in a single day.", "Ocean Conservancy, 2019 International Coastal Cleanup"],
	"kind:bag": ["Sea turtles eat plastic bags: drifting in the water, a bag looks a lot like a jellyfish. Studies of stranded turtles find soft, clear plastic is the kind they pick most.", "Schuyler et al., PLoS ONE (2012)"],
	"kind:rings": ["An estimated 90% of seabirds alive today have eaten plastic, up from under 5% of those studied in 1960. If nothing changes, it could be 99% of species by 2050.", "Wilcox, Van Sebille & Hardesty, PNAS (2015)"],
	"kind:line": ["Corals touching plastic are far more likely to get sick: one survey of 124,000 corals found the chance of disease went from 4% to 89% when plastic was snagged on them.", "Lamb et al., Science (2018)"],
	"kind:net": ["About 2% of all the world's fishing gear is lost at sea every year, including enough longline to wrap around the Earth 18 times. Lost nets keep catching animals for years: \"ghost fishing\".", "Richardson et al., Science Advances (2022)"],
	"kind:drum": ["From 1946 to 1993, thirteen countries dumped radioactive waste at sea, mostly low-level waste sealed in drums. An amendment to the London Convention banned it in 1993.", "IAEA inventory of radioactive waste disposals at sea"],
	"kind:foam": ["Plastic production grew from 2 million metric tons a year in 1950 to over 400 million in 2015, outgrowing almost every other man-made material.", "Geyer, Jambeck & Law, Science Advances (2017)"],
	"zone:patch": ["The Great Pacific Garbage Patch holds at least 79,000 tonnes of floating plastic over 1.6 million km², about three times the size of France. Almost half of it by weight is fishing nets.", "Lebreton et al., Scientific Reports (2018)"],
	"rescue": ["Every one of the seven species of sea turtle has been found entangled in marine debris, along with nearly a third of seabird species and nearly 40% of marine mammals: over 350 species in all.", "NOAA Marine Debris Program, citing Kühn & van Franeker (2020)"],
	"wreck": ["There are around 8,500 \"potentially polluting wrecks\" on the sea floor, about 1,600 of them tankers, most sunk in the two World Wars. As their steel corrodes, the oil still inside them leaks out.", "Michel et al., International Oil Spill Conference (2005); IUCN (2023)"],
	"rescue:gull": ["Nearly a third of all seabird species have been found entangled in marine debris: six-pack rings, fishing line, the handles of plastic bags, balloon strings.", "NOAA Marine Debris Program, citing Kühn & van Franeker (2020)"],
	"rescue:seal": ["Seals and baleen whales are hit hardest by entanglement: it's been recorded in over 70% of their species. A loop of net or packing band round a growing seal's neck cuts in deeper every year.", "NOAA Marine Debris Program, citing Kühn & van Franeker (2020)"],
	"rescue:dolphin": ["Hundreds of thousands of animals are estimated to die each year caught in fishing nets they were never meant to be in. A lost net can keep on catching for decades.", "CSIRO: Richardson, Hardesty, Vince & Wilcox (2022)"],
	"zone:hadal": ["The deepest piece of trash on record is a plastic bag, found 10,898 m down in the Mariana Trench. Of the debris logged in the deep sea, a third was large plastic, and 89% of that was single-use.", "Chiba et al., Marine Policy (2018)"],
}

const PATCH_TARGET := 1100.0 # how far out from the depot the garbage patch collects

var mms: Array = []
var shader: Shader
var cell_zone := {} # Vector2i -> zone index (or -1)
var cell_n := {} # Vector2i -> pieces in the cell (only cells that have any)
var zone_cells: Array = [] # per zone: PackedInt32Array of packed cell keys
var tot_h: Array = [] # per zone: total harm
var tot_n: Array = [] # per zone: total pieces
var got_h: Array = []
var got_n: Array = []
var patch_c := Vector2(1e9, 1e9)
var cache := {}
var cur := Vector2i(1 << 20, 0)
var vis := {} # Vector2i (unwrapped) -> [[slot, kind index, position, item index, mm index, wrapped key]]
var heavy_seen := ""
var heavy_t := 0.0
var full_t := 0.0
var sick := 1.0
var _hp_t := 0.0
var world: CleanWorld # people, the crew, rescues, leaking wrecks (clean_world.gd)
var wreck_xz: Array = [] # where the wrecks lie
var spill_h: Array = [] # per zone: the harm of one leaking wreck there (0 if none)
var dirty := false # a piece went from a cell near you (the crew): redraw
var _dirty_t := 0.0

func _ready() -> void:
	shader = Shader.new()
	shader.code = TRASH_SHADER
	for k in KINDS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = Life._fish_mesh("trash_" + k, true)
		mm.instance_count = 1600 if INFO[k].kg < 1 else 160
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = shader
		mi.material_override = m
		mi.extra_cull_margin = 16384
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_overlay = Highlight.material() # (the gold "you can pick this up" outline)
		add_child(mi)
		mms.append(mm)
	var t0 := Time.get_ticks_msec()
	_survey()
	print("clean: surveyed %d cells in %d ms: %s" % [cell_n.size(), Time.get_ticks_msec() - t0, str(tot_n)])
	recount()

# ---------------------------------------------------------------- the survey
static func wrapi_c(i: int) -> int: return posmod(i + NC / 2, NC) - NC / 2
static func pack(k: Vector2i) -> int: return (k.x + NC / 2) * NC + (k.y + NC / 2)
static func unpack(p: int) -> Vector2i: return Vector2i(p / NC - NC / 2, p % NC - NC / 2)

func _zone_for(ci: int, cj: int) -> int:
	var x := (ci + .5) * TC
	var z := (cj + .5) * TC
	var gy := G.ground_at(x, z)
	if gy >= -.2:
		return 0 if gy < 9 else -1
	var d := -gy
	if d > 150 and Vector2(x, z).distance_to(patch_c) < PATCH_R: return 3
	for i in ZONES.size():
		var Z: Dictionary = ZONES[i]
		if Z.has("d") and d >= Z.d[0] and d < Z.d[1]: return i
	return -1

## where the garbage patch gathers: the open-water spot (150 to 5,000 m deep) closest to a ring
## PATCH_TARGET out from the depot, worked out the same way every time
func _find_patch() -> void:
	var dp := Vector2(6.0, G.EZ(30)) # (where every new world starts, by the shack)
	var best := 1e18
	for ci in range(-NC / 2, NC / 2, 2):
		for cj in range(-NC / 2, NC / 2, 2):
			var x := (ci + .5) * TC
			var z := (cj + .5) * TC
			var d := -G.ground_at(x, z)
			if d < 600 or d > 5000: continue
			var off := absf(Vector2(x, z).distance_to(dp) - PATCH_TARGET)
			# (and keep it clear of the wrap edge, so it isn't split in two)
			if absf(x) > 3072 - PATCH_R - 50 or absf(z) > 3072 - PATCH_R - 50: continue
			if off < best:
				best = off
				patch_c = Vector2(x, z)

func _survey() -> void:
	_find_patch()
	zone_cells.clear()
	tot_h.clear()
	tot_n.clear()
	for i in ZONES.size():
		zone_cells.append(PackedInt32Array())
		tot_h.append(0.0)
		tot_n.append(0)
	for ci in range(-NC / 2, NC / 2):
		for cj in range(-NC / 2, NC / 2):
			var k := Vector2i(ci, cj)
			var z := _zone_for(ci, cj)
			cell_zone[k] = z
			if z < 0: continue
			var items := _gen(k, false)
			if items.is_empty(): continue
			cell_n[k] = items.size()
			zone_cells[z].append(pack(k))
			for e in items:
				tot_h[z] += float(INFO[KINDS[e[0]]].harm)
				tot_n[z] += int(INFO[KINDS[e[0]]].pcs)
	# the leaking wrecks: each adds to its zone's harm, and pumping it out counts toward the health
	wreck_xz = CleanWorld.wreck_spots()
	spill_h.clear()
	for i in ZONES.size(): spill_h.append(0.0)
	for w in CleanWorld.WRECKS:
		var zi: int = w.zi
		spill_h[zi] = tot_h[zi] * CleanWorld.WRECK_HARM
		tot_h[zi] += spill_h[zi]

## a cell's pieces: [kind index, position, yaw, depth, floats]. Without `full`, only the kinds
## (the same random draws either way, so the survey and what you see always agree)
func _gen(k: Vector2i, full: bool) -> Array:
	var zi: int = cell_zone.get(k, -1)
	if zi < 0: return []
	var Z: Dictionary = ZONES[zi]
	var rng := RandomNumberGenerator.new()
	rng.seed = (k.x * 92821) ^ (k.y * 689287) ^ 4242
	var n := clampi(floori(float(Z.dens) * (.4 + 1.2 * rng.randf()) + rng.randf()), 0, 30)
	var pool: Dictionary = Z.pool
	var wsum := 0.0
	for p in pool: wsum += float(pool[p])
	var cl := [Vector2(rng.randf(), rng.randf()), Vector2(rng.randf(), rng.randf())]
	var out: Array = []
	_draw(out, rng, n, pool, wsum, cl, k, zi, Z, full)
	# the second draw (MORE): its own seed and clusters, appended after the first
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = (k.x * 15485863) ^ (k.y * 32452843) ^ 777
	var n2 := clampi(floori(float(Z.dens) * float(MORE[zi]) * (.4 + 1.2 * rng2.randf()) + rng2.randf()), 0, CELL_MAX - n)
	var cl2 := [Vector2(rng2.randf(), rng2.randf()), Vector2(rng2.randf(), rng2.randf()), Vector2(rng2.randf(), rng2.randf())]
	_draw(out, rng2, n2, pool, wsum, cl2, k, zi, Z, full)
	return out

func _draw(out: Array, rng: RandomNumberGenerator, n: int, pool: Dictionary, wsum: float, cl: Array, k: Vector2i, zi: int, Z: Dictionary, full: bool) -> void:
	for i in n:
		var r := rng.randf() * wsum
		var kind := ""
		for p in pool:
			r -= float(pool[p])
			if r <= 0:
				kind = p
				break
		if kind == "": kind = pool.keys()[0]
		var c: Vector2 = cl[i % cl.size()] if rng.randf() < .7 else Vector2(rng.randf(), rng.randf())
		var ox := (rng.randf() - .5) * 14.0
		var oz := (rng.randf() - .5) * 14.0
		var alt := [rng.randf(), rng.randf(), rng.randf()] # (on the beach: other spots to try, for the strandline)
		var yaw := rng.randf() * TAU
		var fl := rng.randf()
		var ki := KINDS.find(kind)
		if not full:
			out.append([ki])
			continue
		var x := clampf((k.x + c.x) * TC + ox, k.x * TC + .5, (k.x + 1) * TC - .5)
		var z := clampf((k.y + c.y) * TC + oz, k.y * TC + .5, (k.y + 1) * TC - .5)
		var gy := G.ground_at(x, z)
		if zi == 0: # the beach: trash washes up along the high-water mark, so pull it toward there
			for a in alt:
				var x2 := k.x * TC + .5 + float(a) * (TC - 1)
				var z2 := k.y * TC + .5 + fmod(float(a) * 7.31, 1.0) * (TC - 1)
				var g2 := G.ground_at(x2, z2)
				if absf(g2 - .8) < absf(gy - .8):
					x = x2; z = z2; gy = g2
		var floats: bool = bool(INFO[kind].float) and (Z.get("float", false) or (zi == 1 and fl < .25))
		var y := gy
		if floats:
			var w := G.water_at(x, z)
			if w.size() and w[0] > gy + .3: y = w[0] - .02
			else: floats = false
		out.append([ki, Vector3(x, y, z), yaw, 30.0 if floats else -gy, floats])

const LITTER := ["butt", "wrapper", "bottle", "cup", "can", "bag", "rings", "foam"]
func _cell(k: Vector2i) -> Array:
	if cache.has(k): return cache[k]
	var out := _gen(k, true)
	for e in out: e.append([]) # (there used to be show-only litter round each piece: it looked like trash you couldn't pick up)
	if cache.size() > 2000: cache.clear()
	cache[k] = out
	return out

## counts what you've already collected (on load), zone by zone
func recount() -> void:
	got_h.clear()
	got_n.clear()
	for i in ZONES.size():
		got_h.append(0.0)
		got_n.append(0)
	var got: Dictionary = G.S.get("cleanGot", {})
	for key in got:
		var p := String(key).split(",")
		if p.size() < 2: continue
		var k := Vector2i(int(p[0]), int(p[1]))
		var zi: int = cell_zone.get(k, -1)
		if zi < 0: continue
		var m := int(got[key])
		var items := _gen(k, false)
		for i in items.size():
			if m & (1 << i):
				got_h[zi] += float(INFO[KINDS[items[i][0]]].harm)
				got_n[zi] += int(INFO[KINDS[items[i][0]]].pcs)
	var sp: Dictionary = G.S.get("cleanSpill", {})
	for w in CleanWorld.WRECKS:
		got_h[w.zi] += spill_h[w.zi] * clampf(float(sp.get(w.id, 0.0)) / float(w.kg), 0, 1)
	cur = Vector2i(1 << 20, 0)
	if world: world.refresh()

func _mask(k: Vector2i) -> int: return int(G.S.cleanGot.get("%d,%d" % [k.x, k.y], 0))

# ---------------------------------------------------------------- health
func health(zi: int) -> float: return clampf(got_h[zi] / maxf(tot_h[zi], 1e-6), 0, 1) if zi >= 0 and zi < tot_h.size() else 1.0
## the whole ocean: every zone counts the same (otherwise the vast deep would swamp the beach)
func overall() -> float:
	var s := 0.0
	var n := 0
	for i in ZONES.size():
		if tot_h[i] <= 0: continue
		s += health(i)
		n += 1
	return s / maxf(n, 1)
func left_n(zi: int) -> int: return maxi(0, tot_n[zi] - got_n[zi])
func zone_at(x: float, z: float) -> int:
	return cell_zone.get(Vector2i(wrapi_c(floori(G.wrap_c(x) / TC)), wrapi_c(floori(G.wrap_c(z) / TC))), -1)
## how much life a spot can hold (fish spawn with this chance): a fifth where it's filthy
func life_at(x: float, z: float) -> float:
	var zi := zone_at(x, z)
	return .2 + .8 * health(zi) if zi >= 0 else 1.0
func restored(zi: int) -> bool: return tot_h[zi] <= 0 or health(zi) >= RESTORED

# ---------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	var P: Player = G.player
	if P == null: return
	if world == null and G.depot and G.state != "": # (after the depot's set up)
		world = CleanWorld.new()
		add_child(world)
		world.setup(wreck_xz)
	var ck := Vector2i(floori(P.x / TC), floori(P.z / TC))
	_dirty_t -= dt
	if ck != cur or (dirty and _dirty_t <= 0):
		cur = ck
		dirty = false
		_dirty_t = .5
		_fill()
	if G.state == "play" and not G.main.ui.paused:
		_pickups(P)
	heavy_t -= dt
	full_t -= dt
	# the look of the place follows how clean it is: the zone you're in (land counts with the shallows)
	var zi := zone_at(P.x, P.z)
	var h := health(zi) if zi > 0 else (health(0) * .5 + health(1) * .5 if zi == 0 else overall())
	sick = lerpf(sick, 1.0 - h, 1 - exp(-1.5 * dt))
	G.sick = sick
	RenderingServer.global_shader_parameter_set("sick", sick)

func _fill() -> void:
	var bufs := []
	var cus := []
	var n := []
	for i in KINDS.size():
		bufs.append(PackedFloat32Array())
		n.append(0)
	vis.clear()
	for i in range(-TR, TR + 1):
		for j in range(-TR, TR + 1):
			var uk := cur + Vector2i(i, j)
			var wk := Vector2i(wrapi_c(uk.x), wrapi_c(uk.y))
			var off := Vector3((uk.x - wk.x) * TC, 0, (uk.y - wk.y) * TC)
			var m := _mask(wk)
			var items := _cell(wk)
			var lst: Array = []
			for q in items.size():
				if m & (1 << q): continue
				var e: Array = items[q]
				var ki: int = e[0]
				var mm: MultiMesh = mms[ki]
				if n[ki] >= mm.instance_count: continue
				var sc: float = float(INFO[KINDS[ki]].sc) * (1.35 if INFO[KINDS[ki]].kg < 1 else 1.0) # (small things drawn bigger, so you can spot them)
				var b := Basis(Vector3.UP, e[2])
				if not e[4]: b = b.rotated(Vector3(1, 0, 0), .08)
				b = b.scaled(Vector3.ONE * sc)
				var p: Vector3 = e[1] + off
				bufs[ki].append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z, 1.0 if e[4] else 0.0, 0.0, 0.0, 0.0])
				lst.append([q, ki, p, e[3], wk])
				n[ki] += 1
				for sat in e[5]:
					var si: int = sat[0]
					if n[si] >= mms[si].instance_count: continue
					var sb := Basis(Vector3.UP, sat[2]).scaled(Vector3.ONE * float(INFO[KINDS[si]].sc))
					var sp: Vector3 = sat[1] + off
					bufs[si].append_array([sb.x.x, sb.y.x, sb.z.x, sp.x, sb.x.y, sb.y.y, sb.z.y, sp.y, sb.x.z, sb.y.z, sb.z.z, sp.z, 1.0 if e[4] else 0.0, 0.0, 0.0, 0.0])
					n[si] += 1
			vis[uk] = lst
	for i in KINDS.size():
		var mm: MultiMesh = mms[i]
		# (per instance: the transform, then the custom data: r = 1 for a piece floating on the swell)
		var buf: PackedFloat32Array = bufs[i]
		buf.resize(mm.instance_count * 16)
		mm.buffer = buf
		mm.visible_instance_count = n[i]

## swim or walk near a piece: your robot sucks it up into his tank, if there's room. A few at once
## (a beach strandline goes in a satisfying sweep), each flying in to him
const PICK_R := 2.4
func _pickups(P: Player) -> void:
	var r := PICK_R + float(G.S.get("magnet", 0)) * .6
	var room := G.cap() - float(G.S.carry)
	var took := 0
	for i in range(-1, 2):
		for j in range(-1, 2):
			var uk := cur + Vector2i(i, j)
			for e in vis.get(uk, []).duplicate():
				if took >= 4: break
				var p: Vector3 = e[2]
				var kind: String = KINDS[e[1]]
				var rr := r + (1.2 if INFO[kind].kg > 5 else 0.0)
				if absf(P.x - p.x) > rr or absf(P.z - p.z) > rr: continue
				if Vector3(P.x - p.x, P.y + .5 - p.y, P.z - p.z).length() > rr + .4: continue
				var kg: float = INFO[kind].kg
				if kg > G.cap():
					if heavy_t <= 0:
						heavy_t = 4.0
						heavy_seen = kind
						G.say("%s weighs %s. Your tank can only lift %s: you'll need a bigger one (Tab → Pumps & Tanks)." % [INFO[kind].n, kg_txt(kg), kg_txt(G.cap())], 5)
						G.sfx.play("click")
					continue
				if kg > room:
					if full_t <= 0:
						full_t = 3.0
						G.say("Your tank's full. Take it back to the depot to recycle it.", 3)
					continue
				_take(P, e, uk, false)
				vis[uk].erase(e)
				room -= kg
				took += 1
	if took > 0: _fill()

func _take(P: Player, e: Array, uk: Vector2i, refill := true) -> void:
	var kind: String = KINDS[e[1]]
	var wk: Vector2i = e[4]
	var info: Dictionary = INFO[kind]
	var zi := _collect(wk, int(e[0]), kind)
	G.S.carry = float(G.S.carry) + float(info.kg)
	G.S.cleanPay = float(G.S.get("cleanPay", 0.0)) + pay(kind, float(e[3]))
	G.S.cleanPcs = int(G.S.get("cleanPcs", 0)) + int(info.pcs)
	var p: Vector3 = e[2]
	G.sfx.play_at("scoop", .7, 1.15 + randf() * .3)
	for q in 8: G.fx.emit(p + Vector3(0, .2, 0), Vector3(randf_range(-1, 1), 1.2 + randf() * 1.5, randf_range(-1, 1)), .7, .14, Fx.BUBBLE if P.swim else Fx.SAND, -3 if not P.swim else 1.0, 1.0)
	# (a little stream of it flying into his tank)
	var to := Vector3(P.x, P.y + 1.1, P.z) - p
	for q in 5: G.fx.emit(p + Vector3(0, .2, 0) + to * (q / 6.0), to.normalized() * 6.0, .18, .1, Fx.FOAM if P.swim else Fx.GOLD, 0, 1)
	G.popup("%s · %s" % [info.n, kg_txt(float(info.kg))])
	if G.robot: G.robot.AN.happy = .6
	fact("kind:" + kind)
	if refill: _fill()

## a piece is gone from the world (you, or the crew): mark it, count it, and celebrate what that finishes
func _collect(wk: Vector2i, q: int, kind: String) -> int:
	var key := "%d,%d" % [wk.x, wk.y]
	G.S.cleanGot[key] = int(G.S.cleanGot.get(key, 0)) | (1 << q)
	var zi: int = cell_zone.get(wk, -1)
	if zi >= 0:
		var was := restored(zi)
		got_h[zi] += float(INFO[kind].harm)
		got_n[zi] += int(INFO[kind].pcs)
		if not was and restored(zi): _restored(zi)
	_milestones()
	return zi

## progress on a leaking wreck (clean_world.gd)
func spill_harm(zi: int) -> float: return spill_h[zi]
func spill_progress(zi: int, h: float) -> void:
	var was := restored(zi)
	got_h[zi] += h
	if not was and restored(zi): _restored(zi)
	_milestones()

## one piece for the crew: from their zones, light enough for them to lift. Returns what it paid,
## or -1 when there's nothing left they can take
var _crew_scan := {}
func crew_take(zones: Array, lift: float, share: float) -> float:
	for zi in zones:
		if left_n(zi) <= 0: continue
		var cells: PackedInt32Array = zone_cells[zi]
		if cells.is_empty(): continue
		var start: int = _crew_scan.get(zi, randi() % cells.size())
		for step in mini(cells.size(), 300):
			var ci := (start + step) % cells.size()
			var k := unpack(cells[ci])
			var m := _mask(k)
			var n: int = cell_n.get(k, 0)
			if m == (1 << n) - 1: continue
			var items := _gen(k, false)
			for q in items.size():
				if m & (1 << q): continue
				var kind: String = KINDS[items[q][0]]
				if float(INFO[kind].kg) > lift: continue
				_crew_scan[zi] = ci
				_collect(k, q, kind)
				var d := 30.0 if zi == 3 else maxf(0.0, -G.ground_at((k.x + .5) * TC, (k.y + .5) * TC))
				var paid := pay(kind, d) * share * G.coin_mult()
				G.earn(paid, "crew")
				G.S.cleanPcs = int(G.S.get("cleanPcs", 0)) + int(INFO[kind].pcs)
				if absi(wrapi_c(k.x - cur.x)) <= TR and absi(wrapi_c(k.y - cur.y)) <= TR: dirty = true
				return paid
		_crew_scan[zi] = (start + 300) % cells.size()
	return -1.0

func pay(kind: String, d: float) -> float:
	return float(INFO[kind].pay) * (1.0 + maxf(d, 0.0) / 40.0)

static func kg_txt(kg: float) -> String:
	if kg <= 1e-6: return "0 kg"
	if kg < 1: return "%d g" % maxi(1, roundi(kg * 1000))
	if kg < 100: return "%.1f kg" % kg
	if kg < 1e6: return "%s kg" % G.fmt_int(roundi(kg))
	return "%s t" % G.big(kg / 1000)

func _restored(zi: int) -> void:
	var Z: Dictionary = ZONES[zi]
	var gems := 2 + zi
	G.S.gems = int(G.S.gems) + gems
	var bonus := 20.0 * pow(3.0, zi)
	G.earn(bonus, "cleanup", "clean-zone:" + String(Z.id))
	G.main.ui.reward(3, "You restored %s!" % Z.n, "+%s%s · +%s%d · the wildlife is coming back" % [G.RD, G.money(bonus), G.GM, gems])
	fact("zone:" + String(Z.id))
	if current_zone() < 0 and world: world.finale()

func _milestones() -> void:
	var o := overall()
	var done: Array = G.S.get("cleanMile", [])
	for m in [10, 25, 50, 75]:
		if o * 100 >= m and not done.has(m):
			done.append(m)
			G.S.cleanMile = done
			G.main.ui.reward(2, "Ocean Health %d%%" % m, "The whole ocean is %d%% of the way back." % m)

## a real fact, once each, as a card on screen
func fact(id: String) -> void:
	if not FACTS.has(id): return
	var seen: Array = G.S.get("cleanFacts", [])
	if seen.has(id): return
	seen.append(id)
	G.S.cleanFacts = seen
	var f: Array = FACTS[id]
	G.main.ui.show_fact(String(f[0]), String(f[1]))

## the depot takes what you carry: paid for what's in the tank
func recycle(kg: float, carry_after: float) -> float:
	if kg <= 0: return 0.0
	var frac := kg / maxf(kg + carry_after, 1e-9)
	var pay_now := float(G.S.get("cleanPay", 0.0)) * frac
	G.S.cleanPay = float(G.S.get("cleanPay", 0.0)) - pay_now
	if carry_after <= 1e-9: G.S.cleanPay = 0.0
	G.S.cleanKg = float(G.S.get("cleanKg", 0.0)) + kg
	var paid := pay_now * G.coin_mult()
	G.earn(paid, "recycling")
	fact("recycle")
	return paid

# ---------------------------------------------------------------- the Notebook card
func current_zone() -> int:
	for zi in ZONES.size():
		if tot_h[zi] > 0 and not restored(zi): return zi
	return -1

func entries(P) -> Array:
	var out: Array = []
	var cz := current_zone()
	var shown := 0
	for zi in ZONES.size():
		if tot_h[zi] <= 0: continue
		var dn := restored(zi)
		if dn and zi < cz - 1: continue
		if shown >= 4: break
		shown += 1
		var Z: Dictionary = ZONES[zi]
		var h := health(zi)
		var sub := "%d%% clean · %s pieces left" % [floori(h * 100), G.fmt_int(left_n(zi))] if not dn else ""
		out.append({"key": "zone:" + String(Z.id), "t": "Restore " + String(Z.n), "sub": sub, "done": dn, "check": true,
			"target": target(zi, P) if not dn and zi == cz else null, "kind": "clean", "dim": zi != cz and not dn, "bar": h})
	if world: out.append_array(world.leads(P))
	if heavy_seen != "" and INFO[heavy_seen].kg > G.cap():
		out.append({"key": "lead:heavy", "t": "%s is too heavy (%s)" % [INFO[heavy_seen].n, kg_txt(INFO[heavy_seen].kg)], "sub": "A bigger tank can lift it", "done": false, "check": false, "target": null, "kind": "lead"})
	return out

func card(P) -> Dictionary:
	var es := entries(P)
	var up := ""
	var pb: Dictionary = G.S.get("pinBuy", {})
	if not pb.is_empty():
		var have: float = float(G.S.gems) if pb.gems else float(G.S.coins)
		var need: float = float(pb.c)
		up = "Saving for: %s · %d%%" % [pb.n, floori(minf(have / maxf(need, 1e-9), 1) * 100)]
	return {"head": "Ocean Health %d%%" % floori(overall() * 100), "entries": es, "up": up, "pin": Notebook.pin_key(P, es)}

## the nearest piece still lying in this zone: among what's shown around you, or else the
## nearest cell of the zone with anything left in it
func target(zi: int, P) -> Variant:
	var best = null
	var bd := 1e18
	for uk in vis:
		for e in vis[uk]:
			if cell_zone.get(e[4], -1) != zi: continue
			if INFO[KINDS[e[1]]].kg > G.cap(): continue
			var p: Vector3 = e[2]
			var d := Vector2(p.x - P.x, p.z - P.z).length_squared()
			if d < bd:
				bd = d
				best = p
	if best != null: return [best + Vector3(0, 1.2, 0), "Trash"]
	for pk in zone_cells[zi]:
		var k := unpack(pk)
		var m := _mask(k)
		var n: int = cell_n.get(k, 0)
		if m == (1 << n) - 1: continue
		var x: float = G.wrap_c((k.x + .5) * TC - P.x) + P.x
		var z: float = G.wrap_c((k.y + .5) * TC - P.z) + P.z
		var d := Vector2(x - P.x, z - P.z).length_squared()
		if d < bd:
			bd = d
			best = Vector3(x, G.ground_at(x, z) + 2, z)
	if best != null: return [best, ZONES[zi].n.capitalize()]
	return null

## the screen marker to the nearest piece you can take (ui.gd shows it when nothing else is marked):
## only while there's room in the tank, and not when there's one right at your feet
func near_marker(P) -> Variant:
	if float(G.S.carry) >= G.cap() * .98: return null
	var room := G.cap() - float(G.S.carry)
	var best = null
	var bd := 1e18
	for uk in vis:
		for e in vis[uk]:
			var kg: float = INFO[KINDS[e[1]]].kg
			if kg > room: continue
			var p: Vector3 = e[2]
			var d := Vector3(p.x - P.x, (p.y - P.y) * .5, p.z - P.z).length_squared()
			if d < bd:
				bd = d
				best = p
	if best == null:
		var t = target(maxi(current_zone(), 0), P)
		return t
	if bd < 16.0: return null
	return [best + Vector3(0, 1.0, 0), "Trash"]

# ---------------------------------------------------------------- (for the test scripts)
func debug_nearest(P) -> Vector3:
	var t = target(maxi(current_zone(), 0), P)
	return t[0] if t != null else Vector3(P.x, P.y, P.z)
func debug_patch() -> Vector3:
	return Vector3(patch_c.x, 0, patch_c.y)
func debug_clean_all() -> void:
	for zi in ZONES.size():
		for pk in zone_cells[zi]:
			var k := unpack(pk)
			G.S.cleanGot["%d,%d" % [k.x, k.y]] = (1 << int(cell_n[k])) - 1
	var sp := {}
	for w in CleanWorld.WRECKS: sp[w.id] = w.kg
	G.S.cleanSpill = sp
	recount()
	if world: world.finale()
func debug_clean_zone(zi: int) -> void:
	for pk in zone_cells[zi]:
		var k := unpack(pk)
		G.S.cleanGot["%d,%d" % [k.x, k.y]] = (1 << int(cell_n[k])) - 1
	recount()

const TRASH_SHADER := """shader_type spatial;
render_mode cull_disabled;
global uniform float sick;
varying float seed;
void vertex() {
	vec3 ip = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(ip.xz, vec2(12.9898, 78.233))) * 43758.5453) * 40.0;
	if (INSTANCE_CUSTOM.r > 0.5) { // floating: bob and roll on the swell
		float t = TIME * 1.1 + seed;
		VERTEX.y += sin(t) * 0.05;
		VERTEX.x += sin(t * 0.7) * 0.02 * VERTEX.y;
	}
}
void fragment() {
	// grubby: faded and slimed with algae, more the longer it's been in there
	vec3 c = COLOR.rgb;
	float g = dot(c, vec3(0.33));
	c = mix(c, vec3(g) * vec3(0.8, 0.85, 0.6), 0.25);
	ALBEDO = c;
	ROUGHNESS = 0.6;
	// a faint glow so it can be spotted in the dark of the deep, and a glint now and then (the sun
	// catching plastic), so it catches your eye from across the beach
	float glint = pow(max(0.0, sin(TIME * 1.3 + seed * 1.7)), 80.0);
	EMISSION = c * 0.12 + vec3(1.0, 0.97, 0.85) * glint * 2.5;
}
void light() {
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
}
"""
