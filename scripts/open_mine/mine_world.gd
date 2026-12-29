extends "res://scripts/rogue/rogue_world.gd"

const Land = preload("res://scripts/open_mine/mine_terrain.gd")
const Atmosphere := preload("res://scripts/open_mine/mine_atmosphere.gd")
const CameraFeedback := preload("res://scripts/open_mine/mine_camera_feedback.gd")
const RailArt := preload("res://scripts/open_mine/mine_rail_art.gd")
const TacticalArt := preload("res://scripts/open_mine/mine_tactical_art.gd")
const EnemyWalk := preload("res://scripts/open_mine/mine_enemy_walk.gd")
const Props := preload("res://scripts/open_mine/mine_prop_art.gd")
const GUARD_ATLAS := preload("res://assets/open_mine/mine_tactical_enemies.png")
const GUARD_PLATE := Rect2(4, 4, 96, 160)
const GUARD_FLASH := Rect2(108, 4, 96, 160)
const SITE_ATLAS := preload("res://assets/open_mine/mine_landmarks.png")
# Each pair shares its footprint. The second frame is empty, or repaired for the winch.
const SITE_ART := {
	"cargo":[0,1,108], "tools":[2,3,116], "vault":[4,5,128], "crystal":[6,7,125],
	"camp":[8,8,184], "station":[9,10,158], "shaft":[11,11,150],
	"molt":[4,5,132], "drill":[2,2,152], "supply":[0,1,108]
}
const COPPER := Color("#d6a16c")
const MINT := Color("#a6dec1")
const IRON := Color("#53615e")

var strata_textures := {}
var explored_image: Image
var explored_texture: ImageTexture
var explored_origin := Vector2i.ZERO
var explored_dirty := false
var observed_survey: Signal
const LAMP_RAYS := 256
const MAX_LAMPS := 4
var lamp_version := -1
var lamp_terrain := -1
var lamp_mask: ImageTexture
var lamp_shadow := Image.create_empty(LAMP_RAYS, MAX_LAMPS, false, Image.FORMAT_R8)
var lamp_cargo := Vector2.INF
var lamp_keys: Array = []
var lamp_visual_radius := -1.0
var atmosphere: Atmosphere
var rail_mesh: ArrayMesh
var feedback := CameraFeedback.new()
var camera_events: Signal
var marked_for_display: Dictionary = {}
var tactical_art := TacticalArt.new()
var enemy_walk := EnemyWalk.new()
var last_camera_projection := Vector2.INF

func _ready():
	super._ready()
	if game.p1 == null: return
	combat_overlay.z_index = 3
	if DisplayServer.get_name() == "headless": return
	atmosphere = Atmosphere.new()
	atmosphere.name = "MineAtmosphere"
	add_child(atmosphere)
	atmosphere.setup(self)
	terrain_layer.set_mine_contact_shadow(true)
	threats.z_index = 3
	combat_overlay.z_index = 4

func _uses_cave_light(_run) -> bool:
	return true

func _sync_cave_light(run) -> void:
	cave_light.set_organ_reach(run.organ_light_reach())
	super._sync_cave_light(run)

func reset_for_run():
	super.reset_for_run()
	enemy_walk.poses.clear()
	if is_instance_valid(camera_events.get_object()): camera_events.disconnect(_camera_event)
	marked_for_display = {}
	rail_mesh = null
	tactical_art = TacticalArt.new()
	feedback.reset(camera)
	last_camera_projection = camera
	if game.p1 != null and game.run != null:
		camera_events = game.run.visual_event
		camera_events.connect(_camera_event)
	if game.run == null or DisplayServer.get_name() == "headless": return
	var land: Land = game.run.cave
	if game.p1 != null: rail_mesh = RailArt.build(land.rail_points)
	explored_origin = Vector2i((land.bounds.position / Land.SURVEY).floor())
	var tiles := Vector2i((land.bounds.end / Land.SURVEY).ceil()) - explored_origin
	explored_image = Image.create_empty(tiles.x, tiles.y, false, Image.FORMAT_R8)
	for cell: Vector2i in game.run.survey:
		_record_survey(cell, game.run.survey[cell])
	if is_instance_valid(observed_survey.get_object()):
		observed_survey.disconnect(_record_survey)
	observed_survey = game.run.surveyed
	observed_survey.connect(_record_survey)
	explored_texture = ImageTexture.create_from_image(explored_image)
	explored_dirty = false
	lamp_version = -1
	lamp_terrain = -1
	lamp_visual_radius = -1.0
	lamp_cargo = Vector2.INF
	lamp_keys.clear()
	_update_station_lights()
	cave_light.fog.set_shader_parameter("mine_sight_radius", Land.SIGHT_RADIUS)
	cave_light.fog.set_shader_parameter("mine_survey", explored_texture)
	var survey_at := Vector2(explored_origin) * Land.SURVEY
	var survey_size := Vector2(tiles) * Land.SURVEY
	cave_light.fog.set_shader_parameter("mine_survey_bounds", Vector4(survey_at.x, survey_at.y, survey_size.x, survey_size.y))
	var layout := Vector2i(land.district, land.layout_seed)
	var strata: ImageTexture
	if atmosphere != null:
		var spec: Dictionary = land.spec if game.act1 != null else {}
		atmosphere.reset(game.run, spec)
		strata = ImageTexture.create_from_image(Atmosphere.hardness_image(land))
	elif not strata_textures.has(layout):
		# Share the actual hardness field with the rock shader. The player can see
		# a chalk band and decide whether to cut across or follow the softer seam.
		var size := Vector2i((land.bounds.size/48.0).ceil())
		var step := land.bounds.size / Vector2(size)
		var values := PackedByteArray()
		values.resize(size.x*size.y)
		for y in size.y:
			for x in size.x:
				var at := land.bounds.position + (Vector2(x,y) + Vector2.ONE * .5) * step
				var cell := Vector2i((at / Land.CELL).floor())
				var hard := land.rock_tier(cell) > 0 if game.p1 != null else land.hard_rock(cell)
				values[y*size.x+x] = 255 if hard else 0
		strata_textures[layout] = ImageTexture.create_from_image(Image.create_from_data(size.x,size.y,false,Image.FORMAT_R8,values))
	if strata == null: strata = strata_textures[layout]
	for layer in [terrain_layer.caps,terrain_layer.unified_pass]:
		layer.material.set_shader_parameter("mine_strata", true)
		var crystal: bool = land.district == 1 or (game.p3 != null and land.spec.theme == "rift")
		layer.material.set_shader_parameter("mine_crystal",crystal)
		var theme: String = land.spec.theme if game.p4 != null else ""
		layer.material.set_shader_parameter("mine_depth_palette",1 if theme == "venom" else (2 if theme == "magma" else 0))
		layer.material.set_shader_parameter("mine_hardness", strata)
		layer.material.set_shader_parameter("mine_bounds",Vector4(land.bounds.position.x,land.bounds.position.y,land.bounds.size.x,land.bounds.size.y))
		if atmosphere != null:
			layer.material.set_shader_parameter("mine_discrete_strata", true)
			layer.material.set_shader_parameter("mine_grid_origin", (land.bounds.position / Land.CELL).floor())
			layer.material.set_shader_parameter("mine_cell_size", Land.CELL)
			layer.material.set_shader_parameter("mine_ecology", atmosphere.ecology)
	terrain_layer.set_mineral_sheen(_has_copper_sheen())

func _has_copper_sheen() -> bool:
	return game.act1.cave.spec.theme == "copper" if game.act1 != null else game.run.district == 0

func _record_survey(cell: Vector2i, material: int):
	var local := cell - explored_origin
	if not Rect2i(Vector2i.ZERO, explored_image.get_size()).has_point(local): return
	explored_image.set_pixelv(local, Color([1.0, .34, .65][material], 0, 0))
	explored_dirty = true

