extends "res://scripts/open_mine/mine_terrain.gd"
## 第 1 关「淘汰铜窟」快节奏吸血鬼幸存者可挖矿洞：宽阔环形主道、软铜矿脉、古裂秘宝室、四方镇柱与中央裁断场。

signal vault_breached(vault_id: String, pos: Vector2)
signal alarm_crystal_broken(site_id: String, pos: Vector2)
signal jaw_struck(ore_hit: bool)

const PIT_BOUNDS := Rect2(-5050, -3850, 10100, 7700)
const SHRINE_POSITIONS := [Vector2(3420, 0), Vector2(0, 2380), Vector2(-3420, 0), Vector2(0, -2380)]
const BOSS_ARENA_CENTER := Vector2.ZERO
const BOSS_ARENA_RADIUS := 620.0
const MERCHANT_POS := Vector2(-1380, -1320)
const VAULT_GATE_RADIUS := 95.0
const CLAMP_TIME := 0.050

# 只记录虫头的这次接触。远处弹道和夹层坍塌也会写 mining_surface。
var jaw_load := 0.0
var jaw_contact := Vector2.ZERO
var jaw_axis := Vector2.RIGHT
var struck_at := -1.0
var struck_point := Vector2.ZERO
var struck_axis := Vector2.RIGHT
var struck_ore := false
var struck_dash := false

var spec := {"id": "copper_pit", "theme": "copper", "title": "淘汰铜窟"}
var vaults: Array[Dictionary] = []
var alarm_pockets: Array[Dictionary] = []
var arena_pillars: Array[Dictionary] = []
var arena_open := false
var wet_pools: Array[Dictionary] = []
var routes: Array[PackedVector2Array] = []
var chamber_xp: Dictionary[Vector2, int] = {}
var can_break_vault_gates := false
var can_break_alarm_crystals := true
var pillar_rects: Array[Rect2] = []

func _init(seed_hint: int = 20261222):
	super(0, seed_hint & 0x7fffffff)
	fast_bites = false
	bite_rate = 1.25
	bite_depth = 1.85
	drill_upgrade = 2
	blast_upgrade = 2
	_build_layout(0)
	reset_cave(true, layout_seed)

