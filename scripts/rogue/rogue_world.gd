extends Node2D
const Art=preload("res://scripts/combat_art.gd")
const BodyArt=preload("res://scripts/centipede_art.gd")
const Charcoal=preload("res://scripts/charcoal_art.gd")
const Brood=preload("res://scripts/brood_theme.gd")
const Projectile=preload("res://scripts/insect_projectiles.gd")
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
const Coin = preload("res://assets/ui_field/ironjaw_gold_coin.png")
const Merchant = preload("res://assets/special_encounters/treasure.png")
const MajorBossAtlas = preload("res://assets/combat_generated/major_bosses.png")
const ExitPortal = preload("res://assets/rogue_warnings/exit_black_hole.png")
const MAJOR_REGIONS = [
	Rect2(33, 46, 501, 440), Rect2(540, 4, 463, 500), Rect2(1048, 0, 454, 512),
	Rect2(4, 516, 509, 480), Rect2(516, 516, 495, 480), Rect2(1014, 516, 519, 480),
]
const LOOT_COLORS = {"xp": Color("83e8ff"), "ore": Color("ffc774"), "heal": Color("ff7094")}
const CORE_SHOT_COLOR = Color("ffe4a4")
const PROJECTILE_SPRITES = {
	"shell": ["skill_shell_round", Vector2(57, 34), Color.WHITE],
	"bone_drill": ["skill_bone_drill", Vector2(105, 53), Color.WHITE],
	"prism_bolt": ["skill_prism_bolt", Vector2(87, 44), Color.WHITE],
	"prism_spore": ["skill_spore_pop", Vector2(31, 23), Color.WHITE],
	"prism_arc": ["skill_electric_hit", Vector2(28, 23), Color.WHITE],
	"acid": ["skill_spore_pop", Vector2(32, 27), Color("cde78c")],
	"spore": ["skill_spore_pop", Vector2(30, 24), Color("ffd1ff")],
	"arc": ["skill_electric_hit", Vector2(27, 21), Color.WHITE]
}

class Ground extends Node2D:
	var scene
	func _draw(): scene.draw_ground(self)

class Threats extends Node2D:
	@onready var scene = get_parent()

	func world(at: Vector2) -> Vector2:
		return scene.world(at)

	var zoom: float:
		get: return scene.zoom

	func _draw():
		scene._paint_fog_overlay(self)

var game
var ground: Ground
var terrain_layer: Node2D
var cave_light: Node2D
var threats: Threats
var legs = Legs.new()
var leg_phase = 0.0
var mouth_activity = 0.0
var camera=Vector2.ZERO
var zoom=1.0
var actor_batches:Dictionary={}
var shadow_batch:MultiMesh
var shadow_source:Texture2D
var use_instance_batches=true
var cat_feedback = CatGunner.new()
var orbit_art = OrbitArt.new()
var major_sprites: Array[AtlasTexture] = []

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
	threats = Threats.new()
	threats.z_index = 2
	threats.hide()
	add_child(threats)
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

func sync_batches():
	if game.run==null:return
	var run=game.run
	var screen = get_viewport_rect().size
	var center = screen * .5
	var rect = Rect2(camera - center / zoom, screen / zoom).grow(120)
	var shadow_offset = Vector2(0, 9) * zoom
	for entry in actor_batches.values():entry.count=0
	var shadows=0
	for enemy in run.enemies:
		if enemy.kind=="boss" or not rect.has_point(enemy.pos):continue
		var entry:Dictionary=actor_batches[enemy.species]
		var index:int=entry.count
		var size=Vector2.ONE*float(enemy.get("visual_extent",enemy.radius*2.8+10))*zoom
		var tint = _enemy_tint(enemy)
		var at = (Vector2(enemy.pos) - camera) * zoom + center
		entry.mesh.set_instance_transform_2d(index,Transform2D(enemy.angle+PI*.5,size,0,at))
		entry.mesh.set_instance_color(index,tint);entry.count+=1
		shadow_batch.set_instance_transform_2d(shadows,Transform2D(0,size*.85,0,at+shadow_offset))
		shadow_batch.set_instance_color(shadows,Color(0,0,0,.6 * tint.a));shadows+=1
	for entry in actor_batches.values():entry.mesh.visible_instance_count=entry.count
	shadow_batch.visible_instance_count=shadows

func _enemy_tint(enemy: Dictionary) -> Color:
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
	threats.hide()
	terrain_layer.cave = game.run.cave if game.run != null else null
	terrain_layer.set_mineral_sheen(game.run != null and game.run.uses_gold())
	camera = game.run.pos if game.run != null else Vector2.ZERO
	if game.run != null: game.run.cat_gunner_feedback = cat_feedback.is_loaded()
	if game.run == null:
		terrain_layer.hide()
		ground.queue_redraw()
		queue_redraw()

