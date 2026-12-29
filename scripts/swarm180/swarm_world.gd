extends "res://scripts/reboot/reboot_world.gd"
## 敞厅只借用原战役的手绘甲壳、步足、虫群骨骼和武器动画。
const MealArt = preload("res://scripts/swarm180/swarm_meal_art.gd")
const Chamber = preload("res://scripts/swarm180/swarm_motion.gd")
const Brood = preload("res://scripts/swarm180/swarm_director.gd")
const FLOOR = preload("res://shaders/swarm180_floor.gdshader")
const GOLD := Color("#ffce78")
const MINT := Color("#60ffdc")
const RED := Color("#ff6459")
var arena: Rect2
var marks: CanvasBridge

func _canvas(parent: Node, paint: Callable, label: String) -> CanvasBridge:
	var layer := CanvasBridge.new()
	layer.name = label
	layer.paint_cb = paint
	parent.add_child(layer)
	return layer

func _setup_layers():
	floor_mat.shader = FLOOR
	floor_mat.set_shader_parameter("ground_texture", FLOOR_PIGMENT)
	floor_mat.set_shader_parameter("shale", preload("res://assets/reboot/folio/floor.png"))
	floor_mat.set_shader_parameter("hall", Chamber.HALL)
	floor_layer = ColorRect.new()
	floor_layer.name = "VeinedSlate"
	floor_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_layer.material = floor_mat
	add_child(floor_layer)
	world_root = Node2D.new()
	world_root.name = "HuntingGround"
	add_child(world_root)
	scenery_canvas = _canvas(world_root, _paint_floor, "Fossils")
	ferns.modulate = Color("#849680b0")
	world_root.add_child(ferns)
	_plant_rim()
	skill_fx = SkillFX.new()
	world_root.add_child(skill_fx)
	entity_canvas = _canvas(world_root, draw_entities, "Loot")
	world_root.add_child(defeats)
	enemy_layer = Node2D.new()
	enemy_layer.name = "Brood"
	world_root.add_child(enemy_layer)
	motion_fx = SkillMotion.new()
	# 敞厅不用火柱地缝，仍由场景托管该批次，退出时一起释放。
	motion_fx.fissures.hide()
	world_root.add_child(motion_fx.fissures)
	world_root.add_child(motion_fx.fire)
	weapon_canvas = _canvas(world_root, draw_attacks, "Weapons")
	weapon_canvas.material = Folio.ink(Folio.Ink.SKILL)
	world_root.add_child(motion_fx.motes)
	marks = _canvas(world_root, _draw_marks, "Tell")
	body_canvas = _canvas(world_root, draw_body, "Centipede")
	body_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	threat_overlay = _canvas(self, draw_threats_above_fog, "Numbers")

func wall_blocked(at: Vector2, radius: float) -> bool:
	return (at / (Chamber.HALL - Vector2.ONE*radius)).length_squared() >= 0.97

func _plant_rim():
	var rng := RandomNumberGenerator.new()
	rng.seed = 1567
	for i in 36:
		var a := i*TAU/36 + rng.randf_range(-0.06,0.06)
		var d := rng.randf_range(0.29,0.73) if i%3==0 else rng.randf_range(0.81,0.96)
		ferns._patch(self,rng, Vector2.from_angle(a)*Chamber.HALL*d, Vector2(98,43)*rng.randf_range(0.6,1.45), a+1.57, i%4 == 0)

func _paint_floor(c: CanvasItem):
	var rng := RandomNumberGenerator.new()
	rng.seed = 75382
	for i in 294:
		var a := rng.randf()*TAU
		var p := Vector2.from_angle(a) * Chamber.HALL * sqrt(rng.randf())
		var key: String = ["gravel","moss","slate","shale","fern","fossil","ammonite"][rng.randi()%7]
		var size := rng.randf_range(38,125) if i%6 else rng.randf_range(120,233)
		Folio.fit(c,key,p,size,rng.randf()*TAU,Color("#859080",rng.randf_range(0.055,0.155)))
	for i in 255:
		var a := i*TAU/255.0
		var p := Vector2.from_angle(a)*Chamber.HALL*rng.randf_range(1.026,1.14)
		var key: String = ["shale","slate","copperstone","frond","rootstock"][rng.randi()%5]
		Folio.fit(c,key,p,rng.randf_range(95,273),a+1.3,Color("#67594b",rng.randf_range(0.42,0.84)))
	# Worn brass inlay at the centre makes it possible to recognise a loop.
	for r in [240,248,268]:
		c.draw_arc(Vector2.ZERO,r,0,TAU,148,Color(GOLD,0.125),1.5,true)
	for i in 64:
		var axis := Vector2.from_angle(i*TAU/64.0)
		c.draw_line(axis*249,axis*(266 if i%4==0 else 256),Color(GOLD,0.15),2,true)
		if i % 8 == 0:
			Folio.fit(c,"hook",axis*233,33,axis.angle(),Color(GOLD,0.26))
	Folio.fit(c,"diadem",Vector2.ZERO,324,PI*0.5,Color("#d0ab74",0.12))

