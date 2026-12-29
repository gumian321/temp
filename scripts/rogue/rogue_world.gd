extends Node2D
const Art=preload("res://scripts/combat_art.gd")
const BodyArt=preload("res://scripts/centipede_art.gd")
const Charcoal=preload("res://scripts/charcoal_art.gd")
const Brood=preload("res://scripts/brood_theme.gd")
const Projectile=preload("res://scripts/insect_projectiles.gd")
const Liquid = preload("res://scripts/viscous_projectiles.gd")
const Catalog=preload("res://scripts/rogue/rogue_catalog.gd")
const Terrain = preload("res://scripts/cave_terrain.gd")
const Legs = preload("res://scripts/centipede_legs.gd")
const SpiderArt = preload("res://scripts/spider_art.gd")
const Run = preload("res://scripts/rogue/rogue_run.gd")
const CatGunner = preload("res://scripts/rogue/cat_gunner_feedback.gd")
const WarningArt = preload("res://scripts/rogue/rogue_warning_art.gd")
const CaveLight = preload("res://scripts/rogue/rogue_cave_light.gd")
const GearArt = preload("res://scripts/rogue/rogue_gear_art.gd")
const UI = preload("res://scripts/game_ui.gd")
const Lightning = preload("res://scripts/rogue/rogue_lightning_art.gd")
const OrbitArt = preload("res://scripts/rogue/rogue_orbit_art.gd")
const WeaponFx = preload("res://scripts/rogue/rogue_weapon_fx.gd")
const ElementalArt = preload("res://scripts/rogue/rogue_elemental_art.gd")
const BranchArt = preload("res://scripts/rogue/rogue_branch_art.gd")
const BossArt = preload("res://scripts/rogue/rogue_boss_art.gd")
const HatcheryArt = preload("res://scripts/rogue/rogue_hatchery_art.gd")
const GroveArt = preload("res://scripts/rogue/rogue_grove_art.gd")
const Coin = preload("res://assets/ui_field/ironjaw_gold_coin.png")
const HEAD_HEAL_ICON = preload("res://assets/ui_field/ironjaw_head_heal.png")
const BODY_REPAIR_ICON = preload("res://assets/ui_field/ironjaw_body_repair.png")
const HEAD_HEAL_COLOR = Color("ffa591")
const BODY_REPAIR_COLOR = Color("9cf6c6")
const ASSEMBLY_GLEAM = Color("fff3cd")
const Merchant = preload("res://assets/special_encounters/treasure.png")
const MajorBossAtlas = preload("res://assets/combat_generated/major_bosses.png")
const ExitPortal = preload("res://assets/rogue_warnings/exit_black_hole.png")
const COMBAT_FEEDBACK = preload("res://assets/combat_generated/ironjaw_combat_feedback.png")
const COMBO_INK = {"storm": 2, "blade": 3, "plague": 4, "brood": 5}
const MAJOR_REGIONS = [
	Rect2(33, 46, 501, 440), Rect2(540, 4, 463, 500), Rect2(1048, 0, 454, 512),
	Rect2(4, 516, 509, 480), Rect2(516, 516, 495, 480), Rect2(1014, 516, 519, 480),
]
const LOOT_COLORS = {"xp": Color("83e8ff"), "ore": Color("ffc774"), "crystal_ore": Color("bbedff"), "heal": Color("ff7094")}
const TREASURE_GOLD := Color("fff1bd")
const CORE_SHOT_COLOR = Color("ffe4a4")
const ARENA_EDGE = Color("e2a779")
const COUNTER_NUMBER_COLOR = Color("ffd27c")
const RESISTED_NUMBER_COLOR = Color("aeb7cc")
const IMMUNE_NUMBER_COLOR = Color("9da6b6")
const CRYSTAL_ARMOR_COLOR = Color("ffdbb8")
const COUNTER_NUMBER_ICON = preload("res://assets/ui_field/ironjaw_damage_up.png")
const RESISTED_NUMBER_ICON = preload("res://assets/ui_field/ironjaw_damage_down.png")

class Ground extends Node2D:
	var scene
	func _draw(): scene.draw_ground(self)

class WorldOverlay extends Node2D:
	var paint: Callable
	@onready var scene = get_parent()

	func world(at: Vector2) -> Vector2:
		return scene.world(at)

	var zoom: float:
		get: return scene.zoom

	func _draw():
		paint.call(self)

var game
var ground: Ground
var terrain_layer: Node2D
var cave_light: Node2D
var threats: WorldOverlay
var combat_overlay: WorldOverlay
var legs = Legs.new()
var leg_phase = 0.0
var mouth_activity = 0.0
var camera=Vector2.ZERO
var zoom=1.0
var actor_batches:Dictionary={}
var shadow_batch:MultiMesh
var shadow_source:Texture2D
var use_instance_batches=true
var external_hunter_models := false
var alternate_enemy_art := false
var use_custom_elite_art := false
var world_art_3d := false
var cat_feedback = CatGunner.new()
var orbit_art = OrbitArt.new()
var weapon_fx = WeaponFx.new()
var boss_art = BossArt.new()
var major_sprites: Array[AtlasTexture] = []
var treasure_glow := _treasure_light([0.0, .26, .60, 1.0], [Color.WHITE, Color(Color.WHITE, .66),
	Color(Color.WHITE, .19), Color(Color.WHITE, 0.0)])
var treasure_ring := _treasure_light([0.0, .48, .58, .64, .69, .74, .81, .87, 1.0], [Color("fff7db", .24),
	Color("fff7db", .14), Color("ffe7ac", .06), Color("f6ca77", .72), Color("fff9d9", .98),
	Color("ffe5a9", .92), Color("ffe582", .88), Color("fff7db", 0.0), Color("fff7db", 0.0)])

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not cat_feedback.is_loaded() and OS.has_feature("editor"):
		cat_feedback.load_from(ProjectSettings.globalize_path("res://distribution/" + CatGunner.ASSET_FOLDER))
	if not cat_feedback.is_loaded() and not cat_feedback.load_project():
		cat_feedback.load_from(OS.get_executable_path().get_base_dir().path_join(CatGunner.ASSET_FOLDER))
	ground = Ground.new(); ground.scene = self; ground.z_index = -7; add_child(ground)
	terrain_layer = Terrain.new(); add_child(terrain_layer); terrain_layer.setup(); terrain_layer.hide()
	cave_light = CaveLight.new()
	cave_light.z_index = 1
	cave_light.hide()
	add_child(cave_light)
	threats = WorldOverlay.new()
	threats.paint = _paint_fog_overlay
	threats.z_index = 2
	threats.hide()
	add_child(threats)
	weapon_fx.attach(self)
	combat_overlay = WorldOverlay.new()
	combat_overlay.paint = _paint_combat_overlay
	add_child(combat_overlay)
	BodyArt.prepare()
	for name in ["grub","beetle","moth","sac","mantis","queen"]:
		var source=Brood.texture("enemy_"+name)
		actor_batches[name]={"source":source.atlas,"mesh":make_batch(source),"count":0}
	for rect in MAJOR_REGIONS:
		var piece = AtlasTexture.new()
		piece.atlas = MajorBossAtlas
		piece.region = rect
		piece.filter_clip = true
		major_sprites.append(piece)
	boss_art.prepare(MajorBossAtlas, MAJOR_REGIONS)
	for key in ["impact","ring","haze","streak","skill_wake_toxin","skill_wake_boneblade","skill_discharge","skill_void_b"]:Art.texture(key)
	var shadow=Art.texture("shadow");shadow_source=shadow.atlas;shadow_batch=make_batch(shadow)

func make_batch(source:AtlasTexture)->MultiMesh:
	var vertices=PackedVector3Array();var uv=PackedVector2Array()
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		vertices.append(Vector3(corner.x-.5,corner.y-.5,0));uv.append((source.region.position+corner*source.region.size)/source.atlas.get_size())
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var batch=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_2D;batch.use_colors=true;batch.mesh=mesh;batch.instance_count=650;batch.visible_instance_count=0
	return batch

func _paint_actor_batches():
	draw_multimesh(shadow_batch,shadow_source)
	for entry in actor_batches.values():draw_multimesh(entry.mesh,entry.source)

func _egg_texture() -> Texture2D:
	return Brood.texture("enemy_sac")

func _uses_enemy_sprite(_enemy: Dictionary) -> bool:
	return true

func _paint_web_spider(enemy: Dictionary, elapsed: float, tint: Color):
	HatcheryArt.paint_spider(self, enemy, elapsed, tint)

func sync_batches():
	if game.run==null:return
	var run=game.run
	if run.enemies.size() > shadow_batch.instance_count:
		shadow_batch.instance_count = nearest_po2(run.enemies.size())
	for entry in actor_batches.values():
		if run.enemies.size() > entry.mesh.instance_count: entry.mesh.instance_count = nearest_po2(run.enemies.size())
	var screen = get_viewport_rect().size
	var center = screen * .5
	var rect = Rect2(camera - center / zoom, screen / zoom).grow(120)
	var shadow_offset = Vector2(0, 9) * zoom
	for entry in actor_batches.values():entry.count=0
	var shadows=0
	for enemy in run.enemies:
		if enemy.kind=="boss" or not rect.has_point(enemy.pos):continue
		if use_custom_elite_art and enemy.kind == "elite": continue
		if enemy.get("room_skill", "") in ["hatchery_web", "mine_web_spinner", "grove_shell", "grove_shield_source", "grove_ram"]: continue
		var size=Vector2.ONE*float(enemy.get("visual_extent",enemy.radius*2.8+10))*zoom
		var tint = _enemy_tint(enemy)
		var at = (Vector2(enemy.pos) - camera) * zoom + center
		if _uses_enemy_sprite(enemy):
			var entry: Dictionary = actor_batches[enemy.species]
			var index: int = entry.count
			var lift: Vector2 = Vector2.UP * float(enemy.get("drill_lift", 0.0)) * zoom
			var angle := float(enemy.angle) + PI * .5 + float(enemy.get("drill_tilt", 0.0))
			entry.mesh.set_instance_transform_2d(index,Transform2D(angle,size*_enemy_hit_scale(enemy),0,at+lift))
			entry.mesh.set_instance_color(index,tint)
			entry.count += 1
		shadow_batch.set_instance_transform_2d(shadows,Transform2D(0,size*.85,0,at+shadow_offset))
		shadow_batch.set_instance_color(shadows,Color(0,0,0,.6 * tint.a));shadows+=1
	for entry in actor_batches.values():entry.mesh.visible_instance_count=entry.count
	shadow_batch.visible_instance_count=shadows

func _enemy_hit_scale(enemy: Dictionary) -> Vector2:
	if enemy.get("room_skill", "") == "pounce" and enemy.windup: return Vector2(1.12, .76)
	if enemy.get("needle_windup", false): return Vector2(1.24, .87)
	var skill: String = enemy.get("room_skill", "")
	if skill == "grove_spore" and enemy.windup: return Vector2(1.28, 1.17)
	if skill == "grove_gate_guard" and enemy.windup: return Vector2(1.10, .78)
	if enemy.flash <= 0.0 or enemy.get("element", "neutral") == "neutral": return Vector2.ONE
	var phase = clampf(enemy.flash / Run.HIT_REACTION_TIMES[Run.HitMatchup.COUNTER], 0.0, 1.0)
	var recoil = phase * phase
	return Vector2(1.0 - recoil * .18, 1.0 + recoil * .12)

func _enemy_status_height(enemy: Dictionary) -> float:
	return enemy.radius


func _enemy_tint(enemy: Dictionary) -> Color:
	var element: String = enemy.get("element", "neutral")
	if element != "neutral":
		var hue: Color = Catalog.ELEMENT_COLORS[element]
		var phase = clampf(enemy.flash / Run.HIT_REACTION_TIMES[Run.HitMatchup.COUNTER], 0.0, 1.0)
		var color = Color.WHITE.lerp(hue, .68 - phase * .57)
		if enemy.has("swarm_entry") and enemy.emerging > 0.0:
			color.a = lerpf(1.0, .20, clampf(enemy.emerging / Run.SwarmRange.ARRIVAL_FADE, 0.0, 1.0))
		return color
	if enemy.kind == "elite": return Color("ecc98e")
	if enemy.has("plates"):
		if enemy.flash > 0.0: return Color("ffd2d8")
		return Color("ffe3bb") if Run.Boss.shell_open(enemy) else Color.WHITE
	if enemy.kind in ["boss", "guard"]:
		var shell = Color("ffd393") if Run.Boss.shell_open(enemy) else Color("b0c8f0")
		return shell.lerp(Color("ffd2d8"), .46) if enemy.flash > 0.0 else shell
	if enemy.flash > 0.0: return Color("ffb6cd")
	var tint = Color("bdddb3") if enemy.poison > 0.0 else Color.WHITE
	if enemy.has("swarm_entry") and enemy.emerging > 0.0:
		tint.a = lerpf(1.0, .20, clampf(enemy.emerging / Run.SwarmRange.ARRIVAL_FADE, 0.0, 1.0))
	return tint

