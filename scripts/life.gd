class_name Life
extends Node3D
## Sea life: reef fish, angelfish, pufferfish, sharks, mantas, squid, octopus, jellyfish, shrimp, crabs
## and lanternfish. Each kind wiggles in its own way on the GPU, and each has a temperament: fish scatter when
## you swim at them and come back to look you over if you hold still; puffers puff up, squid ink and jet off,
## shrimp flick backwards, sharks circle at a distance, mantas don't care. Octopuses are the most curious of
## all: they crawl over and reach out a tentacle to touch you (their arms are posed by a shader: crawling,
## trailing as they jet away, or reaching). Crabs scurry in bursts, dig into the sand when you get close, and
## now and then break into a little dance.

# per kind: depth range, size, speed, how it moves; colours to pick from (if any)
const SPECIES := {
	"reef": {"dep": [1, 1400], "sz": [.5, 1.1], "sp": [1.6, 3.2], "mode": "swim", "cols": [[1, .55, .2], [1, .85, .2], [.3, .75, 1], [1, .4, .6], [.4, 1, .7], [.95, .95, .95], [.6, .6, .75]]},
	"angel": {"dep": [2, 350], "sz": [.5, .9], "sp": [1, 2], "mode": "swim"},
	"puffer": {"dep": [2, 250], "sz": [.6, 1.1], "sp": [.6, 1.1], "mode": "swim", "puff": true},
	"shark": {"dep": [15, 3500], "sz": [1.1, 1.7], "sp": [3, 4.5], "mode": "swim", "col": 1.6},
	"manta": {"dep": [12, 800], "sz": [.9, 1.5], "sp": [1.8, 2.6], "mode": "swim", "col": 1.5},
	"squid": {"dep": [30, 2200], "sz": [.6, 1.2], "sp": [1.5, 2.5], "mode": "squid"},
	"octo": {"dep": [3, 900], "sz": [.6, 1.3], "sp": [.25, .5], "mode": "floor"},
	"jelly": {"dep": [8, 5500], "sz": [.5, 1.2], "sp": [.2, .45], "mode": "jelly", "basic": true, "opacity": .7, "cols": [[1, .55, .85], [.45, .85, 1], [.75, .55, 1], [1, .8, .4]]},
	"shrimp": {"dep": [2, 2800], "sz": [.25, .45], "sp": [1, 2.4], "mode": "shrimp"},
	"crab": {"dep": [-3, 300], "sz": [.5, .95], "sp": [.6, 1.2], "mode": "crab"},
	"lantern": {"dep": [1300, 11000], "sz": [.4, .8], "sp": [1.2, 2.4], "mode": "swim", "basic": true, "cols": [[.3, 1, .95], [.6, .5, 1], [.3, .7, 1]]},
}
var kinds: Array = []
var crits: Array = []
var cx := 6.0
var cz := 0.0
var cy := 0.0
var p_swim := false # the robot is in the water (fish keep near his depth, and get spooked by him)
var p_face := 0.0
var fish_cd := 8.0
# how you're moving, so creatures can read you: a smoothed speed and how long you've been holding still
var p_speed := 0.0
var p_vel := Vector3.ZERO
var still_t := 0.0
var near_angler := 900.0
var _prev := Vector3.INF
var poke_cd := 0.0
## how curious each kind is (the chance any one of them comes over to look at you when you hold still)
const CURIOUS := {"reef": .75, "angel": .65, "puffer": .5, "lantern": .6, "shrimp": .35, "squid": .25}

## the nearest swimming creature within r metres of p (for the robot to wave at), or null
func nearest_fish(p: Vector3, r: float):
	var best = null
	var bd := r * r
	for sp in kinds:
		if sp.mode != "swim": continue
		for c in sp.list:
			if c.dead: continue
			var d: float = pow(c.x - p.x, 2) + pow(c.y - p.y, 2) + pow(c.z - p.z, 2)
			if d < bd:
				bd = d
				best = Vector3(c.x, c.y, c.z)
	return best
## more of the common kinds than the export had: the deep was feeling empty
const MORE := {"reef": 2.0, "jelly": 2.0, "lantern": 2.5, "shrimp": 1.5, "angel": 1.5, "squid": 1.6, "manta": 1.5}

func _ready() -> void:
	G.life = self
	var M: Models = G.models
	for s in M.D.species:
		var def: Dictionary = SPECIES[s.k].duplicate()
		var m: Dictionary = M.D.mats[int(s.mt)]
		var code: String = String(m.prog).substr(5)
		code = code.replace("transformed", "VERTEX").replace("position", "P0").replace("aPh", "INSTANCE_CUSTOM.x").replace("uTime", "TIME")
		code = code.replace("aw", "UV2.x")
		var basic: bool = def.get("basic", false)
		var op: float = def.get("opacity", 1.0)
		var rm := "cull_disabled"
		if basic: rm += ", unshaded"
		if op < 1: rm += ", blend_add, depth_draw_never, shadows_disabled"
		var sh := Shader.new()
		if s.k == "octo" or s.k == "crab":
			sh.code = OCTO_SHADER if s.k == "octo" else CRAB_SHADER
			var om := ShaderMaterial.new()
			om.shader = sh
			_add_kind(def, s, _fish_mesh("octo_rig" if s.k == "octo" else "crab", s.k == "octo"), om)
			continue
		# (tints are display colours: made linear for the Forward+ renderer; cel-shaded like everything else;
		# the see-through glowing ones are dimmer, since they add up where they overlap)
		var lit := "" if basic else "void light() {\n\tfloat lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);\n\tDIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;\n}\n"
		sh.code = "shader_type spatial;\nrender_mode %s;\nvarying vec3 tint;\nvoid vertex() {\n\tvec3 P0 = VERTEX;\n\ttint = INSTANCE_CUSTOM.yzw;\n\t%s\n}\nvoid fragment() {\n\tvec3 t = pow(max(tint, vec3(0.0)), vec3(2.2));\n\tALBEDO = COLOR.rgb * t%s;\n\tROUGHNESS = 1.0;\n\tSPECULAR = 0.2;\n\tMETALLIC = 0.0;\n}\n%s" % [rm, code, " * %.3f" % (op * .45) if op < 1 else "", lit]
		var mat := ShaderMaterial.new()
		mat.shader = sh
		var remodel := _fish_mesh(s.k)
		if not remodel:
			remodel = M.mesh(int(s.g), M.is_flat(int(s.mt)))
			if s.k == "shark": remodel = _attach_shark_tail(remodel)
		_add_kind(def, s, remodel, mat)
	_add_extra()
	angler_light = OmniLight3D.new() # the nearest anglerfish's lure lights up the dark around it
	angler_light.light_color = Color(.75, 1, .55)
	angler_light.omni_range = 5.0
	angler_light.light_energy = 0.0
	add_child(angler_light)

