extends Node2D
## 铜窟与试验场共用标本图集、骨骼和战斗时钟。
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Icons = preload("res://scripts/reboot/reboot_skill_icons.gd")
const PillarArt = preload("res://scripts/four_pillars/pillar_art.gd")
const SurvivalArt = preload("res://scripts/reboot/survival/survival_art.gd")
const Terrain = preload("res://scripts/reboot/reboot_terrain.gd")
const CaveTerrain = preload("res://scripts/cave_terrain.gd")
const CaveLight = preload("res://scripts/rogue/rogue_cave_light.gd")
const FLOOR_PIGMENT = preload("res://assets/charcoal_ink/ground.png")
const CombatArt = preload("res://scripts/combat_art.gd")
const BodyArt = preload("res://scripts/reboot/reboot_shell.gd")
const Legs = preload("res://scripts/centipede_legs.gd")
const SkillFX = preload("res://scripts/reboot/reboot_skill_fx.gd")
const Bloom = preload("res://scripts/reboot/reboot_bloom.gd")
const Pickups = preload("res://scripts/reboot/reboot_pickups.gd")
const SkillMotion = preload("res://scripts/reboot/reboot_skill_motion.gd")
const Flagella = preload("res://scripts/flagella.gd")
const Atmosphere = preload("res://scripts/open_mine/mine_atmosphere.gd")
const GroundDetail = preload("res://scripts/reboot/reboot_ground_detail.gd")
const RailArt = preload("res://scripts/open_mine/mine_rail_art.gd")
const MawArt = preload("res://scripts/reboot/reboot_maw_art.gd")

const FLOOR_SHADER = preload("res://shaders/reboot_ground.gdshader")
const SCREEN_SHADER = preload("res://shaders/mine_atmosphere.gdshader")
const Ironjaw = preload("res://scripts/reboot/reboot_ironjaw.gd")
const EnemyRig = preload("res://scripts/reboot/reboot_enemy_rig.gd")
const Defeats = preload("res://scripts/reboot/reboot_defeats.gd")
const Wakes = preload("res://scripts/reboot/reboot_wakes.gd")
const Ferns = preload("res://scripts/reboot/reboot_fern_beds.gd")
const Props = preload("res://scripts/reboot/reboot_props.gd")
const DiscoveryArt = preload("res://scripts/reboot/reboot_discovery_art.gd")
const DigArt = preload("res://scripts/reboot/reboot_dig_art.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Warnings = preload("res://scripts/reboot/reboot_warnings.gd")
const SITE_ART := {
	"vault": ["vault", 94.0],
	"crystal": ["crystal_5", 98.0],
	"station": ["shop", 139.0],
}

class CanvasBridge extends Node2D:
	var paint_cb: Callable
	func _draw():
		if paint_cb.is_valid():
			paint_cb.call(self)

var game
var run
var camera := Vector2.ZERO
var view_offset := Vector2.ZERO
var zoom := 1.0
var sight := 432.0
var shake_trauma := 0.0
var shake_phase := 0.0
var shake_offset := Vector2.ZERO
var shake_dir := Vector2.RIGHT
var presented_camera := Vector2.ZERO

var floor_layer: ColorRect
var floor_mat := ShaderMaterial.new()
var ground_detail: GroundDetail
var terrain_layer: Node2D
var world_root: Node2D
var skill_fx: SkillFX
var motion_fx: SkillMotion
var bloom: Bloom
var bloom_mode := 1
var pickups := Pickups.new()
var ferns := Ferns.new()
var wakes := Wakes.new()
var warnings := Warnings.new()
var scenery := Props.new()
var chambers: DiscoveryArt
var scenery_canvas: CanvasBridge
var entity_canvas: CanvasBridge
var automatic_canvas: CanvasBridge
var combat_focus := 0.0
var weapon_canvas: CanvasBridge
var body_canvas: CanvasBridge
var hunt_floor: CanvasBridge
var hunt_light: CanvasBridge
var cave_light: Node2D
var combat_labels: CanvasBridge
var threat_overlay: CanvasBridge
var screen_layer: ColorRect
var screen_mat := ShaderMaterial.new()

var rail_mesh: ArrayMesh
var strata_tex: ImageTexture
var explored_image: Image
var explored_tex: ImageTexture
var explored_origin := Vector2i.ZERO
var explored_dirty := false
var last_survey_cell := Vector2i(999999, 999999)
var survey_upload_cd := 0.0
var danger_smooth := 0.0
var mouth_activity := 0.0
var jaw_heading := 0.0
var aiming_pose := false
var legs := Legs.new()
var head_flagella := Flagella.new()

var head_tex: Texture2D = BodyArt.Charcoal.cutout("centipede_parts", 0)
var enemy_layer: Node2D
var enemy_rigs := {}
var defeats := Defeats.new()
var ironjaw: Ironjaw
var enemy_frame := 0
var ui_font: Font
var hit_at := -10.0
var hit_strength := 0.0
var hit_dir := Vector2.RIGHT
var evade_at := -10.0

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ui_font = preload("res://scripts/game_ui.gd").font()
	for key in ["shadow", "connector", "haze", "streak", "shard"]:
		CombatArt.texture(key)
	_setup_layers()
	get_viewport().size_changed.connect(_fit_screen)
	_fit_screen()

func _setup_layers():
	if DisplayServer.get_name() != "headless":
		floor_mat.shader = FLOOR_SHADER
		floor_mat.set_shader_parameter("ground_texture", FLOOR_PIGMENT)
		floor_mat.set_shader_parameter("shale", preload("res://assets/reboot/folio/floor.png"))
		floor_layer = ColorRect.new()
		floor_layer.name = "MineFloor"
		floor_layer.z_index = -8
		floor_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		floor_layer.material = floor_mat
		add_child(floor_layer)

		ground_detail = GroundDetail.new()
		ground_detail.z_index = -7
		add_child(ground_detail)
		add_child(ground_detail.pools)

	terrain_layer = CaveTerrain.new()
	terrain_layer.name = "MineTerrainLayer"
	terrain_layer.setup(null)
	terrain_layer.z_index = -6
	if DisplayServer.get_name() != "headless":
		terrain_layer.detail_strokes["rim"].material.set_shader_parameter("ink_color", Color(0.93, 0.89, 0.80, 0.72))
		terrain_layer.detail_strokes["edges"].material.set_shader_parameter("ink_color", Color(0.08, 0.075, 0.07, 0.96))
		terrain_layer.detail_strokes["hatches"].material.set_shader_parameter("ink_color", Color(0.05, 0.05, 0.045, 0.34))
	add_child(terrain_layer)

	world_root = Node2D.new()
	world_root.name = "WorldRoot"
	world_root.z_index = 0
	add_child(world_root)

	# 草、碎叶、轨道与摆件放在岩壁下，岩壁按实际轮廓遮住越界的叶尖。
	# 洞室图、可拾取物和活虫始终在这些地表细节之上。
	ferns.z_index = -7
	world_root.add_child(ferns)
	scenery_canvas = CanvasBridge.new()
	scenery_canvas.name = "LivingMine"
	scenery_canvas.z_index = -7
	scenery_canvas.material = Folio.ink(Folio.Ink.GROUND)
	scenery_canvas.paint_cb = _draw_scenery
	world_root.add_child(scenery_canvas)
	chambers = DiscoveryArt.new()
	chambers.font = ui_font
	world_root.add_child(chambers)

	skill_fx = SkillFX.new()
	skill_fx.name = "AcidSurface"
	world_root.add_child(skill_fx)
	motion_fx = SkillMotion.new()
	world_root.add_child(motion_fx.fissures)

	entity_canvas = CanvasBridge.new()
	entity_canvas.material = Folio.ink(Folio.Ink.RELIC)
	entity_canvas.paint_cb = Callable(self, "draw_entities")
	world_root.add_child(entity_canvas)
	# 工坊素材已有描边和排线，地面墨迹不再经过甲壳的二次刻线。
	hunt_floor = CanvasBridge.new()
	hunt_floor.name = "HuntFloor"
	hunt_floor.paint_cb = _draw_hunt_floor
	hunt_floor.hide()
	world_root.add_child(hunt_floor)
	warnings.mount(world_root)
	# 让长火舌从敌人的脚下扫过，细火星和受击动作在其上方。
	world_root.add_child(motion_fx.fire)
	world_root.add_child(defeats)
	# 光晕铺到地面与烟火上。黑色外轮廓盖住反光，保持虫腿和投射物的线条。
	if DisplayServer.get_name() != "headless":
		bloom = Bloom.new()
		world_root.add_child(bloom)
		bloom.setup(motion_fx.fire, skill_fx)
		# 方块压住碎片和地面反光，存活的虫子和预警仍在它上方。
		pickups.mount(world_root, bloom.source)
	# 自动技能在活虫下方，碎甲和主动招式的投射物在上方。试招保留原来的展示层级。
	automatic_canvas = CanvasBridge.new()
	automatic_canvas.name = "AutomaticAttacks"
	automatic_canvas.material = Folio.ink(Folio.Ink.SKILL)
	automatic_canvas.paint_cb = _draw_automatic
	world_root.add_child(automatic_canvas)
	enemy_layer = Node2D.new()
	enemy_layer.name = "EnemySprites"
	world_root.add_child(enemy_layer)
	weapon_canvas = CanvasBridge.new()
	weapon_canvas.material = Folio.ink(Folio.Ink.SKILL)
	weapon_canvas.paint_cb = Callable(self, "draw_attacks")
	world_root.add_child(weapon_canvas)
	world_root.add_child(motion_fx.motes)
	body_canvas = CanvasBridge.new()
	body_canvas.material = Folio.ink(Folio.Ink.RELIC)
	body_canvas.paint_cb = Callable(self, "draw_body")
	world_root.add_child(body_canvas)
	hunt_light = CanvasBridge.new()
	hunt_light.name = "HuntLight"
	hunt_light.paint_cb = _draw_hunt_light
	var add_light := CanvasItemMaterial.new()
	add_light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	hunt_light.material = add_light
	hunt_light.z_index = 3
	hunt_light.hide()
	world_root.add_child(hunt_light)

	if DisplayServer.get_name() != "headless":
		cave_light = CaveLight.new()
		cave_light.name = "CaveLight"
		cave_light.z_index = 2
		add_child(cave_light)

	# 敌方血条与飘字走和虫体相同的雾层，预警与自身反馈保留在雾上。
	combat_labels = CanvasBridge.new()
	combat_labels.name = "CombatLabels"
	combat_labels.z_index = 1
	combat_labels.paint_cb = _draw_combat_labels
	add_child(combat_labels)
	threat_overlay = CanvasBridge.new()
	threat_overlay.name = "ThreatOverlay"
	threat_overlay.z_index = 3
	threat_overlay.paint_cb = Callable(self, "draw_threats_above_fog")
	add_child(threat_overlay)

	if DisplayServer.get_name() != "headless":
		screen_mat.shader = SCREEN_SHADER
		screen_mat.set_shader_parameter("rich_atmosphere", true)
		screen_layer = ColorRect.new()
		screen_layer.name = "AtmosphereOverlay"
		screen_layer.z_index = 4
		screen_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen_layer.material = screen_mat
		add_child(screen_layer)

func _fit_screen():
	var vp := get_viewport_rect().size
	if floor_layer != null:
		floor_layer.size = vp
		floor_mat.set_shader_parameter("viewport_size", vp)
	if screen_layer != null:
		screen_layer.size = vp

func world(at: Vector2) -> Vector2:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1440, 900)
	return vp * 0.5 + (at - presented_camera) * zoom

