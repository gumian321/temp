extends RefCounted
## 空腔只登记埋藏位置。实际咬穿岩层之前不生成地板、敌人、战利品或地图图标。
## 取样来自可通行的矿道，沿岩面法线找一整块足够大的实岩，每局单独洗牌。
const SHALLOWS := [Vector2(-468, -324), Vector2(468, 324)]
const SMALL := 0.72
const INNER_PASSAGE := 2040.0
const INNER_RADIUS := 164.0
const REACH := 120.0
const COLLAPSE := "stratum_open"
# 数个互相搭接的岩室。外侧的偏心小洞留给侧壁、窖藏和孵卵室。
const LOBES := [
	Vector3(-46, -51, 128), Vector3(46, 52, 128), Vector3(81, -50, 116),
	Vector3(-91, 43, 113), Vector3(-146, -20, 82), Vector3(159, 13, 75),
	Vector3(-28, 124, 54), Vector3(57, -115, 72),
]
static var _stencils := {}

# 所有洞芯都对齐到岩格中心。相邻两格自己的边缘采样包含相同的点，
# 在已有地形网格上只需合并一次切口。实际的入口仍按本次咬掘位置计算。
static func _stencil(cave, factor: float, reflected: bool) -> Dictionary:
	var code := int(reflected) + (2 if factor < 1.0 else 0)
	if _stencils.has(code):
		return _stencils[code]
	var cuts := {}
	var stride: int = cave.GRAIN_STRIDE
	var half: float = cave.CELL * 0.5
	var step: float = cave.GRAIN_STEP
	var unit: float = cave.CELL
	for lobe: Vector3 in LOBES:
		var center := Vector2(-lobe.x if reflected else lobe.x, lobe.y) * factor
		var radius := lobe.z * factor
		var extent := Vector2.ONE * (radius + half)
		var low := Vector2i(((center - extent) / unit).ceil())
		var high := Vector2i(((center + extent) / unit).floor())
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var key := Vector2i(x, y)
				var mask: int = cuts.get(key, 0)
				var origin := Vector2(key) * unit - Vector2.ONE * half - center
				for row in stride:
					var dy := origin.y + row * step
					var rem := radius * radius - dy * dy
					if rem < 0.0:
						continue
					var span := sqrt(rem)
					var left := maxi(0, ceili((-span - origin.x) / step))
					var right := mini(stride - 1, floori((span - origin.x) / step))
					if right >= left:
						mask |= ((1 << (right - left + 1)) - 1) << (row * stride + left)
				if mask != 0:
					cuts[key] = mask
	_stencils[code] = cuts
	return cuts

static func on_wall(cave, p: Vector2) -> bool:
	return cave.original_solid(Vector2i((p / cave.CELL).floor()))

static func _lip(cave, start: Vector2, axis: Vector2) -> Vector2:
	for length in range(0, 750, 16):
		var point := start + axis * length
		if on_wall(cave, point):
			return point - axis * 12.0
	return Vector2.INF

static func _can_hide(cave, rooms: Array[Dictionary], p: Vector2, mouth: Vector2) -> bool:
	if not cave.bounds.grow(-402.0).has_point(p) or p.length_squared() < 1260.0 ** 2:
		return false
	for room in rooms:
		if p.distance_squared_to(room.pos) < 940.0 ** 2 or mouth.distance_squared_to(room.mouth) < 625.0 ** 2:
			return false
	for hall: Vector2 in cave.SHRINE_POSITIONS:
		if p.distance_squared_to(hall) < 904.0 ** 2:
			return false
	for v in cave.vaults:
		if p.distance_squared_to(v.pos) < 670.0 ** 2 or p.distance_squared_to(v.gate_pos) < 620.0 ** 2:
			return false
	for crystal in cave.alarm_pockets:
		if p.distance_squared_to(crystal.pos) < 640.0 ** 2:
			return false
	if p.distance_squared_to(cave.MERCHANT_POS) < 680.0 ** 2:
		return false
	if not on_wall(cave, p):
		return false
	# 探洞前要能在岩面外停稳。按原始岩格检查虫头的宽度，排除矿道急弯处的窄缝。
	# 此处不加载远处的地形网格，也不让已挖掉的岩块改变同种子的布置。
	var axis := mouth.direction_to(p)
	var approach := mouth - axis * 65.0
	var pad := Vector2.ONE * 37.0
	var low := Vector2i(((approach - pad) / cave.CELL).floor())
	var high := Vector2i(((approach + pad) / cave.CELL).floor())
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			if cave.original_solid(Vector2i(x, y)):
				return false
	for i in 18:
		var offset := Vector2.from_angle(TAU * i / 18.0) * Vector2(251, 216)
		if not on_wall(cave, p + offset):
			return false
	for i in range(29, int(mouth.distance_to(p)), 36):
		if not on_wall(cave, mouth + axis * i):
			return false
	return true

