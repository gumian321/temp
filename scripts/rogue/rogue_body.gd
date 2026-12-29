extends "res://scripts/chain_centipede.gd"

const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const ORGAN_HEALTH = [44.0, 56.0, 68.0, 80.0]
const DASH_SPEED := 850.0

var arena_center = Vector2.INF
var arena_radius = 0.0
var sealed_x = INF
var speed_factor = 1.0
var was_dashing = false

func _init(character: String, cave, source):
	super(source)
	configure_character(character)
	terrain = cave
	history = terrain.initial_trail(head, facing)
	refresh_positions()
	step_flagella(0.0)

func module_cap() -> int:
	return parts.size() + detached_module_count() + pending.size() if character_id == "centipede" else super.module_cap()

func movement_speed() -> float:
	return super.movement_speed() * speed_factor

func advance(dt: float, axis: Vector2, movement_factor: float, dashing: bool, dash_speed: float = DASH_SPEED):
	speed_factor = movement_factor
	if not dashing:
		if was_dashing: velocity = velocity.limit_length(movement_speed())
		was_dashing = false
		step(dt, axis, false)
		return
	was_dashing = true
	terrain.dig(head, axis, facing, collision_radius(0), dt, true)
	facing = axis
	velocity = axis * dash_speed
	if character_id == "centipede":
		motion.step(self, dt, axis, dash_speed)
	else:
		var previous = head
		move_head(head + velocity * dt)
		velocity = (head - previous) / dt
		motion.record_trail(self)
		motion.elapsed += dt
		spider_rig.step(self, dt)
	refresh_positions()
	step_mount_sway(dt)
	step_flagella(dt)

static func arena_head_limit(outer_radius: float, character: String) -> float:
	# Include the visible mandibles and the spider's abdomen overhang.
	var clearance = 80.0 if character == "spider" else 64.0
	return maxf(0.0, outer_radius - clearance)

func move_head(desired: Vector2):
	desired.x = minf(desired.x, sealed_x)
	var confined = arena_center != Vector2.INF
	var limit = 0.0
	var safe_limit = 0.0
	if confined:
		limit = arena_head_limit(arena_radius, character_id)
		safe_limit = maxf(0.0, limit - .01)
		desired = arena_center + (desired - arena_center).limit_length(safe_limit)
	var radius = collision_radius(0)
	var next = terrain.move_player(head, desired, radius) if terrain is Ironjaw else ground_position(head, desired, radius)
	if confined and next.distance_squared_to(arena_center) > limit * limit:
		# A rock slide can carry the step outside the circle. Only keep its
		# projected endpoint if the direct step is still clear of the cave.
		next = arena_center + (next - arena_center).limit_length(safe_limit)
		if next.x > sealed_x: return
		if terrain is Ironjaw and terrain.drain_blocks(head, next, radius): return
		if terrain != null and not terrain.clear_segment(head, next, radius): return
	head = next

func module_index(id: String) -> int:
	return parts.find_custom(func(part): return part.id == id)

func has_detached_organ(id: String) -> bool:
	for group in detached_fragments:
		for part in group.parts:
			if part.id == id: return true
	return false

static func organ_max_health(rank: int) -> float:
	return ORGAN_HEALTH[clampi(rank - 1, 0, ORGAN_HEALTH.size() - 1)]

func refresh_upgrades():
	var organs = parts.slice(1)
	for group in detached_fragments: organs.append_array(group.parts)
	var integrity = PackedFloat64Array()
	for part in organs: integrity.append(clampf(float(part.hp) / maxf(1.0, part.max_hp), 0.0, 1.0))
	super.refresh_upgrades()
	for i in organs.size():
		var part: Dictionary = organs[i]
		part.max_hp = organ_max_health(int(part.get("fusion_level", 1)))
		part.hp = part.max_hp * integrity[i]

func change_organ(index: int, id: String, rank: int):
	if parts[index].id != id:
		parts[index].erase("weapon_clock")
		parts[index].erase("lash_state")
		parts[index].erase("branch_state")
	parts[index].erase("borrowed")
	parts[index].erase("owned_rank")
	parts[index].id = id
	parts[index].fusion_level = rank
	refresh_upgrades()
	step_flagella(0.0)

func apply_weapon_parts(loadout: Array[Dictionary]):
	var next = [parts[0]]
	var available := parts.slice(1)
	for item in loadout:
		var index := available.find_custom(func(part): return part.id == item.id and part.fusion_level == item.get("temporary_rank", item.rank))
		var part: Dictionary = available.pop_at(index) if index >= 0 else make_part(item.id, mount_cell(item.mount))
		part.segment = item.mount
		part.slot = 4
		part.erase("borrowed")
		part.erase("owned_rank")
		if item.get("borrowed", false): part.borrowed = true
		if item.has("temporary_rank"): part.owned_rank = item.rank
		part.fusion_level = item.get("temporary_rank", item.rank)
		part.max_hp = organ_max_health(part.fusion_level)
		part.hp = part.max_hp * float(item.get("integrity", 1.0))
		next.append(part)
	parts.assign(next)
	refresh_positions()
	refresh_upgrades()
	step_flagella(0.0)

func arrive(new_cave):
	terrain = new_cave
	head = Vector2.ZERO
	facing = Vector2.RIGHT
	velocity = Vector2.ZERO
	arena_center = Vector2.INF
	sealed_x = INF
	was_dashing = false
	motion.reset()
	spider_rig.reset()
	character_reset_serial += 1
	history = terrain.initial_trail(head, facing)
	settle_at_entrance()

func settle_at_entrance():
	if character_id == "centipede" and parts.size() > 1:
		var needed: float = (segment_count() + 1) * body_spacing
		var length := 0.0
		for i in range(1, history.size()): length += history[i - 1].distance_to(history[i])
		# Fold an exceptionally long tail along the already-cleared spiral at the entrance.
		# As the head explores, its real route gradually replaces this starting trail.
		if length < needed and history.size() > 2:
			var spiral := history.duplicate()
			var index := spiral.size() - 1
			var direction := -1
			while length < needed:
				index += direction
				var next: Vector2 = spiral[index]
				length += history.back().distance_to(next)
				history.append(next)
				if index == 0 or index == spiral.size() - 1: direction = -direction
		motion.ensure_length(self)
		var poses := motion.cave_trail(self)
		for i in poses.size():
			motion.centers[i] = poses[i].point
			var angle: float = poses[i].direction.angle()
			motion.spine[i] = angle
			motion.route[i] = angle
			motion.orientations[i] = angle
	refresh_positions()
	step_flagella(0.0)