func bind_run(new_run, offset := Vector2.ZERO):
	view_offset = offset
	if run != null and run.visual_event.is_connected(_on_visual_event):
		run.visual_event.disconnect(_on_visual_event)
	_clear_enemy_rigs()
	run = new_run
	visible = run != null
	if run == null: return
	run.visual_event.connect(_on_visual_event)
	reset_pose()
	sync(0.0)

func sync(dt: float, _shot_zoom := 0.0):
	if run == null: return
	var vp := get_viewport_rect().size
	if vp.x < 2 or vp.y < 2: return
	if floor_layer.size != vp: _fit_screen()
	zoom = minf(vp.x/1440.0, vp.y/850.0) * 0.965
	var cent = run.centipede
	var target: Vector2 = cent.head - view_offset
	if dt <= 0:
		camera = target
		shake_offset = Vector2.ZERO
	else:
		camera = camera.lerp(target,1.0-exp(-17.5*dt))
		shake_phase += dt
		shake_trauma = move_toward(shake_trauma,0,dt*3.5)
		var wobble := Vector2(sin(shake_phase*105.0),sin(shake_phase*141.0+1.6))
		shake_offset = (wobble*0.8+hit_dir*0.2).limit_length()*shake_trauma*shake_trauma*7.0
	presented_camera = camera + shake_offset
	world_root.position = vp*0.5 - presented_camera*zoom
	world_root.scale = Vector2.ONE*zoom
	arena = Rect2(presented_camera - vp*0.5/zoom, vp/zoom)
	ferns.sync(run,arena)
	skill_fx.sync(run,arena)
	motion_fx.sync(run,arena,skill_fx)
	_sync_enemy_rigs(arena)
	for puppet: EnemyRig in enemy_rigs.values():
		var e := puppet.actor
		var tint := Color("#ffead3") if e.edible else Color("#f1d6cc")
		if e.wake > 0.0: tint.a = 0.16+0.42*(1.0-minf(e.wake/0.38,1.0))
		puppet.modulate = tint
	if dt > 0.0:
		legs.step(cent,dt)
		head_flagella.step(0, cent.head, cent.facing.angle(), 2, true, dt, cent.motion.elapsed, cent.velocity.length())
		mouth_activity = move_toward(mouth_activity,1.0 if run.digestion.mouth_surge>0 else 0.29,dt*14.0)
	var t: float = run.elapsed
	floor_mat.set_shader_parameter("camera_world",presented_camera)
	floor_mat.set_shader_parameter("camera_zoom",zoom)
	floor_mat.set_shader_parameter("late",smoothstep(121.0,168.0,t))
	floor_mat.set_shader_parameter("hurt",maxf(0.0, 1.0-(t-hit_at)*2.45))
	floor_mat.set_shader_parameter("feast",clampf(run.digestion.overdrive_until-t,0,1))
	for layer in [entity_canvas, weapon_canvas, body_canvas, threat_overlay, marks]:
		layer.queue_redraw()