func screen_to_world(at: Vector2) -> Vector2:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1440, 900)
	return presented_camera + (at - vp * 0.5) / maxf(0.01, zoom)

func reset_pose():
	defeats.clear()
	ferns.rewind()
	wakes.reset()
	camera = run.centipede.head
	presented_camera = camera
	shake_trauma = 0.0
	shake_phase = 0.0
	shake_offset = Vector2.ZERO
	shake_dir = Vector2.RIGHT
	hit_at = -10.0
	hit_dir = Vector2.RIGHT
	evade_at = -10.0
	danger_smooth = 0.0
	mouth_activity = 0.0
	jaw_heading = run.centipede.facing.angle()
	aiming_pose = false
	last_survey_cell = Vector2i(999999, 999999)
	survey_upload_cd = 0.0
	legs.reset()
	head_flagella = Flagella.new()
	head_flagella.step(0, run.centipede.head, jaw_heading, 2, true, 0.0, 0.0, 0.0)

func bind_run(new_run, offset := Vector2.ZERO):
	sight = 432.0
	combat_focus = 0.0
	view_offset = offset
	if run != null and run.visual_event.is_connected(_on_visual_event):
		run.visual_event.disconnect(_on_visual_event)
	_clear_enemy_rigs()
	run = new_run
	if body_canvas != null:
		var fitting: bool = run != null and "ink" in run
		# 甲节、链节和飞出的刃尖可以抬过墙沿。环境及敌群仍在迷雾内。
		body_canvas.material = run.ink.pigment if fitting else Folio.ink(Folio.Ink.RELIC)
		body_canvas.texture_filter = run.ink.PART_FILTER if fitting else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		body_canvas.z_index = 3 if fitting else 0
		hunt_floor.visible = fitting
		hunt_light.visible = fitting and bloom_mode>0
	if run == null:
		if bloom != null:
			bloom.clear()
		if chambers != null:
			chambers.sync(null, Rect2())
		visible = false
		return
	visible = true
	run.visual_event.connect(_on_visual_event)
	reset_pose()

	var land: Terrain = run.cave
	scenery.reset(land)
	ferns.reset(land)
	if land != null and land.has_method("register_wet_pool"):
		for bed in ferns.beds:
			if bed.damp:
				land.register_wet_pool(bed.center, 152.0 * float(bed.ground_scale))
	terrain_layer.cave = land
	terrain_layer.reset()

	if DisplayServer.get_name() != "headless":
		# 预热出生点周边全屏+外环全部矿洞区块，彻底消除移动时冷编译区块卡顿与闪屏！
		var warm_span := float(Terrain.CHUNK * Terrain.CELL)
		for cy in range(-3, 4):
			for cx in range(-3, 4):
				var cid := Vector2i(cx, cy)
				var crect := Rect2(Vector2(cid) * warm_span, Vector2.ONE * warm_span)
				if crect.intersects(land.bounds):
					terrain_layer.prepare_chunk(cid)
		var pal: Array = Atmosphere.PALETTES[0]
		terrain_layer.set_mine_contact_shadow(true)
		terrain_layer.shadow_strokes.material.set_shader_parameter("half_width", 10.5)
		terrain_layer.set_mineral_sheen(false)
		var light_col := Vector3(0.91, 0.84, 0.72)
		for mlayer in [terrain_layer.minerals, terrain_layer.unified_pass]:
			mlayer.material.set_shader_parameter("mine_mineral_sheen", true)
			mlayer.material.set_shader_parameter("mine_mineral_light", light_col)
			mlayer.material.set_shader_parameter("mine_mineral_chroma", 0.48)

		strata_tex = ImageTexture.create_from_image(_build_strata_image(land))
		var b: Rect2 = land.bounds
		for rlayer in [terrain_layer.caps, terrain_layer.unified_pass]:
			rlayer.material.set_shader_parameter("mine_strata", true)
			rlayer.material.set_shader_parameter("mine_crystal", false)
			rlayer.material.set_shader_parameter("mine_depth_palette", 3)
			rlayer.material.set_shader_parameter("mine_hardness", strata_tex)
			rlayer.material.set_shader_parameter("mine_bounds", Vector4(b.position.x, b.position.y, b.size.x, b.size.y))
			rlayer.material.set_shader_parameter("mine_discrete_strata", false)
			rlayer.material.set_shader_parameter("mine_grid_origin", (b.position / Terrain.CELL).floor())
			rlayer.material.set_shader_parameter("mine_cell_size", Terrain.CELL)
			rlayer.material.set_shader_parameter("mine_ecology", 0)

		if ground_detail != null:
			ground_detail.reset(land, land.spec, 0)

		rail_mesh = RailArt.build(land.rail_points)

		explored_origin = Vector2i((b.position / Terrain.SURVEY).floor())
		var tiles := Vector2i((b.end / Terrain.SURVEY).ceil()) - explored_origin
		explored_image = Image.create_empty(maxi(2, tiles.x), maxi(2, tiles.y), false, Image.FORMAT_R8)
		explored_tex = ImageTexture.create_from_image(explored_image)
		explored_dirty = false
		_paint_survey_around(run.centipede.head)

		if cave_light != null:
			cave_light.reset()
			cave_light.show()
			cave_light.set_organ_reach(155.0)
			var fog: ShaderMaterial = cave_light.fog
			fog.set_shader_parameter("mine_atmosphere", true)
			fog.set_shader_parameter("mine_rich_fog", true)
			fog.set_shader_parameter("mine_soft_occlusion", true)
			fog.set_shader_parameter("mine_bedrock", preload("res://assets/reboot/folio/ink_bedrock.png"))
			fog.set_shader_parameter("mine_fog_deep", Vector3(0.026, 0.021, 0.018))
			fog.set_shader_parameter("mine_fog_mist", Vector3(0.078, 0.058, 0.043))
			fog.set_shader_parameter("mine_head_tint", Vector3(1.0, 0.86, 0.64))
			# 必须留出余量小于 SHADOW_RANGE(480)，彻底消除阴影环 6px 步进跳变！
			fog.set_shader_parameter("mine_sight_radius", 432.0)
			fog.set_shader_parameter("mine_survey", explored_tex)
			var survey_at := Vector2(explored_origin) * Terrain.SURVEY
			var survey_sz := Vector2(tiles) * Terrain.SURVEY
			fog.set_shader_parameter("mine_survey_bounds", Vector4(survey_at.x, survey_at.y, survey_sz.x, survey_sz.y))
			fog.set_shader_parameter("mine_low_stamina", 0.0)
			fog.set_shader_parameter("mine_lamp_count", 0)

	sync(0.0)

