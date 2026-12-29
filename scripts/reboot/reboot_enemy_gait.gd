extends RefCounted
## 落脚点在世界坐标中，髋、膝和脚尖的局部坐标用碰撞半径作单位。
## 关节轴分别位于髋、膝和脚尖。坐标相对于关节图块的左上角。
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Art = preload("res://scripts/centipede_art.gd")
const UPPER_ROOT := Vector2(101, 140)
const UPPER_END := Vector2(1154, 185)
const LOWER_ROOT := Vector2(92, 115)
const LOWER_END := Vector2(1460, 365)

class Leg:
	var thigh: Sprite2D
	var claw: Sprite2D
	var hip: Vector2
	var rest: Vector2
	var contact: Vector2
	var takeoff: Vector2
	var knee: Vector2
	var tip: Vector2
	var upper: float
	var lower: float
	var bend: float
	var side: float
	var offset: float
	var raised := false
	var thigh_axis: Vector2
	var claw_axis: Vector2
	var thigh_angle: float
	var claw_angle: float

	func _init(parent: Node2D, socket: Vector2, foot: Vector2, flank: float, phase: float, width: float, massive: bool):
		side = flank
		offset = phase
		hip = socket * Vector2(1, side)
		rest = foot * Vector2(1, side)
		bend = side * (1.0 if socket.x > 0.12 else -1.0)
		var length := hip.distance_to(rest) + 0.33
		upper = length * 0.51
		lower = length - upper
		if massive:
			# 铁颚的胫节呈弯刀形，绕膝球旋转，落点取刀尖。
			claw = _link(parent, Folio.texture("tibia"), Vector2(32, 54), Vector2(291, 122), lower, width)
			thigh = _link(parent, Folio.texture("coxa"), Vector2(46, 86), Vector2(274, 94), upper, width)
			claw_axis = Vector2(259, 68)
			thigh_axis = Vector2(228, 8)
			claw.show_behind_parent = true
			thigh.show_behind_parent = true
		else:
			claw = _link(parent, Art.pieces.lower_leg, LOWER_ROOT, LOWER_END, lower, width * 1.58)
			thigh = _link(parent, Art.pieces.upper_leg, UPPER_ROOT, UPPER_END, upper, width * 1.27)
			claw_axis = LOWER_END - LOWER_ROOT
			thigh_axis = UPPER_END - UPPER_ROOT
		# 贴图原轴的偏角和髋位固定。步态求解时只更新随落脚点变化的膝角与胫节。
		thigh.position = hip
		thigh_angle = -(thigh_axis * thigh.scale).angle()
		claw_angle = -(claw_axis * claw.scale).angle()

	func _link(parent: Node2D, tex: Texture2D, start: Vector2, end: Vector2, length: float, width: float) -> Sprite2D:
		var part := Sprite2D.new()
		part.texture = tex
		part.material = Folio.ink(Folio.Ink.SKILL)
		part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		part.centered = false
		part.offset = -start
		var aspect := Vector2(1.0, side * width)
		var axis := (end - start) * aspect
		part.scale = aspect * (length / axis.length())
		part.rotation = -axis.angle()
		parent.add_child(part)
		return part

	func plant(frame: Transform2D):
		contact = frame * rest
		takeoff = contact
		raised = false

	func step(frame: Transform2D, old_frame: Transform2D, phase: float, advance: float, delta: float, fold: float, reset: bool):
		var home := frame * rest
		if fold > 0.0:
			# 蓄力贴地、跳跃和被气泡卷起时收到腹侧，落地后重新踩实。
			contact = frame * rest.lerp(hip + Vector2(-0.33, side * 0.36), fold)
			takeoff = contact
			raised = true
		elif reset:
			plant(frame)
		elif advance <= 0.0:
			contact = contact.move_toward(home, frame.x.length() * delta * 4.8)
			raised = false
		else:
			var u := fposmod(phase + offset, 1.0)
			if u >= 0.5 or raised:
				if not raised:
					takeoff = contact
				# 预测下半步的中点。转弯时，内外侧脚的落点不同。
				var lead := ((home - old_frame * rest) / advance).limit_length(frame.x.length() * 1.52)
				if u < 0.5:
					contact = home + lead * (0.25 - u)
					raised = false
				else:
					var f := 2.0 * u - 1.0
					contact = takeoff.lerp(home + lead * 0.25, smoothstep(0.0, 1.0, f))
					contact -= frame.y * (side * 0.35 * sin(PI * f))
					raised = true

	func solve(inverse: Transform2D):
		var span := inverse * contact - hip
		var axis := span.normalized() if span.length_squared() > 0.00001 else Vector2(0, side)
		var reach := clampf(span.length(), absf(upper - lower) + 0.01, upper + lower - 0.005)
		var along := (upper * upper + reach * reach - lower * lower) / (2.0 * reach)
		var height := sqrt(maxf(0.0, upper * upper - along * along))
		knee = hip + axis * along + axis.orthogonal() * (height * bend)
		tip = hip + axis * reach
		claw.position = knee
		thigh.rotation = (knee - hip).angle() + thigh_angle
		claw.rotation = (tip - knee).angle() + claw_angle

var legs: Array[Leg] = []
var phase := 0.0
var activity := 0.0
var stride: float
var previous := Transform2D.IDENTITY
var planted := false

func _init(parent: Node2D, pairs: Array, spacing: float, thickness: float, uid: int, massive := false):
	Art.prepare()
	stride = spacing
	phase = fposmod(uid * 0.38197, 1.0)
	for i in pairs.size():
		# 每行依次为髋部与脚尖的坐标，仅列一侧。相邻脚与对侧脚错开半周期。
		var row: Vector4 = pairs[i]
		for side in [-1.0, 1.0]:
			var shift := 0.5 * ((i + int(side > 0)) % 2)
			legs.append(Leg.new(parent, Vector2(row.x, row.y), Vector2(row.z, row.w), side, shift, thickness, massive))

func sync(frame: Transform2D, delta: float, fold: float, braced: bool):
	var turn := absf(angle_difference(previous.get_rotation(), frame.get_rotation()))
	var distance := frame.origin.distance_to(previous.origin) / frame.x.length()
	var reset := not planted or turn > 1.1 or distance > 1.9 or delta > 0.2
	var advance := 0.0
	if not reset and not braced and fold <= 0.0 and distance + turn > 0.001:
		advance = minf((distance + turn * 0.86) / stride, minf(0.40, delta * 8.5))
	phase = fposmod(phase + advance, 1.0)
	activity = move_toward(activity, 1.0 if advance > 0.0 else 0.0, delta * 11.0)
	var inverse := frame.affine_inverse()
	for leg in legs:
		leg.step(frame, previous, phase, advance, delta, fold, reset)
		leg.solve(inverse)
	previous = frame
	planted = true