func sync(dt: float):
	if game != null and game.run != null and explored_image != null: _update_station_lights()
	if explored_dirty:
		explored_texture.update(explored_image)
		explored_dirty = false
	super.sync(dt)
	if game.run == null: return
	if atmosphere != null: atmosphere.update(dt)
	elif not _has_copper_sheen(): return
	var ink: ShaderMaterial = terrain_layer.unified_pass.material if terrain_layer.unified_pass.visible else terrain_layer.minerals.material
	ink.set_shader_parameter("mineral_seconds",fposmod(game.run.elapsed,1.0/.39))

func _update_station_lights():
	var run = game.run
	var lamps: Dictionary = run.jobs.lamps
	var radius: float = run.mine_lamp_radius()
	var carrying: bool = run.chapter != null and run.chapter.encounters.cargo_carried()
	var cargo: Vector2 = run.chapter.encounters.cargo_position() if carrying else Vector2.INF
	var slots := MAX_LAMPS - int(carrying)
	var refresh := lamp_version != int(run.jobs.lit_revision) or not is_equal_approx(radius,lamp_visual_radius)
	refresh = refresh or carrying != lamp_cargo.is_finite()
	if lamps.size() > slots:
		var nearest := lamps.keys()
		nearest.sort_custom(func(a,b): return camera.distance_squared_to(lamps[a]) < camera.distance_squared_to(lamps[b]))
		nearest.resize(slots)
		if nearest != lamp_keys: refresh = true
		lamp_keys = nearest
	elif refresh:
		lamp_keys = lamps.keys()
	# A single excavation carries exact changed bounds. Multiple edits between
	# frames require a full refresh because the terrain retains only the last cut.
	var changed := Rect2()
	if lamp_terrain != run.cave.revision and not refresh:
		if lamp_terrain + 1 == run.cave.revision and run.cave.nav_opening_revision == run.cave.revision:
			changed = run.cave.nav_opening_bounds.grow(Land.CELL * 1.5)
		else:
			refresh = true
	if not refresh and not changed.has_area() and cargo == lamp_cargo: return
	lamp_cargo = cargo
	lamp_version = run.jobs.lit_revision
	lamp_terrain = run.cave.revision
	lamp_visual_radius = radius
	var positions := PackedVector2Array()
	var ranges := PackedFloat32Array()
	var colors := PackedVector3Array()
	positions.resize(MAX_LAMPS)
	ranges.resize(MAX_LAMPS)
	colors.resize(MAX_LAMPS)
	var count := lamp_keys.size() + int(carrying)
	for i in count:
		var moving := i == lamp_keys.size()
		positions[i] = cargo if moving else lamps[lamp_keys[i]]
		ranges[i] = run.chapter.encounters.CARGO_LIGHT_RADIUS if moving else radius
		if moving:
			colors[i] = Vector3(.71, .96, .92)
		else:
			var site: Dictionary = run.cave.site_by_id(lamp_keys[i])
			match site.get("kind"):
				"beacon": colors[i] = Vector3(.42, .94, .84)
				"camp": colors[i] = Vector3(1.0, .68, .34)
				_: colors[i] = Vector3(.95, .78, .46)
		# Leave fixed lamps alone while towing, and only recast rays facing the cut.
		var cutoff := -INF
		var delta := Vector2.ZERO
		if not moving and not refresh:
			if not changed.has_area() or not changed.grow(ranges[i]).has_point(positions[i]): continue
			delta = changed.get_center() - positions[i]
			var tangent := delta.length_squared() - changed.size.length_squared() * .25
			if tangent > 0.0: cutoff = sqrt(tangent)
		for x in LAMP_RAYS:
			var axis := Vector2.from_angle(TAU*x/LAMP_RAYS)
			if axis.dot(delta) < cutoff: continue
			var hit: Dictionary = run.cave.wall_hit(positions[i],positions[i] + axis * ranges[i])
			var reach := positions[i].distance_to(hit.position)/ranges[i] if not hit.is_empty() else 1.0
			lamp_shadow.set_pixel(x,i,Color(reach,0,0))
	if lamp_mask == null: lamp_mask = ImageTexture.create_from_image(lamp_shadow)
	elif count > 0: lamp_mask.update(lamp_shadow)
	cave_light.fog.set_shader_parameter("mine_lamp_count", count)
	cave_light.fog.set_shader_parameter("mine_lamp_ranges", ranges)
	cave_light.fog.set_shader_parameter("mine_lamps", positions)
	cave_light.fog.set_shader_parameter("mine_lamp_shadow", lamp_mask)
	if atmosphere != null: cave_light.fog.set_shader_parameter("mine_lamp_tints", colors)

func _update_camera(run, dt: float):
	var area := get_viewport_rect().size
	var pillar_age: float = run.elapsed - run.pillar_shock_at if game.p3 != null else INF
	var rock_age: float = run.elapsed - run.charge_rock_at
	if game.p1 == null:
		zoom = CameraFeedback.base_scale(area)
		camera = CameraFeedback.legacy_center(camera, run.pos, dt, pillar_age, rock_age)
		return
	# Several existing mine exits and interior moves snap the world camera directly.
	if camera != last_camera_projection: feedback.reset(camera)
	feedback.track(run.pos, area, dt, pillar_age, rock_age)
	var play_area := feedback.baseline_rect()
	var protected := Rect2(run.pos, Vector2.ZERO)
	var mark_offset := Vector2.ZERO
	var dodge_age := INF
	marked_for_display = {}
	if run.combat_actions != null:
		dodge_age = run.elapsed - run.combat_actions.counter_at
		tactical_art.track_focus(run.combat_actions, run.elapsed)
		var marked: Dictionary = run.combat_actions.focus_actor(false)
		if not marked.is_empty() and play_area.has_point(marked.pos) and run.mine_point_lit(marked.pos):
			marked_for_display = marked
			mark_offset = marked.pos - run.pos
			protected = protected.expand(marked.pos)
	var boss: Dictionary = run.boss
	var boss_fight: bool = boss.get("mine_boss", false) and boss.hp > 0.0 and play_area.has_point(boss.pos) \
		and run.pos.distance_squared_to(boss.pos) < 780.0 ** 2 and not run.major_player_withdrawn()
	if boss_fight: protected = protected.expand(boss.pos)
	var safe_area := play_area.grow(-14.0)
	for warning: Dictionary in run.warnings:
		if warning.get("show_warning", true) and safe_area.has_point(warning.pos):
			protected = protected.expand(warning.pos)
			if warning.kind in ["mine_sniper", "charge", "mine_web", "hatchery_web", "shot", "sweep", "burrow"] and safe_area.has_point(warning.end):
				protected = protected.expand(warning.end)
	var work = run.work
	var working: bool = work.held and not work.wait_release and not work.target.is_empty() and work.time_held >= work.THRESHOLD
	feedback.present(game.camera_motion, run.body.velocity, mark_offset, boss_fight, working, dodge_age, dt, protected)
	camera = feedback.center
	zoom = feedback.zoom
	last_camera_projection = camera

func _sync_gameplay_view(run) -> void:
	if game.p1 == null:
		super._sync_gameplay_view(run)
		return
	run.view = feedback.viewport / feedback.base_zoom
	run.view_center = feedback.baseline

func _camera_event(kind: StringName, at: Vector2, axis: Vector2, _tint: Color, subject: int):
	if game.camera_motion == CameraFeedback.Mode.OFF: return
	var amount := 0.0
	match kind:
		&"dig_rock", &"hard_rock": amount = .10
		&"block": amount = .12
		&"counter": amount = .22
		&"shield_break": amount = .34
		&"blast_rock": amount = .38
		&"rock_impact": amount = .48
		&"explosion", &"burst": amount = .52
		&"sever": amount = .55
		&"hurt": amount = lerpf(.16, .45, clampf(subject / 18.0, 0.0, 1.0))
	if amount == 0.0: return
	var run = game.run
	if kind not in [&"dig_rock", &"hard_rock", &"hurt", &"sever", &"counter", &"blast_rock"]:
		if run.pos.distance_squared_to(at) > 430.0 ** 2 or not run.mine_point_lit(at + axis * 6.0): return
	feedback.hit(amount, axis if not axis.is_zero_approx() else at.direction_to(run.pos))