func _paint_survey_around(pos: Vector2):
	if explored_image == null:
		return
	var center := Vector2i((pos / Terrain.SURVEY).floor()) - explored_origin
	if center == last_survey_cell:
		return
	last_survey_cell = center
	var sz := explored_image.get_size()
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			var d2 := dx * dx + dy * dy
			if d2 > 18:
				continue
			var p := center + Vector2i(dx, dy)
			if p.x >= 0 and p.y >= 0 and p.x < sz.x and p.y < sz.y:
				var val := 0.54 if d2 <= 5 else (0.34 if d2 <= 11 else 0.18)
				if explored_image.get_pixelv(p).r < val:
					explored_image.set_pixelv(p, Color(val, 0.0, 0.0))
					explored_dirty = true

func _on_visual_event(kind: String, payload: Dictionary):
	if run == null:
		return
	if kind in ["shake", "hurt", "evade"]:
		scenery.disturb(run.elapsed, run.centipede.head, 1.6 * float(payload.get("strength", 0.8)))
	if kind == "hurt":
		hit_at = run.elapsed
		hit_strength = float(payload.get("strength", 0.45))
		# 受力向量指向击退方向。红边留在来袭的一侧，后续破壁震屏只影响相机。
		shake_dir = Vector2(payload.get("direction", Vector2.RIGHT)).limit_length()
		hit_dir = -shake_dir
		shake_trauma = minf(1.0, shake_trauma + hit_strength * 0.55)
	elif kind == "shake":
		var st := float(payload.get("strength", 0.30))
		shake_dir = Vector2(payload.get("direction", Vector2.RIGHT)).limit_length()
		shake_trauma = minf(1.0, shake_trauma + st * 0.50)
	elif kind == "evade":
		evade_at = run.elapsed

func _clear_enemy_rigs():
	defeats.clear()
	if ironjaw != null:
		ironjaw.free()
		ironjaw = null
	for puppet: EnemyRig in enemy_rigs.values():
		puppet.free()
	enemy_rigs.clear()

func _sync_enemy_rigs(view: Rect2):
	enemy_frame += 1
	var margin := view.grow(115.0)
	var dense: bool = run.enemy_mgr.enemies.size() >= 64
	var boss: Dictionary = run.enemy_mgr.boss
	if ironjaw != null and (not is_same(ironjaw.actor, boss) or boss.is_empty() or boss.hp <= 0.0):
		ironjaw.free()
		ironjaw = null
	if not boss.is_empty() and boss.hp > 0.0:
		if ironjaw == null:
			ironjaw = Ironjaw.new(boss)
			enemy_layer.add_child(ironjaw)
		ironjaw.visible = view.grow(180.0).has_point(boss.pos)
		if ironjaw.visible:
			ironjaw.sync(run.elapsed, run.centipede.head)
	for e: Dictionary in run.enemy_mgr.enemies:
		if e.has("shrine") or e.has("prey") or e.kind == "boss_ironjaw" or e.hp <= 0.0 or not margin.has_point(e.pos):
			continue
		var puppet: EnemyRig = enemy_rigs.get(e.uid)
		# 试招场重放会从 1 重新编号，不能沿用上一个阵型的关节和落脚点。
		if puppet == null or not is_same(puppet.actor, e):
			if puppet != null:
				puppet.free()
			puppet = EnemyRig.new(e)
			if puppet.gait != null and "survival" in run and run.survival != null and run.survival.arcade:
				# 同一只虫先画胫爪，再画髋节。把相同贴图排到一起，仍逐足解算关节。
				var index:=0
				for leg in puppet.gait.legs:
					puppet.move_child(leg.claw,index)
					index+=1
			enemy_layer.add_child(puppet)
			enemy_rigs[e.uid] = puppet
		puppet.seen = enemy_frame
		puppet.sync(run.elapsed, run.centipede.head, dense)
	for uid in enemy_rigs.keys():
		var puppet: EnemyRig = enemy_rigs[uid]
		if puppet.seen != enemy_frame:
			enemy_rigs.erase(uid)
			# 离开视野、试招重置都不能触发碎甲。
			if puppet.actor.hp <= 0.0 and margin.has_point(puppet.position) and puppet.last_time <= run.elapsed:
				defeats.take(puppet, run.centipede.head, run.elapsed)
			else:
				puppet.free()
	defeats.sync(run.elapsed)

func set_bloom_mode(level: int):
	bloom_mode = clampi(level, 0, Bloom.NAMES.size() - 1)
	# 试验场按下 P 后没有模拟帧，切换仍立即生效且不移动镜头。
	if bloom != null and run != null:
		var span := get_viewport_rect().size / zoom
		bloom.sync(run, Rect2(presented_camera - span * 0.5, span), bloom_mode)

