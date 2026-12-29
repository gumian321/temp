extends RefCounted
## 原画纸偶与逐帧动画入口。全部 42 枚技能图标（除双实心旋转锯轮外）均播放 8 帧木刻逐帧原画，
## 战场投射物与场景物件保留按归一化坐标定义的纸偶关节。战场由模拟时间驱动，界面单独计时。
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const FULL := Rect2(0, 0, 1, 1)
const MID := Vector2(0.5, 0.5)

# 掉落物、投射物与全部 42 枚技能图标（除双实心旋转锯轮外）均使用 8 帧木刻逐帧原画，界面和战场共用。
const LOOPS := {
	"tonic": [Cels.TONIC, 8.0], "coin": [Cels.COIN, 12.0],
	"crystal": [Cels.CRYSTAL, 8.0], "crystal_5": [Cels.CLUSTER, 8.0],
	"crystal_20": [Cels.AMETHYST, 8.0], "acid_cyst": [Cels.CYST, 10.0],
	"spit": [Cels.SPIT, 20.0], "over_spit": [Cels.OVER_SPIT, 20.0],
	"coffer": [Cels.CHEST, 11.0],
	"arc_chain": [Cels.SK_ARC_CHAIN, 12.0], "overload_grid": [Cels.SK_OVERLOAD_GRID, 12.0],
	"arc_orb": [Cels.SK_ARC_ORB, 12.0], "tempest_halo": [Cels.SK_TEMPEST_HALO, 12.0],
	"prism_beam": [Cels.SK_PRISM_BEAM, 12.0], "prism_judgement": [Cels.SK_PRISM_JUDGEMENT, 12.0],
	"spine_lance": [Cels.SK_SPINE_LANCE, 12.0], "blood_corridor": [Cels.SK_BLOOD_CORRIDOR, 12.0],
	"pincer_cleave": [Cels.SK_PINCER_CLEAVE, 12.0], "abyss_jaws": [Cels.SK_ABYSS_JAWS, 12.0],
	"magma_spray": [Cels.SK_MAGMA_SPRAY, 12.0], "fire_pillar": [Cels.SK_FIRE_PILLAR, 12.0],
	"inferno_breath": [Cels.SK_INFERNO_BREATH, 12.0], "caldera": [Cels.SK_CALDERA, 12.0],
	"fireball": [Cels.SK_FIREBALL, 12.0], "solar_fission": [Cels.SK_SOLAR_FISSION, 12.0],
	"keen_eye": [Cels.SK_KEEN_EYE, 8.0], "hyper_nerve": [Cels.SK_HYPER_NERVE, 12.0],
	"acid_gland": [Cels.SK_ACID_GLAND, 12.0], "molt_heart": [Cels.SK_MOLT_HEART, 8.0],
	"swift_legs": [Cels.SK_SWIFT_LEGS, 12.0], "magnet_feelers": [Cels.SK_MAGNET_FEELERS, 12.0],
	"brass_pin": [Cels.SK_BRASS_PIN, 12.0], "chitin_plate": [Cels.SK_CHITIN_PLATE, 12.0],
	"hunter_wasp": [Cels.SK_HUNTER_WASP, 12.0], "royal_swarm": [Cels.SK_ROYAL_SWARM, 12.0],
	"bone_sentry": [Cels.SK_BONE_SENTRY, 12.0], "ossuary_choir": [Cels.SK_OSSUARY_CHOIR, 12.0],
	"specimen_pin": [Cels.SK_SPECIMEN_PIN, 12.0], "hundred_pin_funeral": [Cels.SK_HUNDRED_PIN_FUNERAL, 12.0],
	"water_jet": [Cels.SK_WATER_JET, 12.0], "tidal_lance": [Cels.SK_TIDAL_LANCE, 12.0],
	"whirlpool": [Cels.SK_WHIRLPOOL, 12.0], "maelstrom": [Cels.SK_MAELSTROM, 12.0],
	"bubble_prison": [Cels.SK_BUBBLE_PRISON, 8.0], "pearl_tide": [Cels.SK_PEARL_TIDE, 8.0],
	"acid_trail": [Cels.SK_ACID_TRAIL, 12.0], "emerald_plague": [Cels.SK_EMERALD_PLAGUE, 12.0],
	"spore_pod": [Cels.SK_SPORE_POD, 12.0], "bloom_cataclysm": [Cels.SK_BLOOM_CATACLYSM, 8.0],
	"venom_needles": [Cels.SK_VENOM_NEEDLES, 12.0], "contagion_storm": [Cels.SK_CONTAGION_STORM, 12.0],
}

