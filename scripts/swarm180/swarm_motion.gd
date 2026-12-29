extends "res://scripts/centipede_motion.gd"
## 头部当帧按键位移，转弯的惯性只留给颚和随动甲节。
const HALL := Vector2(1720, 1250)
const HEAD_MARGIN := 52.0
const NECK_BEND := 1.19
const BEND := 0.594

static func confine(p: Vector2, inset: float) -> Vector2:
	var axes := HALL - Vector2.ONE * inset
	return (p / axes).limit_length() * axes

func advance(body, dt: float, direction: Vector2, speed: float):
	elapsed += dt
	var start: Vector2 = body.head
	body.head = confine(start + direction * speed * dt, HEAD_MARGIN)
	body.velocity = (body.head - start) / dt
	body.input_velocity = direction
	body.engine_power = speed
	var moving := direction.length_squared() > 0.001
	if moving:
		var a: float = body.facing.angle()
		var turn := angle_difference(a, direction.angle())
		if absf(turn) > PI - 0.01:
			turn = PI * (-1.0 if turn_rate < 0.0 else 1.0)
		turn_rate = clampf(turn / dt, -27.0, 27.0)
		body.facing = Vector2.from_angle(a + turn_rate * dt)
	activity = move_toward(activity, body.velocity.length() / speed, dt * 7.0)
	phase = fmod(phase + lerpf(1.5, 6.0, activity) * dt, TAU)
	# Constrain one link at a time. A reversal folds the chain to one side
	# instead of pushing all the links through the head along the input axis.
	var leader: Vector2 = body.head
	var axis: float = body.facing.angle()
	for i in centers.size():
		var tangent := centers[i].angle_to_point(leader)
		var error := angle_difference(axis, tangent)
		var limit := NECK_BEND if i==0 else BEND
		var bend := clampf(error, -limit, limit)
		var current := axis + bend
		if i==0:
			# Let the head answer the key immediately, while the first hinge
			# absorbs a reversal instead of whipping the entire chain around.
			current = rotate_toward(spine[0],current,dt*9.2)
		else:
			var flex := lerpf(error,bend,1.0-exp(-28.0*dt))
			current = axis + clampf(flex,-0.697,0.697)
		var want: Vector2 = leader - Vector2.from_angle(current) * body.body_spacing
		# An outward-pointing tail slides along the wall without shortening its links.
		var rim := HALL-Vector2.ONE*6.0
		if (want/rim).length_squared()>1.0:
			var inside := (leader/(rim*rim)).angle()
			var rotation := angle_difference(current,inside)
			if absf(rotation)>PI-0.01: rotation = PI if turn_rate>=0.0 else -PI
			var low := 0.0
			var high := 1.0
			for j in 8:
				var f := (low+high)*0.5
				var test: Vector2 = leader-Vector2.from_angle(current+rotation*f)*body.body_spacing
				if (test/rim).length_squared()>1.0: low=f
				else: high=f
			want = leader-Vector2.from_angle(current+rotation*high)*body.body_spacing
		centers[i] = want
		spine[i] = centers[i].angle_to_point(leader)
		orientations[i] = lerp_angle(orientations[i], spine[i], 1.0 - exp(-26.0 * dt))
		leader = centers[i]
		axis = spine[i]
	anchor = body.head

func poses(body) -> Array:
	ensure_length(body)
	var result: Array = [{"point":body.head, "direction":body.facing}]
	for i in centers.size():
		var wave: float = sin(phase - 0.76 * i) * (0.6 + activity * 2.3)
		var axis := Vector2.from_angle(orientations[i])
		result.append({"point":centers[i] + axis.orthogonal() * wave, "direction":axis})
	return result