func reset_for_run():
	legs.reset()
	leg_phase = 0.0
	mouth_activity = 0.0
	terrain_layer.reset()
	cave_light.reset()
	weapon_fx.clear()
	combat_overlay.queue_redraw()
	threats.hide()
	terrain_layer.cave = game.run.cave if game.run != null else null
	terrain_layer.set_mineral_sheen(game.run != null and game.run.uses_gold())
	camera = game.run.pos if game.run != null else Vector2.ZERO
	if game.run != null: game.run.cat_gunner_feedback = cat_feedback.is_loaded()
	if game.run == null:
		terrain_layer.hide()
		ground.queue_redraw()
		queue_redraw()

func _update_camera(run, dt: float) -> void:
	if run.training:
		var screen = get_viewport_rect().size
		if run.training_formation == "swarm":
			var playfield_width = screen.x - minf(332.0, screen.x * .34) - 32.0
			if game is Node and is_instance_valid(game.range_hud):
				playfield_width = game.range_hud.get_global_rect().position.x - 16.0
			zoom = minf(maxf(1.0, playfield_width) / Run.SwarmRange.VIEW_EXTENT.x, screen.y / Run.SwarmRange.VIEW_EXTENT.y)
			camera = Vector2.RIGHT * (screen.x - playfield_width) * .5 / zoom
		else:
			zoom = clampf(minf(screen.x / 1280.0, screen.y / 760.0), .44, 1.0)
			camera = Vector2(155.0, 0.0).lerp(run.pos, .48)
			camera.x += minf(332.0, screen.x * .34) * .50 / zoom
	else:
		zoom = 1.0
		camera = camera.lerp(run.pos, 1.0 - exp(-8.0 * dt))
		if game is Node and game.combination_trial:
			var screen = get_viewport_rect().size
			zoom = clampf(screen.x / 1280.0, .44, 1.0)

func _sync_terrain_view() -> void:
	terrain_layer.sync_view(camera, get_viewport_rect().size, zoom, world(Vector2.ZERO), not game.radar_mode)

func _sync_cave_light(run) -> void:
	var vein: Vector2 = run.cave.nearby_gold_vein(run.pos) if run.first_ironjaw_stage() else Vector2.INF
	cave_light.sync(terrain_layer, run.pos, world(run.pos), run.facing, zoom, run.elapsed, vein, run.body.parts, run.shots)

func _uses_cave_light(run) -> bool:
	return run.expedition and not run.preview and not run.training

func _sync_gameplay_view(run) -> void:
	run.view = get_viewport_rect().size / zoom
	run.view_center = camera

func sync(dt:float):
	if game.run==null:return
	var run=game.run
	_update_camera(run, dt)
	_sync_gameplay_view(run)
	_sync_terrain_view()
	if run.uses_gold():
		var mineral_layer: Node2D = terrain_layer.unified_pass if terrain_layer.unified_pass.visible else terrain_layer.minerals
		mineral_layer.material.set_shader_parameter("mineral_seconds", fposmod(run.elapsed, 1.0 / .39))
	cave_light.visible = terrain_layer.visible and _uses_cave_light(run)
	threats.visible = cave_light.visible and run.expedition
	if cave_light.visible:
		_sync_cave_light(run)
		threats.queue_redraw()
	sync_batches()
	var motion_dt: float = run.player_action_delta(dt)
	if run.body != null and run.body.character_id == "centipede":
		leg_phase += run.body.velocity.length() * motion_dt * .075
		legs.step(run.body, motion_dt)
	mouth_activity = move_toward(mouth_activity, 1.0 if not run.head_aim.is_zero_approx() else 0.0, motion_dt * 8.0)
	if run.cave != null and run.cave.mining_active: mouth_activity = 1.0
	ground.queue_redraw()
	combat_overlay.queue_redraw()
	queue_redraw()

func world(at:Vector2)->Vector2:
	return (at-camera)*zoom+get_viewport_rect().size*.5

func ground_from_screen(at: Vector2) -> Vector2:
	return (at - get_viewport_rect().size * .5) / zoom + camera

func visual_scale(_at: Vector2) -> float:
	return zoom

func nearest_elemental_enemy() -> Dictionary:
	var run = game.run
	if run.stage < Run.Ironjaw.GROVE_STAGE: return {}
	var visible = get_viewport_rect()
	var nearest: Dictionary = {}
	var best = INF
	for enemy in run.enemies:
		if enemy.hp <= 0.0 or enemy.get("element", "neutral") == "neutral": continue
		var distance: float = run.pos.distance_squared_to(enemy.pos)
		var score = distance * (.32 if enemy.get("ward", 0.0) > 0.0 else 1.0)
		if score < best and visible.has_point(world(enemy.pos)) and _nearby_drop(run, enemy.pos):
			nearest = enemy
			best = score
	return nearest

func organ_icon_size(character: String) -> float:
	return 36.0 if character == "spider" else 46.0

func sprite(texture:Texture2D, at:Vector2, size:Vector2, angle:float=0, tint:Color=Color.WHITE):
	if texture==null:return
	draw_set_transform(world(at),angle,Vector2.ONE*zoom)
	draw_texture_rect(texture,Rect2(-size*.5,size),false,tint)
	draw_set_transform(Vector2.ZERO)

func draw_ground(canvas: Node2D):
	var screen=get_viewport_rect().size
	var grove: bool = game != null and game.run != null and game.run.stage == Run.Ironjaw.GROVE_STAGE and game.run.has_campaign_goal()
	var tyrant: bool = game != null and game.run != null and game.run.is_tyrant_stage()
	canvas.draw_rect(Rect2(Vector2.ZERO,screen),Color("142128") if tyrant else (Color("121c19") if grove else Color("141515")))
	var texture=Charcoal.texture("ground")
	var tile=512.0
	var low=camera-screen/(2*zoom)
	var high=camera+screen/(2*zoom)
	var tint = Color(.47,.62,.56,.68) if grove else Color(.6,.6,.6,.65)
	if tyrant: tint = Color(.48, .62, .74, .68)
	for x in range(floori(low.x/tile),ceili(high.x/tile)+1):
		for y in range(floori(low.y/tile),ceili(high.y/tile)+1):
			canvas.draw_texture_rect(texture,Rect2(world(Vector2(x,y)*tile),Vector2.ONE*tile*zoom),false,tint)

func _paint_arena_boundary(run):
	var at = world(run.arena_center)
	var radius: float = run.arena_radius * zoom
	var width = maxf(.65, zoom)
	var offset: Vector2 = run.pos - run.arena_center
	var limit = Run.Body.arena_head_limit(run.arena_radius, run.body.character_id if run.body != null else "centipede")
	var approach = 1.0 - smoothstep(0.0, 105.0, limit - offset.length())
	draw_arc(at, radius + 2.0 * zoom, 0.0, TAU, 257, Color(ARENA_EDGE, .07 + .05 * approach), 12.0 * width, true)
	draw_arc(at, radius, 0.0, TAU, 257, Color("38221d", .82), 5.0 * width, true)
	draw_arc(at, radius, 0.0, TAU, 257, Color(ARENA_EDGE, .67 + .25 * approach), 1.75 * width, true)
	var marks = PackedVector2Array()
	for i in 48:
		var axis = Vector2.from_angle(i * TAU / 48.0)
		marks.append(at + axis * (radius + 4.0 * zoom))
		marks.append(at + axis * (radius + (12.0 if i % 4 == 0 else 8.0) * zoom))
	draw_multiline(marks, Color(ARENA_EDGE, .32), width, true)

func _draw():
	if game==null or game.run==null or game.run.base_refit or game.radar_mode:
		weapon_fx.clear()
		return
	var run=game.run
	weapon_fx.begin_frame(run.elapsed)
	var compact_impacts: bool = run.uses_modern_combat()
	var visible_world = _visible_world()
	var grove_layout: bool = run.cave is Run.Ironjaw and run.cave.grove_layout
	var swarming = run.training and run.training_formation == "swarm"
	if run.training:
		if not swarming: Run.SkillRange.paint_floor(self, self, run.training_formation, run.training_pack)
	elif run.expedition: _paint_expedition(run, visible_world)
	if run.uses_gold() and not world_art_3d: _paint_player_auras(run, visible_world)
	if run.has_arena_boundary(): _paint_arena_boundary(run)
	if not world_art_3d:
		_paint_field_effects(run, visible_world)
		_paint_loot(run, visible_world)
	if use_instance_batches:
		_paint_actor_batches()
	for enemy in run.enemies:
		if not visible_world.has_point(enemy.pos):continue
		if enemy.get("room_skill", "") == "grove_ram": continue # Drawn with its shell and name above the cave light.
		var boss=enemy.kind=="boss"
		var major = boss and enemy.has("plates")
		var web_spider = enemy.get("room_skill", "") in ["hatchery_web", "mine_web_spinner"]
		var grove_ward_actor = enemy.get("room_skill", "") in ["grove_shell", "grove_shield_source"]
		var health_bar = (boss and not major) or enemy.kind == "elite" or enemy.kind == "guard" or web_spider or grove_ward_actor
		var showing_arrival = not grove_layout and not enemy.has("swarm_entry") and enemy.get("emerging", 0.0) > 0.0
		if use_instance_batches and not boss and not health_bar and not showing_arrival and enemy.mark <= 0.0: continue
		var size=Vector2.ONE*float(enemy.get("visual_extent",enemy.radius*2.8+10))
		if boss:size*=1.1+sin(run.elapsed*4)*.025
		var tint = _enemy_tint(enemy)
		if enemy.get("burrowed", false): tint.a *= .26
		if showing_arrival:
			var duration = Run.Boss.ARRIVAL_TIME if boss else Run.ENEMY_ARRIVAL_TIME
			var ready = clampf(1.0 - float(enemy.emerging) / duration, 0.0, 1.0)
			var radius = size.x * (.69 if boss else .50) * zoom
			WarningArt.paint_arrival(self, world(enemy.pos), radius, ready, boss)
		if alternate_enemy_art:
			pass # The alternate batch includes elites, special enemies and bosses.
		elif use_custom_elite_art and enemy.kind == "elite":
			_paint_elite_body(self, enemy, tint)
		elif web_spider:
			_paint_web_spider(enemy, run.elapsed, tint)
		elif grove_ward_actor:
			GroveArt.paint_enemy(self, enemy, run.elapsed, tint)
		elif boss or not use_instance_batches:
			Art.stamp(self,"shadow",world(enemy.pos+Vector2(0,9)),size*.85*zoom,0,Color(0,0,0,.6 * tint.a))
			var recoil = _enemy_hit_scale(enemy)
			if major:
				var index: int = enemy.boss_kind
				if index == 3: index += Run.Boss.major_phase(enemy) - 1
				if index <= Run.Ironjaw.GROVE_STAGE or enemy.get("tyrant_molt", false):
					if enemy.get("hatchery_queen", false) and Run.Boss.shell_open(enemy):
						tint = tint.lerp(Color("fff4ca"), .30)
					if enemy.get("tyrant_molt", false):
						var molt: float = run.tyrant_molt_time()
						var element: Color = Catalog.ELEMENT_COLORS[enemy.element]
						tint = element.lerp(Color.WHITE, .16)
						if molt > 0.0:
							var pulse = sin(molt * 8.0) * .05
							Art.stamp(self, "haze", world(enemy.pos), size * (1.32 + pulse) * zoom, 0.0, Color(element, .38))
							size *= Vector2(1.0 + pulse, .92 - pulse)
					boss_art.paint(self, index, world(enemy.pos), size * recoil * zoom, enemy, run.elapsed, tint)
				else:
					var texture = major_sprites[index]
					var aspect = texture.get_size()
					sprite(texture, enemy.pos, size * recoil * aspect / maxf(aspect.x, aspect.y), enemy.angle, tint)
			else:
				sprite(Brood.texture("enemy_"+enemy.species),enemy.pos,size*recoil,enemy.angle+PI*.5,tint)
		if not world_art_3d: _paint_enemy_status(self, enemy, tint, health_bar)
		if not threats.visible and float(enemy.get("ward", 0.0)) > 0.0: _paint_element_ward(self, enemy, run.elapsed)
	if not world_art_3d:
		for core in run.nests:
			if not visible_world.has_point(core.pos): continue
			if core.get("hatchery", false):
				if not threats.visible or not _nearby_drop(run, core.pos): _paint_hatchery_egg(self, core, run.elapsed)
				continue
			_paint_nest_egg(self, core, run.elapsed)
		_paint_weapon_orbits(run, visible_world)
	_paint_detached_organs(run, visible_world)
	if not world_art_3d: _paint_flagellum(run, visible_world)
	draw_player(run)
	if not world_art_3d: _paint_projectiles(run, visible_world, self)
	if not world_art_3d and (run.uses_modern_combat() or run.cat_gunner_feedback):
		var hit_opacity = 1.0 / sqrt(maxf(1.0, run.hit_effects.size() / 18.0)) if run.uses_modern_combat() else 1.0
		for hit in run.hit_effects:
			if not visible_world.grow(hit.radius).has_point(hit.pos): continue
			if run.uses_modern_combat():
				var opacity: float = hit_opacity * hit.get("opacity", 1.0)
				_paint_expedition_impact(hit, opacity)
			else:
				cat_feedback.paint_impact(self, hit, zoom, 1.0, hit_opacity, compact_impacts)
	if not world_art_3d: _paint_world_effects(run, visible_world)
	weapon_fx.end_frame()

