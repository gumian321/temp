extends RefCounted
## 铜窟夹层。用独立随机源在既有矿道旁找整块实岩，不改洞厅拓扑和怪群的随机序列。
## 只有实际挖掉的岩格才推进露出程度，弹道也能挖出线索，亲自到达破口才得到奖励。
enum { CART, FOSSIL, WELL, IDOL }
const Hollows = preload("res://scripts/reboot/reboot_hollows.gd")
const Treasure = preload("res://scripts/reboot/reboot_treasure.gd")
const ATTRIBUTES := ["power", "cannon", "life", "haste"]
const VALUES := [Treasure.POWER, Treasure.CANNON, Treasure.LIFE, Treasure.HASTE]
const TITLES := ["遗失的铜斗", "海龙遗骨", "菌髓活泉", "窥渊石祠"]
const COLORS := [Color("#ffbd66"), Color("#fff1c2"), Color("#91f0b6"), Color("#d4a4ff")]
const COLLAPSE := Hollows.Layout.COLLAPSE
const OPEN_RADIUS := 142.0
const PROFILES := [
	[Vector3(-36, -43, 96), Vector3(54, -51, 81), Vector3(-67, 36, 91), Vector3(49, 30, 107)],
	[Vector3(-72, -11, 94), Vector3(1, 14, 105), Vector3(70, 3, 99), Vector3(47, -53, 72)],
	[Vector3(-54, -16, 105), Vector3(37, -43, 83), Vector3(69, 28, 96), Vector3(-36, 57, 81)],
	[Vector3(6, -67, 88), Vector3(-62, 5, 93), Vector3(53, 17, 108), Vector3(-8, 65, 75)],
]
# 掘进记录的是已挖岩格的中心。让判定与实际破口同宽，斜咬到边沿也能揭开脉芯。
const TOUCH := 80.0
const REACH := 134.0
const ECHO_RANGE := 760.0

var hollows := Hollows.new()
var sites: Array[Dictionary] = []
var by_chunk := {}
var exposed: Array[Dictionary] = []
var opening: Array[Dictionary] = []
var found := 0
var kinds := {}
var last_find := {}
var recent_cut := {}
var reserved := PackedVector2Array()
var next_echo := 0.0
var echo_until := 0.0
var lightened_until := -INF
var rng := RandomNumberGenerator.new()

func reset(cave):
	lightened_until = -INF
	sites.clear()
	by_chunk.clear()
	exposed.clear()
	opening.clear()
	kinds.clear()
	last_find = {}
	recent_cut = {}
	reserved.clear()
	found = 0
	echo_until = 0.0
	next_echo = 0.0
	hollows.reset(cave)
	if cave.chamber_xp.is_empty():
		return
	# 外环四座主厅给关卡事件留出空间。中央开场的引导脉只占用已有实体墙。
	reserved = PackedVector2Array(cave.SHRINE_POSITIONS)
	rng.seed = int(cave.layout_seed) ^ 0x1dc0b7
	# 出生洞两条斜向矿脉，其中一条的尽头还接着另一处遗迹。
	var first := rng.randi_range(0, 3)
	_from_air(cave, Vector2.ZERO, Vector2(1, -0.86).normalized(), first, 196.0, true)
	_from_air(cave, Vector2.ZERO, Vector2(-1, 0.86).normalized(), (first + 1) % 4, 198.0, false)
	for room: Vector2 in cave.chamber_xp:
		if room in reserved:
			continue
		_place_near(cave, room, 9, TAU * rng.randf())
	# 长廊两侧也有露头，走捷径时有机会从背后挖穿（适配紧凑化后的走廊段长）。
	for path: PackedVector2Array in cave.routes:
		for i in range(1, path.size()):
			var a := path[i - 1]
			var b := path[i]
			if a.distance_to(b) < 620.0 or rng.randf() < 0.25:
				continue
			var start := a.lerp(b, rng.randf_range(0.38, 0.63))
			var angle := a.angle_to_point(b) + (PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5)
			_place_near(cave, start, 3, angle)

func _place_near(cave, start: Vector2, attempts: int, angle: float):
	var pick := rng.randi_range(0, 3)
	var deep := rng.randf() < 0.23
	for attempt in attempts:
		var axis := Vector2.from_angle(angle + TAU * attempt / attempts)
		if _from_air(cave, start, axis, pick, rng.randf_range(148.0, 205.0), deep):
			return

