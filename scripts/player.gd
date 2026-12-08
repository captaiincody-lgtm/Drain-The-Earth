class_name Player
extends RefCounted
## Movement, swimming, climbing, the Heli-brella, pumping and pouring: the web version's update(), ported.

var x := 0.0
var z := 0.0
var y := 0.0
var vx := 0.0
var vz := 0.0
var vy := 0.0
var face := PI
var onG := true
var coy := 0.0
var swim := false
var rest := false
var scoop := false
## the cupped hand doesn't suck water up: you dunk it in and lift out a handful (about a quarter of a
## liter, more with its upgrades). dunk counts down through one dip; hold E and it dips again
const DUNK := .7
var dunk := 0.0
var dunk_done := true
var dump := 0.0
var walk := 0.0
var dive := false
var slide := false
var slideT := 0.0 # (how long this slide has run: it wears out)
var skim := false
var usedDbl := false
var runT := 0.0
var dashCD := 0.0
var dashT := 0.0
var climb := false
var wall_run := false
var draining := false     # standing on the Drain Cart's grate while it empties your tank
var drain_got := 0.0
var drain_pay := 0.0
var drain_snd := 0.0     # sprinting straight up a cliff (Wall Run)
var climbCD := 0.0
var climbPh := 0.0
var crouch := false
var wx := 0.0
var wz := 1.0
var steep := false
var fuel := 2.5
var jetting := false
var jet_armed := false # Space pressed again in the air: holding it now spins the Heli-brella
var jetIdle := 9.0
var airT := 0.0
var jump_buf := 0.0
var e_tap := false
var portal_warned := false
var jump_held := false    # still holding Space since the jump: let go early for a shorter hop
var wet_t := 0.0          # seconds of dripping left after climbing out of the water
var prev_hs := 0.0
var prev_dir := 0.0
var turn_t := 0.0
var puff_cd := 0.0
var wake_t := 0.0
var relax = null # the beach chair you are lounging in
var ride = null  # a zip line or chute ride (a Dictionary from Rides), or the Boat while you drive it
var on_deck := false # standing on the boat's deck (it carries you along)
var on_mob = null    # standing on a creature's back (a whale: giants.gd carries you along)
var hold = null      # holding on to a creature (a dolphin's fin: it tows you; giants.gd)
var reach_pt := Vector3.ZERO
var src_pt := Vector3.ZERO # where the water visibly lifts out of the sea: wanders 0.5–2 m in front of you
var src_d := 1.0
var scoop_tick := 0.0
var yaw := 0.0 # camera yaw (movement is camera-relative)

func AN() -> Dictionary: return G.robot.AN

func sprinting() -> bool: return (G.key(KEY_SHIFT)) and not G.menu_open
func turbo_mult() -> float: return 1 + [.45, .65, .85, 1.1][G.S.turbo] * G.smooth(runT / .45)
func speed() -> float: return G.base_speed() * turbo_mult()

## you can step somewhere if the ground there isn't steeper than STEEP above your feet
func fits(nx: float, nz: float) -> bool:
	return G.ground_at(nx, nz) <= y + G.STEEP * Vector2(nx - x, nz - z).length() + .03

## can the pump arm's intake reach water? Looks a little way ahead and below you
func reach_lake():
	var fx := sin(face)
	var fz := cos(face)
	var down := G.reach_down()
	var fwd := G.reach_fwd()
	var d := 0.0
	while d <= fwd + 1e-6:
		var px := x + fx * d
		var pz := z + fz * d
		var w := G.water_at(px, pz)
		if w.size() and w[0] >= y - down:
			reach_pt = Vector3(px, minf(w[0], y + 1), pz)
			return G.slot_lake[G.lake_owner[w[1]]]
		d += .35
	return null

func at_depot() -> bool:
	var dp: Vector2 = G.depot.dump_point()
	var r: float = 3.2 if G.depot.stage_i >= 5 else maxf(2.6, minf(6, G.depot.stage_r() * .5))
	if y >= G.depot.depot_y + 3 + G.pour_range() * .5: return false
	# any side of the container will do, not just the front by the chute
	return Vector2(x - dp.x, z - dp.y).length() < r + G.pour_range() or G.depot.edge_dist(x, z) < 2.2 + G.pour_range()

func near_pump() -> int:
	var pumps: Array = G.S.pumps
	for i in pumps.size():
		var v: int = int(pumps[i].v)
		if pow(G.vX(v) - x, 2) + pow(G.vZ(v) - z, 2) < 9: return i
	return -1

func pump_action() -> void:
	var np := near_pump()
	if np >= 0:
		G.S.pumps.remove_at(np)
		G.depot.sync_pumps()
		G.say("Field pump picked up.", 3)
		G.sfx.play("click")
		return
	var lk = reach_lake()
	if lk == null:
		G.say("Stand at the edge of a trapped lake to place a field pump.", 3)
		return
	if lk == G.sea:
		G.say("Your machines already handle the open ocean. Field pumps are for trapped lakes.", 4)
		return
	if G.S.pumps.size() >= G.S.fp:
		G.say("All your field pumps are placed. Buy more in the Workshop." if G.S.fp else "You need a field pump. They're in the Workshop.", 4)
		return
	var best := -1
	var bd := 1e18
	for k in G.lake_cells(lk):
		if G.is_wet(k):
			var d := pow(G.vX(k) - x, 2) + pow(G.vZ(k) - z, 2)
			if d < bd:
				bd = d
				best = k
	G.S.pumps.append({"v": best, "rk": Regions.key_of(lk)})
	G.depot.sync_pumps()
	G.sfx.play("pump")
	G.say("Field pump placed. It'll empty this lake in a minute or two, then come back to you.", 4)

func _edge_cell(lk, px: float, pz: float) -> int:
	var best := -1
	var bd := 1e18
	for k in G.lake_cells(lk):
		if G.is_wet(k):
			var d := pow(G.vX(k) - px, 2) + pow(G.vZ(k) - pz, 2)
			if d < bd:
				bd = d
				best = k
	return best