# 归一化 [0..1] 多边形剪片定义（用于石祠钟体与门架无缝划分），首次使用时三角化并缓存为 ArrayMesh。
static var POLY_HALF_L := PackedVector2Array([
	Vector2(0.0, 0.0), Vector2(0.50, 0.0), Vector2(0.50, 1.0), Vector2(0.0, 1.0),
])
static var POLY_HALF_R := PackedVector2Array([
	Vector2(0.50, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.50, 1.0),
])
static var POLY_BELL_BODY := PackedVector2Array([
	Vector2(0.34, 0.195), Vector2(0.62, 0.195), Vector2(0.64, 0.34),
	Vector2(0.65, 0.45), Vector2(0.71, 0.61), Vector2(0.70, 0.705),
	Vector2(0.28, 0.705), Vector2(0.27, 0.61), Vector2(0.30, 0.40),
])
static var POLY_BELL_ROPE := PackedVector2Array([
	Vector2(0.39, 0.705), Vector2(0.59, 0.705),
	Vector2(0.59, 1.0), Vector2(0.39, 1.0),
])

static func _flame_waves(t: float, phase := 0.0) -> Vector2:
	var fa := 0.55 * sin(t * 11.4 + phase) + 0.30 * sin(t * 18.7 + phase * 1.7 + 1.1) + 0.15 * sin(t * 27.3 + 0.4)
	var fb := 0.58 * cos(t * 13.6 + phase + 0.6) + 0.42 * sin(t * 21.2 + phase * 0.8)
	return Vector2(fa, fb)

static func _fire_tint(fa: float, f: float) -> Color:
	var g := 1.0 + 0.11 * fa * minf(f, 1.2)
	return Color(g * 1.04, g * 0.99, g * 0.94, 1.0)

