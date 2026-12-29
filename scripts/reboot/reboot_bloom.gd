extends TextureRect
const MawArt = preload("res://scripts/reboot/reboot_maw_art.gd")
## 光晕只在铜窟和技能试验场的世界层合成。光源取同一帧的原画，角色、战斗文字、
## 迷雾和 HUD 在其后绘制。关掉时停用整张光照缓冲，不切换主项目的渲染器。
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Discoveries = preload("res://scripts/reboot/reboot_discovery_art.gd")
const EXTRACT = preload("res://shaders/reboot_radiance.gdshader")
const BLUR = preload("res://shaders/reboot_bloom.gdshader")
const NAMES := ["关", "柔光", "明亮"]
const GAINS := [0.0, 1.0, 1.55]

class Source extends Node2D:
	var paint: Callable
	func _draw():
		paint.call(self)

var target := SubViewport.new()
var source := Source.new()
var plumes := MultiMeshInstance2D.new()
var diffuse := ColorRect.new()
var pass_mat := ShaderMaterial.new()
var view: Rect2
var run
var fx
var mode := 1

func setup(fire: MultiMeshInstance2D, skills):
	name = "SelectiveBloom"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fx = skills
	target.name = "LightBuffer"
	target.disable_3d = true
	target.world_2d = World2D.new()
	target.transparent_bg = true
	target.gui_disable_input = true
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(target)
	source.name = "EmissiveInk"
	source.paint = _paint
	source.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var extract := ShaderMaterial.new()
	extract.shader = EXTRACT
	source.material = extract
	target.add_child(source)
	# 火流直接共享实例、帧号和喷口。没有第二套粒子模拟。
	plumes.multimesh = fire.multimesh
	plumes.material = fire.material.duplicate()
	plumes.material.set_shader_parameter("radiance", true)
	source.add_child(plumes)
	pass_mat.shader = BLUR
	diffuse.material = pass_mat
	diffuse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.add_child(diffuse)
	texture = target.get_texture()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	hide()

func clear():
	run = null
	hide()
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED

func sync(session, area: Rect2, level: int):
	run = session
	view = area
	mode = clampi(level, 0, GAINS.size() - 1)
	if run == null or mode == 0:
		clear()
		return
	var pixels := Vector2i((area.size * 0.5).ceil()).max(Vector2i(2, 2))
	if target.size != pixels:
		target.size = pixels
		diffuse.size = pixels
	position = area.position
	size = area.size
	source.scale = Vector2(pixels) / area.size
	source.position = -area.position * source.scale
	pass_mat.set_shader_parameter("gain", GAINS[mode])
	plumes.material.set_shader_parameter("seconds", run.elapsed)
	source.queue_redraw()
	target.render_target_update_mode = SubViewport.UPDATE_ONCE
	show()

func _paint(c: CanvasItem):
	if run == null:
		return
	var t := float(run.elapsed)
	var near := view.grow(68)
	var bounds := view.grow(180)
	var w = run.weapons
	Discoveries.radiance(c, run, view)
	# 投射物的几何形状和帧号由正常绘制和本通道共用。密集齐射时先压低友军强度。
	var density: float = fx.shot_density(w)
	for p: Dictionary in w.projectiles:
		if near.has_point(p.pos):
			fx._shot(c, p, t, density, true)
	if "ink" in run:
		run.ink.effects(c,run,true)
	else:
		MawArt.draw_active(c, run, fx, t, true)
	for shot: Dictionary in run.enemy_mgr.enemy_bullets:
		if not near.has_point(shot.pos):
			continue
		var a := Vector2(shot.get("vel", Vector2.RIGHT)).angle()
		if "ink" in run:
			run.ink.enemy_shot(c, shot.pos, a, shot.radius, shot.get("prey", 0), true)
		else:
			Cels.loop(c, Cels.OVER_SPIT, t + a, shot.pos, Vector2(3.8, 2.7) * shot.radius, a, Color("#ff153b"), 22.0)
	fx._beams(c, w.beams, t, true)
	fx._bursts(c, w.bursts, true)
	fx._bursts(c, w.sparks, true)
	# 贴地液面只让气泡和泡沿有弱反光。
	for pool: Dictionary in fx.visible_pools:
		var evo: bool = fx._evolved_pool(pool)
		var tint := Color("#47faad", 0.16) if evo else Color("#c1f25b", 0.145)
		tint.a *= 1.0 - fx.crowding * 0.60
		Cels.pool(c, pool.pos, pool.radius, pool.life, pool.max_life, Cels.VENOM if evo else Cels.ACID, tint, false)
	for sp: Dictionary in run.enemy_mgr.acid_spills:
		if bounds.has_point(sp.pos):
			Cels.pool(c, sp.pos, sp.radius, sp.life, sp.max_life, Cels.SPILL, Color("#79df96", 0.13), false)
	for seg: Dictionary in run.centipede.segments:
		if seg.has("orb_positions"):
			var evo: bool = seg.evolved != ""
			var tint := Color("#c28aff", 0.74) if evo else Color("#49dbff", 0.68)
			for j in seg.orb_positions.size():
				var p: Vector2 = seg.orb_positions[j]
				Parts.fit(c, "tempest_halo" if evo else "arc_orb", p, 42.0 if evo else 30.0, t, t * 2.4 + j, tint)
	fx.draw_currents(c, w.elements.fields, t, true)
	for chest: Dictionary in run.chests:
		if not chest.opened and near.has_point(chest.pos):
			Cels.loop(c, Cels.SPARKS, t + Cels.phase(chest.pos), chest.pos - Vector2(0, 29), Vector2.ONE * 36, 0.0, Color("#ffbb45", 0.86))
	# Campaign cave landmarks & specimen pins emit subtle mineral/alchemical radiance.
	var cave = run.cave
	if "vaults" in cave:
		for v: Dictionary in cave.vaults:
			if not bool(v.opened) and bounds.has_point(v.gate_pos):
				Cels.loop(c, Cels.MIASMA, t + Cels.phase(v.gate_pos), Vector2(v.gate_pos) - Vector2(0, 18), Vector2(148, 86), 0.0, Color("#ffae44", 0.44), 7.0)
	if "alarm_pockets" in cave:
		for ap: Dictionary in cave.alarm_pockets:
			if not bool(ap.triggered) and bounds.has_point(ap.pos):
				Cels.loop(c, Cels.MIASMA, t + Cels.phase(ap.pos), Vector2(ap.pos) - Vector2(0, 27), Vector2(124, 74), 0.0, Color("#5ce8dc", 0.52), 8.0)
	if "merchant_present" in run and bool(run.merchant_present) and not bool(run.merchant_traded):
		var mpos: Vector2 = cave.MERCHANT_POS
		if bounds.has_point(mpos):
			Cels.loop(c, Cels.MIASMA, t, mpos - Vector2(0, 15), Vector2(154, 56), 0.0, Color("#7ef29f", 0.40), 6.0)
	for pin: Dictionary in run.enemy_mgr.specimen_pins:
		var p_pos: Vector2 = pin.pos
		if near.has_point(p_pos):
			var p_col := Color("#ffd96b", 0.56) if str(pin.kind) == "tether" else Color("#ff4c65", 0.56)
			Cels.loop(c, Cels.MIASMA, t + Cels.phase(p_pos), p_pos - Vector2(0, 20), Vector2(52, 66), 0.0, p_col)