func start_dump(auto: bool) -> void:
	if dump > 0 or G.S.carry <= 0: return
	dump = .35 if auto else G.pour_time()
	# the depot sings louder and brighter the fuller it gets
	var si := G.stage_idx()
	var fill := clampf(G.S.D / G.STAGES[si][0], 0, 1)
	G.sfx.play_at("pour", .85 + .35 * fill, 1.0 + .3 * fill)

func finish_dump() -> void:
	var c: float = G.S.carry
	if c <= 0: return
	G.S.carry = 0.0
	var paid := G.credit(c)
	AN().happy = 1.4
	G.sfx.coin()
	var fill := clampf(G.S.D / G.STAGES[G.stage_idx()][0], 0, 1)
	G.sfx.play_at("blip", .5 + .4 * fill, 1.0 + fill) # a rising chime as it fills
	G.fun.on_pour()
	G.popup(("+" + G.load_txt(c) + " recycled" if G.clean else "+" + G.vol(c)) + " · +" + G.RD + G.money(paid))
	G.depot.money_pop(paid)

## the cupped hand: one dip into the water in front of you, and a handful lifted out at the bottom of it
func _dunk(dt: float, want: bool, lk) -> void:
	var S: Dictionary = G.S
	if dunk <= 0:
		if not want: return
		dunk = DUNK
		dunk_done = false
		return
	dunk -= dt
	if not dunk_done and dunk <= DUNK * .45: # the hand is in the water
		dunk_done = true
		var fx_at := Vector3(x + sin(face) * 1.0, y, z + cos(face) * 1.0)
		var sw := G.surface_at(fx_at.x, fx_at.z)
		if sw.size(): fx_at.y = float(sw[0])
		var got := 0.0
		if lk != null and S.carry < G.cap():
			got = G.take_liters(lk, minf(G.cap() - S.carry, G.fill_rate() * 1.2))
			S.carry += got
			if randf() < G.crit_chance() * .7: # Lucky Gulp: a big gulp straight to the depot, paid double
				var gulp := G.take_liters(lk, G.fill_rate() * 5)
				G.fx.big_splash(fx_at, 6)
				G.overflow(gulp, 2.0)
		if swim and y < fx_at.y - 1.0:
			for i in 10: emit(G.robot.hand_pos() + Vector3(rnd() - .5, rnd() - .5, rnd() - .5) * .5, Vector3((rnd() - .5) * 1.5, 1 + rnd() * 1.5, (rnd() - .5) * 1.5), .6, .08, Fx.BUBBLE, 1.0, 1.0)
		else:
			G.fx.small_splash(fx_at)
			G.add_splash(fx_at.x, fx_at.z, .35)
			G.fx.ripple(fx_at, 1.2, 1.0, .5, .35)
		G.sfx.play_at("scoop", .9, .9 + rnd() * .25)
		if got > 0: G.popup("+" + G.vol(got))
		if S.carry >= G.cap() - 1e-6:
			S.carry = G.cap()
			AN().happy = 1
			G.popup("Full!")
	if dunk <= 0:
		dunk = 0.0
		if want and S.carry < G.cap() and lk != null: # holding E: dip again
			dunk = DUNK
			dunk_done = false

## Cannonball Scoop: a hard splash fills part of your tank from the water you landed in
func _cannonball(impact: float) -> void:
	var S: Dictionary = G.S
	if G.clean or S.cannon <= 0 or S.carry >= G.cap() or impact < 8: return
	var w := G.water_at(x, z)
	if w.is_empty(): return
	var lk = G.lake_of(int(w[1]))
	if lk == null: return
	var want: float = minf(G.cap() - S.carry, G.cap() * [0, .15, .3, .5, .75][S.cannon] * clampf((impact - 8) / 22, .15, 1))
	var got := G.take_liters(lk, want)
	if got <= 0: return
	S.carry += got
	G.popup("Cannonball! +" + G.vol(got))
	AN().happy = 1.5
	for i in 30:
		var a := rnd() * TAU
		emit(Vector3(x, y + .5, z), Vector3(cos(a) * 3, 3 + rnd() * 4, sin(a) * 3), .9, .22, Fx.WATER, -14, .5)

var dive_pending := -1.0
var creak_mark := 0
func _dive(hs0: float) -> void:
	if dive or onG or swim or climb or slide: return
	dive = true
	G.fov_kick = maxf(G.fov_kick, 7.0)
	var sp = maxf(hs0, G.base_speed()) * (1.25 + .2 * G.S.jets) + 3
	vx = sin(face) * sp; vz = cos(face) * sp
	vy = maxf(vy, 3)
	AN().sqV += 3
	G.sfx.play("dive")

func feet_prints() -> void:
	if G.depot.on_boardwalk(x, z): return
	for s2 in [-1, 1]:
		var fx = x + cos(face) * .19 * s2
		var fz = z - sin(face) * .19 * s2
		var wf := G.water_at(fx, fz)
		if wf.size() and wf[0] > G.ground_at(fx, fz) + .03: G.fx.small_splash(Vector3(fx, wf[0], fz))
		elif G.floor_at(fx, fz, y) <= G.ground_at(fx, fz) + .05: G.fx.footprint(fx, fz, face)

func start_climb(cwx: float, cwz: float) -> void:
	var l := Vector2(cwx, cwz).length()
	if l == 0: l = 1
	climb = true; wx = cwx / l; wz = cwz / l
	vx = 0; vz = 0; vy = 0
	onG = false; dive = false; usedDbl = false; runT = 0
	G.sfx.play("grab")

