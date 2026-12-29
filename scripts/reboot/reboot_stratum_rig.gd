extends RefCounted
## 岩室的原画剪片。外轮廓直接在 ink_strata 的像素坐标上量取。
## 岩床留在原位，活动件围绕轴承、颌关节、菌柄和石门滑槽运动。
const Finds = preload("res://scripts/reboot/reboot_discoveries.gd")
const SHEET = preload("res://assets/reboot/folio/ink_strata.png")
const PIVOTS := [Vector2(246,458), Vector2(903,286), Vector2(197,825), Vector2(947,881)]
const EDGES := [
	[201,466, 207,448, 221,431, 240,419, 254,414, 273,417, 284,426, 276,436, 266,432,
		254,449, 266,449, 267,455, 282,461, 290,458, 287,471, 279,485, 266,497,
		246,507, 226,507, 212,499, 205,486],
	[674,386, 679,371, 687,370, 694,359, 701,357, 706,352, 712,360, 720,341, 726,340,
		734,333, 741,349, 748,331, 752,323, 763,333, 772,314, 780,323, 791,306, 798,312,
		811,294, 819,299, 830,287, 837,288, 853,272, 874,264, 895,269, 917,279, 929,276,
		921,306, 910,321, 893,327, 872,324, 862,318, 838,324, 785,353, 732,384,
		699,404, 681,405, 674,399],
	[59,752, 80,729, 115,711, 159,707, 202,705, 223,700, 258,705, 291,700, 325,719,
		346,739, 347,757, 329,770, 286,770, 247,795, 220,821, 216,832, 187,829,
		161,811, 144,784, 113,778, 86,765],
	[892,909, 917,891, 941,878, 957,876, 972,887, 987,902, 997,929, 998,973, 988,973,
		978,959, 967,953, 927,953, 912,958, 905,976, 893,976],
]
# 转动后露出原图同一块岩床的暗面。菌盖背后直接露出洞内地面。
const UNDER := [Rect2(128,453,63,51), Rect2(835,372,90,42), Rect2(), Rect2(924,950,42,24)]
static var joints := {}

class Cut:
	var bed := ArrayMesh.new()
	var piece := ArrayMesh.new()
	var backing: ArrayMesh
	var joint: Vector2
	var scale: float

static func _surface(mesh: ArrayMesh, points: PackedVector2Array, uv_points: PackedVector2Array, pivot: Vector2):
	var indices := Geometry2D.triangulate_polygon(points)
	if indices.is_empty():
		return
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var inv := Vector2.ONE / SHEET.get_size()
	for i in points.size():
		verts.append(points[i] - pivot)
		uvs.append(uv_points[i] * inv)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)

static func cut(index: int, src: Rect2, span: float) -> Cut:
	if joints.has(index):
		return joints[index]
	var item := Cut.new()
	var hinge: Vector2 = PIVOTS[index]
	item.joint = hinge - src.get_center()
	item.scale = span / src.size.x
	var xy: Array = EDGES[index]
	var outline := PackedVector2Array()
	var bounds := Rect2(hinge, Vector2.ZERO)
	for i in range(0, xy.size(), 2):
		var p := Vector2(xy[i], xy[i+1])
		outline.append(p)
		bounds = bounds.expand(p)
	_surface(item.piece, outline, outline, hinge)
	# 从活动件中间把底片分成两半再扣除，三角化后的任何一面都没有内孔。
	var split := bounds.get_center().x
	for side in 2:
		var l := src.position.x if side == 0 else split
		var r := split if side == 0 else src.end.x
		var half := PackedVector2Array([Vector2(l, src.position.y), Vector2(r, src.position.y),
			Vector2(r, src.end.y), Vector2(l, src.end.y)])
		for poly in Geometry2D.clip_polygons(half, outline):
			_surface(item.bed, poly, poly, src.get_center())
	var patch: Rect2 = UNDER[index]
	if patch.has_area():
		var samples := PackedVector2Array()
		for v in outline:
			samples.append(patch.position + (v - bounds.position) * patch.size / bounds.size)
		item.backing = ArrayMesh.new()
		_surface(item.backing, outline, samples, hinge)
	joints[index] = item
	return item

static func pose(index: int, t: float, age: float, contact: Vector2, hit_age: float) -> Transform2D:
	var knock := sin(17.0 * age) * exp(-2.22 * age)
	var strike := sin(33.0 * hit_age) * exp(-9.0 * hit_age)
	var near := 1.0 - smoothstep(16.0, 101.0, contact.length())
	match index:
		Finds.CART:
			# 断轮从倾斜的轴承上空转，棘齿卡住后回弹。轴承的投影始终不变。
			var spin := (1.0 - exp(-3.0 * age)) * 5.29 + knock * 0.52
			spin += strike * 0.31 - near * clampf(contact.x / 42.0, -1.0, 1.0) * 0.38
			var axle := Transform2D(-0.89, Vector2(1.0, 0.72), 0, Vector2.ZERO)
			return axle * Transform2D(spin, Vector2.ZERO) * axle.affine_inverse()
		Finds.FOSSIL:
			# 下颚在出土时扣合，骨翼飞出时再落下。
			var snap := smoothstep(0.04, 0.25, age) * (1.0 - smoothstep(0.29, 0.80, age))
			var angle := snap * 0.175 + knock * 0.047 + near * 0.094 + strike * 0.035
			return Transform2D(angle + 0.012 * sin(t * 3.0), Vector2.ZERO)
		Finds.WELL:
			var sway := -0.031 * sin(2.01 * t) + 0.14 * knock + 0.083 * strike
			sway -= near * clampf(contact.x / 41.0, -1.0, 1.0) * 0.21
			return Transform2D(sway, Vector2.ZERO)
		Finds.IDOL:
			var pulse := pow(maxf(0.0, cos(t * TAU / 4.6)), 24.0)
			var latch := 23.0 * (1.0 - smoothstep(0.0, 0.45, age)) + 4.8 * knock
			return Transform2D(0.0, Vector2(0, pulse * 12.0 + 7.0 * near + latch + 6.0 * strike))
	return Transform2D.IDENTITY

static func draw(c: CanvasItem, site: Dictionary, src: Rect2, span: float, head: Vector2,
		t: float, age: float, hit_age: float, tint: Color):
	var index := int(site.kind)
	var item := cut(index, src, span)
	var base := Transform2D(0.0, Vector2.ONE * item.scale, 0, site.pos)
	var joint := base.translated_local(item.joint)
	var motion := pose(index, t, age if site.opened else 0.0, head - joint.origin, hit_age)
	if item.backing != null:
		c.draw_mesh(item.backing, SHEET, joint, tint * Color(0.35, 0.34, 0.33, 1.0))
	c.draw_mesh(item.bed, SHEET, base, tint)
	var shadow_xf := Transform2D(0.0, Vector2(3.8, 5.2)) * joint * motion
	c.draw_mesh(item.piece, SHEET, shadow_xf, Color(0.04, 0.035, 0.032, 0.44 * tint.a))
	c.draw_mesh(item.piece, SHEET, joint * motion, tint * Color(1.03, 1.01, 0.98, 1.0))
