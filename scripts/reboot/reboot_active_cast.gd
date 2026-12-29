extends RefCounted
## 施放时锁定鼠标方向或落点，连射从移动中的虫头发出。场地与视觉共用同一组战斗实体。
const Flight = preload("res://scripts/reboot/reboot_active_flight.gd")
const SOUNDS := {
	"spine_lance":"lance", "saw_wheel":"blade", "pincer_cleave":"cleave",
	"arc_chain":"arc", "arc_orb":"arc", "prism_beam":"laser",
	"acid_trail":"spore", "spore_pod":"spore", "venom_needles":"needle",
	"hunter_wasp":"swarm", "specimen_pin":"pin", "bone_sentry":"pin",
	"magma_spray":"flame", "fireball":"fireball", "fire_pillar":"pillar",
	"water_jet":"jet", "whirlpool":"tide", "bubble_prison":"bubble",
}

static func fire(run, active, c: Dictionary):
	var a: Vector2 = c.start
	var aim: Vector2 = c.axis
	var side := aim.orthogonal()
	var b: Vector2 = c.target
	var dist := a.distance_to(b)
	var w = run.weapons
	var flight = active.flight
	run.play_sfx(SOUNDS[c.id])
	run.shake(0.17)
	match c.id:
		"spine_lance":
			for sign_dir in ([-1, 1] if c.evo else [0]):
				var start := Flight.limit_point(run, a, a + side * (float(sign_dir) * 20.0))
				flight.launch(c, "lance", "lance", start, aim, 1120.0, 23.0 * c.area, c.reach, 0.72 if c.evo else 1.0)
		"saw_wheel":
			for sign_dir in ([-1, 1] if c.evo else [0]):
				var saw: Dictionary = flight.launch(c, "saw", "saw", a, aim, 780.0, 34.0 * c.area, dist, 0.7 if c.evo else 1.0)
				saw.axis = aim
				saw.side = float(sign_dir) * minf(dist * 0.22, 58.0)
				saw.length = dist
		"pincer_cleave":
			_cut(run, a, aim, c.reach, 1.22, c.damage, c.evo)
			if c.master:
				_cut(run, a, -aim, c.reach * 0.83, 1.02, c.damage * 0.85, c.evo)
			if c.evo:
				active.pending.append({"data":c, "index":1, "at":run.elapsed + 0.16})
		"arc_chain":
			_thunder(run, c)
		"arc_orb":
			var storm := {"pos":b, "radius":121.0 * c.area, "damage":c.damage, "evo":c.evo,
				"left":7 if c.master else 5, "tick":0.0, "angle":aim.angle(), "orbs":[]}
			active.storms.append(storm)
			storm_step(run, storm, 0.0)
		"prism_beam":
			for sign_dir in [-1, 1]:
				var from := Flight.limit_point(run, a, a + side * (float(sign_dir) * minf(64.0, dist * 0.42)))
				_ray(run, c, from, from.direction_to(b), c.reach, 1.0)
			if c.master:
				_ray(run, c, a, aim, c.reach, 0.68)
			_blast(run, c, b, "shock", "arc", 78.0, 0.7)
			if c.evo:
				for angle in [-1.16, -0.60, 0.60, 1.16]:
					_ray(run, c, b, aim.rotated(angle), minf(c.reach * 0.47, 280.0), 0.46)
		"acid_trail":
			var count := maxi(1, ceili(dist / 77.0))
			var group := {}
			for i in count:
				var spot := a.lerp(b, float(i + 1) / count)
				Flight.acid(run, spot, 62.0 * c.area, c.damage, 3.35 if c.master else 2.35, c.evo)
				w.pools.back().group = group
			if c.evo:
				_blast(run, c, b, "splash", "venom", 154.0, 3.1)
		"spore_pod":
			var pod: Dictionary = flight.launch(c, "spore", "pod", a, aim, 705.0, 24.0 * c.area, dist)
			pod.payload = "pod"
		"venom_needles", "water_jet":
			volley(run, active, c, 0)
			for i in range(1, 3 if c.master else 2):
				active.pending.append({"data":c, "index":i, "at":run.elapsed + (0.19 if c.id == "water_jet" else 0.125) * i})
		"hunter_wasp":
			var victim := Flight.nearest(run, b, 165.0)
			if not victim.is_empty():
				victim.wasp_mark = 3.0
				w._burst("crown", victim.pos, 58.0, 0.29, c.evo)
			var count := 6 if c.master else 4
			for i in count:
				var dir := aim.rotated((float(i) / (count - 1) - 0.5) * 1.36)
				var bee: Dictionary = flight.launch(c, "wasp", "wasp", a, dir, 616.0, 13.0, c.reach + 300.0)
				bee.homing = 11.0
				bee.target = victim
		"specimen_pin":
			_pins(run, c, side, false)
			if c.evo:
				_pins(run, c, aim, true)
		"bone_sentry":
			var count := 3 if c.evo else 2
			for i in count:
				var pos := Flight.limit_point(run, b, b + side.rotated(i * TAU / count) * 107.0, 12.0)
				var interval := 0.34
				var duration := interval * (4 if c.master else 3)
				w.sentries.append({"owner":{}, "pos":pos, "art":"choir_e" if c.evo else "choir",
					"life":duration, "max_life":duration, "tick":0.045, "interval":interval,
					"shots":1, "reach":340.0, "damage":c.damage, "color":Color("#ffcf66"),
					"explode_end":false, "area":c.area, "zone":"active", "focus":b})
				w._burst("pulse", pos, 52.0, 0.28, c.evo)
		"magma_spray":
			var duration := 1.28 if c.evo else 0.70
			var flame: Dictionary = w.elements._field("flame", a, duration, c.reach, c.damage, c.evo, "active")
			flame.merge({"angle":aim.angle(), "sweep":aim.angle() - 0.74, "span":0.0, "width":0.38 * c.area, "interval":0.092})
		"fireball":
			var meteor: Dictionary = flight.launch(c, "fireball", "fireball", a, aim, 836.0, 24.0 * c.area, dist)
			meteor.payload = "meteor"
		"fire_pillar":
			var count := clampi(ceili(dist / 104.0), 1, 5)
			for i in 5:
				var point := a.lerp(b, float(i + 1) / 5.0)
				_pillar(run, c, point, 0.08 + i * 0.105, 77.0, minf(1.0, 0.3 + count * 0.14))
			if c.master:
				_pillar(run, c, b, 0.72, 137.0, 1.55)
			if c.evo:
				for i in [-2, -1, 1, 2]:
					var wing := b + side * float(i) * 98.0
					if Flight.limit_point(run, b, wing).is_equal_approx(wing):
						_pillar(run, c, wing, 0.5 + absf(i) * 0.10, 85.0, 1.0)
		"whirlpool":
			var vortex: Dictionary = w.elements._field("vortex", b, 1.65, (194.0 if c.master else 152.0) * c.area, c.damage, c.evo, "active")
			vortex.merge({"pull":370.0 if c.master else 230.0, "interval":0.29, "finish":true, "tide":false})
		"bubble_prison":
			_bubbles(run, c)
	if run.cave != null and run.cave.has_method("try_break_alarm_crystal_at") and c.id in [
			"arc_chain", "arc_orb", "prism_beam", "acid_trail", "specimen_pin", "bone_sentry", "fire_pillar", "whirlpool", "bubble_prison"]:
		run.cave.try_break_alarm_crystal_at(b, 52.0)