# 传进来的画布可能是世界、HUD、技能按钮或装配图。一次绘制后恢复默认变换。
class Puppet:
	static var poly_cache := {}
	var canvas: CanvasItem
	var id: String
	var sheet: Texture2D
	var src: Rect2
	var frame: Transform2D
	var tint: Color

	static func _clip_polys(base_polys: Array, cuts: Array) -> Array:
		var current: Array = base_polys
		for cut: PackedVector2Array in cuts:
			var next: Array = []
			for poly: PackedVector2Array in current:
				for out: PackedVector2Array in Geometry2D.clip_polygons(poly, cut):
					if out.size() >= 3:
						next.append(out)
			current = next
		return current

	static func _cached_mesh(sprite_id: String, key: String, tex: Texture2D, region: Rect2, polys: Array) -> ArrayMesh:
		var cache_key := sprite_id + ":" + key
		if poly_cache.has(cache_key):
			return poly_cache[cache_key]
		var mesh := ArrayMesh.new()
		var verts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		var inv_sheet := Vector2.ONE / tex.get_size()
		for poly: PackedVector2Array in polys:
			var tri := Geometry2D.triangulate_polygon(poly)
			if tri.is_empty():
				continue
			var base := verts.size()
			for v: Vector2 in poly:
				verts.append((v - MID) * region.size)
				uvs.append((region.position + v * region.size) * inv_sheet)
			for idx: int in tri:
				indices.append(base + idx)
		if not indices.is_empty():
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_TEX_UV] = uvs
			arrays[Mesh.ARRAY_INDEX] = indices
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		poly_cache[cache_key] = mesh
		return mesh

	static func _cached_clip_mesh(sprite_id: String, key: String, tex: Texture2D, region: Rect2, base_polys: Array, cuts: Array) -> ArrayMesh:
		var cache_key := sprite_id + ":" + key
		if poly_cache.has(cache_key):
			return poly_cache[cache_key]
		return _cached_mesh(sprite_id, key, tex, region, _clip_polys(base_polys, cuts))

	func _init(c: CanvasItem, sprite_id: String, at: Vector2, size: Vector2, angle: float, color: Color):
		canvas = c
		id = sprite_id
		sheet = Folio.sheet(sprite_id)
		src = Folio.REGIONS[sprite_id]
		frame = Transform2D(angle, size / src.size, 0.0, at)
		tint = color

	func piece(cut: Rect2, pivot := MID, turn := 0.0, slide := Vector2.ZERO, fold := Vector2.ONE, color := Color.WHITE):
		var origin := (pivot + slide - MID) * src.size
		var pose := Transform2D(turn, fold, 0.0, origin)
		var crop := Rect2(src.position + cut.position * src.size, cut.size * src.size)
		canvas.draw_set_transform_matrix(frame * pose)
		canvas.draw_texture_rect_region(sheet, Rect2((cut.position - pivot) * src.size, crop.size), crop, tint * color)

	func poly(key: String, polys: Array, pivot := MID, turn := 0.0, slide := Vector2.ZERO, fold := Vector2.ONE, color := Color.WHITE):
		var mesh := Puppet._cached_mesh(id, key, sheet, src, polys)
		_draw_poly_mesh(mesh, pivot, turn, slide, fold, color)

	func poly_clip(key: String, base_polys: Array, cuts: Array, pivot := MID, turn := 0.0, slide := Vector2.ZERO, fold := Vector2.ONE, color := Color.WHITE):
		var mesh := Puppet._cached_clip_mesh(id, key, sheet, src, base_polys, cuts)
		_draw_poly_mesh(mesh, pivot, turn, slide, fold, color)

	func _draw_poly_mesh(mesh: ArrayMesh, pivot: Vector2, turn: float, slide: Vector2, fold: Vector2, color: Color):
		if mesh.get_surface_count() == 0:
			return
		var off_p := (pivot - MID) * src.size
		var off_s := slide * src.size
		var pose := Transform2D(turn, fold, 0.0, off_p + off_s) * Transform2D(0.0, -off_p)
		canvas.draw_set_transform_matrix(frame * pose)
		canvas.draw_mesh(mesh, sheet, Transform2D.IDENTITY, tint * color)

	func fork(x: float, spread: float, tip_left := false, y_sep := 0.21):
		var root := 1.0 - x if tip_left else x
		var start := 0.0 if tip_left else x - 0.025
		for i in 2:
			var flank := (i * 2.0 - 1.0)
			piece(Rect2(start, i * 0.5, 1.025 - x, 0.5), Vector2(root, 0.5 + flank * y_sep), spread * flank * (-1.0 if tip_left else 1.0))
		piece(Rect2(root if tip_left else 0.0, 0, x, 1))

	func fan(y: float, spread: float, rise: float):
		for i in 2:
			var flank := (i * 2.0 - 1.0)
			piece(Rect2(i * 0.66, 0, 0.34, 1),
				Vector2(0.5 + flank * 0.18, y), spread * flank)
		piece(Rect2(0.30, 0.0, 0.40, 1), MID, 0.0, Vector2(0, rise))

	func stream(x: float, wave: float, flip: bool, pivot_y := 0.5):
		var tail := 0.0 if flip else x - 0.023
		var hinge := 1.0 - x if flip else x
		piece(Rect2(tail, 0, 1.023 - x, 1), Vector2(hinge, pivot_y), wave)
		piece(Rect2(hinge if flip else 0.0, 0, x, 1))

	func jet_plume(nozzle: float, pivot_y: float, surge_a: float, surge_b: float,
			flip := false, heat := Color.WHITE, recoil := 0.008):
		var dir := -1.0 if flip else 1.0
		var plume_cut := Rect2(0.0, 0.0, nozzle + 0.02, 1.0) if flip else Rect2(nozzle - 0.02, 0.0, 1.02 - nozzle, 1.0)
		var base_cut := Rect2(nozzle - 0.01, 0.0, 1.01 - nozzle, 1.0) if flip else Rect2(0.0, 0.0, nozzle + 0.005, 1.0)
		var fold := Vector2(1.0 + 0.11 * surge_a, 1.0 + 0.065 * surge_b)
		piece(plume_cut, Vector2(nozzle, pivot_y), 0.0, Vector2(dir * 0.010 * surge_a, 0.0), fold, heat)
		piece(base_cut, MID, 0.0, Vector2(-dir * recoil * surge_a, 0.0))

	func flutter(hinge: float, beat: float):
		for i in 2:
			var side := (2.0 * i - 1.0)
			piece(Rect2(0.0 if i == 0 else 0.54, 0, 0.46, 1), Vector2(0.5 + 0.07 * side, hinge),
				side * beat * 0.12, Vector2.ZERO, Vector2(0.85 + beat * 0.15, 1.0))
		piece(Rect2(0.404, 0, 0.192, 1))