func _paint_magma_zone(canvas, zone: Dictionary, _visible_world: Rect2) -> void:
	ElementalArt.paint_zone(canvas, zone)


func _paint_branch_fields(canvas, run, visible_world: Rect2) -> void:
	BranchArt.paint_fields(canvas, run, visible_world)


func _paint_field_effects(run, visible_world: Rect2, canvas = null, fx = null) -> void:
	if canvas == null: canvas = self
	if fx == null: fx = weapon_fx
	_anchor_world_art(canvas, Vector2.ZERO, 0.0)
	if run.uses_modern_combat(): _paint_branch_fields(canvas, run, visible_world)
	for zone in run.zones:
		var hazard: String = zone.get("boss_hazard", "")
		if hazard in ["scorch", "grove_spores"]: continue
		if hazard == "hatchery_web":
			if not threats.visible and visible_world.intersects(Rect2(zone.pos, Vector2.ZERO).expand(zone.end).grow(zone.radius)):
				WarningArt.paint_hazard(canvas, zone)
			continue
		if not hazard.is_empty():
			var size = Vector2.ONE * zone.radius * 2.08 * zoom
			var opacity = minf(1.0, float(zone.life) * 2.0)
			var key = "skill_wrap" if hazard == "silk" else "skill_shell_crack"
			Art.stamp(canvas, key, canvas.world(zone.pos), size, Vector2(zone.pos).angle(), Color(WarningArt.RED, opacity * .78))
			continue
		if run.uses_modern_combat() and not zone.hostile:
			if zone.get("magma", false): _paint_magma_zone(canvas, zone, visible_world)
			else: fx.paint_pool(canvas, zone, visible_world)
			continue
		var color = WarningArt.RED if zone.hostile else run.attack_tint(zone.get("pressure_recipe", "pool"), Catalog.COLORS.plague)
		color.a=.24*clampf(zone.life/.6,0,1)
		var age: float = 1.0 - clampf(zone.life / zone.total, 0.0, 1.0)
		var at = canvas.world(zone.pos)
		var extent = Vector2.ONE * zone.radius * 2.23 * zoom
		Art.stamp(canvas, "slime_impact", at, extent, zone.pos.x * .1, Color(color, color.a * 2.25))
		Art.stamp(canvas, "skill_wake_toxin", at, extent * Vector2(.82, .54), age * 3.5, Color(color, color.a * 1.28))
		Art.stamp(canvas, "haze", at, extent, 0, Color(color,.12))
	for trap in run.traps:
		if visible_world.has_point(trap.pos):
			if run.uses_modern_combat():
				fx.paint_trap(canvas, trap, run.elapsed)
				continue
			var glow = Color(Catalog.COLORS.plague, .60)
			Art.stamp(canvas, "slime_impact", canvas.world(trap.pos), Vector2.ONE * 62 * zoom, trap.pos.x * .08, Color(glow, .37))
			Art.stamp(canvas, "shard", canvas.world(trap.pos), Vector2.ONE * 32 * zoom, PI * .25, glow)
	if run.cat_gunner_feedback: cat_feedback.paint_smoke(canvas, run.smoke, visible_world, run.elapsed, zoom)

func _paint_weapon_orbits(run, visible: Rect2, canvas = null, fx = null) -> void:
	if canvas == null: canvas = self
	if fx == null: fx = weapon_fx
	_anchor_projectile_art(canvas, {})
	orbit_art.paint(canvas, run, visible, fx if run.uses_modern_combat() else null, not external_hunter_models)

func _paint_flagellum(run, visible: Rect2, canvas = null) -> void:
	if canvas == null: canvas = self
	for part: Dictionary in run.weapon_owners.values():
		if part.id != "gel_lash" or not part.has("lash_state"): continue
		_anchor_projectile_art(canvas, {})
		ElementalArt.paint_flagellum(canvas, part.lash_state, visible)

func _paint_world_effects(run, visible_world: Rect2, canvas = null, fx = null) -> void:
	if canvas == null: canvas = self
	if fx == null: fx = weapon_fx
	var compact_impacts: bool = run.uses_modern_combat()
	if run.uses_modern_combat() and not run.elemental_channels.is_empty():
		_anchor_projectile_art(canvas, {})
		ElementalArt.paint_channels(canvas, run, visible_world)
	for event in run.effects:
		var effect: Dictionary = _present_weapon_muzzle(event) if event.kind == "weapon_muzzle" else event
		if effect.kind in ["player_hit", "recovery_gain", "grove_ram_fall"]: continue
		if alternate_enemy_art and effect.kind == "death": continue
		_anchor_projectile_art(canvas, effect)
		if run.uses_modern_combat() and _paint_expedition_effect(run, effect, visible_world, canvas, fx): continue
		if run.cat_gunner_feedback and cat_feedback.paint_effect(canvas, effect, visible_world, zoom, 1.0, compact_impacts): continue
		var fade=clampf(effect.life/effect.total,0,1)
		var color=Color(effect.color,fade)
		var at=canvas.world(effect.pos)
		match effect.kind:
			"combo_hit":
				if visible_world.has_point(effect.pos):
					var drift = Vector2.from_angle(effect.angle) * 13.0 * zoom * (1.0 - fade)
					_paint_combat_ink(canvas, COMBO_INK[effect.family], at + drift, effect.radius * zoom * (.69 - fade * .12),
						effect.angle + (1.0 - fade) * .16, minf(.48, fade * .82))
			"armor_change":
				if visible_world.has_point(effect.pos):
					for i in 5:
						var angle = i * TAU / 5.0 + effect.pos.x * .021
						var offset = Vector2.from_angle(angle) * effect.radius * (1.16 - fade * .55) * zoom
						Art.stamp(canvas, "shard", at + offset, Vector2(19, 12) * zoom, angle + .7 * fade, color)
			"ward_contact", "hunter_lightning", "storm_network", "relay_impact", "storm_beam", "cleave_sweep", "cleave_cross", "jaw_open", "jaw_snap", \
			"prism_relay", "prism_freeze", "prism_rend", "prism_venom", "shell_shatter", "poison_eruption", "link":
				Lightning.paint(canvas, effect, visible_world, run.campaign_armory)
			"dash":
				var end=canvas.world(effect.end)
				Art.stamp(canvas,"speed_trail",(at+end)*.5,Vector2(at.distance_to(end),48*zoom),(at-end).angle(),color)
			"death":Art.stamp(canvas,"haze",at,Vector2.ONE*effect.radius*2*zoom*(1.2-fade*.2),effect.pos.x,color*.55)
			"ring":Art.stamp(canvas,"ring",at,Vector2.ONE*effect.radius*2*zoom*(1.1-fade*.3),0,color)
			"boss_shockwave":
				if visible_world.grow(effect.radius * 1.1).has_point(effect.pos):
					WarningArt.paint_shockwave(canvas, at, effect.radius * zoom, 1.0 - fade)
			"clutch_hatch":
				if not threats.visible and visible_world.has_point(effect.pos): _paint_clutch_hatch(canvas, effect)
			"hatchery_silk_cast":
				if visible_world.intersects(Rect2(effect.pos, Vector2.ZERO).expand(effect.end).grow(16.0)):
					var tip = at.lerp(canvas.world(effect.end), clampf((1.0 - fade) * 2.7, 0.0, 1.0))
					canvas.draw_line(at, tip, color, 2.4 * zoom, true)
					Art.stamp(canvas, "glint", tip, Vector2(26, 12) * zoom, at.angle_to_point(tip), color)
			"fracture_hit":
				var end = canvas.world(effect.end)
				var extent = Vector2(at.distance_to(end), effect.radius * 2.0 * zoom)
				Art.stamp(canvas, "fissure", (at + end) * .5, extent, at.angle_to_point(end), Color(WarningArt.HOT, fade))
			"mining":
				_paint_mining_impact(effect, at, color, canvas)
			"coin_pickup":
				Art.stamp(canvas, "glint", at - Vector2(0, 13.0 + 22.0 * (1.0 - fade)) * zoom,
					Vector2.ONE * effect.radius * zoom, 0, color)
				Art.stamp(canvas, "haze", at, Vector2.ONE * effect.radius * (1.8 - fade * .45) * zoom, 0, Color(color, fade * .37))
			"impact", "burst":
				var extent: float = minf(64.0, effect.radius * 1.45) if compact_impacts else effect.radius * 2.0
				Art.stamp(canvas,"impact",at,Vector2.ONE*extent*zoom*(1.1-fade*.3),effect.pos.x,color)
			_:Art.stamp(canvas,"impact",at,Vector2.ONE*effect.radius*2*zoom*(1.1-fade*.3),effect.pos.x,color)

func _paint_mining_impact(effect: Dictionary, at: Vector2, color: Color, canvas = null) -> void:
	Art.stamp(self if canvas == null else canvas, "shard", at,
			Vector2.ONE * effect.radius * 2.0 * zoom, effect.pos.x, color)

func _paint_elite_body(_canvas: Node2D, _enemy: Dictionary, _tint: Color) -> void:
	pass

func _anchor_world_art(_canvas, _at: Vector2, _height: float) -> void:
	pass

func _paint_enemy_status(canvas, enemy: Dictionary, tint: Color, health_bar: bool) -> void:
	_anchor_world_art(canvas, enemy.pos, _enemy_status_height(enemy) + 16.0)
	var actor_scale := visual_scale(enemy.pos)
	if enemy.mark > 0:
		Art.stamp(canvas, "glint", world(enemy.pos) + Vector2.UP * (_enemy_status_height(enemy) + 12) * actor_scale,
				Vector2.ONE * 20 * actor_scale, PI / 4, Catalog.COLORS.brood)
	if health_bar:
		var at = world(enemy.pos) + Vector2.UP * (_enemy_status_height(enemy) + 25) * actor_scale
		var width := 48.0 if enemy.kind == "guard" else 64.0
		var bar := Rect2(at - Vector2(width * .5, 3) * actor_scale, Vector2(width, 6) * actor_scale)
		canvas.draw_rect(bar, Color("242126"))
		bar.size.x *= clampf(enemy.hp / enemy.max_hp, 0.0, 1.0)
		var ink := tint if enemy.kind in ["guard", "boss"] else Color("ff6989")
		if enemy.get("route_elite", false): ink = Color("ffc06d")
		canvas.draw_rect(bar, ink)

func _visible_world() -> Rect2:
	var screen = get_viewport_rect().size
	return Rect2(camera - screen / (zoom * 2.0), screen / zoom).grow(120.0)

func _paint_combat_overlay(canvas: WorldOverlay):
	if game == null or game.run == null or game.run.base_refit or game.radar_mode: return
	var run = game.run
	var visible = _visible_world()
	_paint_currency_feedback(canvas, run, visible)
	_paint_damage_numbers(canvas, run.damage_numbers, visible)
	if not threats.visible: _paint_threats(canvas, run, visible)

func _paint_currency_feedback(_canvas: WorldOverlay, _run, _visible: Rect2) -> void:
	pass

func _paint_fog_overlay(canvas: WorldOverlay):
	if game == null or game.run == null or game.radar_mode: return
	var run = game.run
	var visible = _visible_world()
	if run.uses_gold() and not world_art_3d: _paint_cave_pickups(canvas, run, visible)
	for core in run.nests:
		if core.get("hatchery", false) and visible.has_point(core.pos) and _nearby_drop(run, core.pos):
			if run.boss.get("guarded_eggs", 0) > 0 and core.get("queen_uid", -1) == run.boss.uid:
				_paint_egg_thread(canvas, run, run.boss.pos, core.pos, false)
			elif core.has("keeper_uid"):
				var keeper: Dictionary = run.hatchery_egg_keeper(core)
				if not keeper.is_empty() and _nearby_drop(run, keeper.pos):
					_paint_egg_thread(canvas, run, keeper.pos, core.pos, true)
			if not world_art_3d: _paint_hatchery_egg(canvas, core, run.elapsed)
	if run.stage == Run.Ironjaw.HATCHERY_STAGE:
		for effect in run.effects:
			if effect.kind == "clutch_hatch" and visible.has_point(effect.pos) and _nearby_drop(run, effect.pos):
				_paint_clutch_hatch(canvas, effect)
	if run.stage == Run.Ironjaw.GROVE_STAGE:
		if not alternate_enemy_art and run.cave is Run.Ironjaw and run.cave.grove_layout: GroveArt.paint_visible_ridge(canvas, run, visible)
		for enemy in run.enemies:
			if not visible.has_point(enemy.pos): continue
			var linked = false
			if enemy.get("room_skill", "") == "grove_shell":
				var source: Dictionary = run.grove_ward_source(enemy)
				if not source.is_empty() and visible.has_point(source.pos) \
						and Vector2(run.pos).distance_squared_to(source.pos) <= 502.0 * 502.0 \
						and run.line_clear(run.pos, enemy.pos) and run.line_clear(run.pos, source.pos):
					GroveArt.paint_link(canvas, source.pos, enemy.pos, run.elapsed)
					linked = true
			if not linked and not _nearby_drop(run, enemy.pos): continue
			if float(enemy.get("ward", 0.0)) > 0.0: _paint_element_ward(canvas, enemy, run.elapsed)
			if enemy.get("room_skill", "") == "grove_spore" and enemy.windup:
				var mouth = world(enemy.pos) + Vector2.from_angle(enemy.angle) * float(enemy.radius) * zoom
				Art.stamp(canvas, "haze", mouth, Vector2(51, 43) * zoom, enemy.angle, Color("c889b5b8"))
	if run.stage >= Run.Ironjaw.GROVE_STAGE:
		var focus = nearest_elemental_enemy()
		if not focus.is_empty() and focus.get("ward", 0.0) <= 0.0:
			var rim: Color = Catalog.ELEMENT_COLORS[focus.element]
			var ring_at = world(focus.pos)
			var radius = (float(focus.radius) + 7.0) * zoom
			canvas.draw_arc(ring_at, radius, .15, PI - .15, 24, rim, 2.0, true)
	# Keep the boundary of nearby active hazards legible after impact.
	for zone in run.zones:
		if not zone.hostile: continue
		var nearest: Vector2 = zone.pos
		if zone.get("boss_hazard", "") == "hatchery_web":
			nearest = Geometry2D.get_closest_point_to_segment(run.pos, zone.pos, zone.end)
		if not visible.grow(zone.radius).has_point(nearest): continue
		var reach: float = zone.radius + 135.0
		if Vector2(run.pos).distance_squared_to(nearest) >= reach * reach: continue
		if not run.line_clear(run.pos, nearest): continue
		if zone.get("boss_hazard", "") == "grove_spores": _paint_grove_spores(canvas, zone)
		else: WarningArt.paint_hazard(canvas, zone)
	_paint_threats(canvas, run, visible)
	if game.screen == "game" and run.first_ironjaw_stage():
		_paint_drain_sign(canvas, run, visible)