func _from_air(cave, start: Vector2, axis: Vector2, kind: int, depth: float, linked: bool) -> bool:
	var mouth := Vector2.INF
	for i in range(48, 720, 18):
		var p := start + axis * i
		if cave.original_solid(Vector2i((p / cave.CELL).floor())):
			mouth = p - axis * 14.0
			break
	if not mouth.is_finite():
		return false
	var center: Vector2 = cave.cell_center(Vector2i(((mouth + axis * depth) / cave.CELL).floor()))
	if not _clear_of_landmarks(cave, center, 420.0):
		return false
	for d in range(20, int(depth), 30):
		if not cave.original_solid(Vector2i(((mouth + axis * d) / cave.CELL).floor())):
			return false
	var index := _place(cave, mouth, center, kind, -1)
	if linked:
		# 内层从已出土的岩室边缘开始，有自己的脉芯和另一次奖励。
		for turn in [0.0, 0.87, -0.87, 0.66, -0.66, 1.04, -1.04]:
			var branch := axis.rotated(turn)
			var target: Vector2 = cave.cell_center(Vector2i(((center + branch * 332.0) / cave.CELL).floor()))
			if _clear_of_landmarks(cave, target, 314.0):
				var next := _place(cave, center + branch * (OPEN_RADIUS - 8), target, (kind + rng.randi_range(1, 3)) % 4, index)
				sites[index].child = next
				break
	return true

func _clear_of_landmarks(cave, p: Vector2, spacing: float) -> bool:
	if hollows.occupied(p):
		return false
	if not cave.bounds.grow(-284).has_point(p) or p.length() < 476.0:
		return false
	for hall: Vector2 in reserved:
		if hall.distance_squared_to(p) < 500.0 ** 2:
			return false
	for v in cave.vaults:
		if p.distance_squared_to(v.pos) < 405.0 ** 2 or p.distance_squared_to(v.gate_pos) < 365.0 ** 2:
			return false
	for ap in cave.alarm_pockets:
		if p.distance_squared_to(ap.pos) < 425.0 ** 2:
			return false
	if p.distance_squared_to(cave.MERCHANT_POS) < 430.0 ** 2:
		return false
	for site: Dictionary in sites:
		if p.distance_squared_to(site.pos) < spacing * spacing:
			return false
	# 采样岩层中心和外缘，避免把未挖开的藏宝室摆在已有空地上。
	if not cave.original_solid(Vector2i((p / cave.CELL).floor())):
		return false
	for i in 8:
		var sample := p + Vector2.from_angle(TAU * i / 8.0) * 104.0
		if not cave.original_solid(Vector2i((sample / cave.CELL).floor())):
			return false
	return true

func _place(cave, mouth: Vector2, at: Vector2, kind: int, parent: int) -> int:
	var depth := mouth.distance_to(at)
	# 岩室出土后还会留在身后。尽量让同一画面里的下一处发现换一个轮廓。
	var proximity := [INF, INF, INF, INF]
	for site: Dictionary in sites:
		proximity[site.kind] = minf(proximity[site.kind], at.distance_squared_to(site.pos))
	if proximity[kind] < 792.0 ** 2:
		var preferred := kind
		for k in range(1, 4):
			var other := (preferred + k) % 4
			if proximity[other] > proximity[kind]:
				kind = other
			if proximity[kind] >= 792.0 ** 2:
				break
	var record := {"pos": at, "mouth": mouth, "kind": kind, "depth": depth,
		"parent": parent, "child": -1, "phase": rng.randf_range(0.0, 17.0),
		"gap": depth, "face": mouth, "progress": 0.0, "hit": -10.0,
		"cracks": PackedVector2Array(),
		"ready": false, "opened": false, "when": -10.0, "reward": "",
		"coins": rng.randi_range(20, 32) + (10 if parent >= 0 else 0)}
	sites.append(record)
	var begin: Vector2i = cave.chunk_id(Vector2i(((at - Vector2.ONE * depth) / cave.CELL).floor()))
	var end: Vector2i = cave.chunk_id(Vector2i(((at + Vector2.ONE * depth) / cave.CELL).floor()))
	for y in range(begin.y, end.y + 1):
		for x in range(begin.x, end.x + 1):
			var key := Vector2i(x, y)
			if not by_chunk.has(key):
				by_chunk[key] = []
			by_chunk[key].append(record)
	return sites.size() - 1

func excavated(cave, opened: Array, t: float):
	if by_chunk.is_empty():
		return
	for block: Dictionary in opened:
		var cell: Vector2i = block.cell
		var key: Vector2i = cave.chunk_id(cell)
		if not by_chunk.has(key):
			continue
		var pos: Vector2 = cave.cell_center(cell)
		for site: Dictionary in by_chunk[key]:
			if site.opened:
				continue
			var gap := pos.distance_to(site.pos)
			# 一枚弹可以先打通更深但不相连的格子。每个入口都记录到真正接近为止。
			if gap <= TOUCH:
				site.cracks.append(pos)
			if gap >= site.gap:
				continue
			site.hit = t
			site.gap = gap
			site.face = pos
			site.progress = clampf(inverse_lerp(site.depth, TOUCH, gap), 0.0, 1.0)
			if site.progress > 0.18:
				recent_cut = site
			if gap <= TOUCH and not site.ready:
				site.ready = true
				exposed.append(site)

