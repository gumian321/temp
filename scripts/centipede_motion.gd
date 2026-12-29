extends RefCounted
## Persistent followers travel behind the head. Display sway never enters the
## physical chain, so a turn cannot swing the entire tail around a fresh angle.
const MAX_STEP = 1.0 / 120.0
const TRAIL_STEP = 4.0
const TURN_SPEED = 6.0
const TURN_RESPONSE = 40.0
const TURN_GAIN = 10.0
const MAX_BEND = 0.72
var turn_rate = 0.0
var phase = 0.0
var activity = 0.0
var elapsed = 0.0
var spine: Array[float] = []
var route: Array[float] = []
var centers: Array[Vector2] = []
var orientations: Array[float] = []
var anchor = Vector2.ZERO
var reversing = false
var blocked_reverse_axis = Vector2.ZERO
var reverse_along_trail := true

func reset():
	turn_rate = 0.0
	phase = 0.0
	activity = 0.0
	reversing = false
	blocked_reverse_axis = Vector2.ZERO
	elapsed = 0.0
	spine.clear()
	route.clear()
	centers.clear()
	orientations.clear()

func ensure_length(body):
	# Destruction shortens the chain; discard the old tail's solver state.
	var length = body.segment_count()
	if centers.size()>length:
		spine.resize(length);route.resize(length);centers.resize(length);orientations.resize(length)
	if centers.is_empty(): anchor = body.head
	# Explicit teleports/reset fixtures move the whole chain; ordinary movement
	# advances followers in advance(), rather than translating them with the head.
	var relocation: Vector2 = body.head - anchor
	if relocation.length_squared() > 0.000001:
		for i in centers.size(): centers[i] = body.ground_position(centers[i],centers[i]+relocation,27.0)
	anchor = body.head
	while spine.size() < body.segment_count():
		var angle = body.facing.angle() if spine.is_empty() else spine.back()
		spine.append(angle)
		route.append(angle)
		orientations.append(angle)
		var leader: Vector2 = body.head if centers.is_empty() else centers.back()
		var point = leader - Vector2.from_angle(angle) * body.body_spacing
		centers.append(body.ground_position(leader,point,27.0))

func step(body, dt: float, direction: Vector2, speed: float):
	ensure_length(body)
	# Substeps make response and curvature consistent at 30/60/120 Hz. Limit
	# catch-up after a stalled frame, rather than teleporting through the world.
	var remaining = clampf(dt, 0.0, 0.1)
	while remaining > 0.000001:
		var tick = minf(remaining, MAX_STEP)
		advance(body, tick, direction.limit_length(), speed)
		remaining -= tick

func advance(body, dt: float, direction: Vector2, speed: float):
	if body.terrain != null and body.terrain.has_method("dig") and body.terrain.enabled:
		advance_cave(body, dt, direction, speed)
		return
	elapsed += dt
	var moving = direction.length_squared() > 0.0001
	var heading = body.facing.angle()
	if moving:
		var error = angle_difference(heading, direction.angle())
		# Keep the same turning side at an exact reversal, including across -PI/PI.
		if absf(error) > PI - 0.02 and absf(turn_rate) > 0.1:
			error = absf(error) * signf(turn_rate)
		# Critically damped steering eases into alignment without a hard angular
		# stop, and retains momentum when the player changes direction mid-turn.
		var desired_rate = clampf(error * TURN_GAIN, -TURN_SPEED, TURN_SPEED)
		turn_rate = lerpf(turn_rate, desired_rate, 1.0 - exp(-TURN_RESPONSE * dt))
		heading += turn_rate * dt
	else:
		turn_rate = 0.0
	body.facing = Vector2.from_angle(heading)
	var target_speed = speed * direction.length()
	var current_speed = move_toward(body.velocity.length(), target_speed, speed * (6.0 if moving else 10.0) * dt)
	body.velocity = body.facing * current_speed
	body.input_velocity = body.velocity / maxf(speed, 1.0)
	body.engine_power = speed
	body.move_head(body.head + body.velocity * dt)
	if current_speed > 0.001:
		record_trail(body)
	activity = move_toward(activity, current_speed / maxf(speed, 1.0), dt * 5.0)
	phase = fmod(phase + lerpf(1.8, 6.4, activity) * dt, TAU)
	var leader: Vector2 = body.head
	for i in range(spine.size()):
		# Project from each follower's previous world position. The bend travels
		# down the body instead of every shell rebuilding from head-relative angles.
		var tangent: Vector2 = centers[i].direction_to(leader)
		var next = tangent.angle()
		centers[i] = body.ground_position(centers[i],leader - Vector2.from_angle(next) * body.body_spacing,27.0)
		spine[i] = next
		route[i] = next
		leader = centers[i]
	# Shells face the tangent through their centers, rather than the rigid link
	# ahead of them. A quickly turning head can lead without pulling the neck's
	# center around an artificial angular limit and whipping the following body.
	var previous = heading
	for i in spine.size():
		var behind = spine[mini(i+1,spine.size()-1)]
		var target = lerp_angle(spine[i],behind,0.5)
		if i==0: target=lerp_angle(target,heading,0.25)
		var next = lerp_angle(orientations[i],target,1.0-exp(-18.0*dt))
		orientations[i] = previous+clampf(angle_difference(previous,next),-MAX_BEND,MAX_BEND)
		previous = orientations[i]
	anchor = body.head