func draw_ground(canvas):
	if atmosphere == null: super.draw_ground(canvas)
	if game == null or game.run == null: return
	var run = game.run
	var land = run.cave
	var visible := _visible_world().grow(145.0)
	if atmosphere == null:
		var screen := get_viewport_rect().size
		canvas.draw_rect(Rect2(Vector2.ZERO, screen), Color("31707228") if run.district else Color("8051271a"))
	if rail_mesh != null:
		canvas.draw_mesh(rail_mesh, RailArt.ATLAS, Transform2D(0.0, Vector2.ONE * zoom, 0.0, world(Vector2.ZERO)))
	else:
		var rails: PackedVector2Array = land.rail_points
		for i in range(1,rails.size()):
			var a := rails[i-1]
			var b := rails[i]
			if not Rect2(a, Vector2.ZERO).expand(b).grow(36).intersects(visible): continue
			_rails(canvas,a,b,visible)
	for site in land.sites:
		if not visible.has_point(site.pos): continue
		if site.kind in ["room","pillar"]: continue
		if game.p4 != null and land.spec.act == 2 and site.kind == "molt" and not run.chapter.molt_unsealed(site): continue
		var at: Vector2 = world(site.pos)
		canvas.draw_set_transform(at,0,Vector2.ONE*zoom)
		if site.kind in ["nest","den","guard_room"]:
			_husk(canvas, run.elapsed, run.residents.get(site.id,{}).has("cleared"))
		elif site.kind == "beacon":
			_draw_beacon(canvas,run.chapter.beacon_lit(site.id),run.elapsed)
		elif site.kind == "breakwall":
			if not run.chapter.breakwall_open(): _draw_ancient_wall_mark(canvas)
		elif site.kind == "blast_gate":
			_draw_blast_gate(canvas,run,site)
		elif site.kind == "seam":
			if not run.chapter.events.get(site.id,{}).has("sample"):
				Art.stamp(canvas,"shadow",Vector2(0,19),Vector2(98,35),0,Color(0,0,0,.73))
				Props.stamp(canvas, Props.VENOM if site.material == "venom_gland" else Props.IRON, Vector2.ZERO, 88.0)
		elif site.kind == "blast_core":
			if not run.chapter.claimed(site.id): Props.stamp(canvas, Props.CORE, Vector2.ZERO, 58.0)
		elif site.kind == "collapse":
			if not land.collapse_sealed: _draw_site(canvas,run,site.merged({"kind":"crystal"},true))
		elif site.id == "crystal_core" and run.chapter != null:
			# The cargo itself is drawn once, at its resting or towed position.
			_draw_site(canvas, run, site, true)
		else:
			_draw_site(canvas, run, site)
		canvas.draw_set_transform(Vector2.ZERO)
	if run.exploration == null:
		_draw_worksites(canvas,run,visible)
	else:
		if game.act1 == null and run.district == 0 and visible.has_point(land.DEEP_SHAFT):
			canvas.draw_set_transform(world(land.DEEP_SHAFT),0,Vector2.ONE*zoom)
			_draw_site(canvas, run, {"id":"deep_shaft","kind":"shaft"})
			canvas.draw_set_transform(Vector2.ZERO)
		for site: Dictionary in land.sites:
			if site.kind != "nest" or site.id == "nest_west" or not visible.grow(320).has_point(site.pos): continue
			var toward := Vector2(site.pos).direction_to(Land.CAMP)
			for i in 5:
				var clue: Vector2 = site.pos + toward * (site.extent.length() + 55.0 + i*15.0) \
					+ toward.orthogonal() * sin(i*1.7)*32.0
				canvas.draw_set_transform(world(clue), i*.38, Vector2.ONE*zoom)
				_shed_shell(canvas, i)
			canvas.draw_set_transform(Vector2.ZERO)
	# Split chitin plates lead from the western mouth to the acid nest.
	if game.act1 != null:
		_draw_acid_trail(canvas,run,visible)
	elif run.district == 0:
		for i in 8:
			var p := Vector2(-200.0-i*89.0,55.0+sin(i*1.4)*25.0+i*15.0)
			if run.exploration != null: p = Vector2(-190.0-i*69.0,55.0+sin(i*1.4)*17.0+i*11.0)
			if visible.has_point(p):
				canvas.draw_set_transform(world(p), -.5 + sin(i*1.7)*.38, Vector2.ONE*zoom)
				_shed_shell(canvas, i)
				canvas.draw_set_transform(Vector2.ZERO)
	if run.tactics != null: _draw_fuses(canvas, run)

func _draw_beacon(canvas, lit: bool, time: float):
	Art.stamp(canvas,"shadow",Vector2(2,29),Vector2(98,41),0,Color(0,0,0,.68))
	Props.stamp(canvas, Props.BEACON, Vector2.ZERO, 99.0)
	if lit:
		var center := Vector2(0,-11)
		Props.stamp(canvas, Props.LENS, center, 34.0)
		Art.stamp(canvas,"haze",center,Vector2.ONE*(81.0 + 4.0*sin(time*2.3)),0,Color("#a8f3df5f"))

func _draw_ancient_wall_mark(canvas):
	Props.stamp(canvas, Props.WALL, Vector2(17,-4), 126.0)

func _draw_acid_trail(canvas, run, visible: Rect2):
	var trail: Array = run.cave.spec.get("acid_trail",[])
	for index in range(1,trail.size()):
		var start: Vector2 = trail[index-1]
		var finish: Vector2 = trail[index]
		var direction := start.direction_to(finish)
		for step in maxi(1,ceili(start.distance_to(finish)/50.0)):
			var at := start.move_toward(finish,float(step)*47.0) + direction.orthogonal()*sin(step*2.4+index)*18.0
			if not visible.has_point(at): continue
			canvas.draw_set_transform(world(at),direction.angle(),Vector2.ONE*zoom)
			var variant := (index * 7 + step) % 3
			Props.stamp(canvas, Props.ACID + variant, Vector2.ZERO, 44.0, Color("#a8a679d5"))
			if (step + index) % 2 == 0:
				Props.stamp(canvas, Props.SHELL + variant, Vector2(-8,-13), 23.0, Color("#e2d3b9"))
	canvas.draw_set_transform(Vector2.ZERO)

func _draw_blast_gate(canvas, run, site: Dictionary):
	var phase: String = run.chapter.events.get(site.id,{}).get("phase","")
	if phase == "open": return
	var center := Vector2(-22,-7)
	Props.stamp(canvas, Props.GATE, center, 128.0)
	var armed := phase == "armed"
	var count := 2 if armed else clampi(run.bag.get("blast_core",0),0,2)
	var pulse := .5 + .5 * sin(run.elapsed * 12.0)
	for i in 2:
		var at := center + Vector2(-10 + 20*i, 0)
		canvas.draw_circle(at, 8.0, Color("#d19a53"), true, -1, true)
		canvas.draw_circle(at, 6.7, Color("#211b17"), true, -1, true)
		if i >= count: continue
		var ink := Color("#e84028").lerp(Color("#ff9981"),pulse) if armed else Color("#ffc056")
		canvas.draw_circle(at, 5.0, ink, true, -1, true)
		canvas.draw_circle(at-Vector2(1,1.5), 1.9, Color("#ffe4a6"), true, -1, true)
		if armed: Art.stamp(canvas,"haze",at,Vector2.ONE * 44.0,0,Color(ink,.24 + .48*pulse))
	var label := "%s %d/2" % [ExpeditionText.text("爆破芯"), count]
	var origin := center + Vector2(-88,47)
	canvas.draw_string_outline(UI.font(),origin,label,HORIZONTAL_ALIGNMENT_CENTER,176,16,4,Color("#16120f"))
	canvas.draw_string(UI.font(),origin,label,HORIZONTAL_ALIGNMENT_CENTER,176,16,Color("#ffdb9f"))