func _paint_egg_thread(canvas: CanvasItem, run, from: Vector2, to: Vector2, keeper: bool):
	if not run.line_clear(from, to): return
	var start = world(from)
	var finish = world(to)
	var side = start.direction_to(finish).orthogonal() * 9.0 * zoom
	for direction in [-1.0, 1.0]:
		var bend = start.lerp(finish, .55) + side * direction
		var strand = PackedVector2Array([start, start.lerp(bend, .62), bend, bend.lerp(finish, .55), finish])
		var pulse = sin(run.elapsed * 6.0 + direction)
		var silk = Color(1.0, .81, .59, .67 + .18 * pulse) if keeper else Color(.99, .69, .44, .19 + .11 * pulse)
		canvas.draw_polyline(strand, silk, (2.5 if keeper else 1.6) * zoom, true)

func _paint_clutch_hatch(canvas, effect: Dictionary):
	var age = 1.0 - clampf(effect.life / effect.total, 0.0, 1.0)
	var at = world(effect.pos)
	var spread = lerpf(35.0, float(effect.radius), ease(age, .4)) * zoom
	Art.stamp(canvas, "ring", at, Vector2.ONE * spread * 2.0, 0.0, Color(effect.color, (1.0 - age) * .86))
	for i in 9:
		var axis = Vector2.from_angle(i * TAU / 9.0 + effect.pos.x * .04)
		Art.stamp(canvas, "shard", at + axis * spread * .72,
			Vector2(20.0, 11.0) * zoom, axis.angle() + age * .8, Color("ffe1b3", 1.0 - age))

func _paint_element_ward(canvas: CanvasItem, enemy: Dictionary, elapsed: float):
	var at = world(enemy.pos)
	var r = (float(enemy.radius) + 19.0) * zoom
	var remaining = clampf(enemy.ward / enemy.ward_max, 0.0, 1.0)
	var hit: Dictionary = enemy.get("element_hit", {})
	var counter_hit = hit.get("percent", 100) > 100 and elapsed < float(hit.get("until", 0.0))
	var tint: Color = Catalog.ELEMENT_COLORS[hit.attack] if counter_hit else Catalog.ELEMENT_COLORS[enemy.element]
	if enemy.recover > 0.0: tint = tint.lerp(Color.WHITE, .42)
	var shift = sin(elapsed * 2.8) * .08
	if enemy.get("room_skill", "") == "grove_shell":
		var half = acos(Run.GROVE_SHELL_BACK_DOT)
		canvas.draw_arc(at, r, enemy.angle - half, enemy.angle + half, 28, Color(tint, .30), 8.0 * zoom, true)
		canvas.draw_arc(at, r, enemy.angle - half * remaining, enemy.angle + half * remaining, 28,
			Color(tint, .89 + shift), (6.0 if counter_hit else 4.0) * zoom, true)
		return
	canvas.draw_arc(at, r, 0.0, TAU, 48, Color("263c31"), 4.5 * zoom, true)
	canvas.draw_arc(at, r, -PI * .5, -PI * .5 + TAU * remaining, 48, Color(tint, .85 + shift), (4.0 if counter_hit else 3.0) * zoom, true)
	for i in 5:
		var axis = Vector2.from_angle(i * TAU / 5.0 + elapsed * .62)
		Art.stamp(canvas, "shard", at + axis * r, Vector2(13, 7) * zoom, axis.angle(), Color(tint, .76))

func _paint_grove_spores(canvas: CanvasItem, zone: Dictionary):
	var at = world(zone.pos)
	var fade = smoothstep(0.0, .42, zone.life)
	var age: float = zone.total - zone.life
	var radius: float = zone.radius * zoom
	Art.stamp(canvas, "slime_impact", at, Vector2.ONE * radius * 2.0, .32, Color(Color("8e3886"), .73 * fade))
	for i in 3:
		var axis = Vector2.from_angle(i * TAU / 3.0 + .75 * age)
		Art.stamp(canvas, "haze", at + axis * radius * .46, Vector2(1.32, .95) * radius, axis.angle(),
			Color(Color("d184b2"), (.56 + .16 * sin(age * 5.0 + i)) * fade))

func _paint_nest_egg(canvas, core: Dictionary, elapsed: float) -> void:
	var at := world(core.pos)
	var pulse := 1.0 + sin(elapsed * 8.0) * .08
	var size: Vector2 = Vector2.ONE * 60.0 * pulse * zoom
	_anchor_world_art(canvas, core.pos, 0.0)
	WarningArt.paint_hatch(canvas, at, 35.0 * zoom, 1.0 - core.left / core.total)
	_anchor_world_art(canvas, core.pos, 12.0)
	canvas.draw_texture_rect(_egg_texture(), Rect2(at - size * .5, size), false, Color("ecc187"))

func _paint_hatchery_egg(canvas, core: Dictionary, elapsed: float):
	_anchor_world_art(canvas, core.pos, 14.0)
	var at = world(core.pos)
	var dormant: bool = core.dormant
	var clutch: bool = core.get("brood_size", 0) > 3
	var first_clutch: bool = core.get("first_clutch", false)
	var ready = clampf(1.0 - core.left / core.total, 0.0, 1.0)
	var tint = Color("edb477") if clutch else Color("b7b19b")
	if not dormant: tint = Color("ffc888").lerp(Color("ffe4b1"), ready)
	var beat = .065 if first_clutch else .035
	var pulse = 1.0 if dormant else 1.0 + sin(elapsed * (6.0 + ready * 8.0)) * (beat + ready * .055)
	var egg_scale = 1.30 if clutch else 1.0
	var extent = Vector2(63, 70) * zoom * pulse * egg_scale
	Art.stamp(canvas, "shadow", at + Vector2(0, 14) * zoom, Vector2(83, 45) * zoom * egg_scale, 0, Color(0, 0, 0, .74))
	if clutch or not dormant:
		Art.stamp(canvas, "haze", at, Vector2.ONE * (83.0 + ready * 27.0) * zoom * egg_scale, 0, Color(tint, .24 if dormant else .43))
	var sac = _egg_texture()
	if clutch:
		for offset in [Vector2(-24, 9), Vector2(25, 11)]:
			var bud = at + offset * zoom
			canvas.draw_texture_rect(sac, Rect2(bud - extent * .29, extent * .58), false, tint.darkened(.18))
	canvas.draw_texture_rect(sac, Rect2(at - extent * .5, extent), false, tint)
	if core.get("membrane_intact", false):
		Art.stamp(canvas, "ring", at, extent * Vector2(1.14, 1.02), 0.0, Color("ffe1b7", .58 if dormant else .82))
	if dormant: return
	var ring = (45.0 if first_clutch else 39.0) * zoom * egg_scale
	canvas.draw_arc(at, ring, 0.0, TAU, 32, Color(tint, .29), 2.0 * zoom, true)
	canvas.draw_arc(at, ring, -PI * .5, -PI * .5 + TAU * maxf(.03, ready), 32, tint, (3.8 if first_clutch else 2.6) * zoom, true)
	if ready > .68:
		var crack = PackedVector2Array([at + Vector2(6, -18) * zoom, at + Vector2(-3, -5) * zoom,
			at + Vector2(4, 0) * zoom, at + Vector2(-5, 13) * zoom])
		canvas.draw_polyline(crack, Color("fff1ca"), 1.7 * zoom, true)
func _paint_cave_pickups(canvas, run, visible: Rect2):
	var player_at: Vector2 = run.pos
	if run.has_campaign_goal():
		var reachable: Vector2 = run.shop_in_reach()
		var currency: Dictionary = game.campaign_currency_ui()
		var merchant_badge := UI.icon_texture(currency.icon)
		for shop in run.available_shops():
			if shop == reachable or not visible.has_point(shop) or player_at.distance_squared_to(shop) >= 460.0 * 460.0 or not run.line_clear(player_at, shop): continue
			var lift: float = 56 + sin(run.elapsed * 3.0) * 3.5
			_anchor_world_art(canvas, shop, lift)
			var badge_at = world(shop) - Vector2(0, lift) * zoom
			Art.stamp(canvas, "haze", badge_at, Vector2.ONE * 65 * zoom, 0, Color(currency.ink, .36))
			GearArt.emblem(canvas, merchant_badge, badge_at, 35 * zoom)
	for drop in run.loot:
		if drop.kind not in ["coin", "heal", "repair"]: continue
		var at: Vector2 = drop.pos
		if not visible.has_point(at): continue
		if drop.pull or (player_at.distance_squared_to(at) <= 285.0 * 285.0 and run.line_clear(player_at, at)):
			if drop.kind == "coin": _paint_coin(canvas, drop, at, player_at, run.elapsed)
			else: _paint_recovery_pickup(canvas, drop, run.elapsed)
	for drop in run.gear_drops:
		if visible.has_point(drop.pos) and _nearby_drop(run, drop.pos): _paint_organ_drop(canvas, drop)

func _paint_threats(canvas: Node2D, run, visible: Rect2):
	if run.stage == Run.Ironjaw.GROVE_STAGE:
		for enemy in run.enemies:
			if enemy.get("room_skill", "") == "grove_ram" and visible.has_point(enemy.pos) and run.line_clear(run.pos, enemy.pos):
				_paint_ram(canvas, enemy, run)
		for effect in run.effects:
			if not alternate_enemy_art and effect.kind == "grove_ram_fall" and visible.has_point(effect.pos) and run.line_clear(run.pos, effect.pos):
				GroveArt.paint_fallen_ram(canvas, effect)
	if run.expedition and run.state == "running" and run.body != null:
		_paint_assembly_feedback(canvas, run, visible)
	if world_art_3d:
		for shot in run.enemy_shots:
			if not shot.get("dead", false) and shot.has("goal") and visible.grow(shot.radius).has_point(shot.goal):
				WarningArt.paint_landing(canvas, shot)
	else:
		_paint_projectiles(run, visible, canvas, true)
	for warning in run.warnings:
		if not warning.get("show_warning", true): continue
		_paint_attack_warning(canvas, run, warning, visible)
	if run.uses_gold():
		for effect in run.effects:
			match effect.kind:
				"player_hit": _paint_player_hit(canvas, run, effect, visible)
				"recovery_gain": _paint_recovery_gain(canvas, run, effect, visible)
		_paint_attached_health(canvas, run, visible)
	elif run.hit_flash > 0:
		canvas.draw_rect(get_viewport_rect(), Color(.8,.08,.2,run.hit_flash*.6), false, 12)

func _paint_attack_warning(canvas: Node2D, run, warning: Dictionary, visible: Rect2) -> void:
	WarningArt.paint(canvas, run, warning, visible)

func _paint_combat_ink(canvas, index: int, at: Vector2, size: float, angle: float, alpha: float):
	var pixels = Vector2.ONE * 512.0
	var region = Rect2(Vector2(index % 3, floori(index / 3.0)) * pixels, pixels)
	var extent = Vector2.ONE * size
	canvas.draw_set_transform(at, angle)
	canvas.draw_texture_rect_region(COMBAT_FEEDBACK, Rect2(-extent * .5, extent), region, Color(Color.WHITE, alpha))
	canvas.draw_set_transform(Vector2.ZERO)