static func volley(run, active, c: Dictionary, index: int):
	var head: Vector2 = run.centipede.head
	var axis: Vector2 = c.axis
	match c.id:
		"pincer_cleave":
			var center := Flight.limit_point(run, c.start, c.start + axis * c.reach * 0.72)
			_cut(run, center, -axis, c.reach * 0.75, 1.46, c.damage * 0.69, true)
			_blast(run, c, center, "spark", "bone", 83.0, 0.38)
		"venom_needles":
			for i in 7:
				var dir := axis.rotated(float(i - 3) * (0.101 if index == 1 else 0.151))
				var needle: Dictionary = active.flight.launch(c, "needle", "dart", head, dir, 910.0, 7.5 * c.area, c.reach)
				needle.pierce = 3 if c.evo else 1
		"water_jet":
			for i in ([-1, 0, 1] if c.evo else [0]):
				var dir := axis.rotated(float(i) * 0.31)
				var jet: Dictionary = run.weapons.elements._field("jet", head, 0.235, c.reach, c.damage * (1.0 if i == 0 else 0.58), c.evo, "active")
				jet.merge({"axis":dir, "width":float(32 if i == 0 else 20) * c.area,
					"push":280.0, "pulses":1, "seen":{}, "span":0.0})

static func _cut(run, pos: Vector2, axis: Vector2, radius: float, angle: float, damage: float, evo: bool):
	run.weapons.slash_arcs.append({"pos":pos, "angle":axis.angle(), "radius":radius, "arc":angle * 2.0,
		"art":"cleave_e" if evo else "cleave", "life":0.34, "max_life":0.34, "color":Color("#ffe296")})
	run.clear_enemy_bullets_in_arc(pos, axis, radius, angle)
	run.weapons.deal_arc_damage(run, pos, axis, radius, angle, damage, "cleave", 195.0, 1.5, "active")

static func _blast(run, c: Dictionary, pos: Vector2, art: String, family: String, radius: float, factor: float):
	run.weapons._burst(art, pos, radius * c.area, 0.41, c.evo)
	run.weapons.deal_radius_damage(run, pos, radius * c.area, c.damage * factor, family, 45.0, pos, "active")

