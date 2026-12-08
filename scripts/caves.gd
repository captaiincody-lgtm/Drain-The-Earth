class_name Caves
extends Node3D
## The sea caves: six hollow rock domes, one in each depth band from the shallows to the abyss
## (G.cave_sites picks where, on gentle ground; the sea floor's fine relief is smoothed away round
## them). Each has a tunnel mouth facing downhill and, inside, a big treasure chest, three glowing
## geodes to collect, and crystals lighting the walls. The walls are a ring of round colliders; the
## ceiling and the roof are kept by collide(), which the player calls after he moves.
## The model is tools/blender/build_atlantis.py's sea_cave (keep the sizes here in step with it).

const RI := 11.0 # inner radius and height
const HI := 8.0
const RO := 15.5 # outer
const HO := 11.5
const MOUTH_A := .42 # the mouth: half-width in radians round, and its height
const MOUTH_H := 4.2
const GLOW := [Color(.35, 1, .9), Color(.55, .75, 1), Color(1, .55, .9), Color(.6, 1, .5), Color(1, .75, .35), Color(.75, .55, 1)]

var sites: Array = []   # G.cave_sites, with their nodes and geodes
var cave_mat: StandardMaterial3D
var t_scan := 0.0

func _ready() -> void:
	G.caves = self
	sites = G.cave_sites
	var m: StandardMaterial3D = Assets.material("reef", true).duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED # (seen from inside and out)
	cave_mat = m
	for c in sites:
		c.y = G.ground_at(c.x, c.z)
		# the walls: round colliders all round the ring, except across the mouth
		var n := 34
		for k in n:
			var a := k / float(n) * TAU
			if absf(wrapf(a, -PI, PI)) < MOUTH_A + .1: continue
			var w := a + float(c.yaw)
			var r := (RI + RO) * .5
			G.add_col({"x": c.x + sin(w) * r, "z": c.z + cos(w) * r, "r": 2.6, "y0": c.y - 6, "top": c.y + 5.5, "rock": true}, G.col_static)
		# the treasure: a big chest at the back, and three geodes round the walls
		var back := float(c.yaw) + PI
		var cx: float = c.x + sin(back) * 6.5
		var cz: float = c.z + cos(back) * 6.5
		if G.sea_extras: G.sea_extras._add(G.sea_extras.chests, {"id": 3000 + int(c.id), "x": cx, "y": G.ground_at(cx, cz), "z": cz, "big": true, "rot": float(c.yaw), "fixed": true})
		c.geodes = []
		for g in 3:
			var ga: float = c.yaw + PI + (g - 1) * 1.6
			var gx: float = c.x + sin(ga) * 8.0
			var gz: float = c.z + cos(ga) * 8.0
			c.geodes.append({"id": "cave%d-%d" % [int(c.id), g], "p": Vector3(gx, G.ground_at(gx, gz), gz)})

## how far you are from a cave (the nearest), and which: [cave, distance]
func nearest(x: float, z: float) -> Array:
	var best = null
	var bd := INF
	for c in sites:
		var d := Vector2(G.wrap_d(c.x - x), G.wrap_d(c.z - z)).length()
		if d < bd:
			bd = d
			best = c
	return [best, bd]

static func visited(c) -> bool: return (G.S.get("caves", []) as Array).has(int(c.id)) or (G.S.get("caves", []) as Array).has(float(c.id))

## the nearest cave you haven't been inside yet (for the mermaid's tip and the Field Notebook)
static func nearest_unvisited(P):
	if G.caves == null: return null
	var best = null
	var bd := INF
	for c in G.caves.sites:
		if visited(c): continue
		var d := Vector2(G.wrap_d(c.x - P.x), G.wrap_d(c.z - P.z)).length()
		if d < bd:
			bd = d
			best = c
	return best