func sync(dt:float):
	if game.run==null:return
	var run=game.run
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
	run.view = get_viewport_rect().size / zoom
	run.view_center = camera
	terrain_layer.sync_view(camera, get_viewport_rect().size, zoom, world(Vector2.ZERO), not game.radar_mode)
	if run.uses_gold():
		var mineral_layer: Node2D = terrain_layer.unified_pass if terrain_layer.unified_pass.visible else terrain_layer.minerals
		mineral_layer.material.set_shader_parameter("mineral_seconds", fposmod(run.elapsed, 1.0 / .39))
	cave_light.visible = terrain_layer.visible and run.expedition and not run.preview and not run.training
	threats.visible = cave_light.visible
	if cave_light.visible:
		var vein: Vector2 = run.cave.nearby_gold_vein(run.pos) if run.first_ironjaw_stage() else Vector2.INF
		cave_light.sync(terrain_layer, run.pos, world(run.pos), run.facing, zoom, run.elapsed, vein, run.body.parts, run.shots)
		threats.queue_redraw()
	sync_batches()
	if run.body != null and run.body.character_id == "centipede":
		leg_phase += run.body.velocity.length() * dt * .075
		legs.step(run.body, dt)
	mouth_activity = move_toward(mouth_activity, 1.0 if not run.head_aim.is_zero_approx() else 0.0, dt * 8.0)
	if run.cave != null and run.cave.mining_active: mouth_activity = 1.0
	ground.queue_redraw()
	queue_redraw()

func world(at:Vector2)->Vector2:
	return (at-camera)*zoom+get_viewport_rect().size*.5

func sprite(texture:Texture2D, at:Vector2, size:Vector2, angle:float=0, tint:Color=Color.WHITE):
	if texture==null:return
	draw_set_transform(world(at),angle,Vector2.ONE*zoom)
	draw_texture_rect(texture,Rect2(-size*.5,size),false,tint)
	draw_set_transform(Vector2.ZERO)

func draw_ground(canvas: Node2D):
	var screen=get_viewport_rect().size
	canvas.draw_rect(Rect2(Vector2.ZERO,screen),Color("141515"))
	var texture=Charcoal.texture("ground")
	var tile=512.0
	var low=camera-screen/(2*zoom)
	var high=camera+screen/(2*zoom)
	for x in range(floori(low.x/tile),ceili(high.x/tile)+1):
		for y in range(floori(low.y/tile),ceili(high.y/tile)+1):
			canvas.draw_texture_rect(texture,Rect2(world(Vector2(x,y)*tile),Vector2.ONE*tile*zoom),false,Color(.6,.6,.6,.65))

