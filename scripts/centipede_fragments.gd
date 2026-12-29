extends RefCounted
## Salvage is encounter-local. Living detached modules keep identity and damage;
## only the connected body participates in combat. No module is cloned or healed.
const PICKUP_RADIUS = 96.0
const PICKUP_DELAY = 1.0
const WAKE_DELAY = 0.085
var groups: Array = []
var serial = 0

func clear():
	groups.clear()
	serial = 0

func count() -> int:
	var total = 0
	for group in groups: total += group.parts.size()
	return total

func sever(body, indices: Array):
	if indices.is_empty(): return
	if body.character_id == "spider" and body.preserve_spider_fragments:
		_sever_legs(body,indices)
		return
	if body.character_id != "centipede":
		body.remove_parts(indices)
		return
	var ordered: Array = body.body_part_indices()
	var cut = false
	var removed: Array = []
	var survivors: Array = []
	var poses: Array = []
	for index in ordered:
		var part: Dictionary = body.parts[index]
		var dead = index in indices or float(part.hp) <= 0
		if dead:
			cut = true
			store_group(survivors, poses)
			survivors = []; poses = []
		if not cut: continue
		removed.append(index)
		if dead: continue
		survivors.append(part)
		var pose: Dictionary = body.segment_pose(int(part.segment))
		poses.append({"point":Vector2(pose.point),"direction":Vector2(pose.direction),"activation":0.0})
	store_group(survivors, poses)
	body.remove_parts(removed)

func _sever_legs(body, indices: Array):
	var removed := []
	for leg in body.SPIDER_LEGS:
		var cut := false
		var survivors := []
		var poses := []
		for index: int in body.spider_leg_indices(leg):
			var part: Dictionary = body.parts[index]
			if index in indices or part.hp <= 0.0:
				cut = true
				removed.append(index)
				store_group(survivors,poses)
				survivors = []
				poses = []
			elif cut:
				removed.append(index)
				survivors.append(part)
				var pose: Dictionary = body.segment_pose(part.segment)
				poses.append({"point":pose.point,"direction":pose.direction,"activation":0.0})
		store_group(survivors,poses)
	body.remove_parts(removed)

func store_group(parts: Array, poses: Array):
	if parts.is_empty(): return
	serial += 1
	groups.append({"uid":serial,"parts":parts,"poses":poses,"age":0.0,"state":"dormant","wake_age":0.0})

func seed_recovered_motion(body, group: Dictionary, original_count: int):
	body.motion.ensure_length(body)
	var leader: Vector2 = body.segment_pose(original_count).point
	var physical: Vector2 = body.head if original_count==0 else body.motion.centers[original_count-1]
	for j in group.parts.size():
		var i = original_count+j
		var pose: Dictionary = group.poses[j]
		if body.terrain != null and body.terrain.has_method("dig") and body.terrain.enabled:
			body.motion.centers[i] = pose.point
			body.motion.spine[i] = Vector2(pose.direction).angle()
			body.motion.route[i] = body.motion.spine[i]
			body.motion.orientations[i] = body.motion.spine[i]
			leader = pose.point
			continue
		var wave = sin(body.motion.phase-(i+1)*0.9)*lerpf(0.045,0.075,body.motion.activity)*smoothstep(0.0,3.0,float(i+1))*smoothstep(0.0,0.4,body.motion.elapsed)
		var angle = Vector2(pose.point).direction_to(leader).angle()-wave
		body.motion.spine[i]=angle
		body.motion.route[i]=angle
		body.motion.orientations[i]=Vector2(pose.direction).angle()-wave
		physical-=Vector2.from_angle(angle)*body.body_spacing
		body.motion.centers[i]=physical
		leader=pose.point