func _build(c: Dictionary) -> void:
	var g := Node3D.new()
	g.position = Vector3(c.x, c.y, c.z)
	g.rotation.y = c.yaw
	add_child(g)
	var shell := Assets.instance("sea_cave")
	shell.material_override = cave_mat
	g.add_child(shell)
	var col: Color = GLOW[int(c.id) % GLOW.size()]
	var cm := StandardMaterial3D.new()
	cm.albedo_color = col
	cm.emission_enabled = true
	cm.emission = col
	cm.emission_energy_multiplier = 2.5
	cm.roughness = .2
	# crystals growing from the walls (to see by), and the geodes you can take
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + int(c.id)
	for k in 7:
		var a := rng.randf_range(-2.6, 2.6) + PI
		var r := RI * rng.randf_range(.78, .9)
		var cr := Assets.instance("atl_crystal")
		cr.material_override = cm
		cr.position = Vector3(sin(a) * r, rng.randf_range(-.3, 2.5), cos(a) * r)
		cr.rotation = Vector3(rng.randf_range(-.4, .4), rng.randf() * TAU, (rng.randf() - .5) * .8 - sign(sin(a)) * .5)
		cr.scale = Vector3.ONE * rng.randf_range(.8, 1.6)
		g.add_child(cr)
	var gm: StandardMaterial3D = cm.duplicate()
	gm.emission_energy_multiplier = 4.0
	c.gnodes = []
	var got: Array = G.S.get("geodes", [])
	for gd in c.geodes:
		if got.has(gd.id):
			c.gnodes.append(null)
			continue
		var n := Node3D.new()
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = .55; sm.height = .8; sm.radial_segments = 10; sm.rings = 5
		rock.mesh = sm
		rock.material_override = Assets.material("stack_dark")
		n.add_child(rock)
		var cr := Assets.instance("atl_crystal")
		cr.material_override = gm
		cr.scale = Vector3.ONE * .55
		cr.position.y = .15
		n.add_child(cr)
		n.position = gd.p - Vector3(c.x, c.y, c.z)
		n.position = n.position.rotated(Vector3.UP, -float(c.yaw))
		g.add_child(n)
		Highlight.add(n)
		c.gnodes.append(n)
	var L := OmniLight3D.new()
	L.light_color = col
	L.omni_range = 18
	L.light_energy = 1.6
	L.position = Vector3(0, 4, 0)
	g.add_child(L)
	c.node = g

func update(dt: float, P) -> void:
	t_scan -= dt
	if t_scan <= 0:
		t_scan = .5
		for c in sites:
			var d := Vector2(G.wrap_d(c.x - P.x), G.wrap_d(c.z - P.z)).length()
			if d < 260 and not c.has("node"): _build(c)
			elif d > 320 and c.has("node"):
				c.node.queue_free()
				c.erase("node")
	var nc := nearest(P.x, P.z)
	var c = nc[0]
	if c == null or float(nc[1]) > RO + 4 or not c.has("node"): return
	# inside: the first time you're in, it's yours; the geodes are picked up as you swim over them
	if float(nc[1]) < RI - 1 and P.y < c.y + HI and not visited(c):
		var vs: Array = G.S.get("caves", [])
		vs.append(int(c.id))
		G.S.caves = vs
		G.sfx.play("level")
		G.earn_gems(1, "caves", "cave-found:%d" % int(c.id))
		G.popup("Sea cave discovered! (%d of %d) · +%s1" % [vs.size(), sites.size(), G.GM])
		G.say("A sea cave! There's treasure in here: a chest at the back, and glowing geodes on the walls.", 6)
	for i in c.geodes.size():
		var n = c.gnodes[i] if c.has("gnodes") and i < c.gnodes.size() else null
		if n == null: continue
		var gp: Vector3 = c.geodes[i].p
		n.rotation.y += dt * .6
		if Vector3(P.x - gp.x, P.y + .5 - gp.y, P.z - gp.z).length() < 1.8:
			var got: Array = G.S.get("geodes", [])
			got.append(c.geodes[i].id)
			G.S.geodes = got
			var v := 10.0 + G.ref_income() * 20
			G.earn(v, "caves", "geode:" + String(c.geodes[i].id))
			G.earn_gems(1, "caves", "geode-gems:" + String(c.geodes[i].id))
			G.sfx.play("secret")
			G.popup("Glowing geode! · +%s%s · +%s1" % [G.RD, G.money(v), G.GM])
			for q in 24: G.fx.emit(gp + Vector3(0, .5, 0), Vector3(randf_range(-2, 2), randf_range(1, 3), randf_range(-2, 2)), 1.0, .14, [.6, 1, .95], -2, 1, 2, 1)
			n.queue_free()
			c.gnodes[i] = null

## keep the player inside the cave's hollow (under its ceiling) or on top of its roof
func collide(P) -> void:
	var nc := nearest(P.x, P.z)
	var c = nc[0]
	var r: float = nc[1]
	if c == null or r > RO: return
	var base: float = c.y
	var dx := G.wrap_d(P.x - c.x)
	var dz := G.wrap_d(P.z - c.z)
	var a := wrapf(atan2(dx, dz) - float(c.yaw), -PI, PI)
	var mouth := absf(a) < MOUTH_A
	var hin := HI * sqrt(maxf(0.0, 1.0 - pow(r / RI, 2))) * .9 if r < RI else 0.0
	var hout := HO * sqrt(maxf(0.0, 1.0 - pow(r / RO, 2))) * 1.05
	if r < RI - .5 and P.y < base + maxf(hin, MOUTH_H if mouth else 0.0):
		var top := base + maxf(hin, 2.4)
		if P.y + 1.7 > top:
			P.y = top - 1.7
			P.vy = minf(P.vy, 0.0)
	elif mouth and P.y < base + MOUTH_H:
		if P.y + 1.7 > base + MOUTH_H:
			P.y = base + MOUTH_H - 1.7
			P.vy = minf(P.vy, 0.0)
	elif P.y < base + hout and P.y > base + hout - 3.0:
		P.y = base + hout
		P.vy = maxf(P.vy, 0.0)