func _draw():
	var screen=get_viewport_rect().size
	if game==null or game.run==null or game.radar_mode:return
	var run=game.run
	var impact_scale = CatGunner.IMPACT_SCALE if run.expedition else 1.0
	var visible_world=Rect2(camera-screen/(zoom*2),screen/zoom).grow(120)
	var swarming = run.training and run.training_formation == "swarm"
	if run.training:
		if not swarming: Run.SkillRange.paint_floor(self, self, run.training_formation)
	elif run.expedition: _paint_expedition(run, visible_world)
	if run.uses_gold(): _paint_player_auras(run, visible_world)
	if not run.boss.is_empty() and not run.boss.has("plates"):
		Art.stamp(self,"ring",world(run.arena_center),Vector2.ONE*run.arena_radius*2*zoom,0,Color(.95,.58,.68,.55))
	for zone in run.zones:
		var hazard: String = zone.get("boss_hazard", "")
		if not hazard.is_empty():
			var size = Vector2.ONE * zone.radius * 2.08 * zoom
			var opacity = minf(1.0, float(zone.life) * 2.0)
			var key = "skill_wrap" if hazard == "silk" else "skill_shell_crack"
			Art.stamp(self, key, world(zone.pos), size, Vector2(zone.pos).angle(), Color(Color.WHITE, opacity * .78))
			continue
		var color=Color("c95279") if zone.hostile else Catalog.COLORS.plague
		color.a=.24*clampf(zone.life/.6,0,1)
		var age: float = 1.0 - clampf(zone.life / zone.total, 0.0, 1.0)
		var at = world(zone.pos)
		var extent = Vector2.ONE * zone.radius * 2.23 * zoom
		Art.stamp(self, "slime_impact", at, extent, zone.pos.x * .1, Color(color, color.a * 2.25))
		Art.stamp(self, "skill_wake_toxin", at, extent * Vector2(.82, .54), age * 3.5, Color(color, color.a * 1.28))
		Art.stamp(self, "haze", at, extent, 0, Color(color,.12))
	for trap in run.traps:
		if visible_world.has_point(trap.pos):
			var glow = Color(Catalog.COLORS.plague, .60)
			Art.stamp(self, "slime_impact", world(trap.pos), Vector2.ONE * 62 * zoom, trap.pos.x * .08, Color(glow, .37))
			Art.stamp(self, "shard", world(trap.pos), Vector2.ONE * 32 * zoom, PI * .25, glow)
	if run.cat_gunner_feedback: cat_feedback.paint_smoke(self, run.smoke, visible_world, run.elapsed, zoom)
	_paint_loot(run, visible_world)
	if use_instance_batches:
		draw_multimesh(shadow_batch,shadow_source)
		for entry in actor_batches.values():draw_multimesh(entry.mesh,entry.source)
	for enemy in run.enemies:
		if not visible_world.has_point(enemy.pos):continue
		var boss=enemy.kind=="boss"
		var major = boss and enemy.has("plates")
		var health_bar = (boss and not major) or enemy.kind == "elite" or enemy.kind == "guard"
		var showing_arrival = not enemy.has("swarm_entry") and enemy.get("emerging", 0.0) > 0.0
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
		if boss or not use_instance_batches:
			Art.stamp(self,"shadow",world(enemy.pos+Vector2(0,9)),size*.85*zoom,0,Color(0,0,0,.6 * tint.a))
			if major:
				var index: int = enemy.boss_kind
				if index == 3: index += Run.Boss.major_phase(enemy) - 1
				var texture = major_sprites[index]
				var aspect = texture.get_size()
				sprite(texture, enemy.pos, size * aspect / maxf(aspect.x, aspect.y), enemy.angle, tint)
			else:
				sprite(Brood.texture("enemy_"+enemy.species),enemy.pos,size,enemy.angle+PI*.5,tint)
		if enemy.mark>0:Art.stamp(self,"glint",world(enemy.pos+Vector2(0,-enemy.radius-12)),Vector2.ONE*20*zoom,PI/4,Catalog.COLORS.brood)
		if health_bar:
			var at=world(enemy.pos-Vector2(0,enemy.radius+25))
			var width = 48.0 if enemy.kind == "guard" else 64.0
			var bar = Rect2(at - Vector2(width * .5, 3) * zoom, Vector2(width, 6) * zoom)
			draw_rect(bar, Color("242126"))
			bar.size.x *= clampf(enemy.hp / enemy.max_hp, 0.0, 1.0)
			draw_rect(bar, tint if enemy.kind in ["guard", "boss"] else Color("ff6989"))
	for core in run.nests:
		var pulse=1+sin(run.elapsed*8)*.08
		WarningArt.paint_hatch(self, world(core.pos), 35.0 * zoom, 1.0 - core.left / core.total)
		sprite(Brood.texture("enemy_sac"),core.pos,Vector2.ONE*60*pulse,0,Color("ecc187"))
	orbit_art.paint(self, run, visible_world)
	_paint_detached_organs(run, visible_world)
	draw_player(run)
	_paint_projectiles(run, visible_world, self)
	if run.cat_gunner_feedback:
		var hit_opacity = 1.0 / sqrt(maxf(1.0, run.hit_effects.size() / 10.0)) if run.expedition else 1.0
		for hit in run.hit_effects:
			if visible_world.grow(hit.radius * impact_scale).has_point(hit.pos):
				cat_feedback.paint_impact(self, hit, zoom, impact_scale, hit_opacity)
	for effect in run.effects:
		if run.cat_gunner_feedback and cat_feedback.paint_effect(self, effect, visible_world, zoom, impact_scale): continue
		var fade=clampf(effect.life/effect.total,0,1)
		var color=Color(effect.color,fade)
		var at=world(effect.pos)
		match effect.kind:
			"ward_contact", "hunter_lightning", "storm_network", "relay_impact", "storm_beam", "cleave_sweep", "cleave_cross", "jaw_open", "jaw_snap", \
			"prism_relay", "prism_freeze", "prism_rend", "prism_venom", "shell_shatter", "poison_eruption", "link":
				Lightning.paint(self, effect, visible_world)
			"dash":
				var end=world(effect.end)
				Art.stamp(self,"speed_trail",(at+end)*.5,Vector2(at.distance_to(end),48*zoom),(at-end).angle(),color)
			"death":Art.stamp(self,"haze",at,Vector2.ONE*effect.radius*2*zoom*(1.2-fade*.2),effect.pos.x,color*.55)
			"ring":Art.stamp(self,"ring",at,Vector2.ONE*effect.radius*2*zoom*(1.1-fade*.3),0,color)
			"boss_shockwave":
				if visible_world.grow(effect.radius * 1.1).has_point(effect.pos):
					WarningArt.paint_shockwave(self, at, effect.radius * zoom, 1.0 - fade)
			"fracture_hit":
				var end = world(effect.end)
				var extent = Vector2(at.distance_to(end), effect.radius * 2.0 * zoom)
				Art.stamp(self, "fissure", (at + end) * .5, extent, at.angle_to_point(end), color)
			"mining":Art.stamp(self,"shard",at,Vector2.ONE*effect.radius*2*zoom,effect.pos.x,color)
			"coin_pickup":
				Art.stamp(self, "glint", at - Vector2(0, 8.0 + 22.0 * (1.0 - fade)) * zoom,
					Vector2.ONE * effect.radius * zoom, 0, color)
			"impact", "burst":
				Art.stamp(self,"impact",at,Vector2.ONE*effect.radius*2*zoom*impact_scale*(1.1-fade*.3),effect.pos.x,color)
			_:Art.stamp(self,"impact",at,Vector2.ONE*effect.radius*2*zoom*(1.1-fade*.3),effect.pos.x,color)
	_paint_damage_numbers(run.damage_numbers, visible_world)
	# Hostile projectiles and tells are deliberately above every friendly effect.
	if not threats.visible: _paint_threats(self, run, visible_world)