func sync(dt: float, shot_zoom := 0.0):
	if run == null:
		return
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(1440, 900)
	if floor_layer != null and floor_layer.size != vp:
		_fit_screen()
	var target_cam: Vector2 = run.centipede.head - view_offset
	if "kit" in run:
		# 按节数留出抡锤空间。急转弯时不反复缩放，断尾后保持原视野方便找回。
		var length: int = run.centipede.segment_count()+run.chain.loose.size()
		var weight := lerpf(0.30,0.47,smoothstep(4,10,length))
		target_cam += (run.centipede.tail_pos-run.centipede.head)*weight
		var desired := clampf(vp.y*0.91/(length*run.centipede.body_spacing+464.0),0.72,1.0)
		if dt<=0.0: zoom=desired
		elif not run.paused: zoom=lerpf(zoom,desired,1.0-exp(-3.0*dt))
	else:
		zoom = 1.0
	# 录像镜头只改取景。首猎尚无身体节时也可近拍，默认跟随逻辑不变。
	if shot_zoom > 0.0: zoom = shot_zoom
	if dt <= 0.0:
		camera = target_cam
		shake_offset = Vector2.ZERO
	elif not run.paused:
		camera = camera.lerp(target_cam, 1.0 - exp(-8.5 * dt))
		shake_phase += dt
		shake_trauma = move_toward(shake_trauma, 0.0, dt * 2.6)
		var mag := shake_trauma * shake_trauma * 6.0
		if mag > 0.08:
			var wobble := Vector2(sin(shake_phase * 101.0), sin(shake_phase * 127.0 + 1.2)) * 0.68 + shake_dir * 0.32
			shake_offset = wobble.limit_length() * mag
		else:
			shake_offset = Vector2.ZERO
	presented_camera = camera + shake_offset
	var origin: Vector2 = vp * 0.5 - presented_camera * zoom
	world_root.position = origin
	world_root.scale = Vector2.ONE * zoom
	var view := Rect2(presented_camera - vp / (2.0 * zoom), vp / zoom)
	chambers.sync(null if "kit" in run and run.hunting_starter() else run, view)
	ferns.sync(run, view)
	skill_fx.sync(run, view)
	_focus_attacks(dt)
	warnings.sync(run, view)
	wakes.sync(run, skill_fx, ferns.present, view, chambers.active)
	motion_fx.sync(run, view, skill_fx)
	if bloom != null:
		pickups.sync(run.gems, view, run.discoveries.hollows.drops, run.elapsed, combat_focus if run.hunt != null else -1.0)
		bloom.sync(run, view, bloom_mode)
	_sync_enemy_rigs(view)

	# 更新真实世界锚定 IK 步足、动态头部触须与平滑双颚张合
	if dt > 0.0 and not run.paused:
		legs.step(run.centipede, dt)
		_turn_head(dt)
		head_flagella.step(0, run.centipede.head, jaw_heading, 2, true, dt, run.centipede.motion.elapsed, run.centipede.velocity.length())
		var surging: bool = run.elapsed - run.actives.last_cast < 0.18
		var mouth_target := 1.0 if (run.centipede.is_dashing() or run.cave.mining_active or surging) else (0.35 if run.centipede.velocity.length_squared() > 900.0 else 0.0)
		mouth_activity = move_toward(mouth_activity, mouth_target, dt * 10.0)

	terrain_layer.sync_view(presented_camera, vp, zoom, origin, true)

	if DisplayServer.get_name() != "headless":
		var min_mat: ShaderMaterial = terrain_layer.unified_pass.material if terrain_layer.unified_pass.visible else terrain_layer.minerals.material
		if min_mat != null:
			min_mat.set_shader_parameter("mineral_seconds", fposmod(run.elapsed, 1.0 / 0.39))
		if floor_layer != null:
			floor_mat.set_shader_parameter("camera_world", presented_camera)
			floor_mat.set_shader_parameter("camera_zoom", zoom)
		if ground_detail != null and game != null:
			var view_world := Rect2(presented_camera - vp / (2.0 * zoom), vp / zoom)
			ground_detail.update(self, view_world, true)
		_paint_survey_around(run.centipede.head)
		survey_upload_cd = maxf(0.0, survey_upload_cd - dt)
		if explored_dirty and explored_tex != null and survey_upload_cd <= 0.0:
			explored_tex.update(explored_image)
			explored_dirty = false
			survey_upload_cd = 0.28
		if cave_light != null and cave_light.visible:
			if run.hunt != null and not run.paused:
				var fighting: bool = run.hunt.near_guard() or run.hunt.engaged
				sight = move_toward(sight, 552.0 if fighting else 432.0, dt * 485.0)
				cave_light.fog.set_shader_parameter("mine_sight_radius", sight)
			var point: Vector2 = run.cave.mining_surface
			var strike := 0.0
			if not run.cave.chips.is_empty() and point.is_finite():
				strike = 1.0 - smoothstep(0.0, 0.19, run.cave.chip_clock - run.cave.chips.back().born)
			cave_light.fog.set_shader_parameter("mine_strike", Vector3(point.x, point.y, strike) if strike > 0.0 else Vector3.ZERO)
			var light_parts: Array = [{"position": run.centipede.head, "hp": run.centipede.hp}]
			for sp: Vector2 in run.centipede.segment_positions:
				light_parts.append({"position": sp, "hp": 1.0, "mine_light_bonus": -20.0})
			if "ink" in run:
				run.ink.light_sources(run,light_parts)
			chambers.hollows.light_sources(light_parts)
			_append_landmark_lights(light_parts, view)
			# 不传瞬变弹幕给 SubViewport，彻底消除 thread_model=2 下的雾效延迟闪屏！
			cave_light.sync(terrain_layer, run.centipede.head, world(run.centipede.head), run.centipede.facing, zoom, run.elapsed, Vector2.INF, light_parts, [])
		if screen_layer != null:
			var low_hp := 1.0 - smoothstep(0.14, 0.35, run.centipede.hp / maxf(1.0, run.centipede.max_hp))
			var hit_v := minf(1.0,0.45 + hit_strength * 0.73) * (1.0 - smoothstep(0.055, 0.45, run.elapsed - hit_at))
			var evade_v := 1.0 - smoothstep(0.0, 0.22, run.elapsed - evade_at)
			var danger_target := 1.0 if not warnings.zones.is_empty() else 0.0
			if not run.paused:
				danger_smooth = move_toward(danger_smooth, danger_target, maxf(dt, 0.016) * 4.5)
			screen_mat.set_shader_parameter("elapsed", run.elapsed)
			screen_mat.set_shader_parameter("low_stamina", 0.0)
			screen_mat.set_shader_parameter("low_health", low_hp)
			screen_mat.set_shader_parameter("danger", danger_smooth)
			screen_mat.set_shader_parameter("hit", hit_v)
			screen_mat.set_shader_parameter("hit_direction", hit_dir)
			screen_mat.set_shader_parameter("counter", evade_v)

	scenery_canvas.queue_redraw()
	entity_canvas.queue_redraw()
	automatic_canvas.queue_redraw()
	weapon_canvas.queue_redraw()
	body_canvas.queue_redraw()
	if "ink" in run:
		hunt_floor.queue_redraw()
		hunt_light.visible = bloom_mode>0
		if hunt_light.visible: hunt_light.queue_redraw()
	combat_labels.queue_redraw()
	threat_overlay.queue_redraw()

# 头与触须跟着准星转，冲刺、足部和身体路径仍然只认行进方向。
func _turn_head(dt: float):
	var forward: float = run.centipede.facing.angle()
	if run.elapsed - run.actives.last_cast < 0.19:
		jaw_heading = run.actives.last_axis.angle()
		aiming_pose = true
	elif aiming_pose:
		jaw_heading = rotate_toward(jaw_heading, forward, dt * 16.0)
		aiming_pose = absf(angle_difference(jaw_heading, forward)) > 0.001
	else:
		jaw_heading = forward

func _focus_attacks(dt: float):
	if run.hunt == null:
		combat_focus = 0.0
	elif not run.paused:
		var busy := skill_fx.crowding * 0.87
		var firing: bool = run.elapsed - run.actives.last_cast <= 0.52
		if firing or run.elapsed - run.feedback.hurt_at < 0.24:
			busy = maxf(busy,0.59 + 0.41 * busy)
		combat_focus = move_toward(combat_focus,busy,dt * (6.4 if busy > combat_focus else 2.8))
	automatic_canvas.self_modulate.a = 1.0 - 0.18 * combat_focus
	motion_fx.motes.self_modulate.a = 1.0 - 0.22 * combat_focus
	scenery_canvas.self_modulate.a = 1.0 - 0.24 * combat_focus
	if run.hunt != null and skill_fx.visible:
		skill_fx.self_modulate.a = maxf(0.80, skill_fx.self_modulate.a * (1.0 - 0.16 * combat_focus))

func _draw_automatic(c: CanvasItem):
	if run != null and run.hunt != null:
		skill_fx.draw_weapons(c,run,run.elapsed)

func _draw_scenery(c: CanvasItem):
	if run == null:
		return
	if rail_mesh != null:
		c.draw_mesh(rail_mesh, RailArt.ATLAS, Transform2D(0.0, Vector2(2.5, 7.0)), Color(0.0, 0.0, 0.0, 0.32))
		c.draw_mesh(rail_mesh, RailArt.ATLAS)
	var half_span := get_viewport_rect().size / (2.0 * zoom)
	scenery.draw(c, run, Rect2(presented_camera - half_span, half_span * 2.0))
	ferns.draw_bits(c)

