extends Node2D

const Land := preload("res://scripts/open_mine/mine_terrain.gd")
const Particles := preload("res://scripts/open_mine/mine_particle_pool.gd")
const GroundArt := preload("res://scripts/charcoal_art.gd")
const GroundDetail := preload("res://scripts/open_mine/mine_ground_detail.gd")
const FLOOR := preload("res://shaders/charcoal_ground.gdshader")
const SCREEN := preload("res://shaders/mine_atmosphere.gdshader")
const THEMES := ["copper", "acid", "rift", "venom", "magma"]
const PALETTES := [
	[Color("#543823"), Color("#2e221a"), .29, Vector3(.022, .017, .014), Vector3(.068, .049, .036), Vector3(1.0, .85, .62), Color("#ffcf8a")],
	[Color("#2a4224"), Color("#1d261c"), .32, Vector3(.014, .024, .017), Vector3(.044, .072, .046), Vector3(.84, .96, .72), Color("#cbf09e")],
	[Color("#1f4252"), Color("#141f2d"), .34, Vector3(.011, .019, .032), Vector3(.034, .058, .086), Vector3(.76, .93, 1.0), Color("#a8ebff")],
	[Color("#214232"), Color("#1b1a29"), .33, Vector3(.013, .023, .024), Vector3(.042, .068, .062), Vector3(.74, .98, .82), Color("#9ef2bf")],
	[Color("#4d1f14"), Color("#1f1210"), .36, Vector3(.028, .012, .010), Vector3(.088, .036, .022), Vector3(1.0, .72, .44), Color("#ff9d5c")],
]

var world
var floor_layer: ColorRect
var screen_layer: ColorRect
var floor_ink := ShaderMaterial.new()
var screen_ink := ShaderMaterial.new()
var particles := Particles.new()
var ecology := 0
var full := true
var survey_glows: Array[Dictionary] = []
var details := GroundDetail.new()
var hit_at := -INF
var hit_strength := 0.0
var hit_direction := Vector2.ZERO
var evade_at := -INF
var low_stamina := 0.0
var low_health := 0.0
var danger := 0.0
var observed: Signal
var crack_at := Vector2.ZERO
var crack_axis := Vector2.ZERO
var crack_ink := 0.0

static func ecology_for(spec: Dictionary, district: int) -> int:
	if spec.get("id", "") == "act1_02_acid": return 1
	var index := THEMES.find(spec.get("theme", ""))
	return index if index >= 0 else (0 if district == 0 else 2)

static func hardness_image(land) -> Image:
	var origin := Vector2i((land.bounds.position / Land.CELL).floor())
	var size := Vector2i((land.bounds.end / Land.CELL).ceil()) - origin
	var values := PackedByteArray()
	values.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			values[y * size.x + x] = 85 * clampi(land.rock_tier(origin + Vector2i(x, y)), 0, 3)
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, values)

func setup(owner_world):
	world = owner_world
	floor_ink.shader = FLOOR
	floor_ink.set_shader_parameter("ground_texture", GroundArt.texture("ground"))
	floor_ink.set_shader_parameter("terrain_strength", .83)
	screen_ink.shader = SCREEN
	floor_layer = _rect("MineGroundSurface", -8, floor_ink)
	add_child(details)
	add_child(particles)
	add_child(details.pools)
	screen_layer = _rect("MineScreenAtmosphere", 2, screen_ink)
	get_viewport().size_changed.connect(_fit)
	_fit()

func _rect(label: String, layer: int, ink: ShaderMaterial) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = label
	rect.z_index = layer
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = ink
	add_child(rect)
	return rect

func _fit():
	var extent := get_viewport_rect().size
	floor_layer.size = extent
	screen_layer.size = extent
	floor_ink.set_shader_parameter("viewport_size", extent)

func reset(run, spec: Dictionary):
	if is_instance_valid(observed.get_object()): observed.disconnect(_visual_event)
	observed = run.visual_event
	observed.connect(_visual_event)
	ecology = ecology_for(spec, run.district)
	var palette: Array = PALETTES[ecology]
	floor_ink.set_shader_parameter("biome_ground_a", _rgb(palette[0]))
	floor_ink.set_shader_parameter("biome_ground_b", _rgb(palette[1]))
	floor_ink.set_shader_parameter("biome_blend", palette[2])
	var fog: ShaderMaterial = world.cave_light.fog
	fog.set_shader_parameter("mine_atmosphere", true)
	fog.set_shader_parameter("mine_fog_deep", palette[3])
	fog.set_shader_parameter("mine_fog_mist", palette[4])
	fog.set_shader_parameter("mine_head_tint", palette[5])
	for layer in [world.terrain_layer.minerals, world.terrain_layer.unified_pass]:
		layer.material.set_shader_parameter("mine_mineral_sheen", true)
		layer.material.set_shader_parameter("mine_mineral_light", _rgb(palette[6]))
	particles.reset(run.cave.layout_seed, ecology)
	survey_glows.clear()
	details.reset(run.cave, spec, ecology)
	hit_at = -INF
	evade_at = -INF
	low_stamina = 0.0
	low_health = 0.0
	danger = 0.0
	crack_ink = 0.0
	set_quality(world.game.full_atmosphere)