func _paint_fog_overlay(canvas: Threats):
	if game == null or game.run == null or game.radar_mode: return
	var run = game.run
	var screen = get_viewport_rect().size
	var visible = Rect2(camera - screen / (zoom * 2.0), screen / zoom).grow(120.0)
	if run.uses_gold(): _paint_gold_markers(canvas, run, visible)
	# Keep the boundary of nearby active hazards legible after impact.
	for zone in run.zones:
		if not zone.hostile or not visible.grow(zone.radius).has_point(zone.pos): continue
		var reach: float = zone.radius + 135.0
		if Vector2(run.pos).distance_squared_to(zone.pos) >= reach * reach: continue
		if not run.line_clear(run.pos, zone.pos): continue
		WarningArt.paint_hazard(canvas, zone)
	_paint_threats(canvas, run, visible)
	if game.screen == "game" and run.first_ironjaw_stage():
		_paint_drain_sign(canvas, run, visible)

func _paint_gold_markers(canvas: Node2D, run, visible: Rect2):
	var player_at: Vector2 = run.pos
	if run.has_shop():
		var reachable: Vector2 = run.shop_in_reach()
		for shop in run.cave.shop_positions():
			if shop == reachable or not visible.has_point(shop) or player_at.distance_squared_to(shop) >= 460.0 * 460.0 or not run.line_clear(player_at, shop): continue
			var coin_at = world(shop) - Vector2(0, 56 + sin(run.elapsed * 3.0) * 3.5) * zoom
			Art.stamp(canvas, "haze", coin_at, Vector2.ONE * 65 * zoom, 0, Color("ffcc79", .36))
			GearArt.emblem(canvas, Coin, coin_at, 35 * zoom)
	for drop in run.loot:
		if drop.kind != "coin": continue
		var at: Vector2 = drop.pos
		if not visible.has_point(at) or player_at.distance_squared_to(at) > 285.0 * 285.0: continue
		if drop.pull or run.line_clear(player_at, at): _paint_coin(canvas, drop, at, player_at, run.elapsed)
	for drop in run.gear_drops:
		if visible.has_point(drop.pos) and _nearby_drop(run, drop.pos): _paint_organ_drop(canvas, drop)

func _paint_threats(canvas: Node2D, run, visible: Rect2):
	_paint_projectiles(run, visible, canvas, true)
	for warning in run.warnings:
		if not warning.get("show_warning", true): continue
		WarningArt.paint(canvas, run, warning, visible)
	if run.hit_flash > 0:
		canvas.draw_rect(get_viewport_rect(), Color(.8,.08,.2,run.hit_flash*.6), false, 12)

func _paint_expedition(run, visible: Rect2):
	if run.stage == 0 and run.cave is Run.Ironjaw:
		for index in Run.Ironjaw.SHORTCUTS.size():
			if run.cave.open_shortcuts[index]: continue
			var pair = Run.Ironjaw.SHORTCUTS[index]
			var wall = Run.Ironjaw.world(Vector2(pair[0]).lerp(pair[1], .5))
			if visible.has_point(wall):
				Art.stamp(self, "scratch", world(wall), Vector2(102, 54) * zoom,
					Vector2(pair[0]).angle_to_point(pair[1]) + PI * .5, Color("ebc999"))
		var latch: Vector2 = run.cave.drain_latch()
		if visible.has_point(latch):
			Art.stamp(self, "skill_jaw_bite", world(latch), Vector2(112, 66) * zoom, PI * .5, Color("adab9c"))
		if run.body.sealed_x < INF:
			var gate = Run.Ironjaw.world(Run.Ironjaw.GATE)
			if visible.has_point(gate):
				var top = run.clip_to_cave(gate, gate - Vector2(0, 180))
				var bottom = run.clip_to_cave(gate, gate + Vector2(0, 180))
				var at = world((top + bottom) * .5)
				Art.stamp(self, "skill_jaw_bite", at, Vector2(92,top.distance_to(bottom)) * zoom, 0, Color("d5a28c"))
	if run.has_shop():
		var reachable: Vector2 = run.shop_in_reach()
		for shop in run.cave.shop_positions():
			if not visible.has_point(shop): continue
			var at = world(shop)
			var warm = Color("ffcc79")
			Art.stamp(self, "haze", at, Vector2(162, 128) * zoom, 0, Color(warm, .27 if shop == reachable else .15))
			Art.stamp(self, "shadow", at + Vector2(3, 13) * zoom, Vector2(113, 83) * zoom, .25, Color(0, 0, 0, .85))
			sprite(Merchant, shop, Vector2(112, 112), .28, Color("ffe3a8"))
	if run.has_stage_portal() and visible.has_point(run.stage_exit):
		var opened = 1.0 - clampf((run.portal_opens_at - run.elapsed) / Run.PORTAL_OPEN_DELAY, 0.0, 1.0)
		var extent = Vector2.ONE * lerpf(28.0, 170.0, ease(opened, .45))
		sprite(ExitPortal, run.stage_exit, extent, -run.elapsed * .70, Color(Color.WHITE, opened))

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
	var detail = "掉头回前哨，从岔口走矿脉" if blocked else "沿箭头返回前哨洞"
	var tint = Color("ffd294") if blocked else mint
	var bounds = Rect2(at + Vector2(52 * zoom, -26), Vector2(218, 55))
	var margin = Vector2.ONE * 12
	bounds.position = bounds.position.clamp(margin, get_viewport_rect().size - bounds.size - margin)
	GearArt.frame(canvas, bounds, Color(mint, .60), Color(.06, .09, .08, .94))
	var font = ThemeDB.fallback_font
	canvas.draw_string(font, bounds.position + Vector2(12, 22), "单向排矿道", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, GearArt.PAPER)
	canvas.draw_string(font, bounds.position + Vector2(12, 43), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)