func draw_entities(c: CanvasItem):
	if run == null:
		return
	var t := float(run.elapsed)

	var screen := get_viewport_rect().size / (2.0 * zoom)
	var ground_view := Rect2(presented_camera - screen, screen * 2.0).grow(148.0)
	_draw_landmarks(c, t, ground_view)

	skill_fx.draw_pools(c, combat_focus)

	# 漏瓶酸蚤、酸囊和吐弹产生的腐敌酸雾共用落地、沸腾、收液三个阶段。
	for sp in run.enemy_mgr.acid_spills:
		if not ground_view.has_point(sp.pos):
			continue
		var clarity := 1.0 - combat_focus * 0.58
		Cels.pool(c, sp.pos, sp.radius, sp.life, sp.max_life, Cels.SPILL, Color(0.84, 1.0, 0.94, 0.44 * clarity if run.hunt != null else 0.82))
	# 钟罩育卵体吸晶流光
	if "ink" in run:
		run.ink.enemy_cords(c,run,ground_view)
	for st in run.enemy_mgr.siphon_streams:
		if "ink" in run: break
		var a: Vector2 = st.from
		var b: Vector2 = st.to
		Cels.loop(c, Cels.THREAD, t, (a + b) * 0.5, Vector2(a.distance_to(b), 13), a.angle_to_point(b), Color("#7affb4", 0.82), 16.0)

	for d in run.weapons.decoys:
		var ratio := float(d.life) / maxf(0.1, float(d.max_life))
		Cels.frame(c, Cels.SHARDS, 2 + int(t * 8.0) % 3, d.pos, Vector2.ONE * float(d.radius) * 1.52, float(d.angle), Color(0.66, 0.91, 1.0, 0.69 * ratio))
		BodyArt.segment(c, d.pos, float(d.angle), 0.72, t * 4.0, [], Color(0.75, 0.96, 1.0, 0.82 * ratio))

	for ch in run.chests:
		if ch.opened or not ground_view.has_point(ch.pos):
			continue
		var p: Vector2 = ch.pos
		_contact_shadow(c, p + Vector2(0, 14), Vector2(68, 30), 0.45)
		Parts.fit(c, "coffer", p, 63.0, t + 0.1 * p.x)
		Cels.loop(c, Cels.SPARKS, t + Cels.phase(p), p - Vector2(0, 29), Vector2.ONE * 33, 0.0, Color(1, 1, 1, 0.76))

	for tether in run.enemy_mgr.tethers:
		if "ink" in run: break
		var a: Vector2 = tether.from
		var b: Vector2 = tether.to
		var mid := (a + b) * 0.5
		var ang := a.angle_to_point(b)
		var dist := a.distance_to(b)
		Cels.loop(c, Cels.THREAD, t, mid, Vector2(dist, 18.0), ang, Color("#d68dff", 0.91), 12.0)
		Cels.loop(c, Cels.THREAD, t + 0.35, mid, Vector2(dist, 7.0), ang + PI, Color("#ffe696", 0.86), 14.0)

	_draw_specimen_pins(c, t)
	_draw_bursts(c)
	skill_fx.draw_currents(c, run.weapons.elements.fields, t)
	wakes.draw(c)
	_draw_enemy_shadows(c, t)

func _draw_hunt_floor(c: CanvasItem):
	if run == null or not "ink" in run: return
	var span := get_viewport_rect().size/zoom
	run.ink.floor_pass(c,run,Rect2(presented_camera-span*0.5,span).grow(148.0))

func _draw_hunt_light(c: CanvasItem):
	if run == null or not "ink" in run or not bloom_mode: return
	run.ink.radiance(c,run,Bloom.GAINS[bloom_mode])

func _quarry_view() -> Rect2:
	var extent := get_viewport_rect().size * 0.5 / zoom
	return Rect2(presented_camera-extent,extent*2.0).grow(170.0)

func draw_attacks(c: CanvasItem):
	if run != null:
		if run.hunt != null:
			if run.survival != null and not run.survival.hunt_mode:
				SurvivalArt.effects(c,run.survival.links)
			PillarArt.impacts(c, run)
			PillarArt.actors(c, run)
		_draw_enemy_status(c, run.elapsed)
		if run.hunt == null:
			skill_fx.draw_weapons(c, run, run.elapsed)
		if "ink" in run:
			run.ink.enemies(c,run,_quarry_view())
		else:
			MawArt.draw_active(c, run, skill_fx, run.elapsed)
		for bug in run.weapons.reactions.larvae:
			var angle := Vector2(bug.vel).angle() + 0.09 * sin(run.elapsed * 19.0 + float(bug.life))
			Parts.fit(c, "larva", bug.pos, 29.0, run.elapsed, angle, Color.WHITE.lerp(bug.color, 0.29))
		defeats.draw_breaks(c)

func draw_body(c: CanvasItem):
	if run == null:
		return
	DigArt.face(c, run.cave)
	_draw_centipede(c, run.elapsed, 1.0 - smoothstep(0.0, 0.22, run.elapsed - run.actives.last_cast))

	for chip in run.cave.chips:
		var age: float = run.cave.chip_clock - float(chip.born)
		if chip.has("lift"):
			DigArt.flake(c, chip, age, 1.0 - smoothstep(0.16, Terrain.CHIP_LIFE, age))
			continue
		var pos: Vector2 = Vector2(chip.pos) + Vector2(chip.v) * age
		var a := clampf(1.0 - age / 0.40, 0.0, 1.0)
		var col: Color = chip.color
		CombatArt.stamp(c, "shard", pos, Vector2.ONE * (float(chip.size) * 3.0), float(chip.angle) + age * float(chip.spin), Color(col.r, col.g, col.b, a))

func _draw_site_atlas(c: CanvasItem, kind: String, pos: Vector2, spent: bool):
	var art: Array = SITE_ART.get(kind, SITE_ART["vault"])
	var extent := float(art[1])
	_contact_shadow(c, pos + Vector2(0, extent * 0.18), Vector2(extent * 1.24, extent * 0.46), 0.58)
	_contact_shadow(c, pos + Vector2(0, extent * 0.14), Vector2(extent * 0.84, extent * 0.30), 0.36)
	Parts.fit(c, art[0], pos - Vector2(0, extent * 0.16), extent, run.elapsed if not spent else 0.0, 0.0, Color("#ada497", 0.66) if spent else Color.WHITE)

func _draw_landmarks(c: CanvasItem, t: float, view: Rect2):
	if run.survival != null and run.survival.near_guard():
		_contact_shadow(c,run.survival.foe.pos + Vector2(0,38),Vector2(170,61),0.7)
	elif run.hunt != null and run.survival == null:
		PillarArt.landmarks(c, self, run, view)
	if run.cave.arena_open:
		for pillar: Dictionary in run.cave.arena_pillars:
			if bool(pillar.intact) and view.has_point(pillar.pos):
				var pr := float(pillar.radius)
				_contact_shadow(c, Vector2(pillar.pos) + Vector2(0, pr * 0.32), Vector2(pr * 2.6, pr * 1.35), 0.52)
	for v in run.cave.vaults:
		if view.has_point(v.pos):
			if not v.looted:
				CombatArt.stamp(c, "haze", Vector2(v.pos) + Vector2(0, 6), Vector2(142, 76), 0.0, Color("#ffba59", 0.24))
			_draw_site_atlas(c, "vault", v.pos, bool(v.looted))
		if not v.opened and view.has_point(v.gate_pos):
			_contact_shadow(c, Vector2(v.gate_pos) + Vector2(0, 18), Vector2(156, 60), 0.56)
			CombatArt.stamp(c, "haze", Vector2(v.gate_pos) - Vector2(0, 6), Vector2(180, 96), 0.0, Color("#ffa940", 0.26))
			Parts.fit(c, "gate", v.gate_pos, 128.0, t, 0.0, Color.WHITE, 0.24)
			Cels.loop(c, Cels.MIASMA, t + Cels.phase(v.gate_pos), v.gate_pos - Vector2(0, 18), Vector2(156, 91), 0.0, Color("#ffb95e", 0.62), 7.0)

	for ap in run.cave.alarm_pockets:
		if not view.has_point(ap.pos):
			continue
		if not ap.triggered:
			CombatArt.stamp(c, "haze", Vector2(ap.pos) - Vector2(0, 6), Vector2(146, 82), 0.0, Color("#60e8dc", 0.26))
		_draw_site_atlas(c, "crystal", ap.pos, bool(ap.triggered))
		if not ap.triggered:
			Cels.loop(c, Cels.MIASMA, t + Cels.phase(ap.pos), ap.pos - Vector2(0, 27), Vector2(128, 76), 0.0, Color("#7de8e0", 0.76), 8.0)

	if not view.has_point(Terrain.MERCHANT_POS):
		return
	if run.merchant_present and not run.merchant_traded:
		CombatArt.stamp(c, "haze", Terrain.MERCHANT_POS + Vector2(0, 6), Vector2(188, 76), 0.0, Color("#7cf29c", 0.24))
	_draw_site_atlas(c, "station", Terrain.MERCHANT_POS, not run.merchant_present or run.merchant_traded)
	if run.merchant_present and not run.merchant_traded:
		Cels.loop(c, Cels.MIASMA, t, Terrain.MERCHANT_POS - Vector2(0, 15), Vector2(164, 59), 0.0, Color("#96f2a8", 0.52), 6.0)