func _draw_finds(run):
	var visible := _visible_world()
	for item in run.finds:
		if not visible.has_point(item.pos): continue
		var at: Vector2 = world(item.pos)
		if item.kind == "pod":
			at.y -= 2.4 * sin(run.elapsed * 4.5 + item.pos.x * .01) * zoom
			Props.stamp(self, Props.POD, at, 39.0 * zoom)
			continue
		if item.kind == "rune":
			var ink: Color = run.Runes.DATA[item.rune_id].ink
			if run.mine_point_lit(item.pos): Art.stamp(self,"haze",at,Vector2.ONE*72.0*zoom,0,Color(ink,.4))
			Props.stamp(self, Props.RUNE, at, 42.0 * zoom, ink.lerp(Color.WHITE,.40))
			continue
		var texture := GearArt.texture(game.db, "pool" if item.kind == "acid" else item.kind)
		var buried: bool = item.has("unearthed")
		if buried:
			var rise := clampf((run.elapsed - item.unearthed) / run.UNEARTH_TIME, 0.0, 1.0)
			at.y -= (9.0 + sin(PI * rise) * 28.0 + 2.5 * sin(run.elapsed * 4.0)) * zoom
		var size: float = (48.0 if buried else 37.0) * zoom
		var glow := Color(COPPER, .55) if buried else Color(MINT, .4)
		Art.stamp(self, "haze", at, Vector2.ONE * size * 2.0, 0, glow)
		GearArt.emblem(self, texture, at, size)
		if item.kind == "acid" and run.pos.distance_squared_to(item.pos) <= Land.SIGHT_RADIUS ** 2 and run.line_clear(run.pos, item.pos):
			var label: String = run.gear_name("acid")
			var font := UI.font()
			var width := ceilf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x) + 2.0
			var origin := at + Vector2(-width * 0.5, size * 0.5 + 16.0)
			draw_string_outline(font, origin, label, HORIZONTAL_ALIGNMENT_CENTER, width, 17, 3, Color("101419"))
			draw_string(font, origin, label, HORIZONTAL_ALIGNMENT_CENTER, width, 17, MINT)

func _rails(canvas, a: Vector2, b: Vector2, visible: Rect2):
	var along := a.direction_to(b)
	var cross := along.orthogonal()
	for side in [-1,1]:
		var offset: Vector2 = cross * 11.0 * side
		canvas.draw_line(world(a+offset),world(b+offset),Color("#363735"),5*zoom,true)
		canvas.draw_line(world(a+offset-cross),world(b+offset-cross),Color("#968873"),1.6*zoom,true)
	var count := ceili(a.distance_to(b)/28.0)
	for j in count:
		var p := a.lerp(b,float(j)/count)
		if visible.has_point(p):
			canvas.draw_line(world(p-cross*17),world(p+cross*17),Color("#765c45"),5*zoom,true)

func _draw_worksites(c, run, visible: Rect2):
	var jobs = run.jobs
	for line: PackedVector2Array in jobs.cable_paths():
		var visible_points := PackedVector2Array()
		for at in line:
			if visible.has_point(at):
				visible_points.append(world(at))
			elif not visible_points.is_empty():
				_cable(c,visible_points)
				visible_points = PackedVector2Array()
		_cable(c,visible_points)
	if jobs.active.get("stage","") in ["wire","junction"] and jobs.active.has("junction"):
		var box := world(jobs.active.junction)
		Props.stamp(c, Props.JUNCTION, box, 48.0 * zoom)
	if jobs.active.get("stage","") == "wire" and not jobs.active.line.is_empty():
		var tip := world(jobs.active.line[-1])
		c.draw_circle(tip,5*zoom,MINT,true,-1,true)
	for at: Vector2 in jobs.lamps.values():
		if not visible.has_point(at): continue
		var foot := world(at+Vector2(24,10))
		c.draw_line(foot,foot-Vector2(0,30)*zoom,IRON,4*zoom,true)
		var bulb: Vector2 = foot-Vector2(0,32)*zoom
		Art.stamp(c,"haze",bulb,Vector2(84,67)*zoom,0,Color("#f5bc6366"))
		c.draw_circle(bulb,5*zoom,Color("#fff1a6"),true,-1,true)
	if run.district == 0 and visible.has_point(Land.PUMP):
		var at := world(Land.PUMP)
		var powered: bool = jobs.lamps.has("pump")
		if not powered:
			c.draw_set_transform(at+Vector2(24,21)*zoom,.18,Vector2(1,.44)*zoom)
			c.draw_circle(Vector2.ZERO,52,Color("#537e929c"),true,-1,true)
			c.draw_arc(Vector2.ZERO,34,0,PI,24,Color("#9ccad0"),2,true)
			c.draw_set_transform(Vector2.ZERO)
		Props.stamp(c, Props.PUMP, at, 123.0 * zoom)
		if powered:
			var lamp: Vector2 = at + Vector2(20,-21) * zoom
			Art.stamp(c,"haze",lamp,Vector2.ONE * 50.0 * zoom,0,Color(MINT,.44))
			c.draw_circle(lamp,3.5*zoom,MINT,true,-1,true)
	if run.district == 1 and (jobs.active.get("id","") == "rig" or run.flags.has("freight_lift")):
		var at := world(jobs.point("seam"))
		var lift := Rect2(at-Vector2(33,17)*zoom,Vector2(66,34)*zoom)
		c.draw_rect(lift,Color("#242e2e"))
		c.draw_rect(lift,COPPER,false,3*zoom)
		for side in [-1,1]: c.draw_line(at+Vector2(side*27,-15)*zoom,at+Vector2(side*27,-54)*zoom,IRON,3*zoom,true)
		if jobs.active.get("stage","") == "defend":
			c.draw_arc(at,44*zoom,-PI*.5,-PI*.5+TAU*maxf(.005,jobs.active.timer/20.0),44,MINT,4*zoom,true)
	if not jobs.active.is_empty():
		for key: String in jobs.current_targets():
			var target: Vector2 = jobs.point(key)
			if visible.has_point(target) and run.pos.distance_to(target)<Land.SIGHT_RADIUS and run.line_clear(run.pos,target):
				var center := world(target)
				for i in 3: c.draw_arc(center,44*zoom,TAU*i/3,TAU*i/3+.95,10,MINT,2*zoom,true)

func _cable(canvas, points: PackedVector2Array):
	if points.size()<2: return
	canvas.draw_polyline(points,Color("#201d1c"),5.5*zoom,true)
	canvas.draw_polyline(points,Color("#ca945a"),2.4*zoom,true)

func _draw_cargo(run):
	var jobs = run.jobs
	if jobs.active.get("stage","") != "cargo": return
	var tail: Vector2 = run.body.parts.back().position if run.body.parts.size()>1 else run.pos
	var at := world(jobs.cargo_position())
	var axis := world(tail).direction_to(at)
	draw_line(world(tail),at-axis*31.0*zoom,Color("#e1b47d"),3.0*zoom,true)
	draw_set_transform(at,axis.angle(),Vector2.ONE*zoom)
	Props.stamp(self, Props.CART, Vector2.ZERO, 70.0)
	match jobs.active.id:
		"parcel":
			draw_colored_polygon(PackedVector2Array([Vector2(-8,0),Vector2(0,-10),Vector2(8,0),Vector2(0,9)]),Color("#8be0dc"))
			for i in jobs.active.shells: draw_circle(Vector2(-9+i*9,17),2.8,MINT,true,-1,true)
		"rig": draw_polyline(PackedVector2Array([Vector2(5,-9),Vector2(-4,1),Vector2(3,1),Vector2(-4,10)]),Color("#ffe18b"),3,true)
		_: draw_arc(Vector2.ZERO,7,0,TAU,16,Color("#b1b6af"),3,true)
	draw_set_transform(Vector2.ZERO)