# 在两轮重叠处沿前轮齿缘取出完整的骨锯，复用这片原画组装两个反向转轴。
# 后轮镜像翻转使两轮弯曲锯齿均顺旋转方向正向切削。
static var blade_mesh: ArrayMesh
static func saw_pair(c: CanvasItem, p: Vector2, size: Vector2, t: float, angle: float, tint: Color):
	if blade_mesh == null:
		var vertices := PackedVector2Array([
			Vector2(370,892),Vector2(370,848),Vector2(386,817),Vector2(400,811),
			Vector2(402,775),Vector2(416,780),Vector2(427,741),Vector2(434,752),
			Vector2(462,709),Vector2(458,731),Vector2(493,703),Vector2(491,716),
			Vector2(526,699),Vector2(620,698),Vector2(621,928),Vector2(384,928)])
		var uvs := PackedVector2Array()
		for j in vertices.size():
			uvs.append(vertices[j] / Folio.ARSENAL.get_size())
			vertices[j] -= Vector2(506,809)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(vertices)
		blade_mesh = ArrayMesh.new()
		blade_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var frame := Transform2D(angle, size / Vector2(306,299), 0, p)
	for side in [-1.0, 1.0]:
		var center: Vector2 = Vector2(40, 35) * side
		var turn: float = side * (2.72 * t) + (0.32 if side < 0 else 0.0)
		var scale_x := -1.0 if side < 0.0 else 1.0
		c.draw_set_transform_matrix(frame * Transform2D(turn, Vector2(scale_x, 1.0), 0.0, center))
		c.draw_mesh(blade_mesh, Folio.ARSENAL, Transform2D.IDENTITY, tint if side > 0 else tint * Color(0.82,0.80,0.77))
	c.draw_set_transform(Vector2.ZERO)

# 战斗中的蜂群由一只虫身和两片或四片独立翅膜组成。胸肌带动前翅，后翅慢半拍。
static func wasp(c: CanvasItem, p: Vector2, width: float, t: float, angle: float, queen: bool, tint: Color):
	var body_id := "queen_body" if queen else "wasp_body"
	var wing := Folio.texture("queen_wing" if queen else "wasp_wing")
	var pose := Transform2D(angle, p)
	var pulse := sin(t * 42.0)
	for side in [-1.0, 1.0]:
		for i in (2 if queen else 1):
			var beat := sin(t * 42.0 - 0.66 * i)
			var turn: float = side * (1.90 + 0.59 * i + 0.42 * beat)
			var hinge := Vector2(0.093 - i * 0.081, -0.031 + side * 0.085) * width
			var span := width * (0.61 - i * 0.164) * (0.83 + 0.17 * beat)
			var size := wing.get_size() * (span / wing.get_width())
			c.draw_set_transform_matrix(pose * Transform2D(turn, Vector2(1,side), 0, hinge))
			c.draw_texture_rect(wing, Rect2(-size * Vector2(0.057,0.57), size), false, tint)
	var frame := Puppet.new(c, body_id, p, Vector2(width, 0.57 * width), angle, tint)
	frame.piece(Rect2(0,0,0.533,1), Vector2(0.472,0.41), pulse * 0.082)
	frame.piece(Rect2(0.48,0,0.52,1))
	c.draw_set_transform(Vector2.ZERO)

static func eye(c: CanvasItem, p: Vector2, width: float, look: Vector2, open: float, tint: Color):
	var height := width * 0.56 * open
	Folio.stamp(c, "eyelid", p, Vector2(width, height), 0.0, tint)
	if open > 0.21:
		var aim := Vector2(look.x * width * 0.115, (0.05 + look.y * 0.037) * height)
		Folio.stamp(c, "iris", p + aim, Vector2(width * 0.146, height * 0.425), 0.0, tint)

