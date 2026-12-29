extends RefCounted
## 图集中四只守兽各有一套按轮廓分开的关节。缓存局部网格，绘制时只转动对应骨点。
const ATLAS = preload("res://assets/four_pillars/guardians.png")
const CELL := 627.0
const ORIGIN := Vector2(313.5, 313.5)
const PARTS := [
	[ # 青龙的鬃尾、前后爪与下颌
		[[0,0, 204,0, 218,65, 193,111, 165,151, 136,173, 0,196], 191,101, 0.146, 0.0],
		[[627,0, 627,290, 491,257, 464,183, 461,108, 515,55, 515,0], 484,157, -0.125, 1.2],
		[[0,492, 77,445, 147,430, 220,453, 262,520, 264,627, 0,627], 133,462, 0.16, 3.6],
		[[294,627, 332,508, 403,474, 460,466, 514,516, 520,627], 426,481, 0.078, 1.7],
	],
	[ # 朱雀的两侧长翎、尾羽和足爪
		[[0,0, 154,0, 146,110, 156,188, 211,265, 254,366, 260,416, 193,454, 76,453, 0,402], 229,389, 0.215, 0.0],
		[[485,0, 627,0, 627,457, 486,476, 433,431, 405,359, 448,262, 497,189, 525,115], 437,405, -0.205, 0.05],
		[[0,467, 75,459, 179,455, 193,504, 154,562, 170,627, 0,627], 156,462, -0.177, 1.0],
		[[195,627, 190,545, 222,501, 262,488, 331,522, 347,627], 252,506, 0.13, 2.2],
	],
	[ # 白虎的尾根、后腿与交错踏步的前掌
		[[0,0, 328,0, 325,122, 298,139, 177,117, 125,152, 93,202, 0,232], 93,173, 0.18, 2.1],
		[[0,304, 85,295, 129,344, 97,430, 0,470], 72,323, 0.11, 0.0],
		[[58,627, 107,419, 165,383, 233,378, 280,414, 317,475, 392,508, 401,627], 218,406, -0.14, 0.0],
		[[421,627, 441,502, 510,449, 577,436, 627,472, 627,627], 520,486, 0.118, 0.45],
	],
	[ # 玄武的蛇颈、两枚前掌与后足
		[[259,0, 627,0, 627,245, 535,235, 461,211, 380,190, 293,145], 383,173, -0.125, 0.5],
		[[0,380, 78,377, 122,425, 98,509, 0,526], 70,414, 0.12, 0.0],
		[[47,627, 101,498, 145,436, 211,422, 254,484, 261,627], 180,457, -0.14, 0.2],
		[[446,627, 465,499, 491,440, 550,432, 627,468, 627,627], 511,476, -0.12, 3.3],
	],
]
static var rigs := {}

static func _region(points: PackedVector2Array, i: int, pivot: Vector2, swing: float, phase: float) -> Dictionary:
	var uv := PackedVector2Array()
	var offset := Vector2(i % 2, i / 2) * CELL
	var shape := PackedVector2Array()
	for p in points:
		uv.append((offset + p.clamp(Vector2.ONE, Vector2.ONE * 626)) / 1254.0)
		shape.append(p - pivot)
	return {"points":shape, "uv":uv, "pivot":pivot - ORIGIN, "swing":swing, "phase":phase}

static func _build(i: int) -> Array:
	var rest := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT * CELL, Vector2.ONE * CELL, Vector2.DOWN * CELL])
	var list := []
	for part in PARTS[i]:
		var loop := PackedVector2Array()
		for j in range(0, part[0].size(), 2):
			loop.append(Vector2(part[0][j], part[0][j + 1]))
		var cut := Geometry2D.clip_polygons(rest, loop)
		if cut.is_empty():
			continue
		for region in cut:
			if Geometry2D.is_point_in_polygon(ORIGIN, region):
				rest = region
				break
		# 关节内侧重叠一小段皮毛，摆动时不露底。
		var padded := Geometry2D.offset_polygon(loop, 9.0, Geometry2D.JOIN_SQUARE)
		list.append(_region(padded[0] if padded.size() else loop, i, Vector2(part[1], part[2]), part[3], part[4]))
	list.push_front(_region(rest, i, ORIGIN, 0.0, 0.0))
	return list

static func draw(c: CanvasItem, at: Vector2, e: Dictionary, clock: float, d: float):
	var i := int(e.shrine)
	if not rigs.has(i):
		rigs[i] = _build(i)
	var windup := float(e.casting) > clock
	var direction := -1.0 if cos(float(e.angle)) < 0.0 else 1.0
	var step := clock * float([3.9, 6.8, 8.5, 3.4][i])
	var lift := float([6.0, 9.0, 2.6, 1.4][i]) * sin(step)
	var point := at + Vector2(0.0, lift - (12.0 if i == 1 else 3.0))
	var gain := (1.35 if windup else 1.0)
	var pulse := smoothstep(0.54, 1.0, float(e.flash))
	var ink := Color(1.10, 1.09, 1.06).lerp(Color(1.59, 1.30, 1.17), pulse)
	var scale := Vector2(direction, 1) * d / CELL
	var tilt := 0.026 * cos(step + 0.5) + (0.042 if windup else 0.0)
	var parent := Transform2D(tilt * direction, scale, 0.0, point)
	for part in rigs[i]:
		var wave := sin(step + float(part.phase))
		var turn := float(part.swing) * wave * gain
		var pivot: Vector2 = part.pivot
		if i >= 2 and pivot.y > 95.0:
			pivot.y -= maxf(0.0, wave) * (19.0 if i == 2 else 11.0)
		c.draw_set_transform_matrix(parent * Transform2D(turn, pivot))
		c.draw_polygon(part.points, PackedColorArray([ink]), part.uv, ATLAS)
	c.draw_set_transform(Vector2.ZERO)