func _draw_site(c, run, site: Dictionary, empty_base := false):
	var art: Array = SITE_ART[site.kind]
	var spent: bool = empty_base or run.is_looted(site)
	if site.kind == "crystal" and run.chapter != null: spent = spent or run.chapter.claimed(site.id)
	var alternate: bool = run.flags.has("rail") if site.kind == "station" else spent
	if site.kind == "station" and run.exploration != null: alternate = run.exploration.repaired(site.id)
	var frame: int = art[1] if alternate else art[0]
	var extent := float(art[2])
	var target := Rect2(-extent*.5, -extent*.68, extent, extent)
	var cell := SITE_ATLAS.get_size() / Vector2(4,3)
	var source := Rect2(Vector2(frame%4,frame/4)*cell,cell)
	Art.stamp(c,"shadow",Vector2(0,extent*.17),Vector2(extent*.82,extent*.34),0,Color(0,0,0,.67))
	if site.kind == "crystal" and not spent and atmosphere == null:
		Art.stamp(c,"haze",Vector2(0,-16),Vector2(115,94),0,Color("#82ded445"))
	c.draw_texture_rect_region(SITE_ATLAS, target, source, Color("#b4afa3") if spent else Color.WHITE)
	if site.kind == "molt" and not spent:
		Props.stamp(c, Props.MOLT, Vector2(0,-27), 65.0)

func _shed_shell(c, index: int):
	Props.stamp(c, Props.SHELL + index % 3, Vector2.ZERO, 28.0 + (index % 2) * 4.0, Color("#c7b99f"))

func _husk(c,t: float, quiet: bool):
	for i in (4 if quiet else 9):
		var at := Vector2.from_angle(i*2.3999)*sqrt(float(i))*20.0
		var size := Vector2(27,36) * (1+.04*sin(t*1.8+i))
		if quiet: size.y *= .45
		c.draw_texture_rect(Brood.texture("enemy_sac"),Rect2(at-size*.5,size),false,Color("#796f61") if quiet else Color("#b0c691"))

func _enemy_tint(enemy: Dictionary) -> Color:
	var tint := super._enemy_tint(enemy)
	if enemy.has("mine_fuse"):
		return tint.lerp(Color("#ff7547"), .66 + .24 * absf(sin(float(game.run.elapsed) * 25.0)))
	match enemy.get("mine_role",""):
		"shield_linker": return tint.lerp(Color("#75d9db"), .50)
		"sniper_moth": return tint.lerp(Color("#ef9284"), .42)
		"brood_sac": return tint.lerp(Color("#de99e3"), .47)
	if enemy.has("mine_post") and enemy.kind == "guard" and enemy.flash <= 0:
		return tint.lerp(Color("#81b6c8") if game.run.district else Color("#d69957"),.53)
	return tint.lerp(Color("#b4ee8d"),.56) if enemy.get("acid_bearer",false) and enemy.flash <= 0 else tint

func _enemy_hit_scale(enemy: Dictionary) -> Vector2:
	var scale := super._enemy_hit_scale(enemy)
	if enemy.has("mine_fuse"):
		scale *= 1.0 + .32 * clampf(1.0 - float(enemy.mine_fuse) / game.run.tactics.FUSE_TIME, 0.0, 1.0)
	return scale

func sync_batches():
	if game.p1 != null and use_instance_batches and game.run != null:
		enemy_walk.sync(self, game.run, _visible_world())
	else:
		enemy_walk.poses.clear()
	super.sync_batches()

func _uses_enemy_sprite(enemy: Dictionary) -> bool:
	return not use_instance_batches or not enemy_walk.poses.has(enemy.uid)

func _paint_actor_batches():
	super._paint_actor_batches()
	draw_set_transform(Vector2.ZERO)
	enemy_walk.paint(self)

func enemy_visual_heading(enemy: Dictionary) -> float:
	var pose: EnemyWalk.Pose = enemy_walk.poses.get(enemy.uid)
	return float(enemy.angle) if pose == null else pose.heading

func _paint_web_spider(enemy: Dictionary, elapsed: float, tint: Color):
	var pose: EnemyWalk.Pose = enemy_walk.poses.get(enemy.uid)
	if pose == null:
		super._paint_web_spider(enemy, elapsed, tint)
	else:
		HatcheryArt.paint_spider(self, enemy, elapsed, tint, pose.contact_points(), pose.heading)

func _draw():
	super._draw()
	if game == null or game.run == null: return
	if atmosphere != null: atmosphere.draw_cracks(self)
	_draw_mining_chips(game.run.cave)
	_draw_finds(game.run)
	if game.run.tactics != null: _draw_tactics(game.run)
	if game.run.exploration == null:
		_draw_cargo(game.run)
	elif not game.run.exploration.pack.is_empty():
		var at := world(game.run.exploration.pack.pos)
		if game.run.mine_point_lit(game.run.exploration.pack.pos):
			Art.stamp(self,"haze",at,Vector2.ONE*76.0*zoom,0,Color("#d7aa694c"))
		Props.stamp(self, Props.PACK, at, 54.0 * zoom)
	if game.run.chapter != null: _draw_core(game.run)
	for e in game.run.enemies:
		if not e.get("bite_at", Vector2.INF).is_finite(): continue
		var at := world(e.bite_at)
		var ready := clampf(1.0-(float(e.bite_ready)-float(game.run.elapsed))/.65,0,1)
		draw_line(world(e.pos),at,Color("#e57d649e"),1.8*zoom,true)
		draw_circle(at,37*zoom,Color("#d9553a35"),true,-1,true)
		draw_arc(at,37*zoom,0,TAU,40,Color("#f99578"),2*zoom,true)
		var axis := Vector2(e.pos).direction_to(e.bite_at).orthogonal()
		if axis.is_zero_approx(): axis = Vector2.RIGHT
		for side in [-1,1]:
			var jaw: Vector2 = axis * side
			var tip: Vector2 = at + jaw * lerpf(45,23,ready)*zoom
			draw_colored_polygon(PackedVector2Array([tip,tip+(jaw*15+jaw.orthogonal()*6)*zoom,tip+(jaw*12-jaw.orthogonal()*8)*zoom]),Color("#ffb196"))

func _draw_tactics(run):
	var visible := _visible_world()
	tactical_art.draw_links(self, run, visible)
	for actor: Dictionary in run.enemies:
		if actor.hp <= 0.0 or not visible.has_point(actor.pos) or not run.mine_point_lit(actor.pos): continue
		var screen := world(actor.pos)
		if actor.get("mine_role", "") in ["shield_linker", "sniper_moth", "volatile_grub", "brood_sac"]:
			TacticalArt.draw_part(self, actor, run, screen, _enemy_hit_scale(actor))
		if actor.get("mine_role", "") == "iron_guard" and actor.get("mine_named", "") == "":
			_draw_iron_guard(actor, screen, run.elapsed)
		elif actor.has("mine_front_factor") and float(actor.get("mine_rock_left", 0.0)) <= 0.0:
			var start: float = actor.angle - deg_to_rad(65.0)
			var finish: float = actor.angle + deg_to_rad(65.0)
			var edge: float = (actor.radius + 9.0) * zoom
			draw_arc(screen, edge, start, finish, 26, Color("#899c9d72"), 7.0 * zoom, true)
			draw_arc(screen, edge + 2.0 * zoom, start, finish, 26, Color("#dce3d1a8"), 1.4 * zoom, true)
		if run.tactics.warded(actor):
			TacticalArt.draw_shell(self, actor, screen, run.elapsed)
		if run.elapsed < float(actor.get("mine_stagger_until", 0.0)):
			TacticalArt.draw_stagger(self, screen, actor, run.elapsed)