var angler_light: OmniLight3D

func _add_kind(def: Dictionary, s: Dictionary, mesh: Mesh, mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var n := int(int(s.n) * float(MORE.get(s.k, 1.0)))
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.extra_cull_margin = 16384
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if s.cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	def.k = s.k
	def.mm = mm
	def.list = []
	kinds.append(def)
	for i in n:
		var c := {"sp": def, "i": i, "dead": true, "t": 0.0, "x": 0.0, "y": 0.0, "z": 0.0, "h": 0.0, "v": 0.0, "turn": 0.0, "flop": -1.0, "s": 1.0, "ph": 0.0, "pause": 0.0, "tint": [1, 1, 1],
			"st": "", "st_t": 0.0, "cur": randf() < float(CURIOUS.get(s.k, 0.0)), "orb": randf() * TAU, "fx": [0.0, 0.0, 0.0]}
		def.list.append(c)
		crits.append(c)

## the deep sea's own kinds (tools/blender/build_giants.py): dep = the floor depths they're found over,
## zy = the depths they keep to in the water (so anglerfish stay down in the dark), col = their solid radius
const EXTRA := [
	{"k": "squid_giant", "n": 4, "dep": [400, 4000], "zy": [300, 1100], "sz": [.8, 1.05], "sp": [1.0, 1.8], "mode": "squid", "col": .9, "colz": 1.6, "glow": 0.0, "wig": "tentacle"},
	{"k": "squid_colossal", "n": 3, "dep": [1200, 5000], "zy": [1000, 2200], "sz": [.9, 1.15], "sp": [.8, 1.4], "mode": "squid", "col": 1.4, "colz": 1.5, "glow": 3.0, "wig": "tentacle"},
	{"k": "hatchet", "n": 40, "dep": [250, 8000], "zy": [200, 1000], "sz": [.3, .45], "sp": [1.0, 2.0], "mode": "swim", "col": .12, "glow": 2.0, "wig": "swim"},
	# (anglers are rare, and far bigger than real ones, which are a hand's length: for the wow of it)
	{"k": "angler", "n": 4, "dep": [1000, 8000], "zy": [900, 4000], "sz": [2.5, 4.25], "sp": [.5, .9], "mode": "swim", "col": 1.75, "glow": 4.0, "wig": "swim"},
	{"k": "gulper", "n": 10, "dep": [1000, 8000], "zy": [900, 3000], "sz": [.9, 1.4], "sp": [.6, 1.2], "mode": "swim", "col": .25, "glow": 3.0, "wig": "eel"},
	{"k": "vampire", "n": 12, "dep": [600, 6000], "zy": [600, 1200], "sz": [.45, .65], "sp": [.4, .8], "mode": "jelly", "col": .22, "glow": 2.5, "wig": "cloak"},
	{"k": "dumbo", "n": 12, "dep": [3000, 9000], "zy": [2800, 7500], "sz": [.45, .7], "sp": [.3, .6], "mode": "jelly", "col": .3, "glow": 0.0, "wig": "ears"},
	{"k": "seapig", "n": 24, "dep": [3500, 7500], "sz": [.45, .65], "sp": [.12, .25], "mode": "crawl", "col": .2, "glow": 0.0, "wig": "legs"},
	{"k": "tripod", "n": 18, "dep": [2000, 6500], "sz": [.7, 1.0], "sp": [.8, 1.4], "mode": "perch", "col": .15, "glow": 0.0, "wig": ""},
	{"k": "snail", "n": 20, "dep": [6000, 9000], "sz": [.45, .75], "sp": [.4, .9], "mode": "shrimp", "col": .2, "glow": 0.0, "wig": "swim"},
	# bigger fish, so there's always something sizeable at every depth of open water (build_giants.py)
	{"k": "tuna", "n": 24, "dep": [40, 11000], "zy": [0, 700], "sz": [1.8, 2.8], "sp": [4.0, 6.5], "mode": "swim", "col": .35, "glow": 0.0, "wig": "swim"},
	{"k": "sunfish", "n": 6, "dep": [80, 11000], "zy": [0, 600], "sz": [2.2, 3.4], "sp": [.5, 1.0], "mode": "swim", "col": .9, "glow": 0.0, "wig": "swim"},
	{"k": "grouper", "n": 10, "dep": [6, 450], "sz": [1.6, 2.6], "sp": [.5, 1.1], "mode": "swim", "col": .5, "glow": 0.0, "wig": "swim"},
	{"k": "oarfish", "n": 6, "dep": [400, 11000], "zy": [150, 1100], "sz": [5.0, 8.0], "sp": [.4, .8], "mode": "swim", "col": .2, "glow": 1.5, "wig": "eel"},
	{"k": "sixgill", "n": 10, "dep": [500, 9000], "zy": [450, 2800], "sz": [3.0, 4.5], "sp": [1.2, 2.0], "mode": "swim", "col": .5, "glow": 1.2, "wig": "swim"},
	{"k": "rattail", "n": 30, "dep": [1500, 11000], "zy": [1300, 8000], "sz": [.9, 1.5], "sp": [.6, 1.2], "mode": "swim", "col": .15, "glow": 1.5, "wig": "eel"},
	{"k": "siphon", "n": 8, "dep": [700, 11000], "zy": [600, 3500], "sz": [10.0, 20.0], "sp": [.15, .3], "mode": "swim", "col": 0.0, "glow": 3.0, "wig": "eel"},
]
const WIG := {
	"swim": "VERTEX.x += sin(TIME * 6.0 + INSTANCE_CUSTOM.x + P0.z * 4.0) * UV2.x * 0.07;",
	"eel": "VERTEX.x += sin(TIME * 4.0 + INSTANCE_CUSTOM.x + P0.z * 6.0) * UV2.x * 0.14;",
	"tentacle": "VERTEX.x += sin(TIME * 1.6 + INSTANCE_CUSTOM.x + P0.z * 0.5) * UV2.x * 0.6; VERTEX.y += cos(TIME * 1.3 + INSTANCE_CUSTOM.x + P0.z * 0.45) * UV2.x * 0.4;",
	"cloak": "VERTEX.xy *= 1.0 + sin(TIME * 2.0 + INSTANCE_CUSTOM.x) * UV2.x * 0.3;",
	"ears": "VERTEX.y += sin(TIME * 3.0 + INSTANCE_CUSTOM.x) * UV2.x * 0.12;",
	"legs": "VERTEX.z += sin(TIME * 4.0 + INSTANCE_CUSTOM.x + P0.z * 20.0) * UV2.x * 0.04;",
	"": "",
}
## solid radius for the export's kinds
const COLR := {"reef": .18, "angel": .2, "puffer": .25, "shark": .45, "manta": .7, "squid": .25, "octo": .5, "jelly": .3, "shrimp": .08, "crab": .3, "lantern": .15}

func _add_extra() -> void:
	for e in EXTRA:
		var def: Dictionary = e.duplicate()
		var sh := Shader.new()
		var lit := "void light() {\n\tfloat lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);\n\tDIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;\n}\n"
		sh.code = "shader_type spatial;\nrender_mode cull_disabled;\nvarying float gl;\nvoid vertex() {\n\tvec3 P0 = VERTEX;\n\tgl = 1.0 - UV2.y;\n\t%s\n}\nvoid fragment() {\n\tALBEDO = COLOR.rgb;\n\tROUGHNESS = 1.0;\n\tSPECULAR = 0.2;\n\tEMISSION = COLOR.rgb * gl * %.2f * (0.8 + 0.2 * sin(TIME * 2.0));\n}\n%s" % [WIG[e.wig], float(e.glow), lit]
		var mat := ShaderMaterial.new()
		mat.shader = sh
		var model: String = e.k if String(e.k).begins_with("squid_") else "fish_" + e.k
		_add_kind(def, {"k": e.k, "n": e.n, "cast": String(e.k).begins_with("squid_")}, _fish_mesh(model, true), mat)

## a kind's Blender model (tools/blender/build_sea.py), if there is one: vertex colours (stored linear, made
## display colours here, as the exported meshes are) and the wiggle weight in UV2, for the swimming shaders
static func _fish_mesh(k: String, whole_name := false) -> ArrayMesh:
	var nm := k if whole_name else "fish_" + k
	if not ResourceLoader.exists("res://models/%s.glb" % nm): return null
	var a := Assets.mesh(nm, false).surface_get_arrays(0)
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in c.size(): c[i] = c[i].linear_to_srgb()
	a[Mesh.ARRAY_COLOR] = c
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

## the shark's tail fins were modelled 0.75 m behind the end of its body, so they floated loose:
## slide them forward onto the body
static func _attach_shark_tail(m: ArrayMesh) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		if v[i].z < -1.2: v[i].z += .75
	a[Mesh.ARRAY_VERTEX] = v
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

func spawn(c: Dictionary, near: bool) -> void:
	var sp: Dictionary = c.sp
	var colr: float = sp.get("col", 0.0)
	for tries in 40:
		var a := randf() * TAU
		# when you're swimming, fish turn up closer and around your depth, so the deep isn't empty
		var rr := (45.0 if near else 4.0) + randf() * 170
		if p_swim: rr = (22.0 if near else 4.0) + randf() * 170
		if sp.k == "angler": rr = (70.0 if near else 30.0) + randf() * 330 # (their lures show from far off: they can be)
		var x := cx + cos(a) * rr
		var z := cz + sin(a) * rr
		var bot := G.ground_at(x, z)
		var d := -bot
		if d < sp.dep[0] or d > sp.dep[1]: continue
		if G.clean and randf() > G.clean.life_at(x, z): continue # (Clean the Earth: fewer fish where it's filthy)
		var w := G.water_at(x, z)
		var top: float = w[0] - .4 if w.size() else -1e9
		if sp.mode in ["crab", "crawl", "perch"]:
			if G.slope_at(x, z) > .8: continue
		elif top - bot < (colr if colr else .7): continue
		var y: float
		match sp.mode:
			"floor", "crab", "crawl", "perch": y = bot
			"shrimp": y = bot + .25 + randf() * 1.2
			"jelly": y = lerpf(bot + 1.5, top - .6, randf())
			_: y = lerpf(bot + .4 + colr * .4, top, randf())
		if p_swim and sp.mode in ["swim", "squid", "jelly"]: y = clampf(cy + randf_range(-18, 18), bot + .4 + colr * .4, maxf(bot + .4, top))
		y = minf(y, maxf(bot, top))
		if sp.has("zy"):
			y = clampf(y, -float(sp.zy[1]), -float(sp.zy[0]))
			if y < bot + .4 or y > top: continue
		c.dead = false; c.x = x; c.y = y; c.z = z; c.h = randf() * TAU
		c.v = lerpf(sp.sp[0], sp.sp[1], randf()); c.turn = 0.0; c.flop = -1.0
		c.s = lerpf(sp.sz[0], sp.sz[1], randf()) * (1.6 if sp.k == "reef" and d > 300 else 1.0)
		c.ph = randf() * 9; c.pause = 0.0
		c.st = ""; c.st_t = 0.0; c.fx = [0.0, 0.0, 0.0]
		c.tint = sp.cols[randi() % sp.cols.size()] if sp.has("cols") else [1, 1, 1]
		return
	c.dead = true
	c.t = 2.0 + randf() * 4 # retry later, spread out so failed spawns don't pile onto one frame
	c.erase("row")

func respawn_all() -> void:
	for c in crits: spawn(c, false)

var frame := 0
var spawn_budget := 0
func update(dt0: float) -> void:
	var t := G.time
	frame += 1
	spawn_budget = 6 if p_swim else 4
	fish_cd -= dt0
	var t_budget := Time.get_ticks_usec()
	near_angler = 900.0
	var pp := Vector3(cx, cy, cz)
	if _prev != Vector3.INF and dt0 > 0:
		var v := (pp - _prev) / dt0
		if v.length() > 60: v = Vector3.ZERO # (a teleport)
		p_vel = p_vel.lerp(v, 1 - exp(-6 * dt0))
	_prev = pp
	p_speed = p_vel.length()
	still_t = still_t + dt0 if p_swim and p_speed < .5 else 0.0
	poke_cd -= dt0
	for sp in kinds:
		var buf := PackedFloat32Array()
		var colr: float = sp.get("col", 0.0)
		for c in sp.list:
			if c.dead and not c.has("row") and c.t <= 0 and spawn_budget <= 0:
				buf.append_array([0, 0, 0, 0, 0, 0, 0, -9999, 0, 0, 0, 0, 0, 1, 1, 1])
				continue
			# creatures far from you move in bigger, less frequent steps (they're small on screen)
			var d2: float = pow(c.x - cx, 2) + pow(c.z - cz, 2)
			var dt := dt0
			# (step thinning: within 30 m every frame, then every 2nd, 4th, 6th frame further out;
			# and if this frame's budget is spent, everyone not right beside you waits a frame)
			if not c.dead and c.has("row") and d2 > 30 * 30:
				var every := 2 if d2 < 60 * 60 else (4 if d2 < 110 * 110 else 6)
				if (c.i + frame) % every != 0 or Time.get_ticks_usec() - t_budget > 2500:
					buf.append_array(c.row)
					continue
				dt = dt0 * every
			if c.dead or d2 > (460 * 460 if sp.k == "angler" else (250 * 250 if p_swim else 230 * 230)) or (p_swim and not c.dead and absf(c.y - cy) > 120 and c.has("row")):
				if c.dead and c.t > 0: c.t -= dt
				elif spawn_budget > 0:
					spawn_budget -= 1 # only a few new creatures per frame, so respawns never stack up into a hitch
					spawn(c, true)
				else:
					c.dead = true
					c.erase("row")
			if c.dead:
				buf.append_array([0, 0, 0, 0, 0, 0, 0, -9999, 0, 0, 0, 0, 0, 1, 1, 1])
				continue
			var gy := G.ground_at(c.x, c.z)
			var w := G.water_at(c.x, c.z)
			var wl: float = w[0] if w.size() else -1e9
			var sc: float = c.s
			var rot := Vector3.ZERO
			if sp.mode == "crab":
				var r := _crab(c, sp, dt, t)
				rot = r[0]
				sc *= r[1]
			elif sp.mode == "crawl" or sp.mode == "perch":
				if w.is_empty() or wl - gy < .3:
					c.dead = true; c.t = 3.0; c.erase("row")
					buf.append_array([0, 0, 0, 0, 0, 0, 0, -9999, 0, 0, 0, 0, 0, 1, 1, 1])
					continue
				rot = _floor_walker(c, sp, dt, t)
			elif sp.mode == "floor":
				if w.is_empty() or wl - gy < .3:
					c.dead = true; c.t = 3.0; c.erase("row")
					buf.append_array([0, 0, 0, 0, 0, 0, 0, -9999, 0, 0, 0, 0, 0, 1, 1, 1])
					continue
				rot = _octo(c, sp, dt, t, gy, wl)
			else:
				if c.flop < 0 and (w.is_empty() or wl - gy < .25): c.flop = 7.0
				if c.flop >= 0:
					c.flop -= dt
					c.y = gy + .15 + absf(sin(t * 9 + c.ph)) * .35
					if c.flop <= 0:
						c.dead = true; c.t = 4.0; c.erase("row")
						buf.append_array([0, 0, 0, 0, 0, 0, 0, -9999, 0, 0, 0, 0, 0, 1, 1, 1])
						continue
					rot = Vector3(0, c.h, PI / 2 + sin(t * 14 + c.ph) * .6)
				else:
					var r := _swim(c, sp, dt, t, gy, wl, colr)
					rot = r[0]
					sc *= r[1]
			var b := Basis.from_euler(rot, EULER_ORDER_XYZ).scaled(Vector3.ONE * sc)
			var cd: Array = c.fx if sp.mode == "crab" or sp.mode == "floor" else c.tint
			var row := PackedFloat32Array([b.x.x, b.y.x, b.z.x, c.x, b.x.y, b.y.y, b.z.y, c.y, b.x.z, b.y.z, b.z.z, c.z, c.ph, cd[0], cd[1], cd[2]])
			c.row = row
			buf.append_array(row)
			if d2 < 196 and absf(c.y - cy) < 12:
				var cr: float = float(sp.get("col", COLR.get(sp.k, .2))) * sc
				var cp := Vector3(c.x, c.y, c.z)
				if sp.has("colz"): cp += Vector3(sin(c.h), 0, cos(c.h)) * float(sp.colz) * sc
				if sp.mode in ["crab", "floor", "crawl", "perch"]: G.add_mob({"x": cp.x, "z": cp.z, "r": cr, "y0": c.y - .1, "top": c.y + cr * 1.2})
				else: G.add_mob({"x": cp.x, "z": cp.z, "r": cr, "y0": cp.y - cr, "top": cp.y + cr})
			if sp.k == "angler" and d2 < near_angler:
				near_angler = d2
				angler_light.position = Vector3(c.x, c.y, c.z) + Vector3(sin(c.h) * .66, .42, cos(c.h) * .66) * sc
		sp.mm.buffer = buf
	angler_light.light_energy = G.damp(angler_light.light_energy, 2.2 if near_angler < 2500 else 0.0, 3, dt0)
	angler_light.omni_range = 12.0
	# the lures, every frame (far fish only move every few frames, but their lights shouldn't blink)
	for sp in kinds:
		if sp.k != "angler": continue
		for c in sp.list:
			if c.dead: continue
			var lp := Vector3(c.x, c.y, c.z) + Vector3(sin(c.h) * .66, .42, cos(c.h) * .66) * float(c.s)
			_lure(c, lp, Vector3(cx, cy, cz).distance_to(lp))
	for k in lures:
		if int(lures[k].get("seen", -99)) != frame: (lures[k].node as Node3D).visible = false # (that angler's gone)

## an angler's lure, seen from far off: a soft green-white glow that keeps its size on screen and shines
## through the murk (the fog doesn't touch it), pulsing slowly; it fades out beyond 450 m
var lures := {}
var _lure_tex: GradientTexture2D
func _lure(c: Dictionary, p: Vector3, dist: float) -> void:
	var id := int(c.i)
	if not lures.has(id):
		if _lure_tex == null:
			_lure_tex = GradientTexture2D.new()
			_lure_tex.fill = GradientTexture2D.FILL_RADIAL
			_lure_tex.fill_from = Vector2(.5, .5)
			_lure_tex.fill_to = Vector2(1, .5)
			var gr := Gradient.new()
			gr.set_color(0, Color(1, 1, 1, 1))
			gr.set_color(1, Color(1, 1, 1, 0))
			gr.add_point(.18, Color(1, 1, 1, .9))
			gr.add_point(.45, Color(1, 1, 1, .25))
			_lure_tex.gradient = gr
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true # (a billboard drops its node's scale otherwise)
		m.disable_fog = true
		m.albedo_texture = _lure_tex
		m.albedo_color = Color(.75, 1, .55)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		lures[id] = {"node": mi, "mat": m}
	var L: Dictionary = lures[id]
	L.seen = frame
	var mi2: MeshInstance3D = L.node
	mi2.visible = true
	mi2.position = p
	var pulse := .85 + .15 * sin(G.time * 1.6 + float(c.ph))
	var fade := 1.0 - G.smooth((dist - 380.0) / 80.0)
	mi2.scale = Vector3.ONE * maxf(1.4, dist * .045) # (grows with distance, so it stays a bright point on screen however far)
	(L.mat as StandardMaterial3D).albedo_color = Color(.75, 1, .55, pulse * fade)

# ---------------------------------------------------------------- temperaments
## a swimmer's turn: wander, or flee from you, or come and look you over, or circle (sharks); returns
## [rotation, size multiplier]
func _swim(c: Dictionary, sp: Dictionary, dt: float, t: float, gy: float, wl: float, colr: float) -> Array:
	var k: String = sp.k
	var v: float = c.v
	var mult := 1.0
	var to := Vector3(cx - c.x, cy + .9 - c.y, cz - c.z) # toward your chest
	var ed := to.length()
	var jelly: bool = sp.mode == "jelly"
	var steer = null
	var ty = null
	c.st_t -= dt
	if p_swim and not jelly:
		var closing := p_vel.dot(-to / maxf(ed, .01))
		var threat: bool = (ed < 6.5 and p_speed > 2.2) or (ed < 11 and closing > 2.5) or (ed < 1.5 and c.st != "curious")
		if k == "shark" or k == "manta": threat = false
		if threat and c.st != "flee" and c.st != "flick":
			c.st = "flee"
			c.st_t = 1.4 + randf() * .8
			match k:
				"squid":
					_ink(Vector3(c.x, c.y, c.z), c.s)
					c.st_t = 1.3
				"puffer": c.fx[0] = 1.0
				"shrimp":
					c.st = "flick"
					c.st_t = .45
		elif (c.st == "flee" or c.st == "flick") and c.st_t <= 0:
			c.st = ""
		elif c.st == "" or c.st == "curious" or c.st == "circle":
			if k == "shark" and ed < 26 and still_t > 1.0: c.st = "circle"
			elif c.cur and still_t > 1.2 and ed < 16: c.st = "curious"
			elif c.st != "" and (still_t <= 0 or ed > 22): c.st = ""
	elif c.st != "":
		c.st = ""
	match c.st:
		"flee":
			steer = atan2(-to.x, -to.z)
			v *= 3.2
			ty = c.y - signf(to.y) * 1.5
		"flick": # shrimp shoot backwards with a flick of the tail
			v = -6.0
		"curious":
			c.orb += dt * .25 * (1 if c.i % 2 else -1)
			if c.fx[1] > 0: c.fx[1] -= dt
			elif randf() < dt * .12: c.fx[1] = .9 # dart in for a closer look, then back out
			var rad := .8 if c.fx[1] > 0 else 2.3 + float(c.i % 3) * .55
			var tp := Vector3(cx + sin(c.orb) * rad, cy + .9 + sin(t * .5 + c.ph) * .45, cz + cos(c.orb) * rad)
			var d := tp - Vector3(c.x, c.y, c.z)
			var dl := d.length()
			if dl > .7:
				steer = atan2(d.x, d.z)
				v = clampf(dl * .9, .35, c.v * 1.3)
			else: # hover there, facing you, fins going
				steer = atan2(to.x, to.z)
				v = .15
			ty = tp.y
		"circle": # a shark keeps you company, at a respectful distance
			var side := 1.0 if c.i % 2 else -1.0
			steer = atan2(to.x, to.z) + PI / 2 * side - (ed - 9.0) * .06 * side
			v *= .6
			ty = cy + .5
	if k == "puffer":
		if c.fx[0] > 0:
			c.fx[0] = maxf(0.0, c.fx[0] - dt / 5.0)
			v *= .35 # puffed up, they can barely swim
		mult *= 1 + .75 * smoothstep(0.0, .25, c.fx[0])
	if jelly and p_swim and ed < 1.8: # a jelly bumps off you
		c.x -= to.x / ed * dt * 1.2
		c.z -= to.z / ed * dt * 1.2
	if steer != null:
		c.h = G.ang_lerp(c.h, steer, 1 - exp(-(7.0 if c.st == "flee" else 3.0) * dt))
		c.turn = 0.0
	else:
		var shark: bool = k == "shark"
		c.turn = G.damp(c.turn, sin(t * (.15 if shark else .4) + c.ph) * (.35 if shark else .9), 1, dt)
		c.h += c.turn * dt
	if k == "squid": v *= .25 + pow(maxf(0, sin(t * 1.6 + c.ph)), 3) * 2.6
	var nx: float = c.x + sin(c.h) * v * dt * 1.6
	var nz: float = c.z + cos(c.h) * v * dt * 1.6
	var nw := G.water_at(nx, nz)
	if nw.is_empty() or nw[0] - G.ground_at(nx, nz) < (colr if colr else .6):
		if steer == null: c.h += PI * .8
	else:
		c.x = nx; c.z = nz
	var top := wl - .35 - colr * .3
	var bot := gy + .3 + colr * .4
	if ty != null: c.y = G.damp(c.y, ty, 1.5, dt)
	elif sp.mode == "shrimp": c.y = G.damp(c.y, minf(top, gy + .3 + (.5 + .5 * sin(t * .5 + c.ph)) * 1.2), 2, dt)
	elif jelly: c.y += (maxf(0, sin(t * 2.4 + c.ph)) * .5 - .18) * dt
	else: c.y += sin(t * .7 + c.ph) * dt * .6
	c.y = clampf(c.y, bot, maxf(bot, top))
	if sp.has("zy"): c.y = clampf(c.y, maxf(bot, -float(sp.zy[1])), maxf(bot, minf(top, -float(sp.zy[0]))))
	# he spots a fish: now and then he puts a little <>< on his face
	if p_swim and ed < 7 and fish_cd <= 0 and sp.mode == "swim" and Vector2(to.x, to.z).normalized().dot(-Vector2(sin(p_face), cos(p_face))) > .5:
		fish_cd = 25.0 + randf() * 20
		if randf() < .3 or c.st == "curious": G.robot.AN.fish = 3.0
	var pitch := 0.0 if jelly else sin(t * .7 + c.ph) * .12
	return [Vector3(pitch, t * .2 + c.ph if jelly else c.h, 0), mult]

## an octopus's turn: crawl about, come over to you, reach out and touch you, or ink and jet away.
## c.fx = [swimming 0..1, reaching 0..1, mood: -1 alarmed .. 1 curious] for the octopus shader
func _octo(c: Dictionary, sp: Dictionary, dt: float, t: float, gy: float, wl: float) -> Vector3:
	var to := Vector3(cx - c.x, 0, cz - c.z)
	var hd := to.length()
	var dy: float = cy - c.y
	c.st_t -= dt
	var swim_g := 0.0
	var reach_g := 0.0
	var mood_g := 0.0
	var v: float = c.v
	var lift := 0.0
	var near := p_swim and hd < 14 and absf(dy) < 6
	if p_swim and c.st != "flee" and ((hd < 4 and p_speed > 3.2) or (hd < .9 and p_speed > 1.5)):
		c.st = "flee"
		c.st_t = 2.6
		c.h = atan2(-to.x, -to.z)
		_ink(Vector3(c.x, c.y + .4, c.z), c.s * 1.4)
	match c.st:
		"flee": # ink, then jet off arms-first behind
			swim_g = 1.0; mood_g = -1.0; v = 3.6; lift = 1.6
			if c.st_t <= 0:
				c.st = "rest"; c.st_t = 8.0
		"reach": # stop, face you, and reach out a tentacle to touch
			c.h = G.ang_lerp(c.h, atan2(to.x, to.z), 1 - exp(-4 * dt))
			reach_g = 1.0; mood_g = 1.0; v = 0.0
			if c.fx[1] > .85 and poke_cd <= 0:
				poke_cd = 45.0
				G.robot.AN.fish = 3.0
				G.sfx.play("blip")
				G.popup("An octopus gives you a curious little poke")
				if not G.S.sights.has("octo_poke"): G.S.sights.append("octo_poke")
			if c.st_t <= 0 or hd > 2.8 or not p_swim:
				c.st = "rest"; c.st_t = 10 + randf() * 10
		"approach": # crawls over, shimmering with interest
			c.h = G.ang_lerp(c.h, atan2(to.x, to.z), 1 - exp(-2.5 * dt))
			v = c.v * 2.4; mood_g = .35
			if hd < 1.5 and absf(dy) < 2.6:
				c.st = "reach"; c.st_t = 3.5 + randf() * 2.5
			elif not near or p_speed > 2.5: c.st = ""
		"hop": # a short swim for the fun of it
			swim_g = 1.0; v = 1.4; lift = 1.0
			if c.st_t <= 0: c.st = ""
		_:
			if c.st == "rest" and c.st_t <= 0: c.st = ""
			if c.st == "" and near and p_speed < 2.5 and (still_t > .5 or hd < 8) and randf() < dt * .7: c.st = "approach"
			elif c.st == "" and randf() < dt * .025:
				c.st = "hop"; c.st_t = 1.4 + randf()
	if c.st in ["", "rest", "hop"]:
		c.turn = G.damp(c.turn, sin(t * .3 + c.ph) * .8, 1, dt)
		c.h += c.turn * dt
	var nx: float = c.x + sin(c.h) * v * dt
	var nz: float = c.z + cos(c.h) * v * dt
	if G.water_at(nx, nz).is_empty() or G.slope_at(nx, nz) > 1:
		if c.st in ["", "rest", "hop", "flee"]: c.h += PI * .7
	else:
		c.x = nx; c.z = nz
	var ng := G.ground_at(c.x, c.z)
	c.y = G.damp(c.y, minf(ng + lift, wl - .6), 1.2 if lift > 0 else 3.0, dt)
	c.y = maxf(c.y, ng)
	c.fx[0] = G.damp(c.fx[0], swim_g, 3, dt)
	c.fx[1] = G.damp(c.fx[1], reach_g, 2.2, dt)
	c.fx[2] = G.damp(c.fx[2], mood_g, 3, dt)
	return Vector3(0, c.h, 0)

## a crab's turn: scurry in bursts, dig in when you come close, dance now and then (more if you watch).
## c.fx = [walking, dancing, dug in] for the crab shader; returns [rotation, size multiplier]
func _crab(c: Dictionary, sp: Dictionary, dt: float, t: float) -> Array:
	var hd := Vector2(cx - c.x, cz - c.z).length()
	var near := hd < 12 and absf(cy - c.y) < 4
	c.st_t -= dt
	var move_g := 0.0
	var dance_g := 0.0
	var dig_g := 0.0
	var spd := 0.0
	if near and ((hd < 3.5 and p_speed > 1.2) or hd < 1.4) and c.st != "dig":
		c.st = "dig"
		c.st_t = 0.0
		_sand(Vector3(c.x, c.y, c.z), c.s)
	match c.st:
		"dig": # dig in until you've been gone a few seconds, eyes up
			dig_g = 1.0
			c.st_t = c.st_t + dt * 2 if hd > 6 else 0.0
			if c.st_t > 3.0:
				c.st = ""
				_sand(Vector3(c.x, c.y, c.z), c.s * .7)
		"dance":
			dance_g = 1.0
			c.x += cos(c.h) * sin(t * 5 + c.ph) * dt * .5
			c.z -= sin(c.h) * sin(t * 5 + c.ph) * dt * .5
			if c.st_t <= 0: c.st = ""
		"dash":
			move_g = 1.0; spd = c.v * 3.2
			if c.st_t <= 0:
				c.st = ""; c.pause = .5 + randf()
		_:
			c.pause -= dt
			if c.pause < 0:
				move_g = 1.0; spd = c.v
				if c.pause < -1.5 - randf() * 2:
					c.pause = .6 + randf() * 1.4
					if randf() < .5: c.v = -c.v
					c.h += (randf() - .5) * 1.2
				elif randf() < dt * .3:
					c.st = "dash"; c.st_t = .3 + randf() * .5
			else:
				var watched := near and hd < 7 and p_speed < .6
				if randf() < dt * (.3 if watched else .012):
					c.st = "dance"; c.st_t = 2.5 + randf() * 2.5
	if spd != 0.0:
		var nx: float = c.x + cos(c.h) * spd * dt
		var nz: float = c.z - sin(c.h) * spd * dt
		if G.slope_at(nx, nz) > .8 or -G.ground_at(nx, nz) < sp.dep[0]: c.v = -c.v
		else:
			c.x = nx; c.z = nz
	c.fx[0] = G.damp(c.fx[0], move_g, 8, dt)
	c.fx[1] = G.damp(c.fx[1], dance_g, 5, dt)
	c.fx[2] = G.damp(c.fx[2], dig_g, 4, dt)
	var bob: float = absf(sin(t * 10 + c.ph)) * .06 * c.fx[1]
	c.y = G.ground_at(c.x, c.z) - c.fx[2] * .24 * c.s + bob
	return [Vector3(0, c.h + sin(t * 5 + c.ph) * .3 * c.fx[1], sin(t * 10 + c.ph) * .1 * c.fx[1]), 1.0]

## a squid's or octopus's cloud of ink
func _ink(p: Vector3, s: float) -> void:
	for q in 22:
		G.fx.emit(p + Vector3(randf_range(-.3, .3), randf_range(-.2, .3), randf_range(-.3, .3)) * s, Vector3(randf_range(-1, 1), randf_range(-.4, .8), randf_range(-1, 1)), 2.6, randf_range(.5, 1.0) * s, [.1, .08, .15], 0.0, 2.5, 2, 2)

## a puff of sand (a crab digging in or out)
func _sand(p: Vector3, s: float) -> void:
	for q in 10:
		G.fx.emit(p + Vector3(randf_range(-.2, .2), .05, randf_range(-.2, .2)) * s, Vector3(randf_range(-.8, .8), randf_range(.3, 1.2), randf_range(-.8, .8)), 1.4, randf_range(.2, .4) * s, Fx.DUST, -.5, 2.0, 2, 2)

# ---------------------------------------------------------------- the octopus and crab shaders
## The octopus (models/octo_rig.glb, its arms laid out straight: UV2 = (along the arm, arm 1..8; 0 on the
## head)). Each arm is posed along a curve: crawling (curled, rippling), swimming (trailing behind in a
## bundle that opens on each pulse) or reaching (the front arm stretches up and out to you, its tip curling);
## the tube is carried along by rotating it onto the curve. INSTANCE_CUSTOM = (phase, swim, reach, mood).
const OCTO_SHADER := """shader_type spatial;
render_mode cull_disabled;
varying vec3 lp;
varying float mood;
const float R0 = 0.2;
const float AL = 0.7;
const float Y0 = 0.06;
vec3 pose(float t, float a, float k, float ph, float swim, float reach) {
	float r = R0 + AL * t;
	float curl = 0.5 * t * t + sin(TIME * 1.6 + ph + k * 1.7 - t * 5.0) * 0.22 * t;
	vec3 crawl = vec3(cos(a + curl) * r, Y0 + 0.05 * t * sin(TIME * 1.3 + k * 2.1 + ph) + 0.05 * t * t, sin(a + curl) * r);
	float pulse = pow(max(0.0, sin(TIME * 3.0 + ph)), 2.0);
	float rs = R0 * 0.8 + t * (0.05 + 0.24 * pulse);
	vec3 sw = vec3(cos(a) * rs + sin(TIME * 4.0 + t * 4.0 + k) * 0.04 * t, 0.12 + sin(a) * rs * 0.7, -0.12 - AL * 1.05 * t);
	vec3 p = mix(crawl, sw, swim);
	if (abs(k - 2.0) < 0.5) {
		float lr = R0 + AL * 1.7 * t;
		vec3 rp = vec3(sin(t * 6.0 + TIME * 3.0) * 0.04 * t, Y0 + 0.06 + lr * 0.55 + sin(t * 3.14159) * 0.1, 0.12 + lr * 0.85);
		float tc = smoothstep(0.7, 1.0, t);
		rp.z -= tc * 0.14 * (1.0 + 0.3 * sin(TIME * 5.0));
		rp.y += tc * 0.1;
		p = mix(p, rp, reach);
	}
	return p;
}
vec3 onto(vec3 u, vec3 v, vec3 x) {
	vec3 ax = cross(u, v);
	float c = dot(u, v);
	if (c < -0.95) return x;
	return x * c + cross(ax, x) + ax * (dot(ax, x) / (1.0 + c));
}
void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	float swim = INSTANCE_CUSTOM.y;
	float reach = INSTANCE_CUSTOM.z;
	mood = INSTANCE_CUSTOM.w;
	lp = VERTEX;
	float k = floor(1.0 - UV2.y + 0.5) - 1.0; // (glTF stores V flipped: the arm number comes in as 1 - n)
	if (k >= 0.0) {
		float t = UV2.x;
		float a = k * 0.785398 + 0.2;
		vec3 rest = vec3(cos(a) * (R0 + AL * t), Y0, sin(a) * (R0 + AL * t));
		vec3 off = VERTEX - rest;
		vec3 tr = vec3(cos(a), 0.0, sin(a));
		vec3 tn = normalize(pose(t + 0.03, a, k, ph, swim, reach) - pose(max(t - 0.03, 0.0), a, k, ph, swim, reach));
		VERTEX = pose(t, a, k, ph, swim, reach) + onto(tr, tn, off);
		NORMAL = onto(tr, tn, NORMAL);
	} else {
		float br = 1.0 + 0.04 * sin(TIME * 1.5 + ph) + swim * 0.14 * pow(max(0.0, sin(TIME * 3.0 + ph)), 2.0);
		vec3 q = VERTEX - vec3(0.0, 0.15, 0.0);
		q.xz *= br;
		q.y *= 2.0 - br;
		float th = swim * 1.25; // nose-first when swimming: the mantle tips forward
		float cs = cos(th);
		float sn = sin(th);
		q = vec3(q.x, q.y * cs - q.z * sn, q.y * sn + q.z * cs);
		NORMAL = vec3(NORMAL.x, NORMAL.y * cs - NORMAL.z * sn, NORMAL.y * sn + NORMAL.z * cs);
		VERTEX = q + vec3(0.0, 0.15, 0.0);
	}
}
void fragment() {
	vec3 c = COLOR.rgb;
	float stripes = step(0.5, fract(lp.y * 7.0 + length(lp.xz) * 5.0 - TIME * 1.8));
	c = mix(c, vec3(1.0, 0.78, 0.82), max(mood, 0.0) * 0.6 * stripes); // curious: pale ripples run over it
	c = mix(c, vec3(0.42, 0.04, 0.05), max(-mood, 0.0) * 0.8);          // alarmed: flushes dark red
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
void light() {
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
}
"""
## The crab (models/fish_crab.glb): legs patter while it walks (and frantically while it digs in), claws
## wave in the air while it dances and fold down when it hides. INSTANCE_CUSTOM = (phase, walk, dance, dig).
const CRAB_SHADER := """shader_type spatial;
render_mode cull_disabled;
void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	float mv = INSTANCE_CUSTOM.y;
	float dance = INSTANCE_CUSTOM.z;
	float dig = INSTANCE_CUSTOM.w;
	vec3 v = VERTEX;
	float aw = clamp((abs(v.x) - 0.22) / 0.25, 0.0, 1.0);
	if (v.z < 0.17 && abs(v.x) > 0.2)
		v.y += max(0.0, sin(TIME * 16.0 + ph + v.x * 14.0 + v.z * 9.0)) * aw * 0.06 * (mv + dig * 2.5 + 0.15);
	if (v.z > 0.17 && abs(v.x) > 0.08 && v.y < 0.245) {
		float s = sign(v.x);
		vec3 pv = vec3(s * 0.18, 0.13, 0.2);
		float ang = dance * (0.9 + 0.55 * sin(TIME * 9.0 + s * 1.6 + ph)) - dig * 0.45 + mv * 0.15 * sin(TIME * 10.0 + s);
		vec3 q = v - pv;
		float cs = cos(ang);
		float sn = sin(ang);
		q = vec3(q.x, q.y * cs + q.z * sn, -q.y * sn + q.z * cs);
		NORMAL = vec3(NORMAL.x, NORMAL.y * cs + NORMAL.z * sn, -NORMAL.y * sn + NORMAL.z * cs);
		v = q + pv;
	}
	VERTEX = v;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
void light() {
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
}
"""

## (for the test scripts) bring the first few of a kind to a spot
func debug_put(kind: String, p: Vector3, n := 1) -> void:
	for sp in kinds:
		if sp.k != kind: continue
		for i in mini(n, sp.list.size()):
			var c: Dictionary = sp.list[i]
			c.dead = false
			c.x = p.x + cos(i * 2.1) * 2.5; c.z = p.z + sin(i * 2.1) * 2.5
			c.y = G.ground_at(c.x, c.z) if sp.mode in ["floor", "crab"] else p.y + 1.0
			c.h = randf() * TAU; c.v = lerpf(sp.sp[0], sp.sp[1], randf()); c.s = lerpf(sp.sz[0], sp.sz[1], .7)
			c.st = ""; c.st_t = 0.0; c.fx = [0.0, 0.0, 0.0]; c.flop = -1.0; c.t = 0.0
			c.tint = sp.cols[0] if sp.has("cols") else [1, 1, 1]
			c.row = PackedFloat32Array()

## sea pigs trundle along the floor; tripod fish stand on their fin-stilts facing the current and only hop
## off to a new spot now and then (or when you come at them)
func _floor_walker(c: Dictionary, sp: Dictionary, dt: float, t: float) -> Vector3:
	var lift := 0.0
	if sp.mode == "crawl":
		c.turn = G.damp(c.turn, sin(t * .2 + c.ph) * .6, 1, dt)
		c.h += c.turn * dt
		var nx: float = c.x + sin(c.h) * c.v * dt
		var nz: float = c.z + cos(c.h) * c.v * dt
		if G.water_at(nx, nz).is_empty() or G.slope_at(nx, nz) > .8: c.h += PI * .7
		else:
			c.x = nx; c.z = nz
	else:
		c.st_t -= dt
		var hd := Vector2(cx - c.x, cz - c.z).length()
		if c.st == "" and (c.st_t <= 0 or (p_swim and hd < 3 and p_speed > 1.5)):
			c.st = "hop"
			c.st_t = 1.6
			c.h = atan2(c.x - cx, c.z - cz) if hd < 3 else c.h + randf_range(-1.5, 1.5)
		if c.st == "hop":
			lift = sin(PI * clampf(1 - c.st_t / 1.6, 0, 1)) * .8
			var nx: float = c.x + sin(c.h) * c.v * 2 * dt
			var nz: float = c.z + cos(c.h) * c.v * 2 * dt
			if not G.water_at(nx, nz).is_empty() and G.slope_at(nx, nz) < .8:
				c.x = nx; c.z = nz
			if c.st_t <= 0:
				c.st = ""
				c.st_t = 20 + randf() * 30
				c.h = 0.6 # (they all face the same way: into the current)
	c.y = G.ground_at(c.x, c.z) + lift
	return Vector3(0, c.h, 0)

## (for the test scripts) where the anglers' lures are, and whether they show
func debug_lures() -> Array:
	var out: Array = []
	for k in lures: out.append([(lures[k].node as Node3D).position, (lures[k].node as Node3D).visible])
	return out

## (debug) how many creatures of each kind are alive within r metres of you
func debug_near(r: float) -> Dictionary:
	var out := {}
	for c in crits:
		if c.dead: continue
		if Vector3(c.x - cx, c.y - cy, c.z - cz).length() > r: continue
		var k: String = c.sp.k
		out[k] = int(out.get(k, 0)) + 1
	return out