func _draw_specimen_pins(c: CanvasItem, t: float):
	for pin in run.enemy_mgr.specimen_pins:
		var p: Vector2 = pin.pos
		var is_tether := str(pin.kind) == "tether"
		var col := Color("#ffd96b") if is_tether else Color("#ff5b6e")
		if is_tether and not "ink" in run:
			# 只保留锁尾针和实际牵绳，不再铺设放射状裂纹。
			var head_p: Vector2 = run.centipede.head
			Cels.loop(c, Cels.THREAD, t, (p + head_p) * 0.5, Vector2(p.distance_to(head_p), 12.0), p.angle_to_point(head_p), Color("#ffe278", 0.92), 13.0)
		_contact_shadow(c, p + Vector2(0, 3), Vector2(30, 10), 0.62)
		Cels.loop(c, Cels.MIASMA, t + Cels.phase(p), p - Vector2(0, 20), Vector2(55, 71), 0.0, Color(col, 0.77))
		# 骨针的针尖对齐实际牵制位置。
		Folio.stamp(c, "needle", p - Vector2(0, 26), Vector2(56, 13), PI * 0.5 + sin(15.0 * t + p.x) * 0.06)
		if float(pin.hp) < float(pin.max_hp):
			_health_strip(c, p + Vector2(0, -57), 34.0, float(pin.hp) / float(pin.max_hp), col)

func _contact_shadow(c: CanvasItem, at: Vector2, size: Vector2, opacity: float):
	# 原图下沿混入了相邻图块的墨点，阴影仅使用上部的笔刷。
	var art := CombatArt.texture("shadow")
	var crop := art.region
	crop.size.y = 115
	c.draw_texture_rect_region(art.atlas, Rect2(at - size * 0.5, size), crop, Color(0, 0, 0, opacity))

func _health_strip(c: CanvasItem, center: Vector2, width: float, ratio: float, color: Color):
	var at := center - Vector2(width * 0.5, 3.0)
	c.draw_texture_rect(Folio.texture("panel"), Rect2(at - Vector2(2, 2), Vector2(width + 4, 10)), false)
	if ratio > 0.0:
		c.draw_texture_rect(Folio.texture("label"), Rect2(at, Vector2(width * minf(ratio, 1.0), 6)), false, color)

func _draw_enemy_shadows(c: CanvasItem, t: float):
	var boss: Dictionary = run.enemy_mgr.boss
	if not boss.is_empty() and boss.hp > 0.0:
		var r := float(boss.radius)
		_contact_shadow(c, boss.pos + Vector2(0, r * 0.36), Vector2(r * 3.1, r * 1.4), 0.68)
	for puppet: EnemyRig in enemy_rigs.values():
		var e := puppet.actor
		var p: Vector2 = e.pos
		var r := float(e.radius)
		var kind := puppet.kind
		var is_elite: bool = e.tier == "elite"
		var hop_z := EnemyRig.height(e, t)
		var draw_pos := puppet.position
		var shadow_scale := clampf(1.0 - hop_z * 0.012, 0.55, 1.0)
		_contact_shadow(c, p + Vector2(0, r * 0.26), Vector2(r * 2.55, r * 1.18) * shadow_scale, 0.62 * shadow_scale)

		if is_elite:
			Parts.fit(c, "wings", draw_pos, r * 3.6, t * 1.75 + float(e.uid), float(e.angle) - PI * 0.5, Color(1, 1.0, 1.0, 0.92))
		if float(e.get("frenzy_timer", 0.0)) > 0.0:
			Cels.loop(c, Cels.MIASMA, t + e.uid, draw_pos - Vector2(0, 0.3 * r), Vector2(3.18, 2.55) * r, 0.0, Color("#ff633b", 0.78))

		# 冲锋排气管暖烟 & 过载火笼红热预警
		if kind == "ram_colossus" and str(e.state) in ["windup", "charge"]:
			var back := -Vector2.from_angle(float(e.angle))
			Cels.loop(c, Cels.VAPOR, t + e.uid, p + back * (r * 1.2), Vector2.ONE * (r * 2.6), back.angle() + PI * 0.5, Color("#ffba87", 0.66), 13.0)
		elif kind == "belljar_matron" and str(e.state) == "siphon":
			Cels.loop(c, Cels.SWEEP, t, draw_pos, Vector2.ONE * r * 3.6, t * 1.6, Color("#7affb4", 0.54), 16.0)

		if float(e.fuse) >= 0.0:
			Cels.loop(c, Cels.FLARE, t + e.uid, draw_pos - Vector2(0, r * 0.44), Vector2.ONE * r * 3.3, 0.0, Color(1, 0.61, 0.37, 0.67), 17.0)

func _draw_enemy_status(c: CanvasItem, t: float):
	for puppet: EnemyRig in enemy_rigs.values():
		var e := puppet.actor
		var p: Vector2 = e.pos
		var r := float(e.radius)
		var draw_pos := puppet.position
		if e.has("carapace"):
			var shell := Color("#fbb97b") if e.carapace>2 else Color("#fa935b")
			var raised: bool=e.get("spike_until",-1.0)>t
			if raised:
				shell=Color("#fff3a9")
				Cels.loop(c,Cels.FLARE,t+e.uid,draw_pos-Vector2(0,r*0.32),Vector2.ONE*r*3.75,0.0,Color(1.0,0.50,0.16,0.85),14.0)
			Parts.fit(c,"armor",draw_pos-Vector2(0,r*0.17),r*(2.18 if raised else 1.65),t+e.uid,e.angle,shell)
		if e.get("burn_s", 0.0) > 0.0:
			Cels.loop(c, Cels.FLARE, t + e.uid, draw_pos - Vector2(0, r * 0.4), Vector2.ONE * r * 1.62, 0.0, Color(1, 1, 1, 0.90), 15.0)
		if e.has("marks") and e.marks.get("water", -1.0) > t:
			Cels.loop(c, Cels.WET, t + e.uid, p + Vector2(0, r * 0.65), Vector2(2.5, 0.70) * r, 0, Color("#a7eeff", 0.85))
		if float(e.get("ward_hp", 0.0)) > 0.0:
			Parts.fit(c, "armor", draw_pos, r * 1.8, t + e.uid, float(e.angle), Color("#e5baff"))
		if str(e.state) == "stun" or e.get("moth_until",-1.0)>t or float(e.get("vuln_mult", 1.0)) > 1.15 or float(e.get("wasp_mark", 0.0)) > 0.0:
			Cels.loop(c, Cels.SHARDS, t + e.uid, draw_pos - Vector2(0, r * 0.96), Vector2.ONE * r * 1.5, 0, Color.WHITE, 13.0)
		if float(e.get("pinned_timer", 0.0)) > 0.0:
			Folio.stamp(c, "needle", draw_pos + Vector2(0, -14), Vector2(36, 10), PI * 0.5 + 0.08 * sin(18.0 * t + e.uid))

