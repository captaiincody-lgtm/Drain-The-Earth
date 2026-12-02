class_name Life
extends Node3D
## Sea life: reef fish, angelfish, pufferfish, sharks, mantas, squid, octopus, jellyfish, shrimp, crabs
## and lanternfish. Shapes come from the web version; each kind wiggles in its own way on the GPU.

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
		# (tints are display colours: made linear for the Forward+ renderer; cel-shaded like everything else;
		# the see-through glowing ones are dimmer, since they add up where they overlap)
		var lit := "" if basic else "void light() {\n\tfloat lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);\n\tDIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;\n}\n"
		sh.code = "shader_type spatial;\nrender_mode %s;\nvarying vec3 tint;\nvoid vertex() {\n\tvec3 P0 = VERTEX;\n\ttint = INSTANCE_CUSTOM.yzw;\n\t%s\n}\nvoid fragment() {\n\tvec3 t = pow(max(tint, vec3(0.0)), vec3(2.2));\n\tALBEDO = COLOR.rgb * t%s;\n\tROUGHNESS = 1.0;\n\tSPECULAR = 0.2;\n\tMETALLIC = 0.0;\n}\n%s" % [rm, code, " * %.3f" % (op * .45) if op < 1 else "", lit]
		var mat := ShaderMaterial.new()
		mat.shader = sh
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var remodel := _fish_mesh(s.k)
		if remodel: mm.mesh = remodel
		else:
			mm.mesh = M.mesh(int(s.g), M.is_flat(int(s.mt)))
			if s.k == "shark": mm.mesh = _attach_shark_tail(mm.mesh)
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
			var c := {"sp": def, "i": i, "dead": true, "t": 0.0, "x": 0.0, "y": 0.0, "z": 0.0, "h": 0.0, "v": 0.0, "turn": 0.0, "flop": -1.0, "s": 1.0, "ph": 0.0, "pause": 0.0, "tint": [1, 1, 1]}
			def.list.append(c)
			crits.append(c)