func _paint_loot(run, visible_world: Rect2):
	var player_at: Vector2 = run.pos
	for drop in run.loot:
		var position: Vector2 = drop.pos
		if not visible_world.has_point(position): continue
		if drop.kind == "coin":
			var lamp_at: Vector2 = position if not drop.pull else position.lerp(player_at, .12)
			Art.stamp(self, "haze", world(lamp_at), Vector2.ONE * 55.0 * zoom, 0, Color("ffd477", .21))
			continue
		var at = world(position)
		var color: Color = LOOT_COLORS.get(drop.kind, LOOT_COLORS.xp)
		var age = clampf((run.elapsed - drop.born) / .22, 0.0, 1.0)
		var spread = lerpf(4.0, 20.0, ease(age, .4))
		if drop.pull:
			var toward = player_at - position
			spread *= clampf(toward.length() / 110.0, .2, 1.0)
			Art.stamp(self, "streak", at - toward.normalized() * 16.0 * zoom, Vector2(34, 6) * zoom, toward.angle(), Color(color, .65))
		var size = (18.0 if drop.value < 10 else 27.0) * zoom
		Art.stamp(self, "glint", at, Vector2.ONE * size, 0, color)
		for i in drop.shards - 1:
			var offset = Vector2.from_angle(position.x * .028 + position.y * .017 + i * 2.399963) * spread * zoom
			Art.stamp(self, "glint", at + offset, Vector2.ONE * size * .64, 0, Color(color, .84))
	for drop in run.gear_drops:
		if visible_world.has_point(drop.pos) and not (run.uses_gold() and threats.visible and _nearby_drop(run, drop.pos)):
			_paint_organ_drop(self, drop)

func _nearby_drop(run, at: Vector2) -> bool:
	return Vector2(run.pos).distance_squared_to(at) < 285.0 * 285.0 and run.line_clear(run.pos, at)

func _paint_coin(canvas: Node2D, drop: Dictionary, position: Vector2, player_at: Vector2, seconds: float):
	var at = world(position)
	var age = clampf((seconds - float(drop.born)) / .34, 0.0, 1.0)
	var weight = mini(int(drop.value), 3)
	var extent = 23.0 + float(weight) * 3.0
	var tint = Color("ffd477")
	var seed = float(drop.get("phase", position.x * .03 + position.y * .01))
	var height = sin(age * PI) * 35.0 + 5.0
	if drop.pull:
		var axis = position.direction_to(player_at)
		Art.stamp(canvas, "streak", at - axis * 17 * zoom, Vector2(38, 7) * zoom, axis.angle(), Color(tint, .82))
	var center = at - Vector2(0, height) * zoom
	for i in weight:
		var spread = Vector2((i - (weight - 1) * .5) * 11.0, absf(i - (weight - 1) * .5) * 5.0)
		var angle = seed + seconds * 4.2 + i * .64
		var size = Vector2(.71 + .29 * absf(cos(angle)), 1.0) * (extent if i == weight - 1 else extent * .85) * zoom
		var coin_center = center + spread * zoom
		canvas.draw_texture_rect(Coin, Rect2(coin_center - size * .5, size), false)
	var gleam = maxf(1.0 - age * 2.5, pow(maxf(0.0, sin(seconds * 2.7 + seed)), 18.0))
	if gleam > .065:
		Art.stamp(canvas, "glint", center + Vector2(-6, -7) * zoom, Vector2.ONE * 27.0 * zoom, 0, Color("fff0bc", gleam))