func _draw_centipede(c: CanvasItem, t: float, fired := 0.0):
	var cent = run.centipede
	var n: int = cent.segments.size()
	var body_scale := 1.0
	var hit_tint := Color("#f7f1e3").lerp(Color(1.48,0.24,0.16),smoothstep(0.0,0.15,cent.hit_flash))

	if cent.is_coiling():
		Cels.loop(c, Cels.SURF, t, cent.coil_center, Vector2.ONE * 233.0, 0.0, Color("#a9e5ef", 0.58), 15.0)

	# 1. 地面接触阴影
	CombatArt.stamp(c, "shadow", cent.head + Vector2(0, 12), Vector2(76, 52), cent.facing.angle(), Color(0, 0, 0, 0.56))
	for i in n:
		CombatArt.stamp(c, "shadow", cent.segment_positions[i] + Vector2(0, 11), Vector2(68, 48), cent.segment_angles[i], Color(0, 0, 0, 0.50))

	# 2. 真实手绘尾部（严格 1:1 比例挂载在末节中心，与原版 rogue_world.gd 完全一致）
	if n or not "ink" in run:
		BodyArt.tail(c, cent.tail_pos, cent.tail_angle, body_scale, n == 0, hit_tint, t)

	# 3. 倒序绘制：每节先垫与前一节之间的暗色甲壳关节连接体（connector），再按 1:1 原版比例画世界锚定步足与甲壳体节！
	for i in range(n - 1, -1, -1):
		var seg: Dictionary = cent.segments[i]
		var pos: Vector2 = cent.segment_positions[i]
		var prev_pos: Vector2 = cent.head if i == 0 else cent.segment_positions[i - 1]
		var ang: float = cent.segment_angles[i]
		var evo := not str(seg.get("evolved", "")).is_empty()
		var pulse := 1.0 + float(seg.get("pulse", 0.0)) * 0.12

		# 关节连接体（与原版 rogue_world.gd:1457 一致，确保任何弯度严丝合缝不断开！）
		var link_len := pos.distance_to(prev_pos)
		if link_len > 1.0:
			CombatArt.stamp(c, "connector", (pos + prev_pos) * 0.5, Vector2(link_len + 6.0, 22.0 * body_scale), (prev_pos - pos).angle(), Color("#232326"))

		# 相邻同系共振流光丝
		if i > 0 and str(cent.segments[i - 1].family) == str(seg.family):
			var fcol := Catalog.family_color(str(seg.family))
			CombatArt.stamp(c, "streak", (pos + prev_pos) * 0.5, Vector2(link_len + 8.0, 15.0), (prev_pos - pos).angle(), Color(fcol, 0.78))

		if evo:
			Parts.fit(c, "wings", pos, 85.0 * pulse, t * 2.5 + i, ang + PI * 0.5, Color(1, 0.94, 0.76))
		var overheated: bool = (cent.has_method("is_segment_overheated") and cent.is_segment_overheated(i)) or float(seg.get("overheat", 0.0)) > 0.0
		var seg_tint := hit_tint
		if overheated:
			var heat_pulse := 0.5 + 0.5 * sin(t * 22.0 + float(i))
			seg_tint = seg_tint.lerp(Color(1.38, 0.48, 0.30), 0.42 + 0.28 * heat_pulse)
		BodyArt.segment(c, pos, ang, body_scale, cent.walk_phase - float(i) * 0.8, legs.poses(i + 1), seg_tint)
		if not "ink" in run:
			Icons.draw_mount(c, pos, 36.0 * pulse, seg, t + i * 0.36)
		if overheated:
			Cels.loop(c, Cels.VAPOR, t + float(i) * 0.3, pos - Vector2(0, 12), Vector2.ONE * 46.0, 0.0, Color("#ff8a63", 0.68), 14.0)
		var age: float = t - cent.treasure.changed_at
		if age >= 0.0 and age < 1.22 and is_same(seg, cent.treasure.improved):
			var fly := smoothstep(0.0,1.22,age)
			Cels.once(c,Cels.SPARKS,fly,pos,Vector2.ONE * 86.0,ang,Color("#ffdf81"))
			MawArt.prize(c, pos - Vector2(14.0 * sin(age * 6.0),26.0 + 60.0 * fly),46.0,t,1.0 - smoothstep(0.56,1.0,fly))

	var hpos: Vector2 = cent.head
	var hang: float = jaw_heading if aiming_pose else cent.facing.angle()
	var jaw_boost := 1.0 + 0.12 * fired
	if cent.is_dashing():
		Cels.loop(c, Cels.SWEEP, t, hpos - cent.facing * 45.0, Vector2(156, 61), cent.facing.angle(), Color("#a4e2e8", 0.73), 24.0)
	if "ink" in run:
		run.ink.player_pass(c,run,head_flagella.poses(0),hit_tint)
	else:
		var digging := Vector2.ZERO
		if not aiming_pose and fired <= 0.01 and "cave" in run and run.cave != null:
			digging = run.cave.dig_pose()
		BodyArt.head(c, hpos, hang, body_scale, t, head_flagella.poses(0), mouth_activity, hit_tint, jaw_boost, digging)
	if cent.temp_shield > 0.0:
		# 甲片数量和透明度表示护盾余量，具体值紧挨血量。
		var frac := clampf(cent.temp_shield / maxf(1.0, cent.temp_shield_max), 0.0, 1.0)
		for j in 4:
			if frac * 4.0 <= float(j): break
			var flank := 1.0 if j % 2 == 0 else -1.0
			var at: Vector2 = cent.head + Vector2(9.0 - floorf(float(j) * 0.5) * 25.0, 24 * flank).rotated(cent.facing.angle())
			var sh_a := minf(1.0, 0.35 + frac * 4.0 - float(j))
			Parts.paint(c, "armor", at, Vector2(29, 15), t, cent.facing.angle() + (PI if flank < 0 else 0.0), Color(1.05, 0.92, 0.64, sh_a))
	if fired > 0.01 and not "ink" in run:
		MawArt._shine(c, hpos + Vector2.from_angle(hang) * (49.0 + 12.0 * (1.0 - fired)), 62.0 * fired, fired, Color(Color.WHITE, fired))

func _draw_bursts(c: CanvasItem):
	var opacity := clampf(5.0 / maxf(5.0, run.weapons.bursts.size()), 0.32, 1.0)
	for bu in run.weapons.bursts:
		if bu.has("art"):
			continue
		var prog := 1.0 - clampf(float(bu.life) / maxf(0.05, float(bu.max_life)), 0.0, 1.0)
		var col: Color = bu.color
		var sz := Vector2.ONE * (float(bu.radius) * 2.02)
		Cels.once(c, Cels.SPLASH, prog, bu.pos, sz, float(bu.pos.x), Color(col, 0.66 * opacity))

func _draw_combat_labels(c: CanvasItem):
	if run == null:
		return
	for puppet: EnemyRig in enemy_rigs.values():
		var e := puppet.actor
		var elite: bool = e.tier == "elite"
		var notable: bool = e.hp < e.max_hp and (float(e.max_hp) >= 85.0 or float(e.get("front_armor", 0.0)) > 0.0 or e.tier == "disruptor")
		if elite or notable or (run.hunt == null and e.hp < e.max_hp):
			var at := world(puppet.position) - Vector2(0, (float(e.radius) * 1.65 + 7.0) * zoom)
			var bw := float(e.radius) * (1.9 if elite else 1.55) * zoom
			var armored_now := float(e.get("front_armor", 0.0)) > 0.0 and float(e.get("armor_shred", 0.0)) <= 0.0
			var bcol := Color("#ffd568") if elite else (Color("#e3b464") if armored_now else Color("#ff737c"))
			_health_strip(c, at, bw, float(e.hp) / maxf(1.0, float(e.max_hp)), bcol)
	if "ink" in run:
		c.draw_set_transform_matrix(world_root.transform)
		run.ink.health_bars(c,run,_quarry_view())
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	elif ui_font != null:
		_draw_floaters(c, false)

func _draw_floaters(c: CanvasItem, above_fog: bool):
	var head_pos: Vector2 = run.centipede.head
	var hurt_recent: bool = above_fog and (run.elapsed - run.feedback.hurt_at < 0.56)
	for fl in run.floaters:
		if bool(fl.get("player_feedback", false)) != above_fog:
			continue
		if head_pos.distance_squared_to(Vector2(fl.pos)) > 580.0 * 580.0:
			continue
		var a := clampf(float(fl.life) / maxf(0.1, float(fl.max_life)), 0.0, 1.0)
		var col: Color = fl.color
		var at := world(fl.pos)
		if hurt_recent:
			at.y -= 28.0
		# 致命一击的数字先向上弹开，给下方升起的闪电图案留出位置。
		if fl.get("above_drop", false):
			var lift := clampf((float(fl.max_life) - float(fl.life)) / 0.12, 0.0, 1.0)
			at.y -= 5.0 + 40.0 * lift * (2.0 - lift)
		var px := 18 if above_fog else 16
		c.draw_string_outline(ui_font, at, str(fl.text), HORIZONTAL_ALIGNMENT_CENTER, -1, px, 4, Color(0.06, 0.05, 0.07, a))
		c.draw_string(ui_font, at, str(fl.text), HORIZONTAL_ALIGNMENT_CENTER, -1, px, Color(col.r, col.g, col.b, a))

