extends RefCounted
## Presentation state, sampled from the positions the simulation actually moved.
## Planted feet live in world space so camera motion, steering and pauses cannot
## make a stationary foot drift.

const Art := preload("res://scripts/open_mine/mine_enemy_rig.gd")
const MIN_MOTION := 7.5
const TURN_PACE := .43

class Foot:
	var contact := Vector2.ZERO
	var start := Vector2.ZERO
	var landing := Vector2.ZERO
	var hip := Vector2.ZERO
	var knee := Vector2.ZERO
	var toe := Vector2.ZERO
	var swings := false

class Pose:
	var actor: Dictionary
	var rig: Art.Rig
	var species: String
	var extent: float
	var position: Vector2
	var heading: float
	var recoil := Vector2.ONE
	var sampled_at: float
	var velocity := Vector2.ZERO
	var feet: Array[Foot] = []
	var step_group := 0
	var step_clock := 1.0
	var step_time := .10
	var distance_to_step := 0.0
	var wing_phase := 0.0
	var wing_spread := 1.0
	var claw_sweep := 0.0
	var frame: int

	func _init(source: Dictionary, model: Art.Rig, size: float, now: float, scale: Vector2):
		actor = source
		species = source.species
		rig = model
		extent = size
		position = source.pos
		heading = source.angle
		sampled_at = now
		recoil = scale
		step_group = int(actor.uid) & 1
		distance_to_step = extent * rig.stride * .52
		wing_phase = fposmod(float(actor.uid) * 1.73, TAU)
		var basis := _basis()
		for joint in rig.joints:
			var foot := Foot.new()
			feet.append(foot)
			if joint.type != Art.FOOT: continue
			foot.contact = basis * _under_shoulder(joint)
			_solve_foot(foot, joint, basis.affine_inverse())

	func _basis() -> Transform2D:
		return Transform2D(heading + PI * .5, Vector2.ONE * extent, 0.0, position)

	func _under_shoulder(joint: Art.Joint) -> Vector2:
		# Slightly bent at rest, leaving room to reach forward without stretching.
		return joint.hip * recoil + (joint.toe - joint.hip) * .90

	func _solve_foot(foot: Foot, joint: Art.Joint, inverse: Transform2D):
		foot.hip = joint.hip * recoil
		var span := inverse * foot.contact - foot.hip
		var direction := span.normalized() if span.length_squared() > .0000001 else joint.hip.direction_to(joint.toe)
		var reach := clampf(span.length(), absf(joint.upper_length - joint.lower_length) + .001,
			joint.upper_length + joint.lower_length - .001)
		var along := (joint.upper_length ** 2 + reach ** 2 - joint.lower_length ** 2) / (2.0 * reach)
		var out := sqrt(maxf(0.0, joint.upper_length ** 2 - along ** 2)) * joint.bend
		foot.knee = foot.hip + direction * along + direction.orthogonal() * out
		foot.toe = foot.hip + direction * reach

	func step(source: Dictionary, now: float, scale: Vector2, cave):
		var delta := now - sampled_at
		if delta <= 0.0: return
		var travel: Vector2 = Vector2(source.pos) - position
		sampled_at = now
		position = source.pos
		recoil = scale
		var real_velocity := travel / delta
		velocity = velocity.lerp(real_velocity, 1.0 - exp(-22.0 * delta))
		var braced: bool = source.get("mine_aiming", false) or float(source.get("windup", 0.0)) > 0.0
		var charging := float(source.get("charge", 0.0)) > 0.0
		var sliding := Vector2(source.get("knock", Vector2.ZERO)).length_squared() > 125.0 ** 2
		var set_facing: bool = source.get("frontal_armor", false) or braced or charging
		var angle: float = source.angle
		if not set_facing and not sliding and source.kind != "shooter" and velocity.length_squared() > 24.0 ** 2:
			angle = velocity.angle()
		var old_heading := heading
		var turn_limit := 10.0 if species == "mantis" else 8.0
		heading = angle if set_facing else rotate_toward(heading, angle, delta * turn_limit)
		var turned := angle_difference(old_heading, heading)
		if species == "moth":
			wing_phase = fposmod(wing_phase + delta * TAU * 7.5, TAU)
			var flight := smoothstep(5.0, 64.0, velocity.length()) if not braced else 0.0
			var span := 1.0 - (.13 + .08 * cos(wing_phase)) * flight
			wing_spread = move_toward(wing_spread, span, delta * 8.0)
			return
		var basis := _basis()
		var unlocked_turn := absf(turned) if not braced else 0.0
		var spacing := extent * rig.stride
		var distance := travel.length() + unlocked_turn * extent * TURN_PACE
		var pace := distance / delta
		if pace > MIN_MOTION and not sliding:
			distance_to_step = minf(distance_to_step + distance, spacing * 1.6)
		else:
			distance_to_step = minf(distance_to_step, spacing * .58)
		step_clock = minf(1.0, step_clock + delta / step_time)
		for index in feet.size():
			var foot := feet[index]
			if foot.swings:
				var joint := rig.joints[index]
				var lift := sin(step_clock * PI) * extent * .045
				var tuck := Vector2(-joint.side, -.23).rotated(heading + PI * .5)
				foot.contact = foot.start.lerp(foot.landing, smoothstep(0.0, 1.0, step_clock)) + tuck * lift
				foot.swings = step_clock < 1.0
		if step_clock >= 1.0 and distance_to_step >= spacing:
			var interval := spacing / maxf(MIN_MOTION, pace)
			step_time = clampf(interval * rig.swing_share, .048, .16)
			var predicted := real_velocity.lerp(velocity, .28)
			var angular_speed := turned / delta
			var landing_basis := _predict_basis(predicted, angular_speed, step_time)
			var stance_end := _predict_basis(predicted, angular_speed, maxf(step_time + .03, interval * 2.0))
			step_clock = 0.0
			distance_to_step -= spacing
			step_group = 1 - step_group
			for index in feet.size():
				var joint := rig.joints[index]
				if joint.type != Art.FOOT or joint.group != step_group: continue
				var foot := feet[index]
				foot.start = foot.contact
				foot.landing = _landing_point(joint, landing_basis, stance_end)
				if cave != null and cave.wall_blocked(foot.landing, 2.0):
					foot.landing = cave.move(position, foot.landing, 2.0)
				foot.swings = true
		var armed := .22 if braced else (-.16 if charging else 0.0)
		var swing := sin(PI * step_clock) * (.08 if step_group == 0 else -.08)
		claw_sweep = move_toward(claw_sweep, armed + swing, delta * 3.0)
		var inverse := basis.affine_inverse()
		for index in feet.size():
			if rig.joints[index].type == Art.FOOT:
				_solve_foot(feet[index], rig.joints[index], inverse)

	func _predict_basis(speed: Vector2, angular_speed: float, after: float) -> Transform2D:
		var turn := clampf(angular_speed * after, -.66, .66)
		return Transform2D(heading + turn + PI * .5, Vector2.ONE * extent, 0.0,
			position + (speed.rotated(turn * .5) * after).limit_length(extent * .55))

	func _landing_point(joint: Art.Joint, landing: Transform2D, leaving: Transform2D) -> Vector2:
		# A contact must be reachable from touchdown through the end of its stance.
		# Project the neutral toe into the overlap of the two reach circles.
		var touchdown := landing * (joint.hip * recoil)
		var release := leaving * (joint.hip * recoil)
		var middle := touchdown.lerp(release, .5)
		var half_span := touchdown.distance_to(release) * .5
		var reach := (joint.upper_length + joint.lower_length - .007) * extent
		if half_span >= reach: return middle
		var natural := landing.basis_xform(_under_shoulder(joint) - joint.hip * recoil)
		var forward := touchdown.direction_to(release) if half_span > .001 else Vector2.from_angle(heading)
		var side := forward.orthogonal()
		var across_limit := sqrt(reach * reach - half_span * half_span)
		var across := clampf(natural.dot(side), -across_limit, across_limit)
		var along_limit := maxf(0.0, sqrt(reach * reach - across * across) - half_span)
		return middle + side * across + forward * clampf(natural.dot(forward), -along_limit, along_limit)

	func contact_points() -> PackedVector2Array:
		var points := PackedVector2Array()
		var basis := _basis()
		for index in feet.size():
			if rig.joints[index].type != Art.FOOT: continue
			var foot := feet[index]
			points.append(basis * foot.hip)
			points.append(basis * foot.knee)
			points.append(basis * foot.toe)
		return points