func step(body, dt: float):
	if dt <= 0 or groups.is_empty() or body.parts.is_empty() or body.parts[0].hp <= 0: return
	dt = clampf(dt,0.0,0.1)
	var busy = false
	for group in groups:
		group.age += dt
		if group.state == "waking": busy = true
	# Curl poses are a different solver; freeze assembly until uncurl finishes.
	if body.coil_rig.engaged(): return
	if not busy:
		for group in groups:
			if group.age < PICKUP_DELAY: continue
			var near = false
			for pose in group.poses:
				if body.head.distance_squared_to(pose.point) <= PICKUP_RADIUS*PICKUP_RADIUS: near = true; break
			if near:
				group.state = "waking"
				break
	for group in groups:
		if group.state != "waking": continue
		group.wake_age += dt
		if body.character_id == "spider":
			_recover_legs(body,group,dt)
			return
		var leader: Vector2 = body.segment_pose(body.segment_count()).point
		var complete = true
		for i in group.parts.size():
			var local_age: float = maxf(0.0,float(group.wake_age)-float(i)*WAKE_DELAY)
			var pose: Dictionary = group.poses[i]
			pose.activation = smoothstep(0.0,0.55,local_age)
			if local_age > 0:
				# A critically damped approach with finite speed, never teleporting.
				var tangent: Vector2 = Vector2(pose.point).direction_to(leader)
				if tangent.length_squared()<0.001: tangent=Vector2(pose.direction)
				var target: Vector2 = leader-tangent*body.body_spacing
				var cave = body.terrain != null and body.terrain.has_method("dig") and body.terrain.enabled
				if cave: target = body.path_sample((body.segment_count() + i + 1) * body.body_spacing).point
				var delta: Vector2 = target-Vector2(pose.point)
				if cave and not body.terrain.clear_segment(pose.point, target, 27):
					delta = body.terrain.direction(pose.point, target, 27, group.parts[i]) * delta.length()
				pose.point = body.ground_position(pose.point,pose.point+delta.limit_length(720.0*dt)*minf(1.0,local_age/0.25),27.0)
				pose.direction = Vector2.from_angle(lerp_angle(Vector2(pose.direction).angle(),tangent.angle(),1.0-exp(-12.0*dt)))
				group.parts[i].position = pose.point
				if local_age < 0.75 or (Vector2(pose.point).distance_to(target) > 0.01 if cave else absf(Vector2(pose.point).distance_to(leader)-body.body_spacing)>0.01): complete = false
			leader=pose.point
		if complete:
			var original_count: int = body.segment_count()
			var next: int = original_count+1
			for part in group.parts:
				part.segment=next; next+=1
				# Elapsed cooldowns stay frozen during salvage; no free volley,
				# shield recharge, HP repair or fusion-level reset on pickup.
				body.parts.append(part)
			seed_recovered_motion(body,group,original_count)
			body.refresh_positions()
			groups.erase(group)
			body.emit_feedback("installed",group.parts.map(func(p):return p.feedback_uid))
		return

func _recover_legs(body, group: Dictionary, dt: float):
	if body.parts.size() - 1 + group.parts.size() > body.module_cap():
		group.state = "dormant"
		group.wake_age = 0.0
		return
	var close := true
	for index in group.poses.size():
		var pose: Dictionary = group.poses[index]
		var time: float = maxf(0.0,group.wake_age-index*WAKE_DELAY)
		var delta: Vector2 = body.head - pose.point
		pose.activation = smoothstep(0.0,.55,time)
		if time < .15 or delta.length_squared() > 32.0**2: close = false
		if time <= 0.0: continue
		pose.point = body.ground_position(pose.point,pose.point+delta.limit_length(520.0*dt),15.0)
		pose.direction = delta.normalized() if not delta.is_zero_approx() else pose.direction
		group.parts[index].position = pose.point
	if not close or group.wake_age < .74: return
	for part: Dictionary in group.parts:
		var leg: int = body.spider_leg_for_mount(part.segment)
		var depth: int = body.spider_leg_count(leg)
		part.segment = body.spider_mount(leg,depth)
		if part.segment < 1: part.segment = body.first_free_mount().x
		body.parts.append(part)
	groups.erase(group)
	body.refresh_positions()
	body.emit_feedback("installed",group.parts.map(func(part): return part.feedback_uid))