## a kind's Blender model (tools/blender/build_sea.py), if there is one: vertex colours (stored linear, made
## display colours here, as the exported meshes are) and the wiggle weight in UV2, for the swimming shaders
static func _fish_mesh(k: String) -> ArrayMesh:
	if not ResourceLoader.exists("res://models/fish_%s.glb" % k): return null
	var a := Assets.mesh("fish_" + k, false).surface_get_arrays(0)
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
		if p_swim: rr = (22.0 if near else 4.0) + randf() * 75
		var x := cx + cos(a) * rr
		var z := cz + sin(a) * rr
		var bot := G.ground_at(x, z)
		var d := -bot
		if d < sp.dep[0] or d > sp.dep[1]: continue
		var w := G.water_at(x, z)
		var top: float = w[0] - .4 if w.size() else -1e9
		if sp.mode == "crab":
			if G.slope_at(x, z) > .8: continue
		elif top - bot < (colr if colr else .7): continue
		var y: float
		match sp.mode:
			"floor", "crab": y = bot
			"shrimp": y = bot + .25 + randf() * 1.2
			"jelly": y = lerpf(bot + 1.5, top - .6, randf())
			_: y = lerpf(bot + .4 + colr * .4, top, randf())
		if p_swim and sp.mode in ["swim", "squid", "jelly"]: y = clampf(cy + randf_range(-18, 18), bot + .4 + colr * .4, maxf(bot + .4, top))
		y = minf(y, maxf(bot, top))
		c.dead = false; c.x = x; c.y = y; c.z = z; c.h = randf() * TAU
		c.v = lerpf(sp.sp[0], sp.sp[1], randf()); c.turn = 0.0; c.flop = -1.0
		c.s = lerpf(sp.sz[0], sp.sz[1], randf()) * (1.6 if sp.k == "reef" and d > 300 else 1.0)
		c.ph = randf() * 9; c.pause = 0.0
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
			if c.dead or d2 > (130 * 130 if p_swim else 230 * 230) or (p_swim and not c.dead and absf(c.y - cy) > 120 and c.has("row")):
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
			if sp.mode == "crab": # scuttle sideways, stop now and then; fine on dry sand
				c.pause -= dt
				if c.pause < -2 - randf() * 3:
					c.pause = .6 + randf() * 1.5
					if randf() < .5: c.v = -c.v
					c.h += (randf() - .5) * 1.2
				if c.pause < 0:
					var nx: float = c.x + cos(c.h) * c.v * dt
					var nz: float = c.z - sin(c.h) * c.v * dt
					if G.slope_at(nx, nz) > .8 or -G.ground_at(nx, nz) < sp.dep[0]: c.v = -c.v
					else:
						c.x = nx; c.z = nz
				c.y = G.ground_at(c.x, c.z)
				rot = Vector3(0, c.h, 0)
			elif sp.mode == "floor": # octopus crawls slowly along the bottom
				if w.is_empty() or wl - gy < .3:
					c.dead = true; c.t = 3.0; c.erase("row")
					buf.append_array([0, 0, 0, 0, 0, 0, 0, -9999, 0, 0, 0, 0, 0, 1, 1, 1])
					continue
				c.turn = G.damp(c.turn, sin(t * .3 + c.ph) * .8, 1, dt)
				c.h += c.turn * dt
				var nx: float = c.x + sin(c.h) * c.v * dt
				var nz: float = c.z + cos(c.h) * c.v * dt
				if G.water_at(nx, nz).is_empty() or G.slope_at(nx, nz) > 1: c.h += PI * .7
				else:
					c.x = nx; c.z = nz
				c.y = G.ground_at(c.x, c.z)
				rot = Vector3(0, c.h, 0)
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
					var v: float = c.v
					# spooked: the robot came too close, so dart away from him
					if p_swim and sp.mode != "jelly":
						var ex: float = c.x - cx
						var ez: float = c.z - cz
						var ed := Vector3(ex, c.y - cy, ez).length()
						if ed < (9.0 if sp.k == "shark" else 6.5) and sp.k != "shark":
							c.scare = 1.6
							c.turn = 0.0
						if c.get("scare", 0.0) > 0:
							c.scare -= dt
							c.h = G.ang_lerp(c.h, atan2(ex, ez), 1 - exp(-8 * dt))
							v *= 3.2
						# he spots a fish: now and then he puts a little <>< on his face
						if ed < 7 and fish_cd <= 0 and sp.mode == "swim" and Vector2(ex, ez).normalized().dot(Vector2(sin(p_face), cos(p_face))) > .5:
							fish_cd = 25.0 + randf() * 20
							if randf() < .3: G.robot.AN.fish = 3.0
					if sp.mode == "squid": v *= .25 + pow(maxf(0, sin(t * 1.6 + c.ph)), 3) * 2.6
					var shark: bool = sp.k == "shark"
					c.turn = G.damp(c.turn, sin(t * (.15 if shark else .4) + c.ph) * (.35 if shark else .9), 1, dt)
					c.h += c.turn * dt
					var nx: float = c.x + sin(c.h) * v * dt * 1.6
					var nz: float = c.z + cos(c.h) * v * dt * 1.6
					var nw := G.water_at(nx, nz)
					if nw.is_empty() or nw[0] - G.ground_at(nx, nz) < (colr if colr else .6): c.h += PI * .8
					else:
						c.x = nx; c.z = nz
					var top := wl - .35 - colr * .3
					var bot := gy + .3 + colr * .4
					if sp.mode == "shrimp": c.y = G.damp(c.y, minf(top, gy + .3 + (.5 + .5 * sin(t * .5 + c.ph)) * 1.2), 2, dt)
					elif sp.mode == "jelly": c.y += (maxf(0, sin(t * 2.4 + c.ph)) * .5 - .18) * dt
					else: c.y += sin(t * .7 + c.ph) * dt * .6
					c.y = clampf(c.y, bot, maxf(bot, top))
					var jelly: bool = sp.mode == "jelly"
					rot = Vector3(0.0 if jelly else sin(t * .7 + c.ph) * .12, t * .2 + c.ph if jelly else c.h, 0)
					if sp.get("puff", false): sc *= 1 + .35 * pow(maxf(0, sin(t * .45 + c.ph)), 10)
			var b := Basis.from_euler(rot, EULER_ORDER_XYZ).scaled(Vector3.ONE * sc)
			var row := PackedFloat32Array([b.x.x, b.y.x, b.z.x, c.x, b.x.y, b.y.y, b.z.y, c.y, b.x.z, b.y.z, b.z.z, c.z, c.ph, c.tint[0], c.tint[1], c.tint[2]])
			c.row = row
			buf.append_array(row)
		sp.mm.buffer = buf