static func fit(c: CanvasItem, id: String, p: Vector2, span: float, t: float, angle := 0.0, tint := Color.WHITE, force := 1.0):
	var sz: Vector2 = Folio.REGIONS[id].size
	paint(c, id, p, sz * (span / maxf(sz.x, sz.y)), t, angle, tint, force)

static func carapace(c: CanvasItem, at: Vector2, size: Vector2, t: float, angle: float, tint: Color):
	# 活动大颚单独挂在头部。去除标本中的旧颚，颈部鬃毛随步态摆动。
	var q := Puppet.new(c, "head", at, size, angle, tint)
	q.piece(Rect2(0, 0, 0.409, 1), Vector2(0.38, 0.5), 0.095 * sin(t * 5.1))
	q.piece(Rect2(0.365, 0, 0.417, 1))
	c.draw_set_transform(Vector2.ZERO)

static func paint(c: CanvasItem, id: String, p: Vector2, size: Vector2, t: float, angle := 0.0, tint := Color.WHITE, force := 1.0):
	if size.x <= 0 or size.y <= 0 or tint.a <= 0:
		return
	if LOOPS.has(id):
		var loop: Array = LOOPS[id]
		var clip: int = loop[0]
		var dims: Vector2 = Cels.CLIPS[clip].size
		var extent := dims * (maxf(size.x, size.y) / maxf(dims.x, dims.y))
		var tick := floori(t * float(loop[1]))
		# 启合一下，盖回去后停一会儿再开。
		var cel := mini(posmod(tick, 29), 7) if clip == Cels.CHEST else posmod(tick, 8)
		Cels.frame(c, clip, cel, p, extent, angle, tint)
		return
	var f := clampf(force, 0.0, 1.55)
	var q := Puppet.new(c, id, p, size, angle, tint)
	var wave := sin(t * 4.2) * f
	var slow := sin(t * 2.58) * f
	var beat := sin(t * 13.8) * f
	var tap := pow(maxf(0.0, sin(t * 3.3)), 6.0) * f

	match id:
		# === 实心旋转锯轮（60fps 连续机械转动；其余 42 枚技能全部走上方 LOOPS 8 帧木刻逐帧原画） ===
		"saw_wheel":
			# 顺齿向旋转，内轴盖缩至 0.09 避免切住旋转辐条。
			q.piece(FULL, MID, t * (2.2 + 0.25 * f))
			q.piece(Rect2(0.455, 0.455, 0.09, 0.09))
		"thousand_saws":
			saw_pair(c, p, size, t, angle, tint)

		# === 飞行投射物 / 元素弹体 (Flight & Elements) ===
		"meteor":
			# 陨石头部破风前冲，后尾烈焰纯顺流拉长热闪（turn = 0）。
			var fw := _flame_waves(t, 0.2) * minf(f, 1.2)
			var drift := Vector2(0.012 * fw.x, 0.004 * sin(t * 20.0) * f)
			q.piece(Rect2(0.0, 0.0, 0.50, 1.0), Vector2(0.48, 0.50), 0.0, drift,
				Vector2(0.93 + 0.14 * fw.x, 0.97 + 0.05 * fw.y), _fire_tint(fw.x, f))
			q.piece(Rect2(0.47, 0.0, 0.53, 1.0), MID, 0.0, drift)
		"breaker":
			# 破浪鱼雷整体流线摆游与水压伸缩，不切断后掠背鳍与腹鳍。
			var sw := sin(t * 9.0) * f
			var pulse := sin(t * 11.0) * f
			q.piece(FULL, Vector2(0.65, 0.50), 0.036 * sw, Vector2(0.016 * sw, 0.0),
				Vector2(1.0 + 0.048 * pulse, 1.0 - 0.024 * pulse))
		"plume", "tongues":
			# 修正方向：右端白热火首稳直，左端尾焰顺流涌动热闪。
			var fw := _flame_waves(t, 0.9) * minf(f, 1.2)
			var hinge := 0.48 if id == "plume" else 0.52
			var py := 0.56 if id == "plume" else 0.46
			q.jet_plume(hinge, py, fw.x, fw.y, true, _fire_tint(fw.x, f), 0.005)
		"jet":
			q.stream(0.45, 0.052 * beat, false, 0.52)
		"surge":
			# 浪首朝右扑击，左端尾沫起伏翻卷。
			q.stream(0.55, 0.058 * beat, true, 0.54)
		"spear":
			q.stream(0.79, 0.075 * beat, true, 0.42)
		"spear_e":
			q.stream(0.81, 0.075 * beat, true, 0.46)
		"venom":
			q.stream(0.72, 0.075 * beat, true, 0.41)
		"quill":
			q.stream(0.43, 0.068 * beat, true, 0.48)
		"dart":
			q.stream(0.67, 0.068 * beat, true, 0.50)
		"prison":
			q.piece(FULL, MID, 0.095 * wave, Vector2.ZERO, Vector2(1.0 + 0.04 * slow, 1.0 - 0.04 * slow))
		"jelly":
			q.piece(FULL, Vector2(0.58, 0.30), 0.028 * slow, Vector2.ZERO, Vector2(1.0 + 0.05 * wave, 1.0 - 0.05 * wave))
		"ember":
			var fw := _flame_waves(t, 1.4) * minf(f, 1.2)
			q.piece(FULL, Vector2(0.50, 0.90), 0.015 * fw.y, Vector2.ZERO,
				Vector2(1.0 - 0.035 * fw.x, 1.0 + 0.085 * fw.x), _fire_tint(fw.x, f))
		"burst":
			var s := 1.0 + 0.065 * beat
			q.piece(FULL, Vector2(0.22, 0.80), 0.022 * wave, Vector2.ZERO, Vector2(s, s))

		# === 虫体零件 / 场景遗物 / 肖像 ===
		"wings":
			for side in [-1, 1]:
				var root := 0.48 if side < 0 else 0.52
				q.piece(Rect2(0.0 if side < 0 else 0.505, 0, 0.495, 1), Vector2(root, 0.65),
					side * 0.23 * wave, Vector2.ZERO, Vector2(0.87 + 0.13 * beat, 1.0))
		"head", "ironjaw":
			var joint := 0.78 if id == "head" else 0.68
			q.fork(joint, 0.048 + (0.09 if id == "ironjaw" else 0.15) * wave)
		"pincer":
			# 切缝移至 x=0.25 避开铆圈与后刺，铰点贴近真实螯根。
			q.fork(0.25, 0.048 + 0.14 * wave, false, 0.16)
		"shear":
			# 双刃绕剪轴 (0.30, 0.45/0.55) 咬合，红领留在顶层静止。
			q.fork(0.30, 0.045 + 0.13 * wave, false, 0.05)
		"tail":
			q.fork(0.59, 0.14 * wave, true)
		"tendril":
			# 铰点落在真实触须中段脊线 (0.52, 0.53)，不再悬空撕裂。
			q.stream(0.52, 0.15 * wave, false, 0.53)
		"flesh":
			# 盘卷肉块整体有机蠕动胀缩，不横切内卷白尾尖。
			q.piece(FULL, MID, 0.034 * slow, Vector2.ZERO, Vector2(1.0 + 0.042 * wave, 1.0 - 0.042 * wave))
		"frenzy":
			q.piece(FULL, Vector2(0.14, 0.86), 0.072 * wave)
		"volley":
			q.flutter(0.22, beat)
		"chitin":
			for i in 2:
				var side := i * 2 - 1
				q.piece(Rect2(i * 0.49, 0, 0.51, 1), Vector2(0.5 + 0.10 * side, 0.18), side * 0.030 * wave)
		"apex":
			q.fan(0.66, 0.055 * wave, 0.0)
		"boss_chunk":
			q.piece(FULL, Vector2(0.68, 0.45), 0.045 * wave, Vector2.ZERO, Vector2(1.0 + 0.03 * slow, 1.0 - 0.03 * slow))
		"chitin_mine":
			var ps := 1.0 + 0.048 * tap + 0.022 * beat
			q.piece(FULL, Vector2(0.50, 0.54), 0.020 * wave, Vector2.ZERO, Vector2(ps, ps))
		"larva":
			q.stream(0.56, 0.12 * beat, true, 0.58)
		"cocoon":
			q.piece(FULL, MID, 0.036 * slow, Vector2.ZERO, Vector2(1.0 + 0.042 * wave, 1.0 - 0.042 * wave))
		"bite":
			q.piece(FULL, Vector2(0.50, 0.15), 0.022 * wave, Vector2(0.0, 0.050 * tap),
				Vector2(1.0 + 0.03 * tap, 1.0 - 0.03 * tap))
		"crown":
			q.piece(FULL, Vector2(0.50, 0.65), 0.035 * slow, Vector2(0.0, -0.022 * slow))
		"armor":
			q.piece(FULL, MID, 0.026 * wave, Vector2(0.0, -0.016 * slow))
		"saddle":
			# 鞍框整体微张合，不再把细上下横桥沿中线错位切断。
			q.piece(FULL, MID, 0.0, Vector2.ZERO, Vector2(1.0 + 0.022 * wave, 1.0 - 0.018 * slow))
		"scythe":
			# 沿原画 x=0.74 真实关节开合镰刃。
			q.piece(Rect2(0.72, 0.0, 0.28, 1.0), Vector2(0.75, 0.19), 0.10 * wave)
			q.piece(Rect2(0.0, 0.0, 0.75, 1.0))
		"gate":
			# 石拱门稳固不动，门洞内的交叉封门木板间歇震颤。
			q.piece(Rect2(0.30, 0.42, 0.40, 0.44), Vector2(0.49, 0.64),
				0.022 * sin(t * 28.0) * tap, Vector2(0.0, -0.008 * tap), Vector2.ONE * (1.0 + 0.028 * tap))
			q.piece(Rect2(0.0, 0.0, 1.0, 0.425))
			q.piece(Rect2(0.0, 0.41, 0.305, 0.59))
			q.piece(Rect2(0.695, 0.41, 0.305, 0.59))
			q.piece(Rect2(0.29, 0.855, 0.42, 0.145))
		"vault":
			# 上锁宝箱整体震动轻弹，绝不把锁扣与挂锁横向裂开。
			q.piece(FULL, Vector2(0.50, 0.90), 0.024 * sin(t * 24.0) * tap, Vector2(0.0, -0.014 * tap),
				Vector2(1.0 + 0.025 * tap, 1.0 - 0.020 * tap))
		"bell":
			# 多边形精准无缝划分钟体、垂绳与门架（含撞锤），零漏像素、零削钟沿。
			var bell_ang := wave * 0.068
			q.poly("rope", [POLY_BELL_ROPE], Vector2(0.49, 0.705),
				0.15 * sin(t * 4.2 - 0.6) * f, Vector2(-0.51 * sin(bell_ang), 0.0))
			q.poly("body", [POLY_BELL_BODY], Vector2(0.48, 0.195), bell_ang)
			q.poly_clip("frame_l", [POLY_HALF_L], [POLY_BELL_BODY, POLY_BELL_ROPE])
			q.poly_clip("frame_r", [POLY_HALF_R], [POLY_BELL_BODY, POLY_BELL_ROPE])
		"shop":
			# 完整摊车以车轮着地处 (0.58, 0.92) 轻柔摇曳，不横切斜条纹雨篷。
			q.piece(FULL, Vector2(0.58, 0.92), 0.020 * slow, Vector2(0.0, -0.010 * tap))
		"protagonist", "sui", "ling", "officer":
			# 半身像整体呼吸微摆，避免横切发束、举灯手臂、披肩与肩爪。
			q.piece(FULL, Vector2(0.50, 0.92), 0.014 * slow, Vector2(0.0, -0.008 * slow),
				Vector2(1.0 + 0.010 * slow, 1.0 - 0.010 * slow))
		_:
			# 兜底安全呼吸（覆盖图鉴敌虫、遗物等所有未单列原画，绝不拦腰裁切）。
			q.piece(FULL, MID, 0.018 * slow, Vector2(0.0, -0.010 * slow),
				Vector2(1.0 + 0.015 * slow, 1.0 - 0.015 * slow))
	c.draw_set_transform(Vector2.ZERO)