func _paint_player_hit(canvas: Node2D, run, effect: Dictionary, visible: Rect2):
	var head: bool = effect.part.is_empty()
	var position: Vector2 = run.pos if head else (effect.part.position if effect.part.hp > 0.0 else effect.pos)
	if not visible.has_point(position): return
	var age = 1.0 - clampf(effect.life / effect.total, 0.0, 1.0)
	var alpha = minf(1.0, float(effect.life) / .18)
	var axis: Vector2 = effect.axis
	var at = world(position)
	var extent = (34.0 if head else 27.0) * zoom * lerpf(1.05, .62, age)
	var drift = axis * ((19.0 if head else 15.0) + age * 16.0) * zoom
	_paint_combat_ink(canvas, 0 if head else 1, at - drift, extent, axis.angle() + age * .34, alpha)
	var number_at = at + Vector2(-26, -23.0 - age * 17.0)
	var amount = "−%d" % maxi(1, roundi(effect.damage))
	var font = ThemeDB.fallback_font
	var px = 17 if head else 13
	canvas.draw_string_outline(font, number_at, amount, HORIZONTAL_ALIGNMENT_CENTER, 52, px, 3, Color(.10, .06, .09, alpha))
	canvas.draw_string(font, number_at, amount, HORIZONTAL_ALIGNMENT_CENTER, 52, px, Color("ffc6ad", alpha))

func _paint_recovery_gain(canvas: Node2D, run, effect: Dictionary, visible: Rect2):
	var age = 1.0 - float(effect.life) / Run.RECOVERY_FLASH_TIME
	if age < 0.0: return
	var head: bool = effect.part.is_empty()
	var position: Vector2 = run.pos if head else (effect.part.position if effect.part.hp > 0.0 else effect.pos)
	if not visible.has_point(position): return
	var alpha = 1.0 - smoothstep(.39, 1.0, age)
	var repair: bool = effect.pickup_kind == "repair"
	var tint = BODY_REPAIR_COLOR if repair else HEAD_HEAL_COLOR
	var center = world(position)
	var gained = effect.gain > 0.0
	if gained:
		var size = (70.0 if head else 56.0) * zoom * lerpf(.62, 1.35, age)
		Art.stamp(canvas, "ring", center, Vector2.ONE * size, 0.0, Color(tint, .87 * alpha))
		Art.stamp(canvas, "haze", center, Vector2.ONE * size * .88, 0.0, Color(tint, .31 * alpha))
	var label = center + Vector2(0.0, -17.0 - age * 28.0) * maxf(.76, zoom)
	var icon: Texture2D = BODY_REPAIR_ICON if repair else HEAD_HEAL_ICON
	var icon_offset = Vector2(-19.0 if gained else 0.0, -5.0)
	GearArt.emblem(canvas, icon, label + icon_offset, 21.0 if repair else 23.0, Color(Color.WHITE, alpha))
	if not gained: return
	var amount = "+%d" % maxi(1, roundi(effect.gain))
	var font = ThemeDB.fallback_font
	var px = 18 if head else 14
	canvas.draw_string_outline(font, label + Vector2(-6.0, 0.0), amount, HORIZONTAL_ALIGNMENT_LEFT, 46.0, px, 3, Color(.06, .09, .06, alpha))
	canvas.draw_string(font, label + Vector2(-6.0, 0.0), amount, HORIZONTAL_ALIGNMENT_LEFT, 46.0, px, Color(tint, alpha))

func _paint_ram(canvas: Node2D, enemy: Dictionary, run):
	GroveArt.paint_ram(canvas, enemy, run.elapsed, Run.GROVE_RAM_SHELL_FALL, _enemy_tint(enemy))

func _paint_campaign_gate(at: Vector2, height: float, tint: Color, width := 91.0) -> void:
	Art.stamp(self, "skill_jaw_bite", at, Vector2(width * zoom, height), 0, tint)

func _paint_first_shortcut(at: Vector2, rotation_angle: float) -> void:
	Art.stamp(self, "scratch", at, Vector2(102,54)*zoom, rotation_angle, Color("ebc999"))

func _paint_first_latch(at: Vector2) -> void:
	Art.stamp(self, "skill_jaw_bite", at, Vector2(112,66)*zoom, PI*.5, Color("adab9c"))

func _paint_first_gate(top: Vector2, bottom: Vector2) -> void:
	_paint_campaign_gate(world((top + bottom) * .5), top.distance_to(bottom) * zoom, Color("d5a28c"), 92.0)

func _paint_expedition(run, visible: Rect2):
	if not alternate_enemy_art and run.cave is Run.Ironjaw and run.cave.hatchery_layout: HatcheryArt.paint_room(self, visible)
	var tyrant: bool = run.is_tyrant_stage()
	var grove: bool = run.stage == Run.Ironjaw.GROVE_STAGE and run.has_campaign_goal()
	if tyrant or grove:
		var hue = Color("76bdd9") if tyrant else Color("83c8a0")
		if not alternate_enemy_art:
			var glow = Color(hue, .25) if tyrant else Color(.44, .78, .53, .25)
			var tip = hue.lightened(.28) if tyrant else Color("afdc9e")
			var pillars = Run.Ironjaw.TYRANT_PILLARS if tyrant else Run.Ironjaw.GROVE_PILLARS
			if grove and run.cave.grove_layout: pillars = Run.Ironjaw.GROVE_CAMPAIGN_PILLARS
			for pillar in pillars:
				if not visible.has_point(pillar[0]): continue
				var at = world(pillar[0])
				Art.stamp(self, "haze", at, Vector2(pillar[1]) * (2.2 * zoom), .14, glow)
				Art.stamp(self, "shard", at - Vector2(22, 5) * zoom, Vector2(55, 23) * zoom, -.97, hue)
				Art.stamp(self, "shard", at + Vector2(12, 12) * zoom, Vector2(38, 20) * zoom, .52, tip)
		var gate: Vector2 = Run.Ironjaw.TYRANT_GATE if tyrant else Run.Ironjaw.GROVE_GATE
		if run.body.sealed_x < INF and visible.has_point(gate):
			var top = run.clip_to_cave(gate, gate - Vector2(0, 200))
			var bottom = run.clip_to_cave(gate, gate + Vector2(0, 200))
			_paint_campaign_gate(world((top + bottom) * .5), top.distance_to(bottom) * zoom, hue.lightened(.26) if tyrant else Color("a7d8b1"))
	if not alternate_enemy_art and grove and run.cave.grove_layout:
		GroveArt.paint_ridge(self, visible)
		for pool in Run.Ironjaw.GROVE_SHALLOWS:
			if not visible.grow(float(pool[1].x)).has_point(pool[0]): continue
			var extent: Vector2 = pool[1] * (2.0 * zoom)
			var at = world(pool[0])
			Art.stamp(self, "puddle", at, extent, pool[2], Color("3b81898f"))
			Art.stamp(self, "slime_impact", at, extent * Vector2(.91, .84), pool[2], Color("4faba236"))
	if not alternate_enemy_art and tyrant:
		for at in [Run.Ironjaw.TYRANT_FLOOD + Vector2(-260, -210), Run.Ironjaw.TYRANT_FLOOD + Vector2(270, 244),
				Run.Ironjaw.TYRANT_GUARD_HALL + Vector2(330, -184)]:
			if not visible.grow(230.0).has_point(at): continue
			Art.stamp(self, "slime_impact", world(at), Vector2(390, 160) * zoom, .12, Color(.24, .57, .73, .20))
	if run.stage == 0 and run.cave is Run.Ironjaw:
		for index in Run.Ironjaw.SHORTCUTS.size():
			if run.cave.open_shortcuts[index]: continue
			var pair = Run.Ironjaw.SHORTCUTS[index]
			var wall = Run.Ironjaw.world(Vector2(pair[0]).lerp(pair[1], .5))
			if visible.has_point(wall):
				_paint_first_shortcut(world(wall), Vector2(pair[0]).angle_to_point(pair[1]) + PI * .5)
		var latch: Vector2 = run.cave.drain_latch()
		if visible.has_point(latch):
			_paint_first_latch(world(latch))
		if run.body.sealed_x < INF:
			var gate = Run.Ironjaw.world(Run.Ironjaw.GATE)
			if visible.has_point(gate):
				var top = run.clip_to_cave(gate, gate - Vector2(0, 180))
				var bottom = run.clip_to_cave(gate, gate + Vector2(0, 180))
				_paint_first_gate(top, bottom)
	if not world_art_3d: _paint_shops_and_exit(self, run, visible)

func _paint_shops_and_exit(canvas, run, visible: Rect2):
	if run.has_campaign_goal():
		var reachable: Vector2 = run.shop_in_reach()
		for shop in run.available_shops():
			if not visible.has_point(shop): continue
			var at = world(shop)
			var warm = Color("ffcc79")
			_anchor_world_art(canvas, shop, 0.0)
			Art.stamp(canvas, "haze", at, Vector2(162, 128) * zoom, 0, Color(warm, .27 if shop == reachable else .15))
			Art.stamp(canvas, "shadow", at + Vector2(3, 13) * zoom, Vector2(113, 83) * zoom, .25, Color(0, 0, 0, .85))
			_anchor_world_art(canvas, shop, 16.0)
			_paint_merchant(canvas, shop)
	if run.has_stage_portal() and visible.has_point(run.stage_exit):
		var opened = 1.0 - clampf((run.portal_opens_at - run.elapsed) / Run.PORTAL_OPEN_DELAY, 0.0, 1.0)
		var extent = Vector2.ONE * lerpf(28.0, 170.0, ease(opened, .45)) * zoom
		_anchor_world_art(canvas, run.stage_exit, 0.0)
		canvas.draw_set_transform(world(run.stage_exit), -run.elapsed * .70)
		canvas.draw_texture_rect(ExitPortal, Rect2(-extent * .5, extent), false, Color(Color.WHITE, opened))
		canvas.draw_set_transform(Vector2.ZERO)

func _paint_merchant(_canvas, shop: Vector2):
	sprite(Merchant, shop, Vector2(112, 112), .28, Color("ffe3a8"))

func _paint_drain_sign(canvas: CanvasItem, run, visible: Rect2):
	var latch: Vector2 = run.cave.drain_latch()
	if not visible.has_point(latch) or Vector2(run.pos).distance_squared_to(latch) > 185.0 * 185.0: return
	if not run.line_clear(run.pos, latch): return
	var at = world(latch)
	var mint = Color("a7decc")
	for offset in [-20.0, -4.0]:
		var tip = at + Vector2(0, offset) * zoom
		var arrow = PackedVector2Array([tip + Vector2(-9, 8) * zoom, tip, tip + Vector2(9, 8) * zoom])
		canvas.draw_polyline(arrow, Color("151c19"), 5.0, true)
		canvas.draw_polyline(arrow, mint, 2.5, true)
	var radius: float = run.body.collision_radius(0)
	var blocked: bool = run.cave.drain_blocks(run.pos, latch + Vector2.DOWN * 112.0, radius)
	var detail = ExpeditionText.text("掉头回前哨，从岔口走矿脉") if blocked else ExpeditionText.text("沿箭头返回前哨洞")
	var tint = Color("ffd294") if blocked else mint
	var title = ExpeditionText.text("单向排矿道")
	var font = ThemeDB.fallback_font
	var text_width = maxf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x,
		font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	var bounds = Rect2(at + Vector2(52 * zoom, -26), Vector2(ceilf(text_width) + 24, 55))
	var margin = Vector2.ONE * 12
	bounds.position = bounds.position.clamp(margin, get_viewport_rect().size - bounds.size - margin)
	GearArt.frame(canvas, bounds, Color(mint, .60), Color(.06, .09, .08, .94))
	canvas.draw_string(font, bounds.position + Vector2(12, 22), title, HORIZONTAL_ALIGNMENT_LEFT, bounds.size.x - 24, 17, GearArt.PAPER)
	canvas.draw_string(font, bounds.position + Vector2(12, 43), detail, HORIZONTAL_ALIGNMENT_LEFT, bounds.size.x - 24, 14, tint)

func _paint_loot(run, visible_world: Rect2, canvas = null):
	if canvas == null: canvas = self
	var player_at: Vector2 = run.pos
	for drop in run.loot:
		if drop.kind == "coin": continue
		var position: Vector2 = drop.pos
		if not visible_world.has_point(position): continue
		if run.uses_gold() and drop.kind in ["heal", "repair"]:
			if not threats.visible: _paint_recovery_pickup(canvas, drop, run.elapsed)
			continue
		var at = world(position)
		_anchor_world_art(canvas, position, 10.0)
		var color: Color = LOOT_COLORS.get(drop.kind, LOOT_COLORS.xp)
		var age = clampf((run.elapsed - drop.born) / .22, 0.0, 1.0)
		var spread = lerpf(4.0, 20.0, ease(age, .4))
		if drop.pull:
			var toward = player_at - position
			spread *= clampf(toward.length() / 110.0, .2, 1.0)
			Art.stamp(canvas, "streak", at - toward.normalized() * 16.0 * zoom, Vector2(34, 6) * zoom, toward.angle(), Color(color, .65))
		var size = (18.0 if drop.value < 10 else 27.0) * zoom
		Art.stamp(canvas, "glint", at, Vector2.ONE * size, 0, color)
		for i in drop.shards - 1:
			var offset = Vector2.from_angle(position.x * .028 + position.y * .017 + i * 2.399963) * spread * zoom
			Art.stamp(canvas, "glint", at + offset, Vector2.ONE * size * .64, 0, Color(color, .84))
	for drop in run.gear_drops:
		if visible_world.has_point(drop.pos) and not (run.uses_gold() and threats.visible and _nearby_drop(run, drop.pos)):
			_paint_organ_drop(canvas, drop)

