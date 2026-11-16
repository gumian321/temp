extends "res://scripts/chain_centipede.gd"

const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const ORGAN_HEALTH = [44.0, 56.0, 68.0, 80.0]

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

func movement_speed() -> float:
	return super.movement_speed() * speed_factor

func advance(dt: float, axis: Vector2, movement_factor: float, dashing: bool):
	speed_factor = movement_factor
	if not dashing:
		if was_dashing: velocity = velocity.limit_length(movement_speed())
		was_dashing = false
		step(dt, axis, false)
		return
	was_dashing = true
	const DASH_SPEED = 850.0
	terrain.dig(head, axis, facing, collision_radius(0), dt, true)
	facing = axis
	velocity = axis * DASH_SPEED
	if character_id == "centipede":
		motion.step(self, dt, axis, DASH_SPEED)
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

func move_head(desired: Vector2):
	desired.x = minf(desired.x, sealed_x)
	if arena_center != Vector2.INF:
		desired = arena_center + (desired - arena_center).limit_length(arena_radius)
	var radius = collision_radius(0)
	var next = terrain.move_player(head, desired, radius) if terrain is Ironjaw else ground_position(head, desired, radius)
	# Sliding along stone must also respect the active boss arena.
	if arena_center == Vector2.INF or next.distance_squared_to(arena_center) <= arena_radius * arena_radius + 0.01:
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
	parts[index].id = id
	parts[index].fusion_level = rank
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
	refresh_positions()
	step_flagella(0.0)