func _paint_element_ward(canvas: CanvasItem, enemy: Dictionary, elapsed: float):
	if not enemy.has("mine_ward_source"): super._paint_element_ward(canvas, enemy, elapsed)

func _draw_iron_guard(actor: Dictionary, screen: Vector2, now: float):
	var edge := float(actor.radius) + 9.0
	var plate := Rect2(Vector2(edge * .36, -edge * .94), Vector2(edge * .68, edge * 1.88))
	TacticalArt.set_actor_pose(self, actor, screen, _enemy_hit_scale(actor))
	# Layer the two riveted ends behind the shield, clear of the opening when it breaks.
	for side in [-1, 1]:
		var shoulder := GUARD_PLATE
		shoulder.size.y *= .30
		if side == 1: shoulder.position.y = GUARD_PLATE.end.y - shoulder.size.y
		var corner := Vector2(-.19, .82 * side - .30) * edge
		draw_texture_rect_region(GUARD_ATLAS, Rect2(corner, Vector2(.84, .60) * edge), shoulder, Color("#b8c5c4"))
	var recovery := float(actor.get("mine_rock_left", 0.0))
	if recovery > 0.0:
		var opening := smoothstep(0.0, .24, recovery)
		var fraction := .5 - .21 * opening
		for side in [-1, 1]:
			var src := GUARD_PLATE
			var dst := plate
			src.size.y *= fraction
			dst.size.y *= fraction
			if side == 1:
				src.position.y = GUARD_PLATE.end.y - src.size.y
				dst.position.y = plate.end.y - dst.size.y
			dst.position += Vector2(-.09, .14 * side) * edge * opening
			draw_texture_rect_region(GUARD_ATLAS, dst, src, Color.WHITE.lerp(Color("#ba966c"), opening * .65))
	else:
		draw_texture_rect_region(GUARD_ATLAS, plate, GUARD_PLATE)
		var flash := clampf((float(actor.get("mine_block_fx_at", -INF)) - now) / .13, 0.0, 1.0)
		if flash > 0.0: draw_texture_rect_region(GUARD_ATLAS, plate, GUARD_FLASH, Color(1, 1, 1, flash))
	draw_set_transform(Vector2.ZERO)

func _draw_fuses(canvas, run):
	var bounds := _visible_world().grow(run.tactics.BLAST_RADIUS)
	for actor: Dictionary in run.enemies:
		if actor.hp > 0.0 and actor.has("mine_fuse"):
			_draw_fuse(canvas, run, bounds, actor.pos, actor.mine_fuse)
	for key: String in run.residents:
		if not run.tactics.counts_fuses(key): continue
		for fuse: Dictionary in run.residents[key].get("mine_fuses", {}).values():
			_draw_fuse(canvas, run, bounds, fuse.pos, fuse.left)

func _draw_fuse(canvas, run, bounds: Rect2, at: Vector2, left: float):
	if not bounds.has_point(at) or not run.mine_point_lit(at): return
	var fill := clampf(1.0 - left / run.tactics.FUSE_TIME, 0.0, 1.0)
	WarningArt.paint_mine_blast(canvas, world(at), run.tactics.BLAST_RADIUS * zoom, fill, zoom)