func draw_threats_above_fog(c: CanvasItem):
	if run == null:
		return

	for eb in run.enemy_mgr.enemy_bullets:
		var at := world(eb.pos)
		var r := float(eb.radius) * zoom
		var angle := Vector2(eb.get("vel", Vector2.RIGHT)).angle()
		if "ink" in run:
			run.ink.enemy_shot(c,at,angle,r,eb.get("prey",0))
		else:
			Cels.loop(c, Cels.OVER_SPIT, run.elapsed + angle, at, Vector2(3.8, 2.7) * r, angle, Color(1.25, 0.47, 0.53), 22.0)
	for sw in run.sonar_waves:
		if "ink" in run: break
		var a := clampf(float(sw.life) / maxf(0.1, float(sw.max_life)), 0.0, 1.0)
		var angle: float = Vector2(sw.pos).angle_to_point(run.sonar_target)
		var reach := float(sw.radius) * zoom
		Cels.once(c, Cels.ECHO, 1.0 - a, world(sw.pos) + Vector2.from_angle(angle) * reach * 0.76, Vector2(0.48, 0.9) * reach, angle, Color("#ffda7a", 0.72 * a))

	if ui_font != null:
		var head_pos: Vector2 = run.centipede.head
		run.feedback.draw(c, world(head_pos), ui_font, run.elapsed)
		if "kit" in run and run.hunting_starter():
			_draw_floaters(c, true)
			return
		for vault in run.cave.vaults:
			if vault.opened or head_pos.distance_to(vault.gate_pos) > 340.0:
				continue
			var gate_pos := world(vault.gate_pos) - Vector2(165, 54)
			var hint := "空格 · 冲刺破门" if run.cave.can_break_vault_gates else "古裂门 · 6 级可冲破，或引铁砧兽撞开"
			c.draw_string_outline(ui_font, gate_pos, hint, HORIZONTAL_ALIGNMENT_CENTER, 330, 15, 4, Color("#161512"))
			c.draw_string(ui_font, gate_pos, hint, HORIZONTAL_ALIGNMENT_CENTER, 330, 15, Color("#ffdb94"))
		for ap in run.cave.alarm_pockets:
			if ap.triggered or head_pos.distance_to(ap.pos) > 320.0:
				continue
			var ap_pos := world(ap.pos) - Vector2(150, 58)
			var ap_hint := "空格冲刺 / 右键招式 · 击碎晶腔挑战"
			c.draw_string_outline(ui_font, ap_pos, ap_hint, HORIZONTAL_ALIGNMENT_CENTER, 300, 15, 4, Color("#101716"))
			c.draw_string(ui_font, ap_pos, ap_hint, HORIZONTAL_ALIGNMENT_CENTER, 300, 15, Color("#8cf5ea"))
		if run.sonar_until > run.elapsed and not _guidance_busy():
			var target: Vector2 = run.enemy_mgr.boss.pos if run.survival == null and not run.enemy_mgr.boss.is_empty() else run.sonar_target
			var axis := head_pos.direction_to(target)
			var dist := head_pos.distance_to(target)
			if dist > 85.0 and not chambers.hollows.covers_guide(head_pos + axis * minf(184.0, dist)):
				var tip := world(head_pos) + axis * minf(184.0, dist * zoom)
				Parts.paint(c, "dart", tip, Vector2(52, 16), run.elapsed, axis.angle())
				var number := "%.0f 米" % (dist * 0.1)
				c.draw_string_outline(ui_font, tip + Vector2(-40, 28), number, HORIZONTAL_ALIGNMENT_CENTER, 80, 15, 4, Color("#1b1716"))
				c.draw_string(ui_font, tip + Vector2(-40, 28), number, HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color("#ffdf89"))
		_draw_floaters(c, true)
		if run.merchant_present and not run.merchant_traded and run.centipede.head.distance_to(Terrain.MERCHANT_POS) < 520.0:
			var mp := world(Terrain.MERCHANT_POS + Vector2(0, -64))
			c.draw_string_outline(ui_font, mp + Vector2(-56, 0), "黑市 · 铃 (F)", HORIZONTAL_ALIGNMENT_CENTER, 112, 15, 4, Color(0.06, 0.08, 0.07, 0.92))
			c.draw_string(ui_font, mp + Vector2(-56, 0), "黑市 · 铃 (F)", HORIZONTAL_ALIGNMENT_CENTER, 112, 15, Color("#b6ffc5"))
	if run.survival != null:
		return
	if run.hunt != null and run.sonar_until <= run.elapsed and not run.hunt.near_guard() and not chambers.hollows.visible_rooms.is_empty():
		var head: Vector2 = run.centipede.head
		var goal: Vector2 = run.hunt.waypoint(run.hunt.target(head))
		if chambers.hollows.covers_guide(head.move_toward(goal, 233.0)):
			return
	if not _guidance_busy() or (run.hunt != null and run.hunt.near_guard()):
		PillarArt.overlay(c, self, run)

func _guidance_busy() -> bool:
	if "kit" in run and (not run.chain.loose.is_empty() or run.marked or run._catching_loot()):
		return true
	return run.elapsed - run.actives.last_cast < 0.24 or chambers.hollows.looting or chambers.hollows.reporting or chambers.reporting

func _build_strata_image(land) -> Image:
	var origin := Vector2i((land.bounds.position / Terrain.CELL).floor())
	var size := Vector2i((land.bounds.end / Terrain.CELL).ceil()) - origin
	var values := PackedByteArray()
	values.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			var cell := origin + Vector2i(x, y)
			var tier := int(land.rock_tier(cell))
			var val := 0.36
			if tier >= 2:
				val = 0.96
			elif tier == 1:
				val = 0.84
			else:
				var p: Vector2 = land.cell_center(cell)
				var wave := 0.5 + 0.5 * sin(p.y * 0.0082 + p.x * 0.0029 + sin(p.x * 0.0017) * 2.1)
				var geo := 0.5 + 0.5 * float(land.geology.get_noise_2d(p.x * 0.85, p.y * 0.85))
				var radial := clampf(p.length() / 4600.0, 0.0, 1.0)
				val = 0.24 + 0.24 * wave + 0.14 * geo + 0.08 * radial
				if int(land.original_ore(cell)) > 0:
					val = minf(0.76, val + 0.17)
			values[y * size.x + x] = clampi(roundi(val * 255.0), 0, 255)
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, values)

func _append_landmark_lights(light_parts: Array, view: Rect2):
	if light_parts.size() >= 25 or run == null:
		return
	var reach_box := view.grow(240.0)
	var cave = run.cave
	if "merchant_present" in run and bool(run.merchant_present) and not bool(run.merchant_traded):
		if reach_box.has_point(Terrain.MERCHANT_POS):
			light_parts.append({"position": Terrain.MERCHANT_POS, "hp": 1.0, "mine_light_bonus": 60.0})
	if "vaults" in cave:
		for v: Dictionary in cave.vaults:
			if light_parts.size() >= 25:
				return
			if not bool(v.opened) and reach_box.has_point(v.gate_pos):
				light_parts.append({"position": v.gate_pos - Vector2(0, 18), "hp": 1.0, "mine_light_bonus": 32.0})
			elif bool(v.opened) and not bool(v.looted) and reach_box.has_point(v.pos):
				light_parts.append({"position": v.pos, "hp": 1.0, "mine_light_bonus": 45.0})
	if "alarm_pockets" in cave:
		for ap: Dictionary in cave.alarm_pockets:
			if light_parts.size() >= 25:
				return
			if not bool(ap.triggered) and reach_box.has_point(ap.pos):
				light_parts.append({"position": ap.pos, "hp": 1.0, "mine_light_bonus": 38.0})
	for site: Dictionary in chambers.active:
		if light_parts.size() >= 25:
			return
		if bool(site.opened) and reach_box.has_point(site.pos):
			light_parts.append({"position": site.pos, "hp": 1.0, "mine_light_bonus": 28.0})
	for ch: Dictionary in run.chests:
		if light_parts.size() >= 25:
			return
		if not bool(ch.opened) and reach_box.has_point(ch.pos):
			light_parts.append({"position": ch.pos, "hp": 1.0, "mine_light_bonus": 10.0})