## the little things that make moving feel good
func _feel(dt: float, hs: float, g2: float, surf: float) -> void:
	# a short hop if you let go of Space early (a big cut to the climb, not just more gravity)
	if jump_held:
		if vy <= 0 or onG or swim or climb: jump_held = false
		elif not G.key(KEY_SPACE):
			if vy > 3: vy *= .5
			jump_held = false
	puff_cd = maxf(0, puff_cd - dt)
	var dusty: bool = onG and not swim and not slide and not climb and not G.depot.on_boardwalk(x, z) and not (G.water_at(x, z).size() > 0 and G.water_at(x, z)[0] > g2 + .03)
	var col = Fx.SAND if -g2 < 200 else Fx.DUST
	if dusty and puff_cd <= 0:
		var dir := atan2(vx, vz)
		var turn := absf(atan2(sin(dir - prev_dir), cos(dir - prev_dir)))
		var start := prev_hs < 1.0 and hs > 2.5
		var skid := prev_hs > 5.0 and hs < prev_hs - 18 * dt and not _moving_keys()
		var sharp := hs > 4.0 and prev_hs > 4.0 and turn > .5
		if start or skid or sharp:
			puff_cd = .25
			var back := Vector3(-sin(dir), 0, -cos(dir))
			var n := 10 if skid or sharp else 7
			for i in n:
				var sv := (back if start else -back) * (1.5 + rnd() * 2) + Vector3((rnd() - .5) * 2.5, .8 + rnd() * 1.2, (rnd() - .5) * 2.5)
				emit(Vector3(x, g2 + .06, z) + back * (.2 if start else -.25), sv, .55, .2 + rnd() * .1, col, -3, 2.5)
			if skid: G.sfx.step("sand", 1)
	if hs > .5: prev_dir = atan2(vx, vz)
	prev_hs = hs
	# dripping after you climb out of the water
	if wet_t > 0:
		wet_t -= dt
		if randf() < dt * 14 * minf(1, wet_t / 3):
			emit(Vector3(x + (rnd() - .5) * .6, y + .4 + rnd() * 1.2, z + (rnd() - .5) * .6), Vector3((rnd() - .5) * .3, -.5, (rnd() - .5) * .3), .6, .07, Fx.WATER, -14, .2)
	# a wake behind you when you swim at the surface
	if swim and y > surf - 1.6 and hs > 1.5:
		wake_t -= dt
		if wake_t <= 0:
			wake_t = .07
			var f := Vector3(sin(face), 0, cos(face))
			var r := Vector3(cos(face), 0, -sin(face))
			for s in [-1, 1]:
				emit(Vector3(x, surf + .05, z) - f * .5 + r * s * .35, r * s * (1.2 + hs * .15) - f * .4 + Vector3(0, .3, 0), .9, .22, Fx.FOAM, -1, 1.5)
			if randf() < .3: G.fx.ripple(Vector3(x, surf + .02, z) - f * .6, 1.6 + hs * .1, 1.4, .35)

func _moving_keys() -> bool:
	return G.key(KEY_W) or G.key(KEY_A) or G.key(KEY_S) or G.key(KEY_D) or G.key(KEY_UP) or G.key(KEY_DOWN) or G.key(KEY_LEFT) or G.key(KEY_RIGHT)

func emit(p: Vector3, v: Vector3, life: float, size: float, col, grav := -14.0, drag := 1.2, fade := 1) -> void:
	G.fx.emit(p, v, life, size, col, grav, drag, fade)

func rnd() -> float: return randf()