func step(run):
	var t := float(run.elapsed)
	if not run.sonar_waves.is_empty() and t >= next_echo:
		echo_until = maxf(echo_until, t + 3.2)
		next_echo = t + 1.18
	# 等当前咬掘或弹道更新结束再改地形，避免在开采回调中递归切岩。
	for i in range(opening.size() - 1, -1, -1):
		var site: Dictionary = opening[i]
		if t - site.when >= 0.14:
			run.cave.reveal_bed(site.pos, PROFILES[site.kind], COLLAPSE)
			opening.remove_at(i)
	var head: Vector2 = run.centipede.head
	# 快咬穿脉芯时先保留经验。只为虫头附近的这次掘进让出动画时间，
	# 远处的自动武器命中、后续走开或原地停留不会无限推迟升级。
	if not recent_cut.is_empty():
		# 冲刺会先凿通整段矿脉，虫头要再跑几帧才能到脉芯。
		var at_mouth: bool = (run.centipede.is_dashing() or run.centipede.was_dashing) and head.distance_squared_to(recent_cut.mouth) < 105.0 ** 2
		if at_mouth or head.distance_squared_to(recent_cut.face) < 170.0 ** 2:
			run.next_choice_at = maxf(run.next_choice_at, float(recent_cut.hit) + 0.72)
		recent_cut = {}
	for i in range(exposed.size() - 1, -1, -1):
		var site: Dictionary = exposed[i]
		if head.distance_squared_to(site.pos) > REACH * REACH:
			continue
		if not _can_reach(run.cave, head, site.cracks):
			continue
		exposed.remove_at(i)
		site.opened = true
		site.when = t
		opening.append(site)
		run.cave.carve_circle(site.pos, TOUCH, COLLAPSE)
		found += 1
		kinds[site.kind] = true
		site.reward = _reward(run, site)
		last_find = site
		run.next_choice_at = maxf(run.next_choice_at, t + 2.40)
		run.shake(0.26)
		break
	hollows.step(run)

func _can_reach(cave, head: Vector2, cracks: PackedVector2Array) -> bool:
	for p in cracks:
		if cave.wall_hit(head, p, 0.0).is_empty():
			return true
	return false

static func preview(kind: int) -> String:
	return Treasure.benefit(ATTRIBUTES[kind], VALUES[kind])

func _reward(run, site: Dictionary) -> String:
	var cent = run.centipede
	cent.treasure.grant(cent, ATTRIBUTES[site.kind], VALUES[site.kind])
	if run.has_method("_unlock_compendium"):
		run._unlock_compendium("discoveries", ATTRIBUTES[site.kind])
	if int(site.kind) == WELL and run.cave != null and run.cave.has_method("register_wet_pool"):
		run.cave.register_wet_pool(site.pos, 136.0)
	match int(site.kind):
		CART:
			var coins := roundi(float(site.coins) * float(cent.stats.get("copper_bonus", 1.0)))
			run.copper_earned += coins
			for gem: Dictionary in run.gems:
				if Vector2(gem.pos).distance_squared_to(site.pos) < 650.0 ** 2:
					gem.magnetized = true
			return "铜币 +%d  ·  吸回附近掉落" % coins
		FOSSIL:
			run.rerolls_left += 1
			cent.dash_charges = cent.dash_max_charges
			cent.dash_recharge_timer = 0.0
			return "重投 +1  ·  冲刺回满"
		WELL:
			var before := float(cent.hp)
			cent.heal(32.0)
			var healed := float(cent.hp) - before
			var shield := float(cent.temp_shield)
			cent.add_temp_shield(32.0 - healed, 0.65)
			lightened_until = maxf(lightened_until, run.elapsed + 6.0)
			var label := "回复 %d" % roundi(healed) if healed >= 0.5 else ""
			if cent.temp_shield > shield + 0.5:
				label += ("  " if label != "" else "") + "护盾 +%d" % roundi(cent.temp_shield - shield)
			return label + ("  ·  " if label != "" else "") + "疾行 6 秒"
		IDOL:
			cent.coil_charge = cent.coil_max
			var erased: int = run.clear_enemy_bullets_in_radius(site.pos, 610.0)
			echo_until = float(run.elapsed) + 8.0
			if erased > 0:
				return "盘绕回满  ·  清除 %d 枚敌弹" % erased
			return "盘绕回满  ·  照见暗脉"
	return ""