func _build_layout(_which: int):
	bounds = PIT_BOUNDS
	geology.seed = layout_seed & 0x7fffffff
	geology.frequency = 0.0022
	sites.clear()
	habitats.clear()
	vaults.clear()
	alarm_pockets.clear()
	arena_pillars.clear()
	arena_open = false
	wet_pools.clear()
	rooms_by_chunk.clear()
	paths_by_chunk.clear()
	routes.clear()
	chamber_xp.clear()
	ore_by_chunk.clear()

	# 中央十字主轨连接三圈紧凑矿道（保留出生洞与决战厅周围实岩厚度，外环与四柱跨度紧凑化）。
	_add_room(Vector2.ZERO, Vector2(360, 290))
	sites.append({"id": "spawn", "title": "弃置囚笼口", "pos": Vector2.ZERO, "kind": "camp"})
	var inner := PackedVector2Array([
		Vector2(0, -850), Vector2(850, -655), Vector2(1140, 0), Vector2(850, 655),
		Vector2(0, 850), Vector2(-850, 655), Vector2(-1140, 0), Vector2(-850, -655),
	])
	var middle := PackedVector2Array([
		Vector2(0, -1580), Vector2(1380, -1320), Vector2(1980, 0), Vector2(1380, 1320),
		Vector2(0, 1580), Vector2(-1380, 1320), Vector2(-1980, 0), MERCHANT_POS,
	])
	var outer := PackedVector2Array([
		SHRINE_POSITIONS[3], Vector2(2020, -2280), Vector2(3180, -1600), SHRINE_POSITIONS[0],
		Vector2(3180, 1600), Vector2(2020, 2280), SHRINE_POSITIONS[1], Vector2(-2020, 2280),
		Vector2(-3180, 1600), SHRINE_POSITIONS[2], Vector2(-3180, -1600), Vector2(-2020, -2280),
	])
	_ring(inner, Vector2(340, 270), 145.0, 36)
	_ring(middle, Vector2(420, 336), 174.0, 64)
	_ring(outer, Vector2(480, 372), 198.0, 96)
	rail_points = PackedVector2Array([outer[9], middle[6], inner[6], Vector2.ZERO, inner[2], middle[2], outer[3]])
	_route(rail_points, 154.0)
	_route(PackedVector2Array([outer[0], middle[0], inner[0], Vector2.ZERO, inner[4], middle[4], outer[6]]), 136.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	for i in [1, 3, 5, 7]:
		_route(PackedVector2Array([inner[i], middle[i]]), 130.0)
		# 每一象限的斜向捷径，都能直接到达外环的一个大洞厅。
		var fork: int = [1, 4, 7, 10][i / 2] + rng.randi_range(0, 1)
		_route(PackedVector2Array([middle[i], outer[fork]]), 132.0)
		var side := Vector2(signf(middle[i].x), signf(middle[i].y))
		var hollow := Vector2(2560, 840) * side
		_add_room(hollow, Vector2(352, 294))
		_route(PackedVector2Array([middle[2 if i < 4 else 6], hollow, Vector2(3180, 1600) * side]), 146.0)

	for i in SHRINE_POSITIONS.size():
		var spot: Vector2 = SHRINE_POSITIONS[i]
		_add_room(spot, Vector2(580, 508))
		sites.append({"id": "seal_%d" % i, "title": ["东 · 雷脊龙螈柱", "南 · 炽羽蛾皇柱", "西 · 断钢猎虎柱", "北 · 玄甲重鳌柱"][i], "pos": spot, "kind": "shrine"})
	sites.append({"id": "boss_arena", "title": "裁断角斗场", "pos": BOSS_ARENA_CENTER, "kind": "den"})
	for offset in [Vector2(-285,-246), Vector2(285,-246), Vector2(-285,246), Vector2(285,246)]:
		arena_pillars.append({"id": "pillar_%d" % arena_pillars.size(),
			"pos": BOSS_ARENA_CENTER + offset, "radius": 52.0, "intact": true})
	sites.append({"id": "ling_shop", "title": "铃的黑市洞窟", "pos": MERCHANT_POS, "kind": "station"})

	# 从大洞厅边缘向外延伸短支路，古裂门横断支路，开门后可直接进入密室。
	_vault("vault_north", "北壁遗蜕密室", outer[0], Vector2.UP)
	_vault("vault_south", "南壁遗蜕密室", outer[6], Vector2.DOWN)
	_vault("vault_west", "西矿标本暗窖", outer[9], Vector2.LEFT)
	_vault("vault_ne", "冷凝标本库", outer[2], Vector2.RIGHT)
	_vault("vault_sw", "废炉遗蜕仓", outer[8], Vector2.LEFT)
	_crystal("crystal_ne", "东北警报晶腔", middle[1])
	_crystal("crystal_sw", "西南警报晶腔", middle[5])
	_crystal("crystal_se", "东南警报晶腔", middle[3])
	_crystal("crystal_nw", "北井警报晶腔", outer[11])
	_crystal("crystal_east", "东井警报晶腔", outer[4])

	# 让铜脉沿走廊外壁露头，横穿矿区时也能看到可供冲刺开采的矿点。
	for route in routes:
		for i in range(1, route.size()):
			var a := route[i - 1]
			var b := route[i]
			var offset := (b - a).normalized().orthogonal() * rng.randf_range(180, 220)
			if rng.randi() % 2:
				offset = -offset
			_add_vein(a.lerp(b, 0.22) + offset, a.lerp(b, 0.78) + offset, 56.0)
	_add_vein(Vector2(-360,-345), Vector2(360,-335), 48.0)
	_add_vein(Vector2(-360,345), Vector2(360,335), 48.0)

	# 洞厅潮湿水洼导电区（与 FernBeds 的 damp 水洼对齐，无渲染时也可在纯逻辑局内导电）
	register_wet_pool(Vector2(-179, -136), 148.0)
	var wet_idx := 0
	for center: Vector2 in chamber_xp:
		var c_scale := 1.0 if chamber_xp[center] < 64 else 1.27
		for side_i in [-1, 1]:
			if (wet_idx + side_i) % 4 == 0:
				var ang := (0.74 if (wet_idx + side_i) % 3 != 0 else 1.92) + (PI if side_i == -1 else 0.0)
				var pool_at := center + Vector2.from_angle(ang) * 186.0 * c_scale
				register_wet_pool(pool_at, 146.0 * c_scale)
		wet_idx += 1

func register_wet_pool(pos: Vector2, radius: float = 148.0):
	for existing in wet_pools:
		if Vector2(existing.pos).distance_squared_to(pos) < 64.0 * 64.0:
			existing.radius = maxf(float(existing.radius), radius)
			return
	wet_pools.append({"pos": pos, "radius": radius, "cd_until": -10.0})

func _route(points: PackedVector2Array, width: float):
	routes.append(points)
	for i in range(1, points.size()):
		_add_path(points[i - 1], points[i], width)

func _ring(points: PackedVector2Array, extent: Vector2, width: float, xp: int):
	for point in points:
		_add_room(point, extent)
		chamber_xp[point] = xp
	var loop := points.duplicate()
	loop.append(points[0])
	_route(loop, width)

func _vault(id: String, title: String, entrance: Vector2, axis: Vector2):
	var gate := entrance + axis * (480.0 if axis.x == 0 else 560.0)
	var pos := gate + axis * 260.0
	_add_room(pos, Vector2(202, 152))
	_add_path(entrance, pos, 76.0)
	vaults.append({"id": id, "title": title, "pos": pos, "gate_pos": gate,
		"gate_rect": Rect2(gate - Vector2.ONE * 100.0, Vector2.ONE * 200.0),
		"opened": false, "looted": false})
	sites.append({"id": id, "title": title, "pos": pos, "kind": "vault"})

func _crystal(id: String, title: String, pos: Vector2):
	alarm_pockets.append({"id": id, "title": title, "pos": pos, "triggered": false})
	sites.append({"id": id, "title": title, "pos": pos, "kind": "crystal"})
	_add_vein(pos + Vector2(-410, 320), pos + Vector2(410, 320), 96.0)

# 开场两条暗脉恰好穿过撞柱。四印破除才立柱，已结算的矿石不刷新。
func open_final_arena():
	if arena_open:
		return
	arena_open = true
	for rock in arena_pillars:
		restore_pillar_rock(rock)
	var cuts := {}
	var grains: Array[Vector2] = []
	_collect_grains(BOSS_ARENA_CENTER, BOSS_ARENA_RADIUS, cuts, grains)
	if not grains.is_empty():
		bite_serial += 1
		_apply_grains(cuts, BOSS_ARENA_CENTER, "four_seals")

func restore_pillar_rock(rock: Dictionary):
	rock.intact = true
	var center: Vector2 = rock.pos
	var radius := float(rock.radius)
	var reach := Vector2.ONE * (radius + CELL)
	var low := Vector2i(((center - reach) / CELL).floor())
	var high := Vector2i(((center + reach) / CELL).floor())
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var cell := Vector2i(x, y)
			if cell_center(cell).distance_squared_to(center) > (radius + 6.0) ** 2:
				continue
			var data := chunk_at(chunk_id(cell))
			var idx := cell_index(cell)
			data.solid[idx] = 1
			data.damage.erase(idx)
			if data.has("grain_cuts"):
				data.grain_cuts.erase(idx)
			data.version += 1
			data.damage_version += 1
			geometry.erase(cell)
			var patch := Vector2i((Vector2(cell) / DRAW_PATCH).floor())
			patch_versions[patch] = int(patch_versions.get(patch, 0)) + 1
	# 普通开采只会减少岩石，立柱会使之前缓存的空地重新变成实体。
	free_regions.clear()
	blocked_free_regions.clear()
	clear_points.clear()
	clear_point_count = 0
	clear_point_ring.clear()
	clear_point_cursor = 0
	nav_clear_certificates.clear()
	invalidate_excavation(Rect2i(low, high - low + Vector2i.ONE), center)

func _protected_pillar(p: Vector2) -> bool:
	if arena_open and p.length_squared() < BOSS_ARENA_RADIUS ** 2:
		for rock in arena_pillars:
			if rock.intact and p.distance_squared_to(rock.pos) <= float(rock.radius) ** 2:
				return true
	return false

func original_solid(cell: Vector2i) -> bool:
	var p := cell_center(cell)
	if not bounds.grow(-72.0).has_point(p):
		return true
	# 把未来撞柱的位置填成普通实岩，开局同样能挖。
	for pillar in arena_pillars:
		if p.distance_squared_to(pillar.pos) <= float(pillar.radius) * float(pillar.radius):
			return true
	# 密室古裂门初始封闭
	for v in vaults:
		if v.gate_rect.has_point(p):
			return true
	return super.original_solid(cell)

func hard_rock(cell: Vector2i) -> bool:
	var p := cell_center(cell)
	if not bounds.grow(-110.0).has_point(p):
		return true
	for v in vaults:
		if not v.opened and v.gate_rect.has_point(p):
			return true
	return false

func rock_tier(cell: Vector2i) -> int:
	var p := cell_center(cell)
	if not bounds.grow(-110.0).has_point(p):
		return 2
	for v in vaults:
		if not v.opened and v.gate_rect.has_point(p):
			return 1
	return 0

func can_excavate(cell: Vector2i) -> bool:
	var p := cell_center(cell)
	if not bounds.grow(-110.0).has_point(p) or _protected_pillar(p):
		return false
	for v in vaults:
		if not v.opened and v.gate_rect.has_point(p):
			return can_break_vault_gates
	return true

func durability(cell: Vector2i) -> int:
	if hard_rock(cell):
		return 4 if can_break_vault_gates else 99
	return 2 if original_ore(cell) > 0 else 1

func mining_yield(cell: Vector2i, _requested: int) -> int:
	var data := chunk_at(chunk_id(cell))
	var idx := cell_index(cell)
	if data.paid.has(idx):
		return 0
	return 1

func carve_circle(center: Vector2, radius: float, source: String = "blast", allow_hard: bool = false) -> int:
	var cuts := {}
	var grains: Array[Vector2] = []
	var filter := func(cell: Vector2i) -> bool:
		var p := cell_center(cell)
		if not bounds.grow(-110.0).has_point(p):
			return false
		if allow_hard:
			return not _protected_pillar(p)
		return can_excavate(cell)
	_collect_grains(center, radius, cuts, grains, Vector2.ZERO, filter)
	if grains.is_empty():
		return 0
	var before: int = int(removed_count)
	mining_surface = center
	mining_point = center
	mining_normal = Vector2.UP
	bite_serial += 1
	_apply_grains(cuts, center, source)
	_scatter_chips(grains, 14)
	_check_landmarks_after_carve(center, radius, source)
	return removed_count - before

func open_pursuit_path(head: Vector2, spot: Vector2, radius: float) -> bool:
	# 玩家钻进窄巷时，首领从软岩打出一条连到虫头的短路。整段只刷新一次碰撞。
	# 即使玩家已有开门能力，追击也不能替玩家破门、打碎警晶或开启宝藏。
	var cuts := {}
	var grains: Array[Vector2] = []
	var soft := func(cell: Vector2i) -> bool: return not hard_rock(cell) and can_excavate(cell)
	for i in range(1, 7):
		if hard_rock(Vector2i((head.lerp(spot, i / 6.0) / CELL).floor())):
			return false
	for i in range(1, 5):
		_collect_grains(head.lerp(spot, i / 4.0), radius + 36.0, cuts, grains, Vector2.ZERO, soft)
	if not cuts.is_empty():
		bite_serial += 1
		_apply_grains(cuts, spot, "pursuit")
		_scatter_chips(grains, 14)
	return not wall_blocked(spot, radius) and wall_hit(head, spot, 9.0).is_empty()

func reveal_bed(center: Vector2, profile: Array, source: String, stencil: Dictionary = {}):
	# 数段互相咬合的岩层共用一次网格与寻路刷新，所有采样仍走可开采检查。
	var cuts := {}
	var grains: Array[Vector2] = []
	if not stencil.is_empty():
		var base := Vector2i((center / CELL).floor())
		for offset: Vector2i in stencil:
			var cell := base + offset
			if can_excavate(cell):
				cuts[cell] = stencil[offset]
	for piece: Vector3 in profile:
		_collect_grains(center + Vector2(piece.x, piece.y), piece.z, cuts, grains)
	if cuts.is_empty():
		return
	bite_serial += 1
	_apply_grains(cuts, center, source)
	_scatter_chips(grains, 17)

func try_breach_vault_at(pos: Vector2, radius: float = 115.0) -> Dictionary:
	for v in vaults:
		if v.opened:
			continue
		if pos.distance_to(v.gate_pos) <= radius + VAULT_GATE_RADIUS:
			v.opened = true
			carve_circle(v.gate_pos, 128.0, "vault_breach", true)
			vault_breached.emit(str(v.id), v.pos)
			return v
	return {}

func try_smash_pillar_at(pos: Vector2, radius: float = 92.0) -> Dictionary:
	for pillar in arena_pillars:
		if not pillar.intact:
			continue
		if pos.distance_to(pillar.pos) <= float(pillar.radius) + radius:
			pillar.intact = false
			carve_circle(pillar.pos, float(pillar.radius) + 36.0, "pillar_smash", true)
			return pillar
	return {}

# 以实际弹道和扫过的扇形检测主动招式，避免高速弹越过晶体或近战隔墙触发。
func try_break_alarm_crystal_along(start: Vector2, end: Vector2, width: float, half_angle := 0.0):
	var axis := end - start
	if axis.length_squared() < 0.001:
		return
	for ap in alarm_pockets:
		if ap.triggered:
			continue
		var edge := axis
		if half_angle > 0.0:
			edge = axis.rotated(clampf(axis.angle_to(ap.pos - start), -half_angle, half_angle))
		var point := Geometry2D.get_closest_point_to_segment(ap.pos, start, start + edge)
		if point.distance_squared_to(ap.pos) <= (width + 56.0) ** 2 and wall_hit(start, ap.pos, 1.0).is_empty():
			try_break_alarm_crystal_at(point, width)

func try_break_alarm_crystal_at(pos: Vector2, radius: float = 110.0) -> Dictionary:
	if not can_break_alarm_crystals:
		return {}
	for ap in alarm_pockets:
		if ap.triggered:
			continue
		if pos.distance_to(ap.pos) <= radius + 56.0:
			ap.triggered = true
			carve_circle(ap.pos, 84.0, "crystal_smash", false)
			alarm_crystal_broken.emit(str(ap.id), ap.pos)
			return ap
	return {}

func _check_landmarks_after_carve(center: Vector2, radius: float, source: String = "blast"):
	for v in vaults:
		if not v.opened and can_break_vault_gates and center.distance_to(v.gate_pos) <= radius + 82.0:
			v.opened = true
			carve_circle(v.gate_pos, 122.0, "vault_breach", true)
			vault_breached.emit(str(v.id), v.pos)
	if can_break_alarm_crystals and source in ["blast", "crystal_smash", "chomp", "maw", "furnace_blast"]:
		for ap in alarm_pockets:
			if not ap.triggered and center.distance_to(ap.pos) <= radius + 125.0:
				ap.triggered = true
				alarm_crystal_broken.emit(str(ap.id), ap.pos)

func check_player_landmarks(_player_pos: Vector2):
	# 警报晶腔不再因路过 185px 强行踩雷，改为由冲刺或主动招式主动击碎触发挑战。
	pass

func dig(point: Vector2, intent: Vector2, facing: Vector2, radius: float, dt: float, strong := false):
	var hit := _begin_dig(point, intent, facing, radius, dt)
	if hit.is_empty():
		jaw_load = 0.0
		return
	jaw_contact = mining_surface
	jaw_axis = intent.normalized()
	# 掉帧时仍留一帧张颚，正常帧率下接触 50 ms 就切开。
	jaw_load = minf(1.0, jaw_load + minf(0.8, dt / CLAMP_TIME))
	if jaw_load < 0.999 or bite_timer > 0.0:
		return
	var cell: Vector2i = hit.cell
	var resistance := float(durability(cell)) / bite_damage(cell, strong)
	var depth := minf(radius * 2.0, (15.0 + 5.0 / (1.0 + resistance * 0.55)) * bite_depth)
	# 颚尖切前沿，颚根扫清卡住脸颊的斜角。两者一次提交，重叠格只结算一次。
	var cuts := {}
	var grains: Array[Vector2] = []
	var stop: Vector2 = hit.position
	_collect_grains(stop + jaw_axis * depth, radius + GRAIN_STEP * 1.6, cuts, grains)
	_collect_grains(stop + jaw_axis * 12.0, radius + GRAIN_STEP * 1.4, cuts, grains)
	jaw_load = 0.0
	if grains.is_empty():
		return
	bite_timer += (0.18 + 0.024 * resistance) / bite_rate
	bite_serial += 1
	bite_stratum = _stratum(cell)
	mining_point = jaw_contact
	_apply_grains(cuts, point, "bite")
	var first_chip := chips.size()
	_scatter_chips(grains, 10)
	_mark_strike(jaw_axis, first_chip, false)
	jaw_struck.emit(struck_ore)

func _mark_strike(axis: Vector2, first_chip: int, dash: bool):
	struck_point = mining_surface
	struck_axis = axis
	struck_at = chip_clock
	struck_ore = bite_stratum == Stratum.COPPER
	struck_dash = dash
	# 剥落的石片从切口向两颊后方喷出，保留各自的起点、角速度与抛高。
	for i in range(first_chip, chips.size()):
		var chip := chips[i]
		var side := 1.0 if (i - first_chip) % 2 else -1.0
		var speed := 1.32 if dash else 1.0
		var across := axis.orthogonal() * side * (160.0 + absf(chip.spin) * 28.0)
		chip.v = (mining_normal * (82.0 + chip.size * 17.0) + across) * speed
		chip.lift = (78.0 + float(chip.angle) * 3.0) * speed
		chip.spin = side * (4.0 + absf(chip.spin))

# x 为双颚绕各自颚轴的开度增量，y 为头甲沿朝向的位移。收颚与切掉岩层同帧。
func dig_pose() -> Vector2:
	var age := chip_clock - struck_at
	if not struck_dash and age < 0.12:
		var close := 1.0 - smoothstep(0.032, 0.12, age)
		var thrust := 6.0 * (1.0 - smoothstep(0.0, 0.045, age))
		var recoil := 4.0 * smoothstep(0.012, 0.047, age) * (1.0 - smoothstep(0.047, 0.12, age))
		return Vector2(-0.23 * close, thrust - recoil)
	return Vector2(0.39, -3.2) * jaw_load

func dash_excavate(point: Vector2, axis: Vector2, radius: float, travel: float) -> Vector2:
	var hit_crystal := try_break_alarm_crystal_at(point + axis * (travel * 0.5 + 24.0), radius + 58.0)
	var first_chip := chips.size()
	var result := super.dash_excavate(point, axis, radius, travel)
	if result.is_finite():
		_mark_strike(axis, first_chip, true)
		_check_landmarks_after_carve(result, 120.0, "blast")
	elif can_break_vault_gates:
		var v := try_breach_vault_at(point + axis * (travel + 36.0), 86.0)
		if not v.is_empty():
			return v.gate_pos
	if not result.is_finite() and not hit_crystal.is_empty():
		return hit_crystal.pos
	return result

func sonar_targets(from: Vector2) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for v in vaults:
		if not v.looted:
			results.append({"pos": v.pos, "kind": "vault", "title": v.title, "dist": from.distance_to(v.pos)})
	for ap in alarm_pockets:
		if not ap.triggered:
			results.append({"pos": ap.pos, "kind": "crystal", "title": ap.title, "dist": from.distance_to(ap.pos)})
	return results