func _paint_organ_drop(canvas: Node2D, drop: Dictionary):
	var floor_at = world(drop.pos)
	var age: float = maxf(0.0, game.run.elapsed - drop.get("born", game.run.elapsed))
	var phase = game.run.elapsed * 2.9 + float(drop.pos.x) * .016
	var mystery: bool = drop.id == Run.MYSTERY_DROP
	var rim = Color("d9a6ff") if mystery else GearArt.tint(drop.id).lerp(GearArt.PAPER, .34)
	var burst = 1.0 - clampf(age / .42, 0.0, 1.0)
	var lift = (28.0 + sin(phase) * 5.0 + burst * 34.0) * zoom
	var at = floor_at - Vector2(0, lift)
	var reach = Vector2(game.run.pos).distance_to(drop.pos)
	var near = 1.0 - clampf((reach - Run.ORGAN_PICKUP_RADIUS) / 104.0, 0.0, 1.0)
	var blocked = not mystery and near > .72 and game.run.reserve.size() >= game.run.RESERVE_CAPACITY
	var pulse = .5 + .5 * sin(phase)
	Art.stamp(canvas, "shadow", floor_at, Vector2(66, 24) * zoom, 0, Color(0, 0, 0, .74))
	Art.stamp(canvas, "haze", floor_at, Vector2(96, 43) * zoom, 0, Color(rim, .38 + near * .34))
	Art.stamp(canvas, "glint", floor_at, Vector2(38, 12) * zoom, PI * .018, Color(rim, .28 + pulse * .22))
	Art.stamp(canvas, "haze", at, Vector2.ONE * (60.0 + pulse * 13.0) * zoom, 0, Color(rim, .31 + near * .16))
	if mystery:
		var extent = Vector2.ONE * (39.0 + pulse * 4.0) * zoom
		GearArt.frame(canvas, Rect2(at - extent * .5, extent), rim, Color("372346"), 2.25)
		canvas.draw_string(UI.font(), at + Vector2(-extent.x * .5, extent.y * .28), "?",
			HORIZONTAL_ALIGNMENT_CENTER, extent.x, maxi(12, roundi(29.0 * zoom)), Color("f8e5ff"))
	else:
		GearArt.emblem(canvas, GearArt.texture(game.db, drop.id), at, 51.0 * zoom)
	if int(drop.rank) > 1: GearArt.pips(canvas, at + Vector2(0, 25) * zoom, int(drop.rank), rim, 7.0 * zoom)
	for i in 5:
		var angle = phase * .27 + i * TAU / 5.0
		var ray = Vector2.from_angle(angle) * (31.0 + burst * 25.0)
		var spark = Vector2(ray.x, ray.y * .70) * zoom
		Art.stamp(canvas, "glint", at + spark, Vector2.ONE * (7.0 + burst * 8.0) * zoom, angle, Color(rim, .43 + burst * .47))
	if burst > .0:
		for i in 6:
			var direction = Vector2.from_angle(phase * .15 + i * TAU / 6.0) * Vector2(1, .46)
			var point = floor_at + direction * (15.0 + (1.0 - burst) * 38.0) * zoom
			Art.stamp(canvas, "glint", point, Vector2(15.0, 6.0) * zoom, direction.angle(), Color(rim, burst * .76))
	if blocked:
		GearArt.emblem(canvas, UI.icon_texture("lock"), at + Vector2(22,-22) * zoom, 20.0 * zoom)

func _paint_projectiles(run, visible_world: Rect2, canvas: Node2D, hostile: bool = false):
	var ordered = Art.begin_ordered(canvas)
	for trace in run.impact_trails:
		if trace.hostile != hostile: continue
		var fade = clampf((trace.expires - run.elapsed) / Run.IMPACT_TRAIL_TIME, 0.0, 1.0)
		_paint_projectile_path(canvas, trace.points, trace.visual, _projectile_color(trace.visual, trace.family), fade * .80,
			trace.get("head_stage", 0), trace.get("heavy", false), trace.get("visual_scale", 1.0))
	var visible_shots = []
	var shots: Array = run.enemy_shots if hostile else run.shots
	for shot in shots:
		if shot.get("dead", false): continue
		if hostile and shot.has("goal") and visible_world.grow(shot.radius).has_point(shot.goal):
			WarningArt.paint_landing(canvas, shot)
		if not visible_world.has_point(shot.pos): continue
		var points = Run.Trajectory.trail_points(shot)
		var color = _projectile_color(shot.visual, shot.get("family", "neutral"))
		_paint_projectile_path(canvas, points, shot.visual, color, 1.0, shot.get("head_stage", 0), shot.get("heavy", false),
			shot.get("visual_scale", 1.0))
		visible_shots.append(shot)
	Art.end_ordered(canvas, ordered)
	for shot in visible_shots:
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
		"enemy_rock": return Color("f2bd82")
	return Catalog.COLORS[family]

