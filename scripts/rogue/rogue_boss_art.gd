extends RefCounted

const MESH_STEP = 14.0
# Each row has hip, knee, foot and width in atlas pixels. The last row is the jaw.
const KING = [
	[Vector2(204, 155), Vector2(162, 101), Vector2(96, 91), 27.0],
	[Vector2(314, 163), Vector2(287, 94), Vector2(219, 83), 30.0],
	[Vector2(338, 195), Vector2(353, 165), Vector2(360, 142), 22.0],
	[Vector2(383, 213), Vector2(451, 187), Vector2(521, 217), 42.0],
]
const QUEEN = [
	[Vector2(803, 205), Vector2(772, 112), Vector2(620, 91), 26.0],
	[Vector2(835, 205), Vector2(842, 122), Vector2(737, 23), 25.0],
	[Vector2(862, 211), Vector2(931, 146), Vector2(888, 65), 25.0],
	[Vector2(905, 225), Vector2(947, 207), Vector2(985, 223), 25.0],
]
const MOTH = [
	[Vector2(1331, 217), Vector2(1230, 117), Vector2(1115, 32), 71.0],
	[Vector2(1394, 211), Vector2(1428, 168), Vector2(1473, 153), 26.0],
]
const TYRANT = [
	[Vector2(155, 651), Vector2(143, 618), Vector2(78, 612), 29.0],
	[Vector2(224, 650), Vector2(253, 593), Vector2(154, 547), 32.0],
	[Vector2(296, 668), Vector2(371, 596), Vector2(290, 549), 32.0],
	[Vector2(352, 698), Vector2(382, 655), Vector2(437, 629), 27.0],
	[Vector2(416, 721), Vector2(456, 682), Vector2(501, 709), 35.0],
]

var atlas: Texture2D
var rigs: Array[Dictionary] = []

func prepare(source: Texture2D, regions: Array):
	atlas = source
	rigs = [_bind(regions[0], KING, 266.0), _bind(regions[1], QUEEN, 257.0)]
	rigs.append(_bind(regions[2], MOTH, 261.0))
	rigs.append(_bind(regions[3], TYRANT, 755.0))
	rigs.append(_bind(regions[4], TYRANT, 755.0, 512.0))

func _bind(region: Rect2, limbs: Array, mirror_y: float, atlas_offset: float = 0.0) -> Dictionary:
	var joints: Array[Dictionary] = []
	var pivot = region.get_center()
	for side in [-1.0, 1.0]:
		for index in limbs.size():
			var row: Array = limbs[index]
			var anchors = PackedVector2Array()
			for i in 3:
				var p: Vector2 = row[i]
				p.x += atlas_offset
				p.y = mirror_y + (p.y - mirror_y) * -side
				anchors.append(p - pivot)
			joints.append({"hip": anchors[0], "knee": anchors[1], "foot": anchors[2],
				"width": row[3], "side": side, "order": index, "jaw": index == limbs.size() - 1})
	var points = PackedVector2Array()
	var uvs = PackedVector2Array()
	var indices = PackedInt32Array()
	var affected: Array[Dictionary] = []
	var cols = ceili(region.size.x / MESH_STEP)
	var rows = ceili(region.size.y / MESH_STEP)
	for y in range(rows + 1):
		for x in range(cols + 1):
			var at = region.position + region.size * Vector2(float(x) / cols, float(y) / rows)
			var point = at - pivot
			var binding = _influence(joints, point)
			if not binding.is_empty():
				binding.vertex = points.size()
				affected.append(binding)
			points.append(point)
			uvs.append(at / atlas.get_size())
			if x == cols or y == rows: continue
			var i = y * (cols + 1) + x
			var below = i + cols + 1
			indices.append_array(PackedInt32Array([i, i + 1, below, i + 1, below + 1, below]))
	return {"points": points, "uvs": uvs, "indices": indices, "joints": joints, "affected": affected,
		"extent": maxf(region.size.x, region.size.y)}