func _nearby_drop(run, at: Vector2) -> bool:
	return Vector2(run.pos).distance_squared_to(at) < 285.0 * 285.0 and run.line_clear(run.pos, at)

func _paint_recovery_pickup(canvas, drop: Dictionary, seconds: float):
	var body_kit: bool = drop.kind == "repair"
	var tint = BODY_REPAIR_COLOR if body_kit else HEAD_HEAL_COLOR
	var icon: Texture2D = BODY_REPAIR_ICON if body_kit else HEAD_HEAL_ICON
	var age = clampf((seconds - float(drop.born)) / .32, 0.0, 1.0)
	var lift = 10.0 + sin(age * PI) * 19.0 + sin(seconds * 4.6 + Vector2(drop.pos).x * .02) * 2.5
	_anchor_world_art(canvas, drop.pos, lift)
	var at = world(drop.pos) + Vector2.UP * lift * zoom
	var size = (56.0 if body_kit else 47.0) * zoom * lerpf(.77, 1.0, smoothstep(0.0, .48, age))
	Art.stamp(canvas, "haze", at, Vector2(1.34, .95) * size, 0.0, Color(tint, .24))
	GearArt.emblem(canvas, icon, at, size)

func _paint_coin(canvas, drop: Dictionary, position: Vector2, player_at: Vector2, seconds: float):
	var at = world(position)
	var age = clampf((seconds - float(drop.born)) / Run.COIN_PICKUP_DELAY, 0.0, 1.0)
	var weight = mini(int(drop.value), 3)
	var extent = 23.0 + float(weight) * 3.0 + 5.0 * sin(age * PI)
	var tint = Color("ffd477")
	var seed = float(drop.get("phase", position.x * .03 + position.y * .01))
	var mined = drop.get("encounter", "") == "mine"
	var height = sin(age * PI) * (58.0 if mined else 38.0) + 5.0
	var center = at - Vector2(0, height) * zoom
	var spread_scale = 1.0
	if mined and age < 1.0:
		_anchor_world_art(canvas, position, 0.0)
		Art.stamp(canvas, "glint", at, Vector2(46, 32) * zoom, seed, Color(tint, .80 * (1.0 - age)))
	if drop.has("flight_from"):
		var start: Vector2 = drop.flight_from
		var progress = float(drop.flight_age) / Run.COIN_FLIGHT_TIME
		var peak = clampf(start.distance_to(player_at) * .25 + 26.0, 32.0, 78.0)
		extent += 8.0 * sin(progress * PI)
		height = lerpf(5.0, 18.0, progress) + sin(progress * PI) * peak
		_anchor_world_art(canvas, position, height)
		center = at + Vector2.UP * zoom * height
		var past = maxf(0.0, progress - .20)
		var tail = world(start.lerp(player_at, smoothstep(0.0, 1.0, past)))
		tail += Vector2.UP * zoom * (lerpf(5.0, 18.0, past) + sin(past * PI) * peak)
		Art.stamp(canvas, "streak", tail.lerp(center, .5), Vector2(tail.distance_to(center), 12.0 * zoom),
			tail.angle_to_point(center), Color(tint, .95))
		spread_scale = lerpf(1.0, .32, progress)
	_anchor_world_art(canvas, position, height)
	for i in weight:
		var spread = Vector2((i - (weight - 1) * .5) * 13.0, absf(i - (weight - 1) * .5) * 5.0) * spread_scale
		var angle = seed + seconds * 4.2 + i * .64
		var size = Vector2(.71 + .29 * absf(cos(angle)), 1.0) * (extent if i == weight - 1 else extent * .85) * zoom
		var coin_center = center + spread * zoom
		canvas.draw_texture_rect(Coin, Rect2(coin_center - size * .5, size), false)
	var gleam = maxf(1.0 - age * 2.5, pow(maxf(0.0, sin(seconds * 2.7 + seed)), 18.0))
	if gleam > .065:
		Art.stamp(canvas, "glint", center + Vector2(-6, -7) * zoom, Vector2.ONE * 27.0 * zoom, 0, Color("fff0bc", gleam))

static func _treasure_light(offsets: PackedFloat32Array, colors: PackedColorArray) -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.offsets = offsets
	ramp.colors = colors
	var light := GradientTexture2D.new()
	light.width = 64
	light.height = 64
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(.5, .5)
	light.fill_to = Vector2(1.0, .5)
	light.gradient = ramp
	return light

func _paint_organ_drop(canvas, drop: Dictionary):
	var run = game.run
	var position: Vector2 = drop.pos
	var floor_at := world(position)
	var scale := visual_scale(position)
	var elapsed: float = run.elapsed
	var age := elapsed - float(drop.get("born", elapsed - .42))
	var burst := 1.0 - smoothstep(0.0, .42, age)
	var phase := elapsed * 2.9 + position.dot(Vector2(.016, .011))
	var pulse := .5 + .5 * sin(phase)
	var lift := 40.0 + pulse * 6.0 + burst * 26.0
	var at := floor_at + Vector2.UP * lift * scale
	var mystery: bool = drop.id == Run.MYSTERY_DROP
	var rank: int = drop.rank
	var prominent := mystery or rank > 1
	var rim := Color("e6bcff") if mystery else GearArt.tint(drop.id).lerp(TREASURE_GOLD, .60)
	var near := 1.0 - clampf((Vector2(run.pos).distance_to(position) - Run.ORGAN_PICKUP_RADIUS) / 104.0, 0.0, 1.0)
	_anchor_world_art(canvas, position, 0.0)
	var ring_size := Vector2(69, 30) * scale * (1.0 + burst * .20)
	canvas.draw_texture_rect(treasure_ring, Rect2(floor_at - ring_size * .5, ring_size), false,
		Color(Color.WHITE.lerp(rim, .24), .81 + near * .16))
	var beam_height := lift + (44.0 if prominent else 10.0)
	var beam_size := Vector2(17.0 if prominent else 11.0, beam_height) * scale
	var beam_center := floor_at + Vector2.UP * beam_size.y * .5
	_anchor_world_art(canvas, position, beam_height * .5)
	canvas.draw_texture_rect(treasure_glow, Rect2(beam_center - beam_size * .5, beam_size), false,
		Color(rim, (.67 if prominent else .42) + burst * .21))
	_anchor_world_art(canvas, position, lift)
	var glow_size := Vector2.ONE * (68.0 + pulse * 8.0 + burst * 14.0) * scale
	canvas.draw_texture_rect(treasure_glow, Rect2(at - glow_size * .5, glow_size), false,
		Color(rim, .57 + near * .16 + burst * .16))
	if mystery:
		var extent := Vector2.ONE * (39.0 + pulse * 4.0) * scale
		GearArt.frame(canvas, Rect2(at - extent * .5, extent), rim, Color("372346"), 2.25 * scale)
		canvas.draw_string(UI.font(), at + Vector2(-extent.x * .5, extent.y * .28), "?",
			HORIZONTAL_ALIGNMENT_CENTER, extent.x, maxi(12, roundi(29.0 * scale)), Color("f8e5ff"))
	else:
		GearArt.emblem(canvas, GearArt.texture(game.db, drop.id), at, 51.0 * scale)
	if rank > 1: GearArt.pips(canvas, at + Vector2.DOWN * 28.0 * scale, rank, rim, 7.0 * scale)
	var shine := maxf(burst, pow(maxf(0.0, sin(phase * .62)), 6.0))
	var star := at + Vector2(11, -13) * scale
	var tip := (4.0 + shine * 4.0) * scale
	var corner := tip * .21
	canvas.draw_colored_polygon(PackedVector2Array([star + Vector2.UP * tip, star + Vector2(corner, -corner),
		star + Vector2.RIGHT * tip * .79, star + Vector2(corner, corner), star + Vector2.DOWN * tip,
		star + Vector2(-corner, corner), star + Vector2.LEFT * tip * .79, star + Vector2(-corner, -corner)]),
		Color("fffae8", .66 + shine * .34))
	if not mystery and near > .72 and run.reserve.size() >= run.reserve_capacity():
		GearArt.emblem(canvas, UI.icon_texture("lock"), at + Vector2(23, -14) * scale, 20.0 * scale)

func _present_weapon_muzzle(effect: Dictionary) -> Dictionary:
	return effect

func _paint_expedition_impact(hit: Dictionary, opacity: float, canvas = null, fx = null) -> void:
	if canvas == null: canvas = self
	if fx == null: fx = weapon_fx
	if not ElementalArt.paint_impact(canvas, hit, opacity) and not BranchArt.paint_impact(canvas, hit, opacity):
		fx.paint_impact(canvas, hit, opacity)

func _paint_expedition_effect(run, effect: Dictionary, visible_world: Rect2, canvas = null, fx = null) -> bool:
	if effect.kind in ["pressure_wave_break", "chain_discharge", "stone_roller_contact", "stone_roller_break",
			"tide_sickle_contact", "tide_sickle_wet"]: return true
	if canvas == null: canvas = self
	if fx == null: fx = weapon_fx
	if BranchArt.paint_effect(canvas, effect, visible_world):
		if effect.shape in ["sun_aim", "sun"]: fx.paint_sunlight(canvas, effect, visible_world)
		return true
	return ElementalArt.paint_effect(canvas, effect, visible_world) or fx.paint_effect(canvas, run, effect, visible_world)

func _paint_expedition_projectile(_shot: Dictionary, _opacity: float, _canvas = null) -> bool:
	return false

func _present_friendly_shot(shot: Dictionary, _elapsed: float) -> Dictionary:
	return shot

func _anchor_projectile_art(_canvas, _shot: Dictionary) -> void:
	pass

func _paint_projectiles(run, visible_world: Rect2, canvas, hostile: bool = false, fx = null):
	if fx == null: fx = weapon_fx
	if run.uses_modern_combat() and not hostile:
		for trace in run.impact_trails:
			if trace.hostile: continue
			var fade = clampf((trace.expires - run.elapsed) / Run.IMPACT_TRAIL_TIME, 0.0, 1.0)
			_anchor_projectile_art(canvas, trace)
			if trace.has("nest_flight") or trace.has("chain_arc") or trace.visual in ["stone_roller", "tide_sickle"]:
				if _paint_expedition_projectile(trace, fade * .65, canvas): continue
			if trace.visual == "hunter":
				if not external_hunter_models or trace.get("source_weapon", "") != "hunter":
					OrbitArt.paint_hunter_wake(canvas, trace.points, fade * .37)
				continue
			if not ElementalArt.paint_tail(canvas, trace, trace.points, fade * .65) and not BranchArt.paint_tail(canvas, trace, trace.points, fade * .65):
				fx.paint_trail(canvas, trace, trace.points, fade * .65, run.elapsed)
		for projectile in run.shots:
			if projectile.get("dead", false) or not visible_world.has_point(projectile.pos): continue
			if external_hunter_models and projectile.has("hunter_slot"): continue
			if projectile.has("nest_flight") or projectile.has("chain_arc") or projectile.has("glob_hops_left") or projectile.has("wind_boomerang") \
					or projectile.visual in ["magma_lob", "pressure_wave", "stone_roller", "tide_sickle"]:
				if _paint_expedition_projectile(projectile, 1.0, canvas): continue
			var shot := _present_friendly_shot(projectile, run.elapsed)
			_anchor_projectile_art(canvas, shot)
			if BranchArt.paint_shot(canvas, shot, run.elapsed): continue
			if ElementalArt.paint_shot(canvas, shot, run.elapsed): continue
			if shot.has("lob_height"):
				_paint_acid_stream(shot, canvas, fx)
				continue
			if shot.visual == "hunter":
				if not shot.has("escort_return") and shot.get("recipe", "") == "chain_hunter" and not run.combo_contacts.has(shot.volley):
					OrbitArt.paint_hunter_charge(canvas, canvas.world(shot.pos), Vector2(shot.velocity).normalized(), run.elapsed, zoom)
				OrbitArt.paint_hunter_flight(canvas, shot, Run.Trajectory.trail_points(shot), run.elapsed, run.facing)
				continue
			fx.paint_shot(canvas, shot, Run.Trajectory.trail_points(shot), run.elapsed)
		return
	var ordered = Art.begin_ordered(canvas)
	for trace in run.impact_trails:
		if trace.hostile != hostile: continue
		var fade = clampf((trace.expires - run.elapsed) / Run.IMPACT_TRAIL_TIME, 0.0, 1.0)
		_anchor_projectile_art(canvas, trace)
		_paint_projectile_path(canvas, trace.points, trace.visual, _attack_color(trace), fade * .80,
			trace.get("head_stage", 0), trace.get("heavy", false), trace.get("visual_scale", 1.0))
	var visible_shots = []
	var shots: Array = run.enemy_shots if hostile else run.shots
	for shot in shots:
		if shot.get("dead", false): continue
		if hostile and canvas is CanvasItem and shot.has("goal") and visible_world.grow(shot.radius).has_point(shot.goal):
			WarningArt.paint_landing(canvas, shot)
		if not visible_world.has_point(shot.pos): continue
		visible_shots.append(shot)
		if shot.has("lob_height"): continue
		_anchor_projectile_art(canvas, shot)
		var points = Run.Trajectory.trail_points(shot)
		var color = _attack_color(shot)
		_paint_projectile_path(canvas, points, shot.visual, color, 1.0, shot.get("head_stage", 0), shot.get("heavy", false),
			shot.get("visual_scale", 1.0))
	Art.end_ordered(canvas, ordered)
	for shot in visible_shots:
		_anchor_projectile_art(canvas, shot)
		if hostile: _paint_hostile_projectile(canvas, shot)
		else: _paint_friendly_projectile(shot, run.cat_gunner_feedback, run.elapsed)