func _paint_projectile_path(canvas: Node2D, points: PackedVector2Array, visual: String, color: Color, fade: float, stage: int = 0,
		heavy: bool = false, visual_scale: float = 1.0):
	if points.size() < 2: return
	var width = 9.0
	match visual:
		"hostile": width = 7.0
		"arc", "prism_arc", "acid", "enemy_pool", "enemy_egg": width = 16.0
		"relay_arc": width = 24.0
		"thorn", "echo", "hunter", "spore", "prism_spore": width = 15.0
		"shell": width = 31.0
		"bone_drill", "prism_bolt": width = 36.0
		"core":
			width = 10.0 + stage * 3.8 + (14.0 if heavy else 0.0)
			color = Run.HEAD_GLOW[stage]
	width *= sqrt(visual_scale)
	var bright = color.lerp(Color.WHITE, .58)
	if points.size() == 2:
		var head = world(points[0])
		var tail = world(points[1])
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
		screen_points.append(world(points[i]))
		glow_colors.append(Color(color, fade * lerpf(.16, .62, alpha)))
		core_colors.append(Color(bright, fade * lerpf(.28, 1.0, alpha)))
	Art.stroke(canvas, "nerve", screen_points, width * .92 * zoom, Color.WHITE, glow_colors)
	Art.stroke(canvas, "nerve", screen_points, width * .58 * zoom, Color.WHITE, core_colors)

func _paint_friendly_projectile(shot: Dictionary, use_reference: bool, elapsed: float):
	var angle = Vector2(shot.velocity).angle()
	var color = _projectile_color(shot.visual, shot.family)
	var body_scale = float(shot.get("visual_scale", 1.0))
	var at = world(shot.pos)
	if shot.visual == "hunter":
		if shot.get("recipe", "") == "chain_hunter" and not game.run.combo_contacts.has(shot.volley):
			OrbitArt.paint_hunter_charge(self, at, Vector2.from_angle(angle), elapsed + float(shot.born), zoom * sqrt(body_scale))
		sprite(Brood.texture("enemy_grub"), shot.pos, Vector2(31, 37) * sqrt(body_scale), angle + PI * .5, Color("ffe3a2"))
		return
	if shot.visual == "relay_arc":
		Art.stamp(self, "skill_discharge", at, Vector2(58, 38) * zoom * sqrt(body_scale), angle, color)
		Art.stamp(self, "glint", at, Vector2.ONE * 34.0 * zoom * sqrt(body_scale), angle, Color(Lightning.CORE, .90))
		return
	if shot.get("heavy", false):
		Art.stamp(self, "skill_shell_round", at, Vector2(59, 32) * body_scale * zoom, angle)
		return
	if game.run.expedition:
		var ink: Array = PROJECTILE_SPRITES.get(shot.visual, [])
		if not ink.is_empty():
			var spin = elapsed * 8.0 if shot.visual in ["acid", "spore", "prism_spore"] else 0.0
			Art.stamp(self, ink[0], at, Vector2(ink[1]) * body_scale * zoom, angle + spin, ink[2])
			return
		if shot.visual in ["lance", "prism_needle", "thorn", "echo"]:
			var spike = shot.visual in ["thorn", "echo"]
			var tint = Color("fff0bd") if shot.visual == "prism_needle" else (Color("ffca81") if spike else Color.WHITE)
			var extent = Vector2(26, 12) if spike else Vector2(43, 18)
			sprite(Projectile.texture("rail"), shot.pos, extent * body_scale, angle, tint)
			return
		if shot.visual == "core" and int(shot.get("head_stage", 0)) >= 2:
			Art.stamp(self, "skill_shell_round", at, Vector2(37, 20) * body_scale * zoom, angle, Color("fff3d4"))
			return
	if shot.visual == "shell":
		sprite(Projectile.texture("cannon"), shot.pos, Vector2(50, 34), angle, Color("ffdfb5"))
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
		"acid", "spore", "prism_spore": Art.stamp(self, "skill_void_b", world(shot.pos), Vector2(30, 26) * zoom, angle, color)
		"core", "lance": sprite(Projectile.texture("gatling"), shot.pos, Vector2(34, 12) * body_scale, angle, color)
		_: sprite(Projectile.texture("rocket"), shot.pos, Vector2(31, 14), angle, color)

func _paint_hostile_projectile(canvas: Node2D, shot: Dictionary):
	var at = world(shot.pos)
	var color = _projectile_color(shot.visual, "neutral")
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

func _paint_damage_numbers(numbers: Array, visible_world: Rect2):
	var font = ThemeDB.fallback_font
	for number in numbers:
		if not visible_world.has_point(number.pos): continue
		var age = 1.0 - clampf(number.life / Run.DAMAGE_NUMBER_LIFETIME, 0.0, 1.0)
		var alpha = minf(1.0, number.life / .20)
		if game.run.cat_gunner_feedback:
			cat_feedback.paint_number(self, number, world(number.pos) + Vector2(0, -18.0 - age * 46.0), age, alpha)
			continue
		var at = world(number.pos) + Vector2(-54.0, -12.0 - age * 46.0)
		var color: Color = Color("ffda83") if number.critical else Catalog.COLORS.get(number.family, Color("b5c7a9")).lerp(Color.WHITE, .38)
		var size = 27 if number.critical else (15 if number.family == "dot" else 20)
		var amount = str(maxi(1, roundi(number.value)))
		draw_string_outline(font, at, amount, HORIZONTAL_ALIGNMENT_CENTER, 108, size, 4, Color(0.10, 0.08, 0.11, alpha))
		draw_string(font, at, amount, HORIZONTAL_ALIGNMENT_CENTER, 108, size, Color(color, alpha))

