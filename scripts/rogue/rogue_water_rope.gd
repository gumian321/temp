extends RefCounted

const Fusion := preload("res://scripts/flagella.gd")
const ROOT_SIDE := 19.375
const ROOT_FORWARD := 2.232
const ROOT_HEIGHT := 23.87
const TAIL_DELAY := .128
const SIDE_DELAY := .066
const REVERSE_START := .58
const RETURN_TIME := .30
const MAX_LINK_BEND := .44

var mount: Transform2D
var strands: Array[PackedVector2Array] = []
var heights: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var extensions := PackedFloat32Array([0.0, 0.0])
var aim_turns := PackedFloat32Array([0.0, 0.0])
var idle := 0.0


func _init(at: Transform2D) -> void:
	mount = at


static func root_offset(side: int) -> Vector2:
	return Vector2(ROOT_FORWARD, -ROOT_SIDE if side == 0 else ROOT_SIDE)


static func rest_axis(side: int) -> Vector2:
	return Vector2(-.6, -1.0 if side == 0 else 1.0).normalized()


static func return_start(reverse: bool) -> float:
	return .874 if reverse else .514


func step(at: Transform2D, rest_length: float, clock: float, dt: float,
		attack: Dictionary = {}, lift: float = 0.0) -> void:
	var prior := at.affine_inverse() * mount
	var moving := mount.origin.distance_to(at.origin) > 2.0 * dt \
		or absf(angle_difference(mount.get_rotation(), at.get_rotation())) > .04 * dt
	idle = lerpf(idle, 0.0 if moving else 1.0, 1.0 - exp(-(12.0 if moving else 3.0) * dt))
	var casting := not attack.is_empty()
	var reverse: bool = casting and attack.rank == 4
	var reach := float(attack.get("reach", rest_length)) * 1.055
	for side in 2:
		var axis := rest_axis(side)
		var strand: Dictionary = attack.water_strikes[side] if casting else {}
		var phase := float(attack.get("age", 0.0)) - float(strand.get("delay", 0.0)) if casting else -1.0
		var intended := angle_difference(axis.angle() + at.get_rotation(), float(strand.get("aim", 0.0)))
		if phase <= dt + .00001:
			aim_turns[side] = intended
		else:
			aim_turns[side] += angle_difference(aim_turns[side], intended)
		var natural := _natural(side, clock, axis, phase, aim_turns[side], float(strand.get("sign", 1.0)),
			rest_length, reach, reverse, lift)
		if side >= strands.size():
			strands.append(natural)
			continue
		var carried := prior * strands[side]
		if phase > 0.0:
			strands[side] = _follow_sweep(carried, natural, dt)
			continue
		var resting := axis.rotated(sin(clock * 2.4 + side * 1.9) * .28)
		var spring := 1.0 - exp(-lerpf(9.0, 2.5, idle) * dt)
		var settle := (1.0 - exp(-4.5 * dt)) * idle
		strands[side] = Fusion.follow(strands[side], carried, natural, resting,
			axis, rest_length / (Fusion.LINKS - 1), spring, settle)
	mount = at


static func _follow_sweep(carried: PackedVector2Array, guide: PackedVector2Array, dt: float) -> PackedVector2Array:
	var result := PackedVector2Array([guide[0]])
	var last_angle := 0.0
	for i in range(1, guide.size()):
		var u := float(i) / (guide.size() - 1)
		var desired := guide[i] - guide[i - 1]
		var previous := carried[i - 1].angle_to_point(carried[i])
		var response := 1.0 - exp(-lerpf(28.0, 18.0, u) * dt)
		var angle := lerp_angle(previous, desired.angle(), response)
		# Limit the turn between adjacent tangents so the travelling bend cannot fold into a kink.
		if i > 1:
			var bend := angle_difference(last_angle, angle)
			angle = last_angle + clampf(bend, -MAX_LINK_BEND, MAX_LINK_BEND)
		result.append(result[-1] + Vector2.from_angle(angle) * desired.length())
		last_angle = angle
	return result


func _natural(side: int, clock: float, axis: Vector2, phase: float, turn: float, sweep_sign: float,
		rest_length: float, reach: float, reverse: bool, lift: float) -> PackedVector2Array:
	var reference := Fusion.natural_pose(side, false, clock)
	var guide := PackedVector2Array([root_offset(side)])
	var elevation := PackedFloat32Array([ROOT_HEIGHT])
	var drive_total := 0.0
	var return_at := return_start(reverse)
	for i in range(1, reference.size()):
		var u := float(i) / (reference.size() - 1)
		var delay := TAIL_DELAY * pow(u, .94)
		var time := phase - delay
		# The change of direction reaches each link a little later than the one before it.
		var drive := smoothstep(.018, .26, time) * (1.0 - smoothstep(return_at + delay * .55, return_at + RETURN_TIME, phase))
		var arc := lerpf(.88, -.72, smoothstep(.15, .53, time))
		if reverse and time >= REVERSE_START:
			arc = lerpf(-.72, .70, smoothstep(REVERSE_START, .88, time))
		var curl := .66 * sin(TAU * u - phase * 8.8 + .42) * lerpf(.48, 1.0, u)
		var resting_turn := axis.angle_to(reference[i] - reference[i - 1])
		var angle := lerpf(resting_turn, turn + (arc + curl) * sweep_sign, drive)
		var length := lerpf(rest_length, reach, drive) / (reference.size() - 1)
		guide.append(guide[-1] + axis.rotated(angle) * length)
		var hanging := lerpf(ROOT_HEIGHT, 8.0, smoothstep(.015, .94, u))
		var sway := sin(clock * 2.4 + side * 1.9 - u * 4.8) * 2.0 * u
		var rise := lift * drive * sin(PI * .85 * u) * (.87 + .13 * sin(phase * 8.8 - u * TAU))
		elevation.append(maxf(6.0, hanging + sway + rise))
		drive_total += drive
	heights[side] = elevation
	extensions[side] = drive_total / (reference.size() - 1)
	return guide


func pose(run, side: int) -> PackedVector3Array:
	var points := strands[side]
	var elevation := heights[side]
	var last := mount * points[0]
	if not run.line_clear(mount.origin, last): return PackedVector3Array()
	var visible := PackedVector3Array([Vector3(last.x, ROOT_HEIGHT, last.y)])
	for i in range(1, points.size()):
		var at := mount * points[i]
		var clipped: Vector2 = run.clip_to_cave(last, at)
		var fraction := clampf(last.distance_to(clipped) / last.distance_to(at), 0.0, 1.0)
		if fraction > .01:
			var height := lerpf(elevation[i - 1], elevation[i], fraction)
			visible.append(Vector3(clipped.x, height, clipped.y))
		if not clipped.is_equal_approx(at): break
		last = at
	return visible