func draw_entities(c: CanvasItem):
	if run == null: return
	var t: float = run.elapsed
	skill_fx.draw_pools(c)
	var bounds := arena.grow(72)
	for g in run.gems:
		if not bounds.has_point(g.pos): continue
		var p: Vector2 = g.pos
		p.y += 2.5*sin(t*4.0 + g.phase) - sin(minf(1,g.age*4.5)*PI)*12.0
		var key := "crystal_20" if g.xp>=6 else ("crystal_5" if g.xp>=2 else "crystal")
		var tint := GOLD if g.xp>=6 else (Color("#86d4ff") if g.xp>=2 else MINT)
		var span := 28.0 if g.xp>=6 else (23.0 if g.xp>=2 else 19.0)
		CombatArt.stamp(c,"haze",p,Vector2.ONE*span*2.25,0,Color(tint,0.53))
		if g.taken:
			var tail := Vector2(g.v)*0.040
			CombatArt.stamp(c,"streak",p-tail*0.5,Vector2(tail.length()+5,7),tail.angle(),Color(tint,0.76))
		Folio.fit(c,key,p,span,0.1*sin(t*3+g.phase),tint)
		c.draw_circle(p-Vector2(1,2),1.7,Color("#dffff7"),true,-1,true)
	for chest in run.chests:
		var p: Vector2 = chest.pos
		CombatArt.stamp(c,"haze",p,Vector2.ONE*133,0,Color(GOLD,0.69))
		Folio.fit(c,"coffer",p + Vector2(0, sin(t*4)*4.0),64,0,GOLD)
		c.draw_arc(p,42+3*sin(t*5.4),0,TAU,44,Color(GOLD,0.63),2.0,true)
	for e in run.enemy_mgr.enemies:
		if e.hp<=0.0 or not bounds.has_point(e.pos): continue
		if e.wake>0:
			var close := Vector2(e.pos).distance_squared_to(run.centipede.head)<280*280
			if close or e.tier in ["boss","elite"]:
				c.draw_arc(e.pos,e.radius+8+e.wake*20.0,0,TAU,28,Color("#ff9a64b3"),2,true)
			else:
				Folio.fit(c,"dust",e.pos,e.radius*3.35,e.angle,Color("#c49867",0.36))
		elif e.edible:
			CombatArt.stamp(c,"haze",e.pos,Vector2.ONE*e.radius*4.8,0.0,Color(GOLD,0.23))
	_draw_enemy_shadows(c,t)

func draw_attacks(c: CanvasItem):
	if run == null: return
	skill_fx.draw_weapons(c,run,run.elapsed)

func _draw_marks(c: CanvasItem):
	if run == null: return
	var t: float = run.elapsed
	for it in run.effects:
		var p: Vector2 = it.pos
		if it.burst:
			var u: float = 1.0-it.life/0.38
			c.draw_arc(p,it.radius*(1.0-pow(1.0-u,3.0)),0,TAU,54,Color(it.tint,(1.0-u)*0.87),1.0+4.0*(1-u),true)
		else:
			var u: float = 1.0-it.life/0.30
			if u<0.45:
				CombatArt.stamp(c,"haze",p,Vector2.ONE*it.radius*3.8,0,Color("#ffedc7",0.67-u))
			for i in 5:
				var a: float = it.angle + i*1.257
				var at: Vector2 = p+Vector2.from_angle(a)*it.radius*(0.72+u*(2.15+i%2))
				CombatArt.stamp(c,"shard",at,Vector2(14,7)*(1-u*0.74),a+u*4,Color(it.tint.lerp(GOLD,0.44),1.0-u))
	for foe in enemy_rigs.values():
		var e: Dictionary = foe.actor
		if not e.edible or e.wake>0: continue
		var d2 := Vector2(e.pos).distance_squared_to(run.centipede.head)
		var big: bool = e.tier=="elite"
		if not big and d2>475*475: continue
		var p: Vector2 = foe.position - Vector2(0, e.radius*1.19+12+2.35*sin(t*6+e.uid))
		var span := 39.0 if big else 26.0
		c.draw_circle(p,span*0.48,Color("#20140abf"),true,-1,true)
		Folio.fit(c,"bite",p,span,0,Color("#ffecb5"))
	for e in run.enemy_mgr.enemies:
		if e.hp > 0.0 and e.tier in ["elite","boss"] and e.state=="windup":
			_charge(c,e,t)
	for shot in run.enemy_mgr.spores:
		var u := clampf(1.0-(shot.strike-t)/Brood.SPORE_DELAY,0,1)
		var p: Vector2 = shot.pos
		c.draw_circle(p,Brood.SPORE_RADIUS,Color(RED,0.11+0.12*u))
		c.draw_arc(p,Brood.SPORE_RADIUS,0,TAU,40,Color(RED,0.88),2,true)
		c.draw_arc(p,Brood.SPORE_RADIUS*(1.0-u),0,TAU,40,Color("#ffb092"),3,true)
		var fleck: Vector2 = Vector2(shot.origin).lerp(p,u)-Vector2(0,sin(u*PI)*128)
		CombatArt.stamp(c,"haze",fleck,Vector2.ONE*62,0,RED)
		Folio.fit(c,"seedpod",fleck,28,u*8,Color("#ff7657"))

