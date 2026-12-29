extends RefCounted
## 战斗预警。地面底色和雾上细边共用一批实例，只有攻击判定决定大小。
const Enemies = preload("res://scripts/reboot/reboot_enemies.gd")
const Hunt = preload("res://scripts/four_pillars/pillar_hunt.gd")
const PAINT = preload("res://assets/rogue_warnings/painted_telegraphs.png")
const INK = preload("res://shaders/reboot_warnings.gdshader")
enum { DISK, LANE, FAN, WAVE }

var zones: Array[Dictionary] = []
var instances := MultiMesh.new()
var materials: Array[ShaderMaterial] = []

func mount(layer: CanvasItem):
	materials.clear()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	instances.transform_format = MultiMesh.TRANSFORM_2D
	instances.use_custom_data = true
	instances.use_colors = true
	instances.mesh = quad
	for rim in [false, true]:
		var ink := ShaderMaterial.new()
		ink.shader = INK
		ink.set_shader_parameter("rim_only", rim)
		materials.append(ink)
		var sprite := MultiMeshInstance2D.new()
		sprite.name = "DangerRims" if rim else "DangerGround"
		sprite.z_index = 3 if rim else 0
		sprite.texture = PAINT
		sprite.multimesh = instances
		sprite.material = ink
		layer.add_child(sprite)

func sync(run, view: Rect2):
	collect(run, view)
	for ink in materials:
		ink.set_shader_parameter("seconds", float(run.elapsed))
	if instances.instance_count < zones.size():
		instances.instance_count = maxi(16, nearest_po2(zones.size()))
	instances.visible_instance_count = zones.size()
	for i in zones.size():
		var z := zones[i]
		var size := Vector2.ONE * (float(z.radius) + 5.0) * 2.0
		if z.shape == LANE:
			size.x += 2.0 * z.extent
		instances.set_instance_transform_2d(i, Transform2D(z.angle, size, 0.0, z.pos))
		instances.set_instance_custom_data(i, Color(z.radius, z.extent, z.ready, z.shape))
		instances.set_instance_color(i, Color(1, 1, 1, z.alpha))

# extent 分别是直线半长、扇形半角或波环内半径。所有距离均为世界像素。
func _zone(at: Vector2, radius: float, ready: float, shape := DISK, extent := 0.0, angle := 0.0, alpha := 1.0):
	zones.append({"shape":shape, "pos":at, "angle":angle, "radius":radius, "extent":extent,
		"ready":clampf(ready, 0.0, 1.0), "alpha":alpha})

func _lane(a: Vector2, b: Vector2, radius: float, ready: float, alpha := 1.0):
	_zone((a + b) * 0.5, radius, ready, LANE, a.distance_to(b) * 0.5, a.angle_to_point(b), alpha)

func collect(run, view: Rect2):
	zones.clear()
	var mgr = run.enemy_mgr
	for w in mgr.warnings:
		_zone(w.pos, w.radius, 1.0 - float(w.life) / float(w.max_life))
	for web in mgr.webs:
		_zone(web.pos, web.radius, 0.0, DISK, 0.0, 0.0, 0.74)
	var near := view.grow(730.0)
	for e in mgr.enemies:
		if e.state == "chase" and e.kind != "lantern_moth":
			continue
		if e.hp <= 0 or e.get("away", false) or e.has("shrine") or e.has("prey") or not near.has_point(e.pos):
			continue
		if e.kind == "lantern_moth":
			if e.skill_cd <= 0 and e.pinned_timer <= 0 and not e.get("fixed", false) and e.get("suspended_until", 0.0) <= run.elapsed:
				_zone(e.pos, Enemies.LAMP_RANGE, e.lock_meter, FAN, Enemies.LAMP_HALF, e.cone_angle)
		elif e.state != "stalk":
			_actor(run, e)
	_pin_lines(mgr.specimen_pins)
	for beam in mgr.sweep_beams:
		_lane(beam.from, beam.to, Enemies.BLADE_RADIUS, 1.0, float(beam.life) / float(beam.max_life))
	if run.hunt != null:
		_pillars(run.hunt, run.elapsed, "ink" in run)