static func _rgb(ink: Color) -> Vector3:
	return Vector3(ink.r, ink.g, ink.b)

func set_quality(complete: bool):
	full = complete
	world.cave_light.fog.set_shader_parameter("mine_rich_fog", full)
	screen_ink.set_shader_parameter("rich_atmosphere", full)
	particles.set_quality(full)
	update(0.0)

func _visual_event(kind: StringName, at: Vector2, axis: Vector2, tint: Color, subject: int):
	var run = world.game.run
	if kind == &"hurt":
		hit_at = run.elapsed
		hit_strength = clampf(.30 + subject * .025, .30, 1.0)
		hit_direction = axis
		return
	if kind == &"counter": evade_at = run.elapsed
	if not at.is_finite() or not world._visible_world().has_point(at): return
	if kind == &"block" or kind == &"flank":
		if run.elapsed - float(particles.hit_times.get(subject, -INF)) < .07: return
	var lit_at := at
	if kind in [&"dig_rock", &"hard_rock", &"blast_rock", &"rock_impact", &"sniper_wall"]: lit_at += axis * 6.0
	if not run.mine_point_lit(lit_at): return
	particles.emit_event(kind, at, axis, tint, subject, run.elapsed)

func update(dt: float):
	var run = world.game.run
	if run == null or floor_layer == null: return
	floor_ink.set_shader_parameter("camera_world", world.camera)
	floor_ink.set_shader_parameter("camera_zoom", world.zoom)
	_update_screen(run, dt)
	if run.cave.mining_active:
		crack_at = run.cave.mining_surface
		crack_axis = run.cave.mining_normal
		crack_ink = run.cave.mining_ink
	else:
		crack_ink = move_toward(crack_ink, 0.0, dt * 5.8)
	particles.begin(world, dt)
	details.update(world, particles.view, full)
	_environment_lights(run)
	_warning_lights(run)
	particles.finish(dt, run.elapsed)

func _update_screen(run, dt: float):
	low_health = move_toward(low_health, 1.0 - smoothstep(.11, .30, run.hp / maxf(1.0, run.max_hp)), dt * 5.0)
	low_stamina = move_toward(low_stamina, 1.0 - smoothstep(.02, .20, run.stamina_ratio()), dt * 4.5)
	var imminent: bool = not run.warnings.is_empty()
	danger = move_toward(danger, float(imminent), dt * 7.0)
	var hit := hit_strength * (1.0 - smoothstep(0.0, .28, run.elapsed - hit_at))
	var counter := 1.0 - smoothstep(0.0, .22, run.elapsed - evade_at)
	screen_layer.visible = full or maxf(maxf(low_health, low_stamina), maxf(hit, counter)) > .001
	world.cave_light.fog.set_shader_parameter("mine_low_stamina", low_stamina)
	if not screen_layer.visible: return
	screen_ink.set_shader_parameter("elapsed", run.elapsed)
	screen_ink.set_shader_parameter("low_stamina", low_stamina)
	screen_ink.set_shader_parameter("low_health", low_health)
	screen_ink.set_shader_parameter("danger", danger)
	screen_ink.set_shader_parameter("hit", hit)
	screen_ink.set_shader_parameter("hit_direction", hit_direction)
	screen_ink.set_shader_parameter("counter", counter)

func _environment_lights(run):
	# A pickup, a turn around a wall or a broken target must retire its light this frame.
	_scan_glows(run)
	for lamp: Dictionary in survey_glows:
		var beat := .94 + .06 * sin(run.elapsed * lamp.rate + lamp.pos.x * .017)
		var span: float = lamp.span if full else lamp.span * .78
		particles.glow(lamp.pos, Vector2.ONE * span, Color(lamp.tint, lamp.tint.a * beat), .17)
	if not full: return
	var beam: Color = PALETTES[ecology][6]
	var tip: Vector2 = run.pos + run.facing * 115.0
	particles.glow(tip, Vector2(260.0, 175.0), Color(beam, .12 - .036 * low_stamina), .05, run.facing.angle())
	for index in range(1, run.body.parts.size()):
		var part: Dictionary = run.body.parts[index]
		if part.hp <= 0.0 or (part.fusion_level < 3 and str(part.get("rune", "")).is_empty()): continue
		particles.glow(part.position, Vector2.ONE * 57.0, Color(beam, .14), .45)