func _paint_player_auras(run, visible: Rect2):
	var player = run.body
	for i in player.parts.size():
		var part: Dictionary = player.parts[i]
		var head = i == 0
		var at: Vector2 = run.pos if head else part.position
		if not visible.has_point(at): continue
		var angle: float = run.facing.angle() if head else part.body_angle
		var scale_factor = zoom * (.8 if not head and player.character_id == "spider" else 1.0)
		var salve = clampf((part.get("salve_glow_until", 0.0) - run.elapsed) / Run.SALVE_GLOW_TIME, 0.0, 1.0)
		GearArt.paint_aura(self, world(at), angle, scale_factor, run.auras_for(part.id).size(), head, salve)

func draw_player(run):
	var player = run.body
	var tint = Color("ff9fbb") if run.hit_flash > 0 else Color.WHITE
	if run.invulnerable > 0 and run.dash_left <= 0: tint.a = .65 + sin(run.elapsed * 30) * .2
	if player == null:
		BodyArt.segment(self, world(run.pos), run.facing.angle(), zoom, 0.0, true)
		return
	for part in player.parts.slice(1):
		if int(part.fusion_level) <= 1: continue
		var pose: Dictionary = player.segment_pose(int(part.segment))
		BodyArt.Flagella.paint(self, player.flagella.poses(int(part.feedback_uid)), world(pose.point), Vector2(pose.direction).angle(), zoom, true)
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
		BodyArt.segment(self, world(run.pos), run.facing.angle(), zoom, leg_phase, true, false, false, mouth_activity, run.elapsed, [], player.flagella.poses(head_uid), tint)
	var turret: Texture2D = player.db.core_sprite(player.db.asset(player.hq_weapon))
	var angle: float = run.head_weapon_angle if run.metric.casts.has("core") else run.facing.angle()
	if not run.head_aim.is_zero_approx(): angle = run.head_aim.angle()
	sprite(turret, player.weapon_origin(0), Vector2.ONE * player.module_size(0), angle + PI * .5, tint)
	var organ_size = Vector2.ONE * (36.0 if player.character_id == "spider" else 46.0)
	for part in player.parts.slice(1):
		sprite(GearArt.texture(player.db, part.id), part.position, organ_size, part.body_angle)
	if run.body_takes_damage():
		for i in range(1, player.parts.size()):
			var part: Dictionary = player.parts[i]
			var offset = Vector2(0, 28)
			if player.character_id == "spider": offset = Vector2(run.pos).direction_to(part.position) * 20.0
			_paint_organ_health(world(part.position) + offset * zoom, part)

func _paint_organ_health(at: Vector2, part: Dictionary):
	var integrity = clampf(float(part.hp) / maxf(1.0, part.max_hp), 0.0, 1.0)
	var width = clampf(34.0 * zoom, 22.0, 34.0)
	var height = maxf(4.0, 6.0 * zoom)
	var bar = Rect2(at - Vector2(width * .5, height * .5), Vector2(width, height))
	draw_rect(bar.grow(1.3), Color("101419"))
	draw_rect(bar, Color("4a3837"))
	bar.size.x *= integrity
	draw_rect(bar, Color("72e8bf") if integrity > .53 else (Color("ffcb78") if integrity > .27 else Color("ff6969")))

func _paint_detached_organs(run, visible: Rect2):
	if not run.body_takes_damage(): return
	for group in run.body.detached_fragments:
		for i in range(group.parts.size() - 1, -1, -1):
			var pose: Dictionary = group.poses[i]
			if not visible.has_point(pose.point): continue
			var at = world(pose.point)
			var angle = Vector2(pose.direction).angle()
			var pigment = Color("77858c").lerp(Color("bde4c6"), float(pose.activation))
			if i == group.parts.size() - 1: BodyArt.tail(self, at, angle, zoom, false, pigment)
			BodyArt.segment(self, at, angle, zoom, 0.0, false, false, false, 0.0, -1, [], [], pigment)
			sprite(GearArt.texture(run.body.db, group.parts[i].id), pose.point, Vector2.ONE * 46.0, angle, pigment)
			_paint_organ_health(at + Vector2(0, 28) * zoom, group.parts[i])
			if i == 0:
				var label = "接回中" if group.state == "waking" else "可接回"
				var origin = at - Vector2(54, 33) * zoom
				draw_string_outline(UI.font(), origin, label, HORIZONTAL_ALIGNMENT_CENTER, 108.0 * zoom, 17, 3, Color("101419"))
				draw_string(UI.font(), origin, label, HORIZONTAL_ALIGNMENT_CENTER, 108.0 * zoom, 17, Color("a7e4cb"))

