extends RefCounted

const Art = preload("res://scripts/combat_art.gd")
const RELAY = Color("d8adff")
const RELAY_GLOW = Color("eabaff")
const SKY = Color("79e6ff")
const CORE = Color("f0fcff")
const ARCS = ["skill_arc_a", "skill_arc_b", "skill_arc_c"]

static func paint(canvas, effect: Dictionary, visible: Rect2, elemental: bool = false):
	var bounds = Rect2(effect.pos, Vector2.ZERO).expand(effect.end).grow(effect.radius + 210.0)
	if not visible.intersects(bounds): return
	var age = 1.0 - clampf(effect.life / effect.total, 0.0, 1.0)
	var at: Vector2 = canvas.world(effect.pos)
	var end: Vector2 = canvas.world(effect.end)
	var scale: float = canvas.zoom
	var fade = 1.0 - smoothstep(.18, 1.0, age)
	var color: Color = effect.color
	match effect.kind:
		"ward_contact":
			var flash = 1.0 - smoothstep(.22, .94, age)
			var phase: float = age * effect.total + (effect.pos.x + effect.pos.y) * .021
			current(canvas, at, end, phase, 4.8 * scale, Color(color if elemental else SKY, flash))
			Art.stamp(canvas, "glint", end, Vector2(17, 27) * scale * lerpf(.86, 1.44, age),
				at.angle_to_point(end) + age, Color(CORE, flash * .92))
		"hunter_lightning":
			var flash = 1.0 - smoothstep(.06, .44, age)
			_texture_span(canvas, "skill_fork_a", at, at + Vector2(-36, -186) * scale, 116.0 * scale, Color(SKY, flash))
			_texture_span(canvas, "skill_fork_b", at, at + Vector2(67, -94) * scale, 84.0 * scale, Color(CORE, flash * .76))
			Art.stamp(canvas, "skill_discharge", at, Vector2.ONE * (105.0 + 77.0 * age) * scale, age,
				Color(SKY, fade * .90))
			Art.stamp(canvas, "skill_electric_hit", at, Vector2.ONE * (85.0 + 84.0 * age) * scale, -PI * .5, Color(Color.WHITE, fade * .70))
		"storm_network", "relay_impact", "prism_relay":
			var tint = RELAY if effect.kind != "prism_relay" else Color(effect.color).lerp(RELAY, .38)
			var edge = Color.WHITE if effect.kind == "prism_relay" else RELAY_GLOW
			if elemental:
				tint = color
				edge = color.lerp(Color.WHITE, .32)
			var frame = mini(2, floori(age * 4.0))
			_texture_span(canvas, ARCS[frame], at, end, (62.0 if effect.kind == "storm_network" else 45.0) * scale,
				Color(edge, fade))
			Art.stamp(canvas, "skill_discharge", end, Vector2.ONE * (79.0 + 29.0 * age) * scale, age,
				Color(tint, fade * .90))
		"storm_beam":
			_texture_span(canvas, "skill_ray_b", at, end, lerpf(104.0, 52.0, age) * scale, Color(color.lerp(Color.WHITE, .35) if elemental else CORE, fade))
			Art.stamp(canvas, "skill_discharge", end, Vector2.ONE * (100.0 + 44.0 * age) * scale, age,
				Color(color if elemental else SKY, fade * .80))
		"cleave_sweep", "cleave_cross":
			var frame = "skill_cleave_a" if age < .27 else "skill_cleave_b"
			var reach = at.distance_to(end)
			var center = at.lerp(end, lerpf(.46, .66, age))
			var sweep = lerpf(-.48, .46, ease(age, .65))
			if effect.kind == "cleave_cross": sweep *= -1.0
			Art.stamp(canvas, frame, center, Vector2(1.10, 1.07) * reach * lerpf(.79, 1.19, age),
				at.angle_to_point(end) + sweep, Color(color, fade))
		"jaw_open", "jaw_snap":
			var is_open = effect.kind == "jaw_open"
			var jaw_span = lerpf(2.45, 1.98, age) if is_open else lerpf(1.9, 1.55, age)
			Art.stamp(canvas, "skill_jaw_bite", at, Vector2(1.76, jaw_span) * effect.radius * scale,
				at.angle_to_point(end), Color(color, .69 + age * .31 if is_open else fade))
			if not is_open and age < .45:
				Art.stamp(canvas, "glint", at, Vector2(1.61, .62) * effect.radius * scale, at.angle_to_point(end),
					Color("ffe1cd", (1.0 - age / .45) * .75))
		"shell_shatter":
			Art.stamp(canvas, "skill_shell_crack", at, Vector2(2.3, 1.93) * effect.radius * scale * (1.0 + age * .75),
				at.angle_to_point(end) + age * .32, Color(color, fade))
			Art.stamp(canvas, "glint", at, Vector2.ONE * effect.radius * scale, PI * .25, Color("fff3ba", fade * (1.0 - age)))
		"prism_freeze", "prism_rend", "prism_venom", "poison_eruption":
			var key: String = {"prism_freeze": "skill_electric_hit", "prism_rend": "skill_cleave_b",
				"prism_venom": "skill_spore_pop", "poison_eruption": "skill_spore_pop"}[effect.kind]
			var center = at.lerp(end, .36 * age) if effect.kind == "poison_eruption" else at
			var direction = at.angle_to_point(end)
			Art.stamp(canvas, key, center, Vector2(2.05, 1.73) * effect.radius * scale * lerpf(.75, 1.3, age),
				direction, Color(color, fade))
			if effect.kind == "prism_rend":
				Art.stamp(canvas, "skill_cleave_a", center, Vector2(1.52, 1.22) * effect.radius * scale,
					direction + PI, Color(Color.WHITE, fade * .77))
		"link":
			var tint = Color(effect.color, fade * .90)
			_texture_span(canvas, "skill_tendril", at, end, 50.0 * scale, tint)
			Art.stamp(canvas, "impact", end, Vector2.ONE * (54.0 + age * 28.0) * scale, age, tint)

static func current(canvas, start: Vector2, end: Vector2, clock: float, width: float, tint: Color):
	var distance = start.distance_to(end)
	if distance <= 2.0 or tint.a <= .01: return
	var side = start.direction_to(end).orthogonal()
	var reach = minf(width * 2.5, distance * .23)
	var points = PackedVector2Array()
	var core = PackedColorArray()
	var halo = PackedColorArray()
	var hot = tint.lerp(CORE, .72)
	# Animate the curvature and move a bright pulse down the same filament.
	for i in 7:
		var u = float(i) / 6.0
		var arc = sin(clock * 19.0 - i * 2.75) * .67 + sin(clock * 31.0 + i * 4.6) * .33
		points.append(start.lerp(end, u) + side * (arc * reach * sin(PI * u)))
		var pulse = .5 + .5 * sin(clock * 17.0 - u * TAU)
		halo.append(Color(tint, tint.a * (.24 + .32 * pulse)))
		core.append(Color(hot, tint.a * (.58 + .42 * pulse)))
	Art.stroke(canvas, "nerve", points, width * 3.1, Color.WHITE, halo)
	Art.stroke(canvas, "nerve", points, width, Color.WHITE, core)

static func _texture_span(canvas, key: String, at: Vector2, end: Vector2, width: float, color: Color):
	var distance = at.distance_to(end)
	if distance < 2.0: return
	Art.stamp(canvas, key, at.lerp(end, .5), Vector2(distance * 1.08, width), at.angle_to_point(end), color)