class Batch:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()

	func clear():
		points.clear()
		uv.clear()
		indices.clear()
		colors.clear()

	func add(cut: Art.Cutout, transform: Transform2D):
		var first := points.size()
		points.append_array(transform * cut.points)
		uv.append_array(cut.uv)
		for index in cut.indices:
			indices.append(first + index)

	func paint(canvas: CanvasItem, texture: Texture2D):
		if indices.is_empty(): return
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors,
			uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())

var poses := {}
var batches := {}
var frame := 0

func sync(canvas, run, visible: Rect2):
	frame += 1
	var now: float = run.elapsed
	for actor: Dictionary in run.enemies:
		var species: String = actor.species
		if actor.hp <= 0.0 or actor.kind == "boss" or not Art.supports(species) or not visible.has_point(actor.pos):
			continue
		var pose: Pose = poses.get(actor.uid)
		var extent := Art.SPIDER_EXTENT if species == "widow" else float(actor.get("visual_extent", actor.radius * 2.8 + 10.0))
		var reset := pose == null or not is_same(pose.actor, actor) or pose.species != species
		if not reset:
			reset = now < pose.sampled_at or now - pose.sampled_at > .24 \
				or pose.position.distance_squared_to(actor.pos) > (extent * .75) ** 2
		var recoil: Vector2 = canvas._enemy_hit_scale(actor)
		if reset:
			pose = Pose.new(actor, Art.rig_for(species), extent, now, recoil)
			poses[actor.uid] = pose
		else:
			pose.step(actor, now, recoil, run.cave)
		pose.frame = frame
	for uid in poses.keys():
		if poses[uid].frame != frame: poses.erase(uid)