func _paint_tactic_actions(canvas: WorldOverlay):
	var run = game.run
	var actions = run.combat_actions
	var marked := marked_for_display
	if not marked.is_empty() and (marked.hp > 0.0) and get_viewport_rect().has_point(world(marked.pos)):
		tactical_art.draw_focus(canvas, world(marked.pos), marked.radius, run.elapsed)
	var counter_age: float = run.elapsed - actions.counter_at
	if counter_age >= 0.0 and counter_age < .65 and _visible_world().has_point(actions.counter_position):
		var label := ExpeditionText.text("闪避反击!")
		var font := UI.font()
		var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var at := world(actions.counter_position) - Vector2(0.0, 51.0 + counter_age * 55.0)
		var alpha := 1.0 - smoothstep(.34, .65, counter_age)
		var scale := lerpf(1.28, 1.0, smoothstep(0.0, .18, counter_age))
		canvas.draw_set_transform(at, 0.0, Vector2.ONE * scale)
		canvas.draw_string_outline(font, Vector2(-width * .5, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color("#172925", alpha))
		canvas.draw_string(font, Vector2(-width * .5, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(actions.COUNTER_TINT, alpha))
		canvas.draw_set_transform(Vector2.ZERO)

func _draw_core(run):
	var move = run.chapter.encounters
	if move.cargo.get("status") == "delivered": return
	var site: Dictionary = run.cave.site_by_id("crystal_core")
	if site.is_empty(): return
	var point: Vector2 = move.cargo_position() if move.cargo_carried() else site.pos
	if not _visible_world().grow(105.0).has_point(point): return
	var at := world(point)
	var angle := 0.0
	if move.cargo_carried():
		var tail := world(run.body.parts.back().position)
		var tow := at.direction_to(tail)
		angle = tow.angle() - PI * .5
		var eye: Vector2 = at + tow * 31.0 * zoom
		draw_line(tail,eye,Color("#272320"),4.6*zoom,true)
		draw_line(tail,eye,Color("#e8c38e"),2.1*zoom,true)
	draw_set_transform(at, angle, Vector2.ONE * zoom)
	Props.stamp(self, Props.CARGO, Vector2.ZERO, 74.0)
	draw_set_transform(Vector2.ZERO)

func _paint_nest_egg(canvas, core: Dictionary, elapsed: float) -> void:
	if not (core.has("mine_sac") or core.has("mine_pillar") or core.has("mine_cluster")):
		super._paint_nest_egg(canvas,core,elapsed)
		return
	if core.hp <= 0.0: return
	var at := world(core.pos)
	if core.has("mine_sac"):
		Props.stamp(canvas, Props.SAC, at, 54.0 * zoom)
		var ratio := clampf(core.hp / core.max_hp, 0.0, 1.0)
		canvas.draw_arc(at,30*zoom,0,TAU,48,Color("#24271c"),5*zoom,true)
		canvas.draw_arc(at,30*zoom,-PI*.5,-PI*.5+TAU*ratio,48,Color("#cee67e"),2.8*zoom,true)
	elif core.has("mine_pillar"):
		Props.stamp(canvas, Props.PILLAR, at, 99.0 * zoom)
	else:
		Props.stamp(canvas, Props.CLUSTER, at, 61.0 * zoom)

func _paint_combat_overlay(canvas: WorldOverlay):
	super._paint_combat_overlay(canvas)
	if game == null or game.run == null or not game.mode.is_empty() or game.run.exploration == null: return
	if game.run.combat_actions != null and not game.radar_mode: _paint_tactic_actions(canvas)
	if game.p1 != null:
		_paint_p1_overlay(canvas)
		return
	var explore = game.run.exploration
	var pulse: Dictionary = explore.pulse
	if pulse.is_empty(): return
	var age: float = game.run.elapsed - pulse.born
	if age < 0.0 or age > explore.WAVE_TIME + explore.ECHO_TIME: return
	if age <= explore.WAVE_TIME:
		var progress: float = age / explore.WAVE_TIME
		var extent: float = pulse.radius * progress * zoom
		var at := world(pulse.origin)
		draw_sonar_wave(canvas, at, extent, 1.0 - progress)
	var viewport := get_viewport_rect().grow(36.0)
	for point: Dictionary in pulse.hits:
		var here := world(point.pos)
		var echo_age: float = age - point.delay
		if echo_age < 0.0 or echo_age >= explore.ECHO_TIME or not viewport.has_point(here) or not explore.sonar_hit_live(point): continue
		var fade := 1.0 - smoothstep(.8, explore.ECHO_TIME, echo_age)
		_draw_sonar_echo(canvas, here, explore.signal_color(point,pulse.level), point.group if pulse.level > 0 else "", echo_age, fade)

func _paint_p1_overlay(canvas: WorldOverlay):
	var r = game.p1
	var projection := get_viewport_rect()
	var edge_rect := projection.grow(-38.0)
	var obstacles: Array[Rect2] = game.hud.sonar_obstacles()
	_paint_p1_objective(canvas, projection, edge_rect, obstacles)
	if game.pin.is_finite() and not edge_rect.has_point(world(game.pin)):
		_p1_arrow(canvas,edge_rect,world(game.pin),"◇",r.pos.distance_to(game.pin),Color("#8ce7da"),.86,obstacles)
	_draw_p1_pulse(canvas,projection,edge_rect,obstacles)
	for enemy: Dictionary in r.enemies:
		if enemy.hp <= 0.0 or r.elapsed >= enemy.get("p1_sonar_until",0.0): continue
		var at := world(enemy.pos)
		if not projection.has_point(at): continue
		var size: float = (enemy.radius + 13.0) * zoom
		if not r.line_clear(r.pos,enemy.pos) or r.pos.distance_to(enemy.pos) >= Land.SIGHT_RADIUS:
			if enemy.kind != "boss":
				var texture: Texture2D = Brood.texture("enemy_"+enemy.species)
				canvas.draw_set_transform(at,enemy.angle+PI*.5,Vector2.ONE)
				canvas.draw_texture_rect(texture,Rect2(-Vector2.ONE*size,Vector2.ONE*size*2.0),false,Color("#f0aa9399"))
				canvas.draw_set_transform(Vector2.ZERO)
		canvas.draw_arc(at,size,0,TAU,28,Color("#fcb4a7bd"),1.6,true)
	_paint_hold(canvas,projection)

func _paint_p1_objective(canvas: WorldOverlay, projection: Rect2, edge_rect: Rect2, obstacles: Array[Rect2]):
	var r = game.p1
	var objective: Vector2 = r.chapter.objective_position()
	if not objective.is_finite() or objective.distance_to(r.pos) <= 35.0: return
	var direction := (world(objective) - projection.get_center()).normalized()
	var edge := _sonar_pointer(edge_rect,direction,_on_screen_edge(edge_rect,direction),obstacles,21.0)
	if not edge.is_finite(): return
	var angle := direction.angle()
	var notice: Dictionary = r.handoff
	var age: float = r.elapsed - notice.get("born",-INF)
	var pulses := INF
	if notice.get("kind") == "complete" and not notice.get("next",{}).is_empty():
		pulses = age - r.TASK_NEXT_BEAT
	elif notice.get("kind") == "accepted" and notice.done == ExpeditionText.text(r.chapter.lead().title):
		pulses = age
	var opacity := .35
	if pulses >= 0.0 and pulses < 1.7: opacity += .47 * sin(pulses / 1.7 * TAU) ** 2
	var ink := Color("#ecc181",opacity)
	Art.stamp(canvas,"haze",edge,Vector2(64,42),angle,Color(ink,opacity*.6))
	canvas.draw_arc(edge-direction*14.0,17.0,angle-.76,angle+.76,22,ink,3.0,true)
	obstacles.append(Rect2(edge-Vector2.ONE*19.0,Vector2.ONE*38.0))
	if not projection.has_point(world(objective)):
		_p1_echo_label(canvas,edge_rect,edge-direction*41.0,ExpeditionText.text("主线"),Color("#f0cb91"),minf(.85,opacity+.26),obstacles,edge)

func _draw_p1_pulse(canvas: WorldOverlay, projection: Rect2, edges: Rect2, obstacles: Array[Rect2]):
	var r = game.p1
	var chapter = r.chapter
	var pulse: Dictionary = chapter.pulse
	if pulse.is_empty(): return
	var age: float = r.elapsed - pulse.born
	var wave: float = chapter.P1_WAVE
	if age <= wave and age >= 0.0:
		draw_sonar_wave(canvas,world(pulse.origin),pulse.radius * age / wave * zoom,1.0 - age / wave)
	for target: Dictionary in pulse.hits:
		var echo_age: float = age - target.delay
		if echo_age < 0.0 or echo_age >= chapter.P1_ECHO or not chapter.sonar_hit_live(target): continue
		var fade := 1.0 - smoothstep(3.3,4.5,echo_age)
		var mineral := target.has("cell")
		var classified: bool = mineral or pulse.level > 0
		var ink: Color = chapter.signal_color(target, 1 if classified else 0)
		var at := world(target.pos)
		var distance: float = r.pos.distance_to(target.pos)
		var label := ExpeditionText.text(target.label) if classified else ExpeditionText.text("? 未知信号")
		var badge := -1
		if classified:
			match target.group:
				"ore": badge = Props.ORE_ECHO
				"gear": badge = Props.GEAR_ECHO
				"nest": badge = Props.NEST_ECHO
		var beat := .5 + .5 * sin(echo_age * 7.5)
		var radius: float = (lerpf(8.0, 13.0, beat) if mineral else lerpf(26.0, 38.0, beat)) * zoom
		if not edges.has_point(at) or not _sonar_space_clear(at, radius, obstacles):
			_p1_arrow(canvas,edges,at,label,distance,ink,fade,obstacles,badge)
		else:
			if mineral:
				canvas.draw_circle(at, 2.5 * zoom, Color(ink, fade))
			else:
				Art.stamp(canvas,"haze",at,Vector2.ONE*radius*3.6,0,Color(ink,fade*.43))
				canvas.draw_arc(at,radius*.71,0,TAU,36,Color(ink,fade*.53),1.4,true)
			canvas.draw_arc(at,radius,0,TAU,44,Color(ink,fade*.92),1.6 if mineral else 2.2,true)
			_p1_echo_label(canvas,projection.grow(-18.0),at+Vector2(0,radius+23.0),
				"%s  ·  %dm" % [label,ceili(distance/Land.CELL)],ink,fade,obstacles,at,badge)

func _on_screen_edge(rect: Rect2, direction: Vector2) -> Vector2:
	var half := rect.size * .5
	var factor := minf(half.x/maxf(.001,absf(direction.x)),half.y/maxf(.001,absf(direction.y)))
	return rect.get_center() + direction * factor

func _sonar_pointer(rect: Rect2, direction: Vector2, point: Vector2, obstacles: Array[Rect2], clearance := 14.0) -> Vector2:
	if not rect.has_area() or direction.is_zero_approx(): return Vector2.INF
	var edge := point if rect.has_point(point) else _on_screen_edge(rect,direction)
	var tangent := direction.orthogonal()
	for inward: float in [0.0,32.0,72.0,124.0,188.0,258.0,332.0]:
		for across: float in [0.0,-36.0,36.0,-82.0,82.0,-144.0,144.0]:
			var candidate := (edge - direction * inward + tangent * across).clamp(rect.position, rect.end)
			if _sonar_space_clear(candidate, clearance, obstacles): return candidate
	return Vector2.INF

func _sonar_space_clear(at: Vector2, extent: float, obstacles: Array[Rect2]) -> bool:
	var occupied := Rect2(at-Vector2.ONE*extent,Vector2.ONE*extent*2.0)
	for block in obstacles:
		if block.intersects(occupied): return false
	return true

func _p1_arrow(canvas: WorldOverlay, rect: Rect2, point: Vector2, label: String, distance: float, ink: Color, fade: float, obstacles: Array[Rect2], badge := -1):
	var direction := (point - rect.get_center()).normalized()
	var edge := _sonar_pointer(rect,direction,point,obstacles)
	if not edge.is_finite(): return
	var wing := direction.orthogonal()
	var triangle := PackedVector2Array([edge+direction*7.0,edge-direction*11.0+wing*9.0,edge-direction*11.0-wing*9.0])
	Art.stamp(canvas,"haze",edge,Vector2(73,62),direction.angle(),Color(ink,fade*.72))
	canvas.draw_colored_polygon(triangle,Color(ink,fade))
	obstacles.append(Rect2(edge-Vector2.ONE*10.0,Vector2.ONE*20.0))
	_p1_echo_label(canvas,rect,edge-direction*42.0,"%s  %dm" % [label,ceili(distance/Land.CELL)],ink,fade,obstacles,edge,badge)

func _p1_echo_label(canvas: WorldOverlay, rect: Rect2, at: Vector2, label: String, ink: Color, fade: float, obstacles: Array[Rect2], anchor: Vector2, badge := -1):
	var font := UI.font()
	var width := ceilf(font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	if badge >= 0: width += 23.0
	if width + 12.0 > rect.size.x: return
	for offset in [Vector2.ZERO,Vector2(-86,0),Vector2(86,0),Vector2(0,32),Vector2(0,-32),
			Vector2(-126,32),Vector2(126,32),Vector2(-168,-31),Vector2(168,-31)]:
		var baseline: Vector2 = at+offset
		var left := clampf(baseline.x-width*.5,rect.position.x+6.0,rect.end.x-width-6.0)
		var y := clampf(baseline.y,rect.position.y+20,rect.end.y-6)
		var box := Rect2(left-6,y-18,width+12,24)
		if obstacles.any(func(block): return block.intersects(box)): continue
		if offset != Vector2.ZERO:
			var elbow := anchor.clamp(box.position,box.end)
			if anchor.distance_squared_to(elbow) < 165.0**2:
				canvas.draw_line(anchor.lerp(elbow,.28),elbow,Color(ink,fade*.5),1.3,true)
		canvas.draw_rect(box,Color("#171b1b",fade*.86))
		if badge >= 0:
			Props.stamp(canvas, badge, Vector2(left+9.0,y-6.0), 20.0, Color(Color.WHITE,fade))
			left += 23.0
		canvas.draw_string(font,Vector2(left,y),label,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(ink,fade))
		obstacles.append(box.grow(3.0))
		return

func _paint_hold(canvas: WorldOverlay, view: Rect2):
	var r = game.p1
	var ring: Dictionary = r.work.ring()
	if ring.is_empty(): return
	var site := world(ring.pos)
	var at := site + Vector2(0,-maxf(54.0,56.0*zoom))
	if not view.has_point(at): return
	var color := "#f5d08b"
	if ring.job in ["repair","beacon","cargo","deliver","crystal"]: color = "#a0e3d5"
	if ring.job in ["drill","shaft"]: color = "#f4aa82"
	var ink := Color("#f08777" if ring.hit else color,ring.alpha)
	canvas.draw_circle(at,29.0,Color("#161c1a",.92*ring.alpha),true,-1,true)
	canvas.draw_arc(at,24.5,0,TAU,64,Color("#161916",.95*ring.alpha),5.5,true)
	if ring.progress > 0.0:
		var end_angle: float = TAU * ring.progress - PI * .5
		canvas.draw_arc(at,24.5,-PI*.5,end_angle,64,ink,3.8,true)
		canvas.draw_circle(at + Vector2.from_angle(end_angle)*24.5,2.6,Color("#ffecd0",ring.alpha),true,-1,true)
	canvas.draw_rect(Rect2(at-Vector2(10,11),Vector2(20,22)),Color("#e8e4d8",ring.alpha))
	canvas.draw_string(UI.font(),at+Vector2(-10,6),"F",HORIZONTAL_ALIGNMENT_CENTER,20,16,Color("#141514",ring.alpha))
	var origin := world(r.pos)
	match ring.job:
		"deposit","deliver","cargo":
			if ring.job in ["deliver","cargo"]: origin = world(r.body.parts.back().position)
			for i in 6:
				var phase := fposmod(r.elapsed * (1.4+.9*ring.progress) + i / 6.0, 1.0)
				var stream := origin.lerp(site,phase)
				canvas.draw_circle(stream+Vector2(0,-3.0-9.0*sin(PI*phase)),2.0,Color(ink,ring.alpha*sin(PI*phase)),true,-1,true)
		"repair","beacon":
			var wire := PackedVector2Array([origin])
			var normal := origin.direction_to(site).orthogonal()
			for i in range(1,6):
				wire.append(origin.lerp(site,i/6.0) + normal * sin(i * 3.0 + r.elapsed * 40.0) * 6.0)
			wire.append(site)
			canvas.draw_polyline(wire,Color(ink,ring.alpha*(.28+.57*ring.progress)),2.0,true)
		"drill","shaft","blast_gate","pillar":
			var flash: float = .3 + .7 * sin(r.elapsed * (9.0+14.0*ring.progress)) ** 2
			Art.stamp(canvas,"haze",site,Vector2.ONE*88.0,0,Color("#fa663e",ring.alpha*flash*.6))
		_:
			for i in 5:
				var phase := fposmod(r.elapsed * 1.9 + i * .2, 1.0)
				var spark: Vector2 = site + Vector2.from_angle(i*2.4) * phase * (18.0+28.0*ring.progress)
				canvas.draw_circle(spark,2.0,Color(ink,ring.alpha*(1.0-phase)),true,-1,true)

func draw_sonar_wave(canvas: WorldOverlay, at: Vector2, extent: float, fade: float):
	if extent < 3.0: return
	var steps := clampi(ceili(extent * .42), 64, 256)
	var soft := minf(16.0,extent * .35)
	canvas.draw_arc(at,extent-soft*.5,0,TAU,steps,Color("#9ceada",.09*fade),soft,true)
	canvas.draw_arc(at,extent-soft*.2,0,TAU,steps,Color("#aaeeda",.22*fade),soft*.43,true)
	canvas.draw_arc(at,extent,0,TAU,steps,Color("#ffecd8",.72*fade),2.2,true)
	canvas.draw_arc(at,extent*.91,0,TAU,steps,Color("#f1deae",.25*fade),1.3,true)

func _draw_sonar_echo(canvas: WorldOverlay, at: Vector2, ink: Color, group: String, age: float, fade: float):
	var beat := .62 + .38 * sin(age * (12.0 if group == "ore" else 6.0)) ** 2
	var span := (8.0 + 5.0 * beat) * sqrt(zoom)
	Art.stamp(canvas,"haze",at,Vector2.ONE*span*5.0,0,Color(ink,.7*fade))
	if group == "gear":
		canvas.draw_polyline(PackedVector2Array([at+Vector2.UP*span,at+Vector2.RIGHT*span*.76,
			at+Vector2.DOWN*span,at+Vector2.LEFT*span*.76,at+Vector2.UP*span]), Color(ink,fade), 2.0, true)
	elif group == "nest":
		canvas.draw_arc(at,span,0.0,TAU,22,Color(ink,.8*fade),2.0,true)
		canvas.draw_circle(at,span*.4,Color(ink,fade),true,-1,true)
	else:
		canvas.draw_circle(at,span*.34,Color(ink,.9*beat*fade),true,-1,true)

func _draw_mining_chips(land: Land):
	for chip in land.chips:
		var age := land.chip_clock - float(chip.born)
		var progress := clampf(age / Land.CHIP_LIFE, 0.0, 1.0)
		var floor_at := world(Vector2(chip.pos) + Vector2(chip.v) * age * (1.0 - .5 * progress))
		var at: Vector2 = floor_at - Vector2.DOWN * sin(PI * progress) * 7.0 * zoom
		var axis: Vector2 = Vector2.from_angle(chip.angle + age * chip.spin) * float(chip.size) * zoom
		var side := axis.orthogonal() * .65
		var ink: Color = chip.color
		ink.a = 1.0 - smoothstep(.55, 1.0, progress)
		draw_line(floor_at - axis * .6, floor_at + axis * .6, Color(0, 0, 0, ink.a * .36), maxf(1.0, zoom * 2))
		draw_colored_polygon(PackedVector2Array([at - axis, at + side, at + axis, at - side * .55]), ink)