func _projectile_color(visual: String, family: String) -> Color:
	match visual:
		"core": return CORE_SHOT_COLOR
		"arc", "prism_arc": return Color("82e5ff")
		"relay_arc": return Lightning.RELAY
		"shell": return Color("ffad60")
		"bone_drill": return Color("fff0d6")
		"prism_bolt": return Color("ecd2ff")
		"thorn", "echo", "hunter": return Color("ffbd76")
		"spore": return Color("d8a3ff")
		"prism_spore": return Color("bceb81")
		"hostile", "enemy_pool", "enemy_egg": return Color("ff8297")
		"boss_seeker": return WarningArt.HOT
		"enemy_rock": return Color("f2bd82")
	return Catalog.COLORS[family]

func _attack_color(shot: Dictionary) -> Color:
	var fallback = _projectile_color(shot.visual, shot.get("family", "neutral"))
	return game.run.attack_tint(shot.get("pressure_recipe", shot.get("source_weapon", "")), fallback)

func _paint_projectile_path(canvas, points: PackedVector2Array, visual: String, color: Color, fade: float, stage: int = 0,
		heavy: bool = false, visual_scale: float = 1.0):
	if points.size() < 2: return
	var width = 9.0
	match visual:
		"hostile": width = 7.0
		"boss_seeker": width = 17.0
		"arc", "prism_arc", "acid", "enemy_pool", "enemy_egg": width = 16.0
		"relay_arc": width = 24.0
		"thorn", "echo", "hunter", "spore", "prism_spore": width = 15.0
		"shell": width = 31.0
		"bone_drill", "prism_bolt": width = 36.0
		"core":
			width = 10.0 + stage * 3.8 + (14.0 if heavy else 0.0)
			if not game.run.campaign_armory: color = Run.HEAD_GLOW[stage]
	width *= sqrt(visual_scale)
	var bright = color.lerp(Color.WHITE, .58)
	if points.size() == 2:
		var head: Vector2 = canvas.world(points[0])
		var tail: Vector2 = canvas.world(points[1])
		Art.stamp(canvas, "streak", (head + tail) * .5, Vector2(tail.distance_to(head), width * zoom),
			tail.angle_to_point(head), Color(bright, fade * .95))
		return
	var screen_points = PackedVector2Array()
	var glow_colors = PackedColorArray()
	var core_colors = PackedColorArray()
	var length = 0.0
	for i in range(1, points.size()): length += points[i - 1].distance_to(points[i])
	var remaining = length
	for i in points.size():
		if i > 0: remaining -= points[i - 1].distance_to(points[i])
		var alpha = clampf(remaining / length, 0.0, 1.0)
		screen_points.append(canvas.world(points[i]))
		glow_colors.append(Color(color, fade * lerpf(.16, .62, alpha)))
		core_colors.append(Color(bright, fade * lerpf(.28, 1.0, alpha)))
	Art.stroke(canvas, "nerve", screen_points, width * .92 * zoom, Color.WHITE, glow_colors)
	Art.stroke(canvas, "nerve", screen_points, width * .58 * zoom, Color.WHITE, core_colors)

func _paint_friendly_projectile(shot: Dictionary, use_reference: bool, elapsed: float):
	if shot.has("lob_height"):
		_paint_acid_stream(shot)
		return
	var angle = Vector2(shot.velocity).angle()
	var color = _attack_color(shot)
	var body_scale = float(shot.get("visual_scale", 1.0))
	var at = world(shot.pos)
	if shot.visual == "hunter":
		if shot.get("recipe", "") == "chain_hunter" and not game.run.combo_contacts.has(shot.volley):
			OrbitArt.paint_hunter_charge(self, at, Vector2.from_angle(angle), elapsed + float(shot.born), zoom * sqrt(body_scale))
		sprite(Brood.texture("enemy_grub"), shot.pos, Vector2(31, 37) * sqrt(body_scale), angle + PI * .5,
			color if game.run.campaign_armory else Color("ffe3a2"))
		return
	if shot.visual == "relay_arc":
		Art.stamp(self, "skill_discharge", at, Vector2(58, 38) * zoom * sqrt(body_scale), angle, color)
		Art.stamp(self, "glint", at, Vector2.ONE * 34.0 * zoom * sqrt(body_scale), angle, Color(Lightning.CORE, .90))
		return
	if shot.get("heavy", false):
		Art.stamp(self, "skill_shell_round", at, Vector2(59, 32) * body_scale * zoom, angle, Color.WHITE)
		return
	if shot.visual == "shell":
		sprite(Projectile.texture("cannon"), shot.pos, Vector2(50, 34) * body_scale, angle, Color("ffdfb5"))
		return
	if use_reference:
		if shot.travel > 0.0 and shot.visual in ["thorn", "echo"]:
			var tip = world(shot.pos)
			var tail = tip.move_toward(world(shot.previous), 42.0 * zoom)
			cat_feedback.stamp(self, "muzzle", 0, (tip + tail) * .5,
				Vector2(tip.distance_to(tail), 21.0 * zoom), tail.angle_to_point(tip), Color("ffa859"))
		cat_feedback.paint_shot(self, shot, elapsed, zoom)
		return
	match shot.visual:
		"arc", "prism_arc": Art.stamp(self, "skill_discharge", world(shot.pos), Vector2(32, 23) * zoom, angle, color)
		"acid", "spore", "prism_spore": Art.stamp(self, "skill_void_b", world(shot.pos), Vector2(30, 26) * body_scale * zoom, angle, color)
		"core", "lance": sprite(Projectile.texture("gatling"), shot.pos, Vector2(34, 12) * body_scale, angle, color)
		_: sprite(Projectile.texture("rocket"), shot.pos, Vector2(31, 14) * body_scale, angle, color)

func _paint_acid_stream(shot: Dictionary, canvas = null, fx = null):
	if canvas == null: canvas = self
	if fx == null: fx = weapon_fx
	var liquid = Color("4bced7") if shot.deep else WeaponFx.INK.water
	var liquid_highlight = liquid.lerp(Color.WHITE, .70)
	var origin: Vector2 = shot.origin
	var landing: Vector2 = shot.goal
	var span = landing - origin
	var progress = clampf(float(shot.travel) / maxf(span.length(), 1.0), 0.0, 1.0)
	var peak: float = shot.lob_height
	var size = sqrt(float(shot.get("visual_scale", 1.0)))
	var spread = span.normalized().orthogonal()
	if progress > .22:
		var radius: float = game.run.pool_radius(shot.pool_rank) * (.75 if shot.split_pool else 1.0)
		var ring = radius * zoom * lerpf(.35, .91, progress)
		canvas.draw_arc(canvas.world(landing), ring, 0.0, TAU, 48, Color(liquid, smoothstep(.22, .92, progress) * .39), 1.35 * zoom, true)
	Art.stamp(canvas, "shadow", canvas.world(shot.pos), Vector2(24, 13) * zoom * size, span.angle(), Color(Color.WHITE, .58))
	var points = PackedVector2Array()
	var tint = PackedColorArray()
	var gleam = PackedColorArray()
	for i in 8:
		var fraction = float(i) / 7.0
		var t = lerpf(maxf(0.0, progress - .34), progress, fraction)
		var at = origin + span * t + Vector2.UP * (4.0 * peak * t * (1.0 - t))
		points.append(canvas.world(at))
		tint.append(Color(liquid, fraction * .84))
		gleam.append(Color(liquid_highlight, fraction * fraction * .94))
	Art.stroke(canvas, "stream", points, (13.0 if shot.deep else 10.0) * zoom * size, Color.WHITE, tint)
	Art.stroke(canvas, "nerve", points, 3.3 * zoom * size, Color.WHITE, gleam)
	var bead = Liquid.texture("goo_bead")
	for i in range(1, 5):
		var t = progress - float(i) * .068
		if t <= 0.0: break
		var offset = spread * sin(float(i) * 3.83 + t * 8.4) * float(i) * 2.1
		var at = origin + span * t + Vector2.UP * (4.0 * peak * t * (1.0 - t)) + offset
		var tangent = span + Vector2.UP * (4.0 * peak * (1.0 - 2.0 * t))
		var taper = 1.0 - float(i) * .15
		canvas.sprite(bead, at, Vector2(15, 7) * size * taper, tangent.angle(), Color(liquid_highlight, taper))
	var tip = origin + span * progress + Vector2.UP * (4.0 * peak * progress * (1.0 - progress))
	var motion = span + Vector2.UP * (4.0 * peak * (1.0 - 2.0 * progress))
	fx.paint_water_seed(canvas.world(tip), zoom, motion.angle(), shot.deep, size)

func _paint_hostile_projectile(canvas, shot: Dictionary):
	var at: Vector2 = canvas.world(shot.pos)
	var color = _projectile_color(shot.visual, "neutral")
	if shot.visual == "mine_sniper":
		var forward := Vector2(shot.velocity).normalized()
		canvas.draw_line(at - forward * 34.0 * zoom, at, Color("#ff7338"), 5.0 * zoom, true)
		canvas.draw_line(at - forward * 20.0 * zoom, at + forward * 4.0 * zoom, Color("#fff0a1"), 2.0 * zoom, true)
		return
	if shot.visual == "boss_seeker":
		Art.stamp(canvas, "skill_bone_drill", at, Vector2(64, 33) * zoom, Vector2(shot.velocity).angle(), color)
		return
	if shot.visual == "enemy_rock":
		Art.stamp(canvas, "rock_chip", at, Vector2(27, 21) * zoom, Vector2(shot.velocity).angle() + shot.travel * .045, color)
		return
	if shot.has("goal"):
		var angle = Vector2(shot.velocity).angle()
		if shot.visual == "enemy_egg":
			var size = Vector2(35, 33) * zoom
			canvas.draw_set_transform(at, angle + PI * .5)
			canvas.draw_texture_rect(Brood.texture("enemy_sac"), Rect2(-size * .5, size), false, Color("ffac9c"))
			canvas.draw_set_transform(Vector2.ZERO)
		else:
			Art.stamp(canvas, "skill_void_b", at, Vector2(34, 28) * zoom, angle, color)
		return
	canvas.draw_circle(at, 9.0 * zoom, Color("20141a"))
	canvas.draw_circle(at, 6.0 * zoom, color)
	canvas.draw_circle(at - Vector2.ONE * zoom, 2.0 * zoom, Color("fff3da"))

func _paint_damage_numbers(canvas: Node2D, numbers: Array, visible_world: Rect2):
	var font = ThemeDB.fallback_font
	for number in numbers:
		if not visible_world.has_point(number.pos): continue
		if game.run.combat_actions != null and not game.run.mine_point_lit(number.get("anchor", number.pos)): continue
		var age = 1.0 - clampf(number.life / number.get("total", Run.DAMAGE_NUMBER_LIFETIME), 0.0, 1.0)
		var alpha = minf(1.0, number.life / .20)
		var matchup: int = number.get("matchup", Run.HitMatchup.NORMAL)
		var shield: bool = number.get("shield", false)
		if game.run.cat_gunner_feedback and matchup == Run.HitMatchup.NORMAL and not shield:
			cat_feedback.paint_number(canvas, number, world(number.pos) + Vector2(0, -18.0 - age * 46.0), age, alpha)
			continue
		var color: Color = Color("ffda83") if number.critical else Catalog.COLORS.get(number.family, Color("b5c7a9")).lerp(Color.WHITE, .38)
		var size = 27 if number.critical else (15 if number.family == "dot" else 20)
		var amount = str(maxi(1, roundi(number.value)))
		var rise = 46.0
		var icon: Texture2D
		match matchup:
			Run.HitMatchup.COUNTER:
				icon = COUNTER_NUMBER_ICON
				color = COUNTER_NUMBER_COLOR
				size = (33 if number.critical else 28) + roundi(5.0 * (1.0 - smoothstep(0.0, .30, age)))
				rise = 58.0
			Run.HitMatchup.RESISTED:
				amount = "<1" if number.value < 1.0 else amount
				icon = RESISTED_NUMBER_ICON
				color = RESISTED_NUMBER_COLOR
				size = 22 if number.critical else 18
				rise = 30.0
			Run.HitMatchup.IMMUNE:
				amount = ExpeditionText.text("免疫")
				color = IMMUNE_NUMBER_COLOR
				size = 17
				rise = 24.0
			Run.HitMatchup.CRYSTAL_ARMOR:
				amount = ExpeditionText.text("晶甲抵挡")
				icon = RESISTED_NUMBER_ICON
				color = CRYSTAL_ARMOR_COLOR
				size = 23
				rise = 27.0
		match number.get("mine_style", Run.MineHitStyle.NORMAL):
			Run.MineHitStyle.FRONT:
				color = Color("#a0b5ba")
				size = 16
				rise = 29.0
				alpha *= .77
			Run.MineHitStyle.FLANK:
				color = Color("#ffce76")
				size = 30 if number.critical else 25
				rise = 54.0
			Run.MineHitStyle.VOLATILE:
				color = Color("#ff9f60")
				size = 24
		if shield and matchup != Run.HitMatchup.CRYSTAL_ARMOR: amount = ExpeditionText.text("盾 ") + amount
		var text_width = font.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var icon_extent = Vector2.ONE * clampf(roundf(size * .90), 18.0, 28.0) if icon != null else Vector2.ZERO
		var group_width = text_width + (icon_extent.x + 2.0 if icon != null else 0.0)
		var at = world(number.pos) - Vector2(group_width * .5, 12.0 + age * rise)
		canvas.draw_string_outline(font, at, amount, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.10, 0.08, 0.11, alpha))
		canvas.draw_string(font, at, amount, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, alpha))
		if icon != null:
			var icon_at = at + Vector2(text_width + 2.0, -size * .36 - icon_extent.y * .5)
			canvas.draw_texture_rect(icon, Rect2(icon_at, icon_extent), false, Color(Color.WHITE, alpha))