func update(dt: float) -> void:
	var S: Dictionary = G.S
	var AN := AN()
	S.played += dt
	var ar := G.auto_rate()
	if ar > 0 and G.sea: G.credit(G.take_liters(G.sea, ar * dt), "machine")
	var q = S.pumps.size() - 1
	while q >= 0:
		var lk = G.depot.pump_lake(S.pumps[q])
		if lk == null:
			S.fpCleared = int(S.get("fpCleared", 0)) + 1
			# with the Pump Network, it walks on to the next lake in the same region
			var nxt = null
			var rk: String = S.pumps[q].get("rk", "")
			if S.get("pumpNet", false) and rk != "":
				var v0 := int(S.pumps[q].v)
				nxt = Regions.next_lake_in_region(rk, Vector2(G.vX(v0), G.vZ(v0)))
			if nxt != null:
				var c: int = G.lake_deep_cell(nxt)
				S.pumps[q] = {"v": _edge_cell(nxt, G.vX(c), G.vZ(c)), "rk": rk}
				G.depot.sync_pumps()
				G.say("A lake ran dry. The networked field pump moved on to the next lake in the region.", 4)
			else:
				S.pumps.remove_at(q)
				G.say("A lake ran dry. Its field pump came back to you.", 4)
		else:
			G.credit(G.take_liters(lk, G.field_pump_liters(lk, dt)))
		q -= 1
	if ride != null: # riding: the zip line, the chute or the boat is in charge of where you are
		if ride is Dictionary: G.rides.drive(self, dt)
		else: ride.drive(self, dt)
		e_tap = false
		if ride != null: return
	var busy: bool = dump > 0 or G.menu_open
	if relax != null: # lounging in a beach chair: get up with E, a move key or Space
		var up := not busy and (e_tap or jump_buf > 0 or G.key(KEY_W) or G.key(KEY_S) or G.key(KEY_A) or G.key(KEY_D) or G.key(KEY_UP) or G.key(KEY_DOWN) or G.key(KEY_LEFT) or G.key(KEY_RIGHT))
		e_tap = false; jump_buf = 0
		if up:
			var c: Dictionary = relax
			G.beach.stand(self)
			x = c.x + sin(c.face) * 1.1; z = c.z + cos(c.face) * 1.1
			y = G.ground_at(x, z)
		else:
			x = relax.x; z = relax.z; y = relax.y
			face = relax.face
			vx = 0; vz = 0; vy = 0; onG = true; swim = false; scoop = false
			return
	var f := 0.0 if busy else (1.0 if G.key(KEY_W) or G.key(KEY_UP) else 0.0) - (1.0 if G.key(KEY_S) or G.key(KEY_DOWN) else 0.0)
	var r := 0.0 if busy else (1.0 if G.key(KEY_D) or G.key(KEY_RIGHT) else 0.0) - (1.0 if G.key(KEY_A) or G.key(KEY_LEFT) else 0.0)
	var mx := -sin(yaw) * f + cos(yaw) * r
	var mz := -cos(yaw) * f - sin(yaw) * r
	var ml := Vector2(mx, mz).length()
	if ml > 0:
		mx /= ml; mz /= ml
	var wa0 := G.surface_at(x, z) # the moving surface, waves and all
	var surf: float = wa0[0] if wa0.size() else -1e9
	# hanging on to a dolphin's fin: it tows you (steer with the move keys); E or Space lets go
	if hold != null:
		var let_go: bool = not busy and (e_tap or jump_buf > 0)
		e_tap = false
		if let_go or not hold.holding():
			hold.let_go()
			hold = null
			jump_buf = 0
			vy = 2.5
		else:
			hold.steer(mx * ml, mz * ml, dt)
			var hp: Vector3 = hold.hold_point()
			x = hp.x; y = hp.y; z = hp.z
			face = hold.hold_face()
			vx = 0; vz = 0; vy = 0; onG = false; on_mob = null
			swim = y < surf - .75
			scoop = false
			return
	if e_tap and not busy and G.giants and G.giants.try_grab(self):
		e_tap = false
		return
	var wasSwim := swim
	swim = not skim and not on_deck and on_mob == null and y < surf - .75
	if swim and not wasSwim and vy < -3:
		G.sfx.splash(minf(1, -vy / 22))
		G.fx.big_splash(Vector3(x, surf, z), -vy * .6)
		G.add_splash(x, z, clampf(-vy / 14, .4, 1.6))
		G.fun.on_splash()
		_cannonball(-vy)
	if not swim and wasSwim: wet_t = 7.0
	if not swim and wasSwim and vy > 3 and surf > -1e8:
		G.fx.small_splash(Vector3(x, surf, z))
		G.add_splash(x, z, .3)
		G.sfx.splash(.3)
	if swim and y > surf - 1.8 and Vector2(vx, vz).length() > 1:
		AN.wakeT -= dt
		if AN.wakeT <= 0:
			AN.wakeT = .32
			G.fx.ripple(Vector3(x, surf, z), 1.8, 1.3, .4, .3)
	if swim:
		dive = false; slide = false
		if climb: climb = false
	var gy := G.ground_at(x, z)
	var hs0 := Vector2(vx, vz).length()
	coy = .12 if onG and not steep else maxf(0, coy - dt)
	dashCD = maxf(0, dashCD - dt); dashT = maxf(0, dashT - dt); climbCD = maxf(0, climbCD - dt)
	airT = 0.0 if onG or swim or climb else airT + dt
	if not climb: wall_run = false
	# ---- E taps: the radio ----
	var tapE := e_tap
	e_tap = false
	if tapE and not busy and G.finale.near(self):
		G.finale.press(self)
		tapE = false
	# E in the air: dive (Mario Sunshine style), then belly-slide when you land
	if tapE and not busy and not onG and not swim and not climb and not dive and not slide and not jetting and airT > .05 and ride == null:
		_dive(hs0)
		tapE = false
	if tapE and not busy and G.boat and G.boat.hint(self) == "E: take the wheel":
		G.boat.take_wheel(self)
		return
	if tapE and not busy and G.rides and G.rides.try_start(self, false):
		return
	if tapE and not busy and G.events.squad_near(self):
		G.events.join_squad()
		tapE = false
	if tapE and not busy and G.events.uncle_near(self):
		G.events.talk_uncle()
		tapE = false
	if tapE and not busy and onG and not swim and G.beach.near_chair(self) != null:
		G.beach.sit(self, G.beach.near_chair(self))
		return
	if tapE and not busy and G.depot.near_radio(self):
		G.sfx.next_song()
		G.sfx.play("click")
		G.depot.radio_spin += 1.2
	# ---- Heli-brella: Space to jump, then Space again (and hold) to fly. A single jump never opens it
	if onG or swim or climb: jet_armed = false
	jetting = bool(S.jet) and jet_armed and G.key(KEY_SPACE) and not busy and not onG and not swim and not climb and not dive and not slide and fuel > 0 and (airT > .08 or vy < -1)
	if jetting:
		fuel = maxf(0, fuel - dt)
		jetIdle = 0
		if fuel <= 0: G.say("The Heli-brella ran out of charge. It recharges on the ground or while you climb.", 3)
	else:
		jetIdle += dt
		if (onG or climb or swim) and jetIdle > .5: fuel = minf(G.j_fuel_max(), fuel + G.j_recharge() * dt)
	var wasCrouch := crouch
	crouch = G.key(KEY_C) and not busy and onG and not swim and not climb and not slide and not dive and not jetting and not scoop
	if crouch and not wasCrouch:
		G.fun.on_bounce()
		G.sfx.play("crouch")
		AN.sqV -= 2.5
	if climb: # ---- climbing a cliff face ----
		var g := G.grad_at(x + wx * .5, z + wz * .5)
		var gl := g.length()
		if gl > .8:
			var nx := lerpf(wx, g.x / gl, 1 - exp(-6 * dt))
			var nz := lerpf(wz, g.y / gl, 1 - exp(-6 * dt))
			var nl := Vector2(nx, nz).length()
			if nl == 0: nl = 1
			wx = nx / nl; wz = nz / nl
		var into := mx * wx + mz * wz if ml > 0 else 0.0
		var side := -mx * wz + mz * wx if ml > 0 else 0.0
		var cs := G.climb_speed()
		wall_run = bool(S.get("wallrun", 0)) and G.key(KEY_SHIFT) and into > .3
		if wall_run: cs *= 3.0
		if jump_buf > 0 and not busy: # wall jump: kick off and away
			climb = false; climbCD = .45
			vy = G.jump_v() * .9; vx = -wx * 6.5; vz = -wz * 6.5
			face = atan2(-wx, -wz)
			jump_buf = 0
			AN.sqV += 4
			G.sfx.play("jump")
			for i in 10: emit(Vector3(x, y + .4, z), Vector3((rnd() - .5) * 2 - wx * 2, rnd() * 2, (rnd() - .5) * 2 - wz * 2), .5, .18, Fx.DUST, -4, 2)
		elif into < -.5: # let go
			climb = false; climbCD = .35
			vx = -wx * 2; vz = -wz * 2; vy = 0
		else:
			vy = cs if into > .3 else 0.0
			vx = -wz * side * cs * .8; vz = wx * side * cs * .8
			var mv := absf(vy) + absf(side) * cs * .8
			climbPh += dt * (mv * 2.4 if not wall_run else 15.0)
			face = G.ang_lerp(face, atan2(wx, wz), 1 - exp(-12 * dt))
			AN.climbSnd -= dt * (mv if not wall_run else 9.0)
			if AN.climbSnd <= 0:
				AN.climbSnd = 1.1
				G.sfx.step("rock", 1)
				if wall_run:
					for i in 3: emit(Vector3(x + wx * .3, y + .1, z + wz * .3), Vector3((rnd() - .5) * 2 - wx * 1.5, -1 - rnd(), (rnd() - .5) * 2 - wz * 1.5), .7, .16, Fx.DUST, -6, 1.5)
				emit(Vector3(x + wx * .2, y + 1.2, z + wz * .2), Vector3((rnd() - .5) * .8, -.5, (rnd() - .5) * .8), .6, .12, Fx.DUST, -8, 1)
	elif slide: # ---- belly slide: friction, gravity pulls you downhill, gentle steering ----
		slideT += dt
		var fr := maxf(1.2, 6 - 1.6 * S.slick)
		var pull = 22.0 + 9 * S.slick
		var g := G.grad_at(x, z)
		# a slide wears out: after a couple of seconds the friction builds, and the downhill boost fades,
		# so even a kilometre-long slope (or a slick belly on the flat) brings you to a stop
		var tire := clampf((slideT - 2.0) / 4.0, 0, 1)
		if not skim:
			# gravity along the slope: steeper hills pull harder, and going downhill there's little friction
			vx -= g.x * pull * (1 - .7 * tire) * dt; vz -= g.y * pull * (1 - .7 * tire) * dt
			var downhill := -(vx * g.x + vz * g.y) / maxf(.001, Vector2(vx, vz).length())
			if downhill > .05: fr *= lerpf(clampf(1 - downhill * 2.5, .15, 1), 1.0, tire)
		fr *= 1 + 3 * tire
		# pull back against the way you're going to brake hard
		if ml > 0 and (mx * vx + mz * vz) < -.5 * Vector2(vx, vz).length(): fr += 30
		var sp := Vector2(vx, vz).length()
		var ns := maxf(0, sp - fr * dt)
		if sp > 0:
			vx *= ns / sp; vz *= ns / sp
		sp = ns
		var steer := -r * 1.6 * dt
		var c := cos(steer)
		var s := sin(steer)
		var nvx := vx * c - vz * s
		var nvz := vx * s + vz * c
		vx = nvx; vz = nvz
		if sp > 75:
			vx *= 75 / sp; vz *= 75 / sp
		if sp > 25 and onG and randf() < dt * 20: G.cam_shake = maxf(G.cam_shake, .05)
		if sp > .5: face = G.ang_lerp(face, atan2(vx, vz), 1 - exp(-10 * dt))
		AN.slideSnd -= dt
		if AN.slideSnd <= 0 and onG:
			AN.slideSnd = .11
			G.sfx.play("slide")
		if onG and randf() < dt * 30: emit(Vector3(x - sin(face) * .6, y + .05, z - cos(face) * .6), Vector3((rnd() - .5) * 2, 1 + rnd(), (rnd() - .5) * 2), .5, .2, Fx.FOAM if skim else (Fx.SAND if -gy < 200 else Fx.DUST), -6, 2)
		var get_up: bool = tapE or G.key(KEY_C) # (E or C: get up off your belly, keeping a bit of the speed)
		if get_up and not jump_buf > 0:
			tapE = false
			vx *= .35; vz *= .35
			AN.sqV += 2
		if sp < 1.4 or jump_buf > 0 or get_up:
			slide = false; skim = false
			if jump_buf > 0:
				jump_buf = 0
				vy = G.jump_v() * .8
				onG = false
				AN.sqV += 4
				G.sfx.play("jump")
	else: # ---- normal movement ----
		var sp := speed() * (G.swim_mult() if swim else 1.0) * (.25 if scoop else 1.0) * (.4 if crouch else 1.0)
		if jetting: sp = maxf(sp, G.base_speed()) * G.j_h_mult()
		if ml > 0 and onG and not swim and not steep:
			var g1 := G.ground_at(x + mx * .8, z + mz * .8)
			var sl := (g1 - gy) / .8
			sp *= clampf(1 - sl * .32, .45, 1.15)
		if dive: sp = 0
		var acc := 0.0 if dive else ((14.0 if ml > 0 else 11.0) if onG or swim else (7.0 if jetting else 4.0))
		if steep: # too steep to stand on: you slide down it
			var g := G.grad_at(x, z)
			var gl := g.length()
			if gl == 0: gl = 1
			vx -= g.x / gl * 24 * dt; vz -= g.y / gl * 24 * dt
			vx *= exp(-.6 * dt); vz *= exp(-.6 * dt)
		elif not dive and dashT <= 0:
			vx = G.damp(vx, mx * sp, acc, dt); vz = G.damp(vz, mz * sp, acc, dt)
		elif dashT > 0:
			vx *= exp(-1.5 * dt); vz *= exp(-1.5 * dt)
		if ml > 0 and not dive and not steep: face = G.ang_lerp(face, atan2(mx, mz), 1 - exp(-14 * dt))
		if sprinting() and (onG or swim) and ml > 0 and not scoop and not crouch: runT += dt
		else: runT = maxf(0, runT - dt * 4)
		if turbo_mult() > 1.12 and randf() < dt * 25: emit(Vector3(x + (rnd() - .5), y + .3 + rnd() * 1.2, z + (rnd() - .5)), Vector3(-vx * .3, 0, -vz * .3), .25, .08, Fx.SPEED, 0, 0)
	if swim:
		var up := G.key(KEY_SPACE) and not busy
		var dn := (G.key(KEY_C) or G.key(KEY_CTRL)) and not busy
		var pm = (1 + .3 * S.prop) * (1.4 if sprinting() else 1.0)
		vy += -5 * dt
		if up: vy += 20 * pm * (1 + .35 * S.floaty) * dt
		if dn: vy -= 16 * pm * (1 + .35 * S.ballast) * dt
		vy *= exp(-2.2 * dt)
		if up and y > surf - 1.4: vy = maxf(vy, 7.5)
		if randf() < dt * (20.0 if S.prop and (hs0 > 1 or up or dn) else 5.0): emit(Vector3(x + (rnd() - .5) * .4, y + 1.4, z + (rnd() - .5) * .4), Vector3(-sin(face) * (2.0 if S.prop else 0.0), 1.2, -cos(face) * (2.0 if S.prop else 0.0)), 2, .12, Fx.BUBBLE, 1.5, .5)
	elif not skim and not climb:
		vy -= (52.0 if vy > 0 and not G.key(KEY_SPACE) and not dive else 30.0) * dt
		if jetting:
			var capv := G.j_up_max()
			if vy < capv: vy = minf(capv, vy + (30 + G.j_thrust()) * dt)
		vy = maxf(vy, -90) # terminal velocity
		if jump_buf > 0 and not busy and not slide and not dive:
			if coy > 0:
				vy = G.jump_v(); coy = 0; jump_buf = 0; onG = false
				jump_held = true
				G.fun.on_bounce()
				AN.sqV += 5
				G.sfx.play("jump")
				feet_prints()
				for i in 8: emit(Vector3(x, y + .05, z), Vector3((rnd() - .5) * 3, 1 + rnd(), (rnd() - .5) * 3), .5, .18, Fx.DUST, -4, 2)
			elif S.dbl and not usedDbl and not steep:
				vy = G.jump_v() * .9; usedDbl = true; jump_buf = 0
				AN.flip = 1
				G.sfx.play("flip")
				for i in 14: emit(Vector3(x, y + .3, z), Vector3((rnd() - .5) * 4, -1 - rnd() * 2, (rnd() - .5) * 4), .5, .18, Fx.FOAM, -2, 2)
				jet_armed = bool(S.jet) # keep holding Space after the double jump to fly on
			elif S.jet and not climb and not swim and not dive:
				# Space again in the air: hold it and the Heli-brella lifts you
				jump_buf = 0
				jet_armed = true
			else: jump_buf = 0 # (diving is E in the air now)
	if jetting:
		AN.jetSnd -= dt
		if AN.jetSnd <= 0:
			AN.jetSnd = .075
			G.sfx.play("jet")
	# ---- move, without walking up cliffs: you're blocked, and can climb ----
	var oldVy := vy
	var px := x
	var pz := z
	var blocked := false
	var nx := x + vx * dt # (no edges: the world loops, main.gd moves you across)
	var nz := z + vz * dt
	if not fits(nx, nz):
		blocked = true
		if fits(nx, z):
			nz = z; vz *= .3
		elif fits(x, nz):
			nx = x; vx *= .3
		else:
			nx = x; nz = z
			if not climb:
				vx = 0; vz = 0
				if slide or dive:
					slide = false; dive = false; skim = false
					AN.ouch = .6
					G.sfx.play("boing")
	x = nx; z = nz; y += vy * dt
	if climb: # stay pressed against the face as you climb, and pull yourself over the top
		for d in [.3, .15, .07, .03]:
			var ax: float = x + wx * d
			var az: float = z + wz * d
			if fits(ax, az):
				x = ax; z = az
				break
		y = maxf(y, G.ground_at(x, z))
		var ahead := G.ground_at(x + wx * .7, z + wz * .7)
		if ahead < y + .25:
			var into := mx * wx + mz * wz if ml > 0 else 0.0
			climb = false; climbCD = .25
			if into > .3:
				vy = 5; vx = wx * 3.5; vz = wz * 3.5
				AN.sqV += 3
				G.sfx.play("jump")
			else:
				vx = 0; vy = 0; vz = 0
	# grab a wall you're pushing into (on the ground, falling past it, or when the Heli-brella runs dry)
	if not climb and blocked and ml > 0 and not swim and not dive and not slide and not skim and climbCD <= 0 and not jetting:
		var g := G.grad_at(x + mx * .6, z + mz * .6)
		var gl := g.length()
		var cwx := g.x / gl if gl > .5 else mx
		var cwz := g.y / gl if gl > .5 else mz
		if mx * cwx + mz * cwz > .35: start_climb(cwx, cwz)
	if not climb and steep and ml > 0 and climbCD <= 0 and not swim:
		var g := G.grad_at(x, z)
		var gl := g.length()
		if gl == 0: gl = 1
		if (mx * g.x + mz * g.y) / gl > .35: start_climb(g.x, g.y)
	# solid things: rocks, posts, the counter, the depot, creatures
	var RR := .4
	for c in G.cols_at(x, z):
		if y >= c.top - .35 or y + 1.6 < c.y0: continue
		var d: float = G.col_dist(c, x, z) - RR
		if d >= 0: continue
		# swimming into a whale's flank near the surface: haul yourself up onto its back
		if swim and c.get("climb", false) and c.top - y < 2.8 and ml > 0:
			y = c.top + .02; vy = 0; swim = false; onG = true
			G.sfx.play("jump")
			continue
		var cnx := 0.0
		var cnz := 0.0
		if c.has("r"):
			cnx = x - c.x; cnz = z - c.z
		else:
			var ddx: float = absf(x - c.x) - c.hx
			var ddz: float = absf(z - c.z) - c.hz
			if ddx > 0 or ddz > 0:
				cnx = x - clampf(x, c.x - c.hx, c.x + c.hx); cnz = z - clampf(z, c.z - c.hz, c.z + c.hz)
			elif ddx > ddz:
				cnx = signf(x - c.x) if x != c.x else 1.0; cnz = 0
			else:
				cnx = 0; cnz = signf(z - c.z) if z != c.z else 1.0
		var l := Vector2(cnx, cnz).length()
		if l == 0: l = 1
		cnx /= l; cnz /= l
		x -= cnx * d; z -= cnz * d
		var vn := vx * cnx + vz * cnz
		if vn < 0:
			if (slide or dive) and -vn > 10:
				slide = false; dive = false; skim = false
				AN.ouch = .6
				G.sfx.play("boing")
				G.cam_shake = .2
			vx -= cnx * vn; vz -= cnz * vn
	if G.caves: G.caves.collide(self) # (a sea cave's ceiling, or its roof)
	var g2 := G.floor_at(x, z, y)
	var deck_h: float = G.boat.deck_at(x, z) if G.boat else -INF
	var deck_here := deck_h > g2 and deck_h <= y + .45
	if deck_here: g2 = deck_h
	var wa2 := G.water_at(x, z)
	var surf2: float = wa2[0] if wa2.size() else -1e9
	var wasOn := onG
	var hd := Vector2(x - px, z - pz).length()
	if climb:
		onG = false
	elif (slide or dive) and S.skim and surf2 > g2 + .3 and y <= surf2 + .05 and Vector2(vx, vz).length() > 7: # skimming: a fast slide rides on the water
		if not slide: slideT = 0.0
		y = surf2; vy = 0; onG = true; skim = true; slide = true; dive = false
		AN.skimT -= dt
		if AN.skimT <= 0:
			AN.skimT = .14
			G.fx.ripple(Vector3(x, surf2, z), 1.4, .9, .45, .2)
		if randf() < dt * 40: emit(Vector3(x, surf2 + .05, z), Vector3((rnd() - .5) * 3, 2 + rnd() * 2, (rnd() - .5) * 3), .6, .2, Fx.FOAM, -12)
	else:
		if skim: skim = false
		if y <= g2:
			y = g2
			if not wasOn and not swim and airT > .3 and (dive or oldVy < -5):
				var imp := maxf(0, -oldVy)
				var dsoil := -g2 < 200
				if dive:
					dive = false; slide = true; slideT = 0.0
					AN.sqV -= 2
					G.sfx.land(maxf(6, imp * .6))
					for i in 20: emit(Vector3(x, g2 + .05, z), Vector3((rnd() - .5) * 4 + vx * .2, 1 + rnd() * 2, (rnd() - .5) * 4 + vz * .2), .6, .24, Fx.SAND if dsoil else Fx.DUST, -5, 2)
				else:
					AN.sqV -= minf(imp, 40) * .32
					G.sfx.land(imp)
					feet_prints()
					if imp > 22:
						AN.ouch = .9
						G.sfx.play("boing")
					var n := int(minf(70, 14 + imp))
					for i in n:
						var a := rnd() * TAU
						var sp := 2 + minf(imp, 60) * .15
						emit(Vector3(x + cos(a) * .3, g2 + .05, z + sin(a) * .3), Vector3(cos(a) * sp, .6 + rnd() * (4.0 if imp > 40 else 1.0), sin(a) * sp), .5 + (.5 if imp > 40 else 0.0), .22, Fx.SAND if dsoil else Fx.DUST, -3, 3)
					if imp > 14: G.cam_shake = minf(.6, imp / 90)
			if vy < 0: vy = 0
			onG = true; usedDbl = false
		elif wasOn and vy <= 0 and y - g2 < .08 + G.STEEP * hd and not swim:
			y = g2; onG = true
		else:
			onG = false
	on_deck = deck_here and onG
	if G.boat: G.boat.carry(self, on_deck)
	on_mob = null
	if onG and not on_deck: # standing on a creature's back? (giants.gd moves you with it)
		for c in G.cols_at(x, z):
			if c.has("mob") and absf(c.top - y) < .08 and G.col_dist(c, x, z) < 0:
				on_mob = c.mob
				break
	steep = not deck_here and not swim and not slide and not skim and not climb and y - g2 < .5 and g2 <= G.ground_at(x, z) + .05 and G.slope_at(x, z) > G.STEEP
	if steep:
		var g := G.grad_at(x, z)
		var gl := g.length()
		if gl == 0: gl = 1
		wx = g.x / gl; wz = g.y / gl
	rest = swim and y <= g2 + .08 and Vector2(vx, vz).length() < 1
	# footsteps
	var hs := Vector2(vx, vz).length()
	_feel(dt, hs, g2, surf)
	if not slide and not dive and not climb: walk += hs * dt * (1.2 if swim else 2.3)
	var stepI := floori(walk / PI)
	if stepI != AN.lastStepI:
		AN.lastStepI = stepI
		if onG and not swim and not slide and not steep and hs > 1.2:
			var side := 1 if stepI % 2 else -1
			var ffx := x + cos(face) * .19 * side
			var ffz := z - sin(face) * .19 * side
			var wf := G.water_at(ffx, ffz)
			var wet: bool = wf.size() > 0 and wf[0] > g2 + .03
			var onTop := g2 > G.ground_at(x, z) + .05
			var board: bool = G.depot.on_boardwalk(x, z)
			var kind := "water" if wet else ("wood" if board else ("rock" if onTop or G.rock_at(x, z) > .45 else "sand"))
			G.sfx.step(kind, side)
			if wet: G.fx.small_splash(Vector3(ffx, wf[0], ffz))
			elif wet_t > 0 and (board or onTop): G.fx.footprint(ffx, ffz, face, g2) # wet prints on the boards and rocks
			elif not board and not onTop:
				G.fx.footprint(ffx, ffz, face)
				for i in 3: emit(Vector3(ffx, g2 + .05, ffz), Vector3((rnd() - .5) * 1.2, .4 + rnd() * .6, (rnd() - .5) * 1.2), .45, .16, Fx.SAND if -g2 < 200 else Fx.DUST, -2, 2.5)
	# ---- E: pour at the depot, otherwise pump ----
	var lk = reach_lake()
	var near := at_depot()
	var keyE := G.key(KEY_E)
	if dump > 0:
		dump -= dt
		if dump <= 0: finish_dump()
	elif S.carry > 0 and near and not slide and not dive and not climb and not G.depot.near_radio(self) and keyE and not G.menu_open:
		start_dump(false)
	# the Drain Cart: stand on its grate and your tank empties down its hose into the depot, as fast
	# as its pump allows
	draining = S.carry > 0 and dump <= 0 and not swim and G.relay != null and G.relay.on_grate(self)
	if G.relay: G.relay.draining = draining
	if draining:
		var a := minf(S.carry, G.relay.flow_rate() * dt)
		S.carry -= a
		if S.carry < G.cap() * .002:
			a += S.carry
			S.carry = 0.0
		drain_pay += G.credit(a)
		drain_got += a
		G.relay.drain_fx(dt)
		drain_snd -= dt
		if drain_snd <= 0:
			drain_snd = .16
			G.sfx.play_at("scoop", .55, .7 + randf() * .2)
		if S.carry <= 0:
			AN().happy = 1.4
			G.sfx.coin()
			G.fun.on_pour()
			G.popup("+" + G.load_txt(drain_got) + " · +" + G.RD + G.money(drain_pay))
			G.depot.money_pop(drain_pay)
			drain_got = 0.0
			drain_pay = 0.0
	var want_scoop: bool = not G.clean and dump <= 0 and keyE and not G.menu_open and lk != null and not G.depot.near_radio(self) and not slide and not dive and not climb and not jetting and not (near and S.carry > 0) and not (G.relay and G.relay.held) and S.carry < G.cap()
	scoop = want_scoop and S.arm > 0
	_dunk(dt, want_scoop and S.arm == 0, lk)
	if scoop:
		var amt := minf(G.cap() - S.carry, G.fill_rate() * dt)
		S.carry += G.take_liters(lk, amt)
		# Lucky Gulp: now and then five seconds' worth shoots straight to the depot, paid double; your
		# own tank keeps filling as normal (so it never stops you pumping)
		if randf() < G.crit_chance() * dt:
			var gulp := G.take_liters(lk, G.fill_rate() * 5)
			G.fx.big_splash(src_pt, 6)
			G.add_splash(src_pt.x, src_pt.z, .7)
			G.overflow(gulp, 2.0)
		if G.cap() - S.carry < G.cap() * .004:
			S.carry = G.cap(); scoop = false
			AN.happy = 1
			G.popup("Full!")
		scoop_tick -= dt
		if scoop_tick <= 0:
			scoop_tick = .11
			G.sfx.play("scoop")
		# the water lifts out of the sea a little way in front of you (not at your feet)
		var want := .5 + 1.5 * (.5 + .5 * sin(G.time * .8) * cos(G.time * .37))
		var best := 0.0
		var found := false
		var dd := want
		for qi in 5: # the wandering distance if there's water there, else the nearest spot that has some
			var cand = [want, 2.0, 1.4, 1.0, .5][qi]
			var sw := G.surface_at(x + sin(face) * cand, z + cos(face) * cand)
			if sw.size() and sw[0] > G.ground_at(x + sin(face) * cand, z + cos(face) * cand) + .05:
				dd = cand
				best = sw[0]
				found = true
				break
		src_d = G.damp(src_d, dd, 4, dt)
		var tgt := Vector3(x + sin(face) * src_d, best, z + cos(face) * src_d) if found else reach_pt
		src_pt = tgt if src_pt == Vector3.ZERO or src_pt.distance_to(tgt) > 4 else src_pt.lerp(tgt, 1 - exp(-10 * dt))
		var hp: Vector3 = G.robot.hand_pos()
		for i in (3 if S.arm else 2):
			var sx := src_pt.x + (rnd() - .5) * .6
			var sz := src_pt.z + (rnd() - .5) * .6
			var sy := maxf(src_pt.y, G.ground_at(sx, sz)) + .05
			var tt := .22 + rnd() * .12
			emit(Vector3(sx, sy, sz), Vector3((hp.x - sx) / tt, (hp.y - sy) / tt, (hp.z - sz) / tt), tt, .13, Fx.FOAM if rnd() < .4 else Fx.WATER, 0, 0)
	if S.portal and G.key(KEY_Q) and not G.menu_open and S.carry > 0 and dump <= 0 and not portal_warned:
		if S.carry < G.cap() * .5:
			G.say("The Pocket Portal needs at least half a tank to open.", 2.5)
			portal_warned = true
		else:
			finish_dump()
			for i in 30: emit(Vector3(x, y + 1, z), Vector3((rnd() - .5) * 4, rnd() * 4, (rnd() - .5) * 4), .7, .2, [.7, .5, 1], -2, 2)
	if not G.key(KEY_Q): portal_warned = false
	G.depot.update_secrets(dt, self)
	# the hull creaks under the pressure as you go deeper: every 100 m, and now and then on the way down
	var dm := floori(-y / 100)
	if -y > 50 and vy < -1 and dm > creak_mark:
		creak_mark = dm
		G.sfx.play("creak")
	elif dm < creak_mark - 1: creak_mark = dm
	if -y > 80 and vy < -2 and randf() < dt * .05: G.sfx.play("creak")
	var myM := -y
	if myM > S.maxDepth:
		var old: float = S.maxDepth
		S.maxDepth = myM
		G.sfx.depth_unlocks(old, myM)
	var seaM: float = -G.sea.L if G.sea else G.MAXD_M
	while S.news < G.NEWS.size() and seaM >= G.NEWS[S.news][0]:
		G.say(G.NEWS[S.news][1], 7)
		S.news += 1
	jump_buf = maxf(0, jump_buf - dt) # count down after use so a press is never lost