func _influence(joints: Array[Dictionary], point: Vector2) -> Dictionary:
	var binding = {}
	var strongest = .01
	for index in joints.size():
		var joint = joints[index]
		var hip: Vector2 = joint.hip
		var knee: Vector2 = joint.knee
		var foot: Vector2 = joint.foot
		var width: float = joint.width
		var outward = (point.x - hip.x) if joint.jaw else (point.y - hip.y) * float(joint.side)
		if outward <= -15.0: continue
		var upper = point.distance_to(Geometry2D.get_closest_point_to_segment(point, hip, knee))
		var lower = point.distance_to(Geometry2D.get_closest_point_to_segment(point, knee, foot))
		var weight = smoothstep(-15.0, 24.0, outward) * (1.0 - smoothstep(width * .70, width * 1.52, minf(upper, lower)))
		if weight <= strongest: continue
		strongest = weight
		var bend = 0.0 if joint.jaw else smoothstep(-13.0, 21.0, (point - knee).dot(knee.direction_to(foot)))
		binding = {"joint": index, "weight": weight, "bend": bend}
	return binding

func posed_points(index: int, boss: Dictionary, elapsed: float) -> PackedVector2Array:
	var rig = rigs[index]
	var shoulders: Array[Transform2D] = []
	var knees: Array[Transform2D] = []
	var gait: float = boss.get("gait", 0.0)
	var stride: float = boss.get("stride", 0.0)
	var windup: float = boss.get("brace", smoothstep(0.0, .28, float(boss.get("windup", 0.0))))
	var strike = boss.get("charge", 0.0) > 0.0
	var guarding = boss.get("guarded_eggs", 0) > 0
	var recoil = 1.0 - smoothstep(0.03, .42, elapsed - float(boss.get("egg_break_time", -100.0)))
	for joint in rig.joints:
		var side: float = joint.side
		var beat = gait + joint.order * 2.08 + (PI if side > 0.0 else 0.0)
		var shoulder_angle = side * (sin(beat) * stride * .34 + sin(elapsed * 5.0 + joint.order) * .045)
		var knee_angle = side * cos(beat - .4) * stride * .34
		if index == 2 and not joint.jaw:
			shoulder_angle = side * (sin(elapsed * (8.0 if windup > .4 else 5.0)) * (.065 + stride * .075) - .15 * windup)
			knee_angle = side * sin(elapsed * 7.0 + .6) * .045
		elif joint.jaw:
			var spread = -.35 if strike else .32 * windup - .21 * recoil + sin(elapsed * 6.8) * .070
			shoulder_angle = side * spread
			knee_angle = 0.0
		else:
			shoulder_angle += side * (.12 * windup - (.18 if strike else 0.0) + .19 * recoil)
			if guarding: knee_angle += side * .086
			if index == 4 and joint.order >= 2:
				shoulder_angle -= side * windup * .36
				knee_angle += side * windup * .29
		var hip: Vector2 = joint.hip
		var knee: Vector2 = joint.knee
		var shoulder = Transform2D(shoulder_angle, hip - hip.rotated(shoulder_angle))
		shoulders.append(shoulder)
		knees.append(shoulder * Transform2D(knee_angle, knee - knee.rotated(knee_angle)))
	var points: PackedVector2Array = rig.points.duplicate()
	for binding in rig.affected:
		var vertex: int = binding.vertex
		var joint: int = binding.joint
		var rest: Vector2 = points[vertex]
		var upper: Vector2 = shoulders[joint] * rest
		var lower: Vector2 = knees[joint] * rest
		points[vertex] = rest.lerp(upper.lerp(lower, binding.bend), binding.weight)
	return points

func paint(canvas: CanvasItem, index: int, at: Vector2, size: Vector2, boss: Dictionary, elapsed: float, tint: Color):
	var rig = rigs[index]
	var points = posed_points(index, boss, elapsed)
	var colors = PackedColorArray()
	colors.resize(points.size())
	colors.fill(tint)
	canvas.draw_set_transform(at, boss.angle, size / float(rig.extent))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), rig.indices, points, colors,
		rig.uvs, PackedInt32Array(), PackedFloat32Array(), atlas.get_rid())
	canvas.draw_set_transform(Vector2.ZERO)