func paint(canvas):
	for batch: Batch in batches.values():
		batch.clear()
	for pose: Pose in poses.values():
		if pose.rig.body == null: continue # The spider has its own shell and leg renderer.
		if not batches.has(pose.species): batches[pose.species] = Batch.new()
		_add_actor(canvas, batches[pose.species], pose)
	for species: String in batches:
		batches[species].paint(canvas, Art.rig_for(species).atlas)

func _add_actor(canvas, batch: Batch, pose: Pose):
	var actor := pose.actor
	var pivot: Vector2 = canvas.world(pose.position)
	pivot.y -= float(actor.get("drill_lift", 0.0)) * canvas.zoom
	var angle := pose.heading + PI * .5 + float(actor.get("drill_tilt", 0.0))
	var basis := Transform2D(angle, Vector2.ONE * pose.extent * float(canvas.zoom), 0.0, pivot)
	var first := batch.points.size()
	for index in pose.rig.joints.size():
		var joint := pose.rig.joints[index]
		var foot := pose.feet[index]
		match joint.type:
			Art.FOOT:
				batch.add(joint.upper, basis * _joint_transform(joint.hip, joint.knee, foot.hip, foot.knee))
				batch.add(joint.lower, basis * _joint_transform(joint.knee, joint.toe, foot.knee, foot.toe))
			Art.CLAW:
				var curl := pose.claw_sweep * joint.side
				batch.add(joint.upper, basis * Transform2D(curl, joint.hip * pose.recoil - joint.hip.rotated(curl)))
			Art.WING:
				var spread := Vector2(pose.wing_spread, 1.0)
				batch.add(joint.upper, basis * Transform2D(0.0, spread, 0.0, joint.hip * (pose.recoil - spread)))
	batch.add(pose.rig.body, basis.scaled_local(pose.recoil))
	var tint: Color = canvas._enemy_tint(actor)
	batch.colors.resize(batch.points.size())
	for index in range(first, batch.points.size()):
		batch.colors[index] = tint

static func _joint_transform(a: Vector2, b: Vector2, shoulder: Vector2, joint: Vector2) -> Transform2D:
	var angle := (b - a).angle_to(joint - shoulder)
	return Transform2D(angle, shoulder - a.rotated(angle))