static func _thunder(run, c: Dictionary):
	var pos: Vector2 = c.target
	var path := [pos]
	var seen := {}
	for enemy: Dictionary in run.enemies_in_radius(pos, 91.0 * c.area):
		seen[enemy.uid] = true
	_blast(run, c, pos, "thunder", "arc", 91.0, 1.0)
	for i in (7 if c.master else 4):
		var e := Flight.nearest(run, pos, 217.0, seen)
		if e.is_empty():
			break
		seen[e.uid] = true
		var next: Vector2 = e.pos
		run.weapons.deal_damage(run, e, c.damage * 0.74, "arc", 36.0, 1.0, pos, "active")
		pos = next
		path.append(pos)
	if path.size() > 1:
		run.weapons.beams.append({"pts":path, "life":0.36, "max_life":0.36, "art":"bolt_e" if c.evo else "bolt"})
	if c.evo:
		_blast(run, c, pos, "thunder", "arc", 125.0, 0.85)

static func storm_step(run, f: Dictionary, dt: float):
	f.angle += dt * 5.6
	f.tick -= dt
	f.orbs.clear()
	for i in 3:
		var p: Vector2 = Vector2(f.pos) + Vector2.from_angle(f.angle + i * TAU / 3.0) * f.radius * 0.81
		p = Flight.limit_point(run, f.pos, p)
		f.orbs.append(p)
		run.clear_enemy_bullets_in_radius(p, 40.0)
	if f.tick <= 0.0:
		f.tick += 0.32
		f.left -= 1
		run.weapons._burst("shock", f.pos, f.radius, 0.27, f.evo)
		run.weapons.deal_radius_damage(run, f.pos, f.radius, f.damage, "arc", 0.0, f.pos, "active")
		if f.left <= 0 and f.evo:
			run.weapons._burst("thunder", f.pos, f.radius * 1.22, 0.47, true)
			run.weapons.deal_radius_damage(run, f.pos, f.radius * 1.22, f.damage * 2.5, "arc", 145.0, f.pos, "active")

static func _ray(run, c: Dictionary, origin: Vector2, axis: Vector2, length: float, factor: float):
	var end := Flight.limit_point(run, origin, origin + axis * length)
	var width := (19.0 if factor >= 0.6 else 11.0) * float(c.area)
	run.weapons.beams.append({"pts":[origin, end], "width":width, "life":0.32, "max_life":0.32,
		"split":factor < 0.6, "art":"prism_e" if c.evo else "prism"})
	if run.cave != null:
		run.cave.try_break_alarm_crystal_along(origin, end, width)
	for e in run.enemies_along_segment(origin, end, width):
		run.weapons.deal_damage(run, e, c.damage * factor, "arc", 0.0, 1.0, origin, "active")

static func _pins(run, c: Dictionary, axis: Vector2, cross: bool):
	var count := 3 if c.master else 2
	var hit := {}
	for i in range(-count, count + 1):
		if i == 0 and cross:
			continue
		var pos := Vector2(c.target) + axis * (i * 71.0)
		if not Flight.limit_point(run, c.target, pos).is_equal_approx(pos):
			continue
		run.weapons.pins.append({"pos":pos, "radius":49.0 * c.area, "damage":c.damage, "delay":0.11 + absi(i) * 0.035,
			"stay":1.95, "hold":1.12, "shred":true, "landed":false, "color":Color("#ffda8b"),
			"ring_burst":false, "evolved":c.evo, "zone":"active", "group":hit})

static func _pillar(run, c: Dictionary, pos: Vector2, delay: float, radius: float, power: float):
	var f: Dictionary = run.weapons.elements._field("pillar", pos, delay + 0.55, radius * c.area, c.damage * power, c.evo, "active")
	f.delay = delay
	f.triggered = 0

static func _bubbles(run, c: Dictionary):
	var hold := 1.65 if c.master else 1.15
	var radius := 142.0 * float(c.area)
	var w = run.weapons
	w._burst("foam", c.target, radius, 0.41, c.evo)
	var count := 0
	for enemy: Dictionary in run.enemies_in_radius(c.target, radius):
		if not Flight.targetable(run, enemy) or not Flight.limit_point(run, c.target, enemy.pos).is_equal_approx(enemy.pos):
			continue
		var lift: bool = enemy.tier not in ["boss", "elite"] and not enemy.get("fixed", false) and not enemy.has("shrine")
		if lift:
			enemy.suspended_until = maxf(float(enemy.get("suspended_until", 0.0)), run.elapsed + hold)
		else:
			w.elements._slow(enemy, hold)
		w.deal_damage(run, enemy, c.damage * 0.63, "water", 0.0, 1.0, c.target, "active")
		if count < 8 and enemy.hp > 0:
			var f: Dictionary = w.elements._field("bubble", enemy.pos, hold + count * 0.028, 59.0 * c.area, c.damage * 0.54, c.evo, "active")
			f.merge({"lift":lift, "target":enemy, "size":maxf(32.0, enemy.radius * 1.36)})
			count += 1
	if count == 0 or c.evo:
		w.elements._field("echo", c.target, hold + 0.22, radius, c.damage * 0.85, c.evo, "active")