func _charge(c: CanvasItem,e: Dictionary,t: float):
	var axis: Vector2 = e.charge_dir
	var p: Vector2 = e.pos
	var end := p + axis*655.0
	var side: Vector2 = axis.orthogonal()*(e.radius+15.5)
	c.draw_line(p,end,Color(RED,0.21+0.07*sin(t*17)),side.length()*2,true)
	for signum in [-1,1]:
		c.draw_line(p+side*signum,end+side*signum,Color(RED,0.91),3,true)
	for i in 8:
		var tip := p + axis*(i*75+fmod(310*t,75)+38)
		c.draw_polyline(PackedVector2Array([tip+side*0.37-axis*22,tip,tip-side*0.37-axis*22]),Color("#ffb08b"),3,true)

func draw_body(c: CanvasItem):
	if run == null: return
	var cent = run.centipede
	var full: bool = run.digestion.has_overdrive(run)
	var p: Vector2 = cent.head
	if full or run.elapsed-run.last_grow<0.60:
		for at in cent.segment_positions:
			CombatArt.stamp(c,"haze",at,Vector2.ONE*105,0,Color(GOLD,0.36))
	CombatArt.stamp(c,"haze",p,Vector2.ONE*121,0,Color(GOLD,0.48 if full else 0.26))
	_draw_centipede(c,run.elapsed)
	MealArt.draw_body_bulges(c, run, run.elapsed)

func draw_threats_above_fog(c: CanvasItem):
	if run == null: return
	var vp := get_viewport_rect().size
	for chest in run.chests:
		var dest := world(chest.pos)
		var pin := dest.clamp(Vector2(56,120),vp-Vector2(56,102))
		if pin.distance_to(dest)>28:
			Folio.fit(c,"coffer",pin,39,0,GOLD)
			var dir := pin.direction_to(dest)
			c.draw_line(pin+dir*24,pin+dir*34,GOLD,4,true)
	for it in run.numbers:
		var u: float = 1.0-it.life/(0.61 if it.large else 0.42)
		var p := world(it.pos) - Vector2(0,17+u*(49 if it.large else 36))*zoom
		var sz := roundi((23.0 if it.large else 17.0)*zoom*(1.0+0.13*sin(PI*minf(1.0,u*4))))
		var a := 1.0-smoothstep(0.56,1.0,u)
		var origin := (p - Vector2(86,0)).round()
		c.draw_string_outline(ui_font,origin,it.text,HORIZONTAL_ALIGNMENT_CENTER,172,sz,5,Color("#140e0a",0.93*a))
		c.draw_string(ui_font,origin,it.text,HORIZONTAL_ALIGNMENT_CENTER,172,sz,Color(it.tint,a))
	var cent = run.centipede
	# 触角与武器交叠时，一粒金箭仍能标明头部位置。
	var crown := world(cent.head) + Vector2(0,-50)*zoom
	var tip := PackedVector2Array([crown+Vector2(-8,-7)*zoom,crown+Vector2(8,-7)*zoom,crown+Vector2(0,3)*zoom])
	c.draw_colored_polygon(tip,Color("#ffcb60"))
	c.draw_polyline(PackedVector2Array([tip[0],tip[2],tip[1]]),Color("#372211"),2,true)
	if cent.hp < cent.max_hp*0.995:
		var bar := Rect2(world(cent.head)+Vector2(-30,42)*zoom,Vector2(60,5)*zoom)
		c.draw_rect(bar.grow(1.5),Color("#120b09d9"))
		c.draw_rect(bar,Color("#422d2c"))
		bar.size.x *= maxf(0.0,cent.hp/cent.max_hp)
		c.draw_rect(bar,Color("#ff7770") if cent.hp<33 else Color("#8fe090"))