func _warning_lights(run):
	if not run.combat_overhaul: return
	var drawn := 0
	var area := particles.view.grow(65.0)
	for warning: Dictionary in run.warnings:
		if warning.kind != "mine_sniper" or warning.left > .40 or warning.get("mine_cancelled", false): continue
		var shooter: Dictionary = run.actor_by_id(warning.owner)
		if shooter.is_empty() or shooter.hp <= 0.0 or not area.has_point(shooter.pos) or not run.mine_point_lit(shooter.pos): continue
		particles.glow(shooter.pos, Vector2.ONE * 56.0, Color("#ff5a4f45"), .85)
		drawn += 1
		if drawn >= 12: return
	for actor: Dictionary in run.enemies:
		if actor.hp <= 0.0 or not area.has_point(actor.pos): continue
		var fuse: float = actor.get("mine_fuse", INF)
		var linked: bool = run.tactics.warded(actor)
		if fuse > .35 and not linked: continue
		if not run.mine_point_lit(actor.pos): continue
		if linked: particles.glow(actor.pos, Vector2.ONE * 68.0, Color("#5ee6f54a"), .52)
		if fuse <= .35:
			var heat := 1.0 - clampf(fuse / .35, 0.0, 1.0)
			particles.glow(actor.pos, Vector2.ONE * lerpf(74.0, 110.0, heat), Color(Color("#ff7a38"), lerpf(.08, .28, heat)), .70)
		drawn += 1
		if drawn >= 12: return

func _scan_glows(run):
	survey_glows.clear()
	var area := particles.view.grow(170.0)
	for site: Dictionary in run.cave.sites:
		if not area.has_point(site.pos): continue
		var tint := Color.TRANSPARENT
		var span := 0.0
		match site.kind:
			"camp":
				tint = Color("#ffa25554")
				span = 248.0
			"station":
				if run.jobs.lamps.has(site.id) or (run.exploration != null and run.exploration.repaired(site.id)):
					tint = Color("#ffd58d42")
					span = 184.0
			"beacon":
				if run.chapter.beacon_lit(site.id) and run.jobs.lamps.has(site.id):
					tint = Color("#78f7db56")
					span = 196.0
			"seam":
				if run.chapter != null and not run.chapter.events.get(site.id,{}).has("sample"):
					tint = Color("#b1ef7850") if site.get("material", "") == "venom_gland" else Color("#ff873d52")
					span = 162.0
			"molt":
				if run.exploration != null and not run.exploration.claimed(site.id) and not run.exploration.molt_choices(site.id).is_empty():
					tint = Color("#8cebc73b")
					span = 150.0
			"crystal":
				if site.id == "crystal_core" and run.chapter != null:
					if not run.chapter.encounters.cargo.is_empty(): continue
				elif run.is_looted(site) or (run.chapter != null and run.chapter.claimed(site.id)):
					continue
				tint = Color("#96ebe84c")
				span = 164.0
		if span > 0.0 and run.mine_point_lit(site.pos): _add_light(site.pos, tint, span, 3.6)
	for item: Dictionary in run.finds:
		if item.kind == "pod" and area.has_point(item.pos) and run.mine_point_lit(item.pos):
			_add_light(item.pos, Color("#92edaa47"), 86.0, 4.5)
	for core: Dictionary in run.nests:
		if core.get("hp",0.0) <= 0.0 or not area.has_point(core.pos): continue
		if core.has("mine_cluster") and run.mine_point_lit(core.pos):
			_add_light(core.pos, Color("#bee5f038"), 140.0, 2.3)
		elif core.has("mine_pillar") and run.mine_point_lit(core.pos):
			_add_light(core.pos, Color("#c193ef4a"), 168.0, 2.6)
		elif core.has("mine_sac") and run.mine_point_lit(core.pos):
			_add_light(core.pos, Color("#bbdc7032"), 104.0, 3.1)
	if run.chapter != null and run.chapter.encounters.cargo_carried():
		_add_light(run.chapter.encounters.cargo_position(), Color("#b5f5eb49"), 160.0, 3.0)
	if survey_glows.size() > 8:
		survey_glows.sort_custom(func(a, b): return run.pos.distance_squared_to(a.pos) < run.pos.distance_squared_to(b.pos))
		survey_glows.resize(8)

func _add_light(at: Vector2, tint: Color, span: float, rate: float):
	survey_glows.append({"pos": at, "tint": tint, "span": span, "rate": rate})

func draw_cracks(canvas):
	if crack_ink <= .005: return
	var normal := crack_axis
	var tangent := normal.orthogonal()
	var face := crack_at - normal * 2.5
	var width: float = maxf(.8, world.zoom * (1.05 + crack_ink * .65))
	var length := lerpf(9.0, 22.0, crack_ink)
	for side: float in [-1.0, 1.0]:
		var elbow := face + tangent * (side * length * .49) - normal * 3.0
		var tip := face + tangent * (side * length) - normal * (length * .49)
		var edge := Color("#160e0c")
		edge.a = crack_ink * .83
		canvas.draw_polyline(PackedVector2Array([world.world(face), world.world(elbow), world.world(tip)]), edge, width, true)
		if crack_ink >= .52:
			canvas.draw_line(world.world(elbow), world.world(elbow + tangent * side * 4.0 - normal * 8.0), edge, width * .66, true)