func advance_cave(body, dt: float, direction: Vector2, speed: float):
	elapsed += dt
	var input = direction.limit_length()
	var axis = input.normalized()
	var moving = input.length_squared() > 0.001
	var side = Vector2(body.facing).orthogonal()
	var narrow = body.terrain.wall_blocked(body.head + side * 60, 15) or body.terrain.wall_blocked(body.head - side * 60, 15)
	var wants_reverse = reverse_along_trail and narrow and input.dot(body.facing) < -0.65
	if not wants_reverse or axis.dot(blocked_reverse_axis) < .94: blocked_reverse_axis = Vector2.ZERO
	var current_speed = move_toward(body.velocity.length(), speed * input.length(), speed * (6.0 if moving else 10.0) * dt)
	var distance = current_speed * dt
	var old: Vector2 = body.head
	reversing = wants_reverse and blocked_reverse_axis == Vector2.ZERO
	if reversing and not _rewind_cave_trail(body, distance):
		# Once the old trail hits a lip, drive with the held input until the
		# head has turned or the input changes. Reusing the trail here can
		# oscillate between the same two contacts.
		blocked_reverse_axis = axis
		reversing = false
	if reversing or not moving:
		turn_rate = 0.0
	if not reversing:
		if moving:
			var heading: float = body.facing.angle()
			var error = angle_difference(heading, axis.angle())
			var desired_rate = clampf(error * TURN_GAIN, -TURN_SPEED, TURN_SPEED)
			turn_rate = lerpf(turn_rate, desired_rate, 1.0 - exp(-TURN_RESPONSE * dt))
			body.facing = Vector2.from_angle(heading + turn_rate * dt)
		var start: Vector2 = body.head
		var remaining = maxf(0.0, distance - old.distance_to(start))
		var drive: Vector2 = axis if blocked_reverse_axis != Vector2.ZERO else body.facing
		body.move_head(start + drive * remaining)
		if moving and drive.dot(axis) < .995 and start.distance_squared_to(body.head) <= .000001:
			body.move_head(start + axis * remaining)
		if old.distance_squared_to(body.head) > 0.000001: record_trail(body)
	body.velocity = (body.head - old) / maxf(dt, 0.00001)
	body.input_velocity = input; body.engine_power = speed
	activity = move_toward(activity, body.velocity.length() / maxf(speed, 1), dt * 5)
	phase = fmod(phase + lerpf(1.8, 6.4, activity) * dt, TAU)
	var trail = cave_trail(body)
	for i in centers.size():
		var pose: Dictionary = trail[i]
		var target: Vector2 = centers[i].move_toward(pose.point, maxf(speed, 180) * dt * 1.8)
		centers[i] = body.ground_position(centers[i], target, 27.0)
		spine[i] = Vector2(pose.direction).angle(); route[i] = spine[i]
		orientations[i] = lerp_angle(orientations[i], spine[i], 1 - exp(-18 * dt))
	anchor = body.head

func _rewind_cave_trail(body, distance: float) -> bool:
	var start: Vector2 = body.head
	var retreat: Vector2 = body.path_sample(distance).point
	body.move_head(retreat)
	var progress: float = (body.head - start).dot(start.direction_to(retreat))
	if progress < maxf(.000001, distance * .25): return false
	var remaining = distance if retreat.distance_squared_to(body.head) <= .000001 else minf(progress, distance)
	while body.history.size() > 2:
		var length = Vector2(body.history[0]).distance_to(body.history[1])
		if length > remaining + .0001: break
		remaining = maxf(0.0, remaining - length)
		body.history.remove_at(0)
	body.history[0] = body.head
	return true

func cave_trail(body) -> Array:
	# Sample the shared trail once for the entire chain, including 60 modules.
	var result: Array = []
	var cursor = 0
	var previous: Vector2 = body.head
	var traveled = 0.0
	for i in centers.size():
		var wanted = (i + 1) * body.body_spacing
		var found = false
		while cursor < body.history.size():
			var next: Vector2 = body.history[cursor]
			var length = previous.distance_to(next)
			if length > 0.0001 and traveled + length >= wanted:
				result.append({"point": previous.lerp(next, (wanted - traveled) / length), "direction": (previous - next).normalized()})
				found = true; break
			traveled += length; previous = next; cursor += 1
		if not found: result.append({"point": previous, "direction": body.facing})
	return result

func record_trail(body):
	body.history[0] = body.head
	var anchor: Vector2 = body.history[1]
	var distance = anchor.distance_to(body.head)
	while distance >= TRAIL_STEP:
		anchor = anchor.move_toward(body.head, TRAIL_STEP)
		body.history.insert(1, anchor)
		distance -= TRAIL_STEP
	var history_needed := maxi(2400, ceili((body.segment_count() + 2) * body.body_spacing / TRAIL_STEP) + 2)
	while body.history.size() > history_needed:
		body.history.pop_back()

func poses(body) -> Array:
	ensure_length(body)
	var result: Array = [{"point": body.head, "direction": body.facing}]
	if body.terrain != null and body.terrain.has_method("dig") and body.terrain.enabled:
		for i in centers.size(): result.append({"point": centers[i], "direction": Vector2.from_angle(orientations[i])})
		return result
	var point: Vector2 = body.head
	var previous = body.facing.angle()
	for i in range(body.segment_count()):
		var onset = smoothstep(0.0, 3.0, float(i + 1))
		var wave = sin(phase - (i + 1) * 0.9) * lerpf(0.045, 0.075, activity) * onset * smoothstep(0.0, 0.4, elapsed)
		point -= Vector2.from_angle(spine[i]+wave)*body.body_spacing
		if body.terrain!=null:
			point=body.ground_position(centers[i],point,27.0)
		var angle = previous+clampf(angle_difference(previous,orientations[i]+wave),-0.82,0.82)
		var direction = Vector2.from_angle(angle)
		result.append({"point": point, "direction": direction})
		previous = angle
	return result