func _actor(run, e: Dictionary):
	var at: Vector2 = e.pos
	var dir: Vector2 = e.charge_dir
	var time := float(e.state_timer)
	var ready := 1.0 - time / float(e.get("windup_time", 1.0))
	var contact := float(e.radius) + Enemies.CONTACT_PAD
	match e.state:
		"hop_windup", "hop":
			var aiming: bool = e.state == "hop_windup"
			var heading := at.direction_to(run.centipede.head) if aiming else Vector2(e.hop_dir)
			# 跳跃中段越过虫头不会受伤，只标示下降至接触高度后扫过的短段。
			var remaining := Enemies.HOP_TIME if aiming else time
			var low := Enemies.HOP_TIME * asin(Enemies.HOP_CLEARANCE / Enemies.HOP_HEIGHT) / PI
			var landing := at + heading * Enemies.HOP_SPEED * maxf(0.0, remaining - low)
			var end := at + heading * Enemies.HOP_SPEED * remaining
			if run.cave != null:
				landing = run.cave.move(at, landing, e.radius)
				end = run.cave.move(at, end, e.radius)
			_lane(landing, end, contact, ready if aiming else 1.0)
		"snip_windup":
			_zone(Enemies.snip_point(e, run.cave), Enemies.SNIP_RADIUS, ready)
		"roll_burst", "pin_windup", "pin_lunge":
			var rolling: bool = e.state == "roll_burst"
			var aiming: bool = e.state == "pin_windup"
			var speed := Enemies.roll_speed(e) if rolling else Enemies.PIN_SPEED
			var end := at + dir * speed * (Enemies.PIN_TIME if aiming else time)
			if run.cave != null:
				end = run.cave.move(at, end, e.radius)
			_lane(at, end, contact if rolling else Enemies.PIN_REACH, ready if aiming else 1.0)
		"windup", "charge_windup", "charge":
			var boss: bool = e.kind == "boss_ironjaw"
			var speed := Enemies.boss_charge_speed(e) if boss else Enemies.RAM_SPEED
			var duration := Enemies.boss_charge_time(e) if boss else Enemies.RAM_TIME
			var charging: bool = e.state == "charge"
			var end := at + dir * speed * (time if charging else duration)
			_lane(at, _charge_end(run.cave, e, end, boss), contact, 1.0 if charging else ready)
		"shear_windup":
			_zone(at, Enemies.SHEAR_RADIUS, ready, FAN, Enemies.SHEAR_HALF, dir.angle())
		"hall_shear_windup", "hall_shear":
			if e.state == "hall_shear":
				ready = 1.0
			for side in [1.0, -1.0]:
				var axis := Vector2.from_angle(e.sweep_angle) * float(side)
				_lane(at + axis * Enemies.BLADE_START, at + axis * Enemies.BLADE_END, Enemies.BLADE_RADIUS, ready)

# 只查询碰撞，蓄力时不能调用会撞破石柱或大门的实际攻击方法。
static func _charge_end(cave, e: Dictionary, end: Vector2, boss: bool) -> Vector2:
	if cave == null:
		return end
	var at: Vector2 = e.pos
	var hit: Dictionary = cave.wall_hit(at, end, e.radius)
	if not hit.is_empty():
		end = hit.position
	var blocks: Array = cave.arena_pillars if boss else cave.vaults
	for block in blocks:
		if (boss and not block.intact) or (not boss and block.opened):
			continue
		var p: Vector2 = block.pos if boss else block.gate_pos
		var radius: float = block.radius + e.radius + Enemies.CONTACT_PAD if boss else Hunt.Terrain.VAULT_GATE_RADIUS + Enemies.RAM_BREACH
		if at.distance_squared_to(p) <= radius * radius:
			return at
		var fraction := Geometry2D.segment_intersects_circle(at, end, p, radius)
		if fraction >= 0.0:
			end = at.lerp(end, fraction)
	return end

func _pin_lines(pins: Array):
	var triads := {}
	for pin in pins:
		if pin.kind == "boss_triad":
			if not triads.has(pin.triad_id):
				triads[pin.triad_id] = []
			triads[pin.triad_id].append(pin)
	# 击碎一根只剩一条边，再碎一根立即撤销，三角形中间始终安全。
	for group: Array in triads.values():
		for i in group.size():
			for j in range(i + 1, group.size()):
				var pin: Dictionary = group[i]
				_lane(pin.pos, group[j].pos, Enemies.BLADE_RADIUS, 1.0 - float(pin.life) / float(pin.max_life))

func _pillars(hunt: Hunt, now: float, drawn_in_world := false):
	var tunnel: Dictionary = hunt.tide.tunnel
	if not tunnel.is_empty():
		_zone(tunnel.pos, tunnel.radius, (now - tunnel.start) / tunnel.delay)
	for h in hunt.hazards:
		var age := now - float(h.start)
		var active := age - float(h.wind)
		if h.hit or age < 0.0 or active > h.duration:
			continue
		var radius := Hunt.hit_radius(h)
		var ready := age / maxf(0.001, h.wind)
		match h.shape:
			"bolt":
				_lane(h.a, h.b, radius, ready)
			"dash":
				var current := Vector2(h.a).lerp(h.b, maxf(0.0, active) / float(h.duration))
				_lane(current, h.b, radius, ready)
			"fire":
				_zone(h.a, radius, ready)
			"wave":
				if drawn_in_world: continue
				var front := hunt.wave_radius(active)
				_zone(h.a, front + radius, ready, WAVE, maxf(0.0, front - radius))