static func _record(rooms: Array[Dictionary], rng: RandomNumberGenerator, p: Vector2,
		mouth: Vector2, scale: float, hive: bool):
	var depth := mouth.distance_to(p)
	var id := rooms.size()
	rooms.append({"id": id, "pos": p, "mouth": mouth, "face": mouth, "depth": depth,
		"gap": depth, "scale": scale, "phase": rng.randf_range(0, 30), "seed": rng.randi(),
		"hive": hive, "hit": -100.0, "opened": false, "retired": false, "when": -100.0,
		"cracks": PackedVector2Array(), "entrance": mouth, "pieces": [], "taken": 0,
		"hatched": 0, "quota": 0, "nectar": Vector2.INF, "finished": false, "paid_at": -100.0})

static func populate(cave, rooms: Array[Dictionary]):
	if cave.chamber_xp.is_empty():
		return
	for factor in [SMALL, 1.0]:
		_stencil(cave, factor, false)
		_stencil(cave, factor, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cave.layout_seed) ^ 0x471d6a1
	# 出生十字的两面厚墙各留一个较浅的空腔。宝库和虫巢换边，避免开局只有惩罚。
	var west_hive := rng.randf() < 0.5
	for center: Vector2 in SHALLOWS:
		var mouth := _lip(cave, Vector2(center.x, 0.0), Vector2(0.0, signf(center.y)))
		if mouth.is_finite():
			_record(rooms, rng, center, mouth, SMALL, west_hive if center.x < 0 else not west_hive)
	var rays: Array[Vector4] = []
	for path: PackedVector2Array in cave.routes:
		for i in range(1, path.size()):
			var a := path[i - 1]
			var b := path[i]
			if a.distance_squared_to(b) < 665.0 ** 2:
				continue
			var dir := a.direction_to(b).orthogonal()
			var compact := maxf(a.length_squared(), b.length_squared()) < INNER_PASSAGE ** 2
			for side in [-1.0, 1.0]:
				# 两圈之间只剩窄岩带。沿直廊的垂线取样，避开两端扩宽的洞口。
				if compact:
					for offset in [0.35, 0.40, 0.60, 0.65]:
						var start := a.lerp(b, offset)
						rays.append(Vector4(start.x, start.y, dir.x * side, dir.y * side))
					continue
				for offset in [0.26, 0.53, 0.77]:
					var start := a.lerp(b, offset + rng.randf_range(-0.078, 0.078))
					var axis: Vector2 = (dir * side).rotated(rng.randf_range(-0.34, 0.34))
					rays.append(Vector4(start.x, start.y, axis.x, axis.y))
	# 只使用本地随机序列，开局布置不会消耗武器、选牌和普通敌群的随机数。
	for i in range(rays.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var item := rays[i]
		rays[i] = rays[j]
		rays[j] = item
	var goal := rng.randi_range(16, 20)
	var hive_count := 1
	var inner: Array[Vector4] = []
	var outer: Array[Vector4] = []
	for ray in rays:
		if Vector2(ray.x, ray.y).length_squared() < INNER_PASSAGE ** 2:
			inner.append(ray)
		else:
			outer.append(ray)
	inner.append_array(outer)
	for ray in inner:
		var base := Vector2(ray.x, ray.y)
		var near := base.length_squared() < INNER_PASSAGE ** 2
		if rooms.size() >= 7 and near:
			continue
		var axis := Vector2(ray.z, ray.w)
		var mouth := _lip(cave, base, axis)
		if not mouth.is_finite():
			continue
		# 内圈岩带约 500 像素厚，沿用外圈的埋深会让洞厅的背面伸进下一条矿道。
		var depth := 252.0 if near else rng.randf_range(304, 388)
		var center: Vector2 = cave.cell_center(Vector2i(((mouth + axis * depth) / cave.CELL).floor()))
		if not _can_hide(cave, rooms, center, mouth):
			continue
		var hive := rng.randf() < clampf(0.46 + (rooms.size() * 0.46 - hive_count) * 0.23, 0.12, 0.86)
		if hive:
			hive_count += 1
		_record(rooms, rng, center, mouth, 1.0, hive)
		if rooms.size() >= goal:
			break

static func breach(cave, room: Dictionary, entry: Vector2, head: Vector2):
	var at: Vector2 = room.pos
	var pieces := []
	# 沿亲手挖穿的方向崩开洞颈，允许从侧面或背后挖入。保留入口外面的原始岩壁。
	var outward := at.direction_to(entry)
	if outward.is_zero_approx():
		outward = at.direction_to(room.mouth)
	var end := (head - at).limit_length(entry.distance_to(at) + 30.0)
	var exit := entry - at
	for offset: Vector2 in [end, exit]:
		pieces.append(Vector3(offset.x, offset.y, 70.0))
	room.entrance = at + outward * maxf(at.distance_to(entry), INNER_RADIUS * room.scale)
	cave.reveal_bed(at, pieces, COLLAPSE, _stencil(cave, room.scale, int(room.seed) % 2 == 1))