func _paint_player_auras(run, visible: Rect2, canvas = null):
	if canvas == null: canvas = self
	_anchor_world_art(canvas, Vector2.ZERO, 0.0)
	var player = run.body
	for i in player.parts.size():
		var part: Dictionary = player.parts[i]
		var head = i == 0
		var at: Vector2 = run.pos if head else part.position
		if not visible.has_point(at): continue
		var angle: float = run.facing.angle() if head else part.body_angle
		var scale_factor = zoom * (.8 if not head and player.character_id == "spider" else 1.0)
		var salve = 0.0
		if run.elapsed >= part.get("salve_glow_from", 0.0):
			salve = clampf((part.get("salve_glow_until", 0.0) - run.elapsed) / Run.SALVE_GLOW_TIME, 0.0, 1.0)
		GearArt.paint_aura(canvas, canvas.world(at), angle, scale_factor, run.auras_for(part.id).size(), head, salve)

func draw_player(run):
	var player = run.body
	var tint = Color.WHITE
	if not run.uses_gold():
		if run.hit_flash > 0: tint = Color("ff9fbb")
		if run.invulnerable > 0 and run.dash_left <= 0: tint.a = .65 + sin(run.elapsed * 30) * .2
	var head_tint = Color("ffe0d5") if run.uses_gold() and run.hit_flash > .095 else tint
	if player == null:
		BodyArt.segment(self, world(run.pos), run.facing.angle(), zoom, 0.0, true)
		return
	for part in player.parts.slice(1):
		if int(part.fusion_level) <= 1: continue
		var pose: Dictionary = player.segment_pose(int(part.segment))
		BodyArt.Flagella.paint(self, player.flagella.poses(int(part.feedback_uid)), world(pose.point), Vector2(pose.direction).angle(), zoom, part.fusion_level)
	if player.character_id == "spider":
		SpiderArt.draw_body(self, player, world(run.pos), zoom, run.elapsed)
	else:
		var last: Dictionary = player.segment_pose(player.segment_count())
		BodyArt.tail(self, world(last.point), Vector2(last.direction).angle(), zoom, player.segment_count() == 0, tint)
		for i in range(player.segment_count(), 0, -1):
			var pose: Dictionary = player.segment_pose(i)
			var at = world(pose.point)
			var previous = world(player.segment_pose(i - 1).point)
			Art.stamp(self, "connector", (at + previous) * .5, Vector2(at.distance_to(previous), 22 * zoom), (previous - at).angle(), Color("232326"))
			BodyArt.segment(self, at, Vector2(pose.direction).angle(), zoom, leg_phase - i * .8, false, false, false, 0, -1, legs.poses(i), [], tint)
		var head_uid = int(player.parts[0].feedback_uid)
		BodyArt.segment(self, world(run.pos), run.facing.angle(), zoom, leg_phase, true, false, false, mouth_activity, run.elapsed, [], player.flagella.poses(head_uid), head_tint)
	_paint_player_weapons(run, head_tint)

func _paint_player_weapons(run, head_tint: Color):
	var player = run.body
	GearArt.paint_head_weapon(self, run, world(player.head), run.facing.angle(), zoom, head_tint)
	var organ_size = Vector2.ONE * organ_icon_size(player.character_id)
	for part in player.parts.slice(1):
		sprite(GearArt.texture(player.db, part.id), part.position, organ_size, part.body_angle)

func _paint_assembly_feedback(canvas: Node2D, run, visible: Rect2):
	var player = run.body
	var rim = (organ_icon_size(player.character_id) * .5 + 2.0) * zoom
	for id in run.links:
		var recipe: String = run.links[id]
		var pair: Array = Catalog.LINKS[recipe].parts
		if id != pair[0]: continue
		var first: int = player.module_index(id)
		var second: int = player.module_index(pair[1])
		if first < 1 or second < 1: continue
		var a: Vector2 = player.parts[first].position
		var b: Vector2 = player.parts[second].position
		if visible.has_point(a) or visible.has_point(b):
			_paint_linked_pair(canvas, world(a), world(b), rim, run.assembly_flash_progress(recipe))
	for id in Catalog.FUSED:
		var progress: float = run.assembly_flash_progress(id)
		if progress >= 1.0: continue
		var index: int = player.module_index(id)
		if index < 1: continue
		var point: Vector2 = player.parts[index].position
		if not visible.has_point(point): continue
		var at = world(point)
		_paint_assembly_rim(canvas, at, rim, 0.0, progress)
		_paint_assembly_rim(canvas, at, rim, PI, progress)
		var fade = 1.0 - smoothstep(.18, .73, progress)
		Art.stamp(canvas, "glint", at + Vector2(0, -rim), Vector2(32, 27) * zoom, 0.0, Color(ASSEMBLY_GLEAM, fade))

func _paint_linked_pair(canvas: Node2D, a: Vector2, b: Vector2, rim: float, progress: float):
	var axis = a.direction_to(b)
	if axis.is_zero_approx(): return
	var side = axis.orthogonal()
	# Offset steeper connections to keep the clasp clear of the horizontal health bars.
	var lift = side * (5.0 + 14.0 * absf(axis.y)) * zoom
	var center = a.lerp(b, .5) + lift
	var reach = clampf(a.distance_to(b) * .22, 5.0 * zoom, 14.0 * zoom)
	var left = center - axis * reach - lift * .20
	var right = center + axis * reach - lift * .20
	var joined = smoothstep(0.0, .20, progress)
	var brightness = 1.0 - smoothstep(.25, 1.0, progress)
	if progress < 1.0:
		_paint_assembly_rim(canvas, a, rim, axis.angle() + PI, progress)
		_paint_assembly_rim(canvas, b, rim, axis.angle(), progress)
		Art.stamp(canvas, "haze", center, Vector2(56, 40) * zoom, axis.angle(), Color(GearArt.BRASS, .34 * brightness))
	var bridge = PackedVector2Array([left, left.lerp(center, joined), right, right.lerp(center, joined)])
	canvas.draw_multiline(bridge, Color("211910"), 5.0 * zoom, true)
	canvas.draw_multiline(bridge, Color(GearArt.BRASS, .84 + .16 * brightness), (1.8 + brightness) * zoom, true)
	for socket in [left, right]:
		canvas.draw_circle(socket, 2.0 * zoom, GearArt.BRASS, true, -1.0, true)
	var locked = smoothstep(.13, .22, progress)
	if locked <= 0.0: return
	var spark = locked * (1.0 - smoothstep(.25, .64, progress))
	if spark > 0.0:
		Art.stamp(canvas, "glint", center, Vector2(41, 35) * zoom, axis.angle(), Color(ASSEMBLY_GLEAM, spark))
		var drift = (8.0 + 21.0 * smoothstep(.17, .73, progress)) * zoom
		for i in 4:
			var ray = Vector2.from_angle(axis.angle() + PI * (.25 + .5 * i))
			canvas.draw_line(center + ray * drift, center + ray * (drift + 5.0 * zoom), Color(ASSEMBLY_GLEAM, spark), 1.7 * zoom, true)
	var long_axis = axis * (5.0 + 2.0 * spark) * zoom
	var short_axis = side * (3.5 + 1.5 * spark) * zoom
	canvas.draw_colored_polygon(PackedVector2Array([center - long_axis, center + short_axis,
		center + long_axis, center - short_axis]), Color(ASSEMBLY_GLEAM, .89 * locked + .11 * spark))

func _paint_assembly_rim(canvas: Node2D, at: Vector2, rim: float, angle: float, progress: float):
	var radius = rim + 10.0 * zoom * smoothstep(0.0, .8, progress)
	var alpha = 1.0 - smoothstep(.12, .93, progress)
	canvas.draw_arc(at, radius, angle - 1.10, angle + 1.10, 16, Color(GearArt.BRASS, .30 * alpha), 6.0 * zoom, true)
	canvas.draw_arc(at, radius, angle - .97, angle + .97, 16, Color(ASSEMBLY_GLEAM, alpha), 2.0 * zoom, true)

func _paint_attached_health(canvas: Node2D, run, visible: Rect2):
	var near_head: Array[Vector2] = []
	var center = world(run.pos)
	for i in range(1, run.body.parts.size()):
		var part: Dictionary = run.body.parts[i]
		if not visible.has_point(part.position): continue
		var offset = Vector2(0, 28)
		if run.body.character_id == "spider": offset = Vector2(run.pos).direction_to(part.position) * 20.0
		var at = world(part.position) + offset * zoom
		_paint_health_bar(canvas, at, part.hp, part.max_hp)
		if center.distance_squared_to(at) < 92.0 * 92.0: near_head.append(at)
	_paint_health_bar(canvas, _head_health_position(center, near_head), run.hp, run.max_hp, true)

func _head_health_position(center: Vector2, near_head: Array[Vector2]) -> Vector2:
	var scale = maxf(.76, zoom)
	for offset in [Vector2(0, -43), Vector2(0, 43), Vector2(49, -30), Vector2(-49, -30)]:
		var candidate = center + offset * scale
		if not near_head.any(func(at): return absf(at.x - candidate.x) < 46.0 and absf(at.y - candidate.y) < 11.0):
			return candidate
	return center + Vector2(0, -60) * scale

func _paint_health_bar(canvas: Node2D, at: Vector2, hp: float, maximum: float, head: bool = false):
	var integrity = clampf(hp / maxf(1.0, maximum), 0.0, 1.0)
	var width = clampf(56.0 * zoom, 42.0, 58.0) if head else clampf(34.0 * zoom, 22.0, 34.0)
	var height = maxf(5.0, 8.0 * zoom) if head else maxf(4.0, 6.0 * zoom)
	var bar = Rect2(at - Vector2(width * .5, height * .5), Vector2(width, height))
	if head: canvas.draw_rect(bar.grow(2.0), Color("e2c9a3"))
	canvas.draw_rect(bar.grow(1.3), Color("101419"))
	canvas.draw_rect(bar, Color("4a3837"))
	bar.size.x *= integrity
	if width * integrity > 0.0:
		canvas.draw_rect(bar, Color("72e8bf") if integrity > .53 else (Color("ffcb78") if integrity > .27 else Color("ff6969")))

func _paint_detached_organs(run, visible: Rect2):
	if not run.body_takes_damage(): return
	for group in run.body.detached_fragments:
		for i in range(group.parts.size() - 1, -1, -1):
			var pose: Dictionary = group.poses[i]
			if not visible.has_point(pose.point): continue
			var at = world(pose.point)
			var pigment = Color("77858c").lerp(Color("bde4c6"), float(pose.activation))
			_paint_detached_segment(run, group.parts[i], pose, i == group.parts.size() - 1, pigment)
			_paint_health_bar(self, at + Vector2(0, 28) * zoom, group.parts[i].hp, group.parts[i].max_hp)
			if i == 0:
				var label = ExpeditionText.text("接回中") if group.state == "waking" else ExpeditionText.text("可接回")
				var width = ceilf(UI.font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x) + 2
				var origin = at - Vector2(width * .5, 33 * zoom)
				draw_string_outline(UI.font(), origin, label, HORIZONTAL_ALIGNMENT_CENTER, width, 17, 3, Color("101419"))
				draw_string(UI.font(), origin, label, HORIZONTAL_ALIGNMENT_CENTER, width, 17, Color("a7e4cb"))

func _paint_detached_segment(run, part: Dictionary, pose: Dictionary, tail: bool, pigment: Color):
	var at = world(pose.point)
	var angle = Vector2(pose.direction).angle()
	if tail: BodyArt.tail(self, at, angle, zoom, false, pigment)
	BodyArt.segment(self, at, angle, zoom, 0.0, false, false, false, 0.0, -1, [], [], pigment)
	sprite(GearArt.texture(run.body.db, part.id), pose.point, Vector2.ONE * 46.0, angle, pigment)

