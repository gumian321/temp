extends RefCounted

const ID := "mirror_ray"
const CONTACT := "mirror_missile_contact"
const FINISH := "mirror_missile_finish"
const DEPARTURE_STEPS := 24
const CHASE_STEPS := 16
const CHASE_START := .56
const LOCK_INTERVAL := .085
const FLIGHT_LIMIT := 2.60
const VOLLEY_COUNTS := [1, 1, 2, 2, 3, 3, 4, 4, 5, 5]
const START_HEIGHT := 38.0
const FINISH_HEIGHT := 24.0
const FADE_TIME := .32

var grade: int
var index: int
var launch_at: float
var launch_interval := .24
var turned_at := INF
var locked_at := INF
var arrived_at := INF
var origin := Vector2.ZERO
var departure := Vector2.RIGHT
var reversal := Vector3.INF
var focus: Dictionary
var contacts: Dictionary
var bounds := Rect2()
# Map X and Y are stored in X and Z. Y is the rendered flight height in map units.
var path := PackedVector3Array()
var sample_ages := PackedFloat32Array()
var muzzle_offset := Vector3.INF

var _side: float
var _arc_scale: Vector2
var _goal: Vector2
var _heading := Vector3.FORWARD
var _speed: float
var _route := PackedVector3Array()
var _next := 0
var _reversal_index := -1
var _chasing := false
var _next_lock := INF


func _init(at: float, level: int, rank: int, shot_index: int, target: Dictionary, side: float,
		arc_scale := Vector2.ONE) -> void:
	launch_at = at
	grade = level
	index = shot_index
	focus = target
	_side = side
	_arc_scale = arc_scale
	_goal = target.pos
	contacts = {"hit": {}, "hit_radius": 13.0 + rank * 4.0}


static func volley_count(level: int) -> int:
	return VOLLEY_COUNTS[clampi(level, 1, VOLLEY_COUNTS.size()) - 1]


func thrust(clock: float) -> float:
	return smoothstep(0.0, .20, clock - locked_at)


static func ground_point(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


static func _lift(at: Vector2, height: float) -> Vector3:
	return Vector3(at.x, height, at.y)


func advance(run, dt: float) -> bool:
	var clock: float = run.elapsed
	if clock < launch_at: return false
	if path.is_empty():
		return not _begin(run, clock)
	if clock - launch_at >= FLIGHT_LIMIT:
		arrived_at = clock
		return true
	if _chasing and clock >= _next_lock: _plan_chase(run, clock, false)
	var speed := _speed * lerpf(.86, 1.84, thrust(clock))
	var remaining := speed * minf(dt, maxf(0.0, clock - launch_at - sample_ages[-1]))
	while remaining > .0001:
		if _next == _route.size():
			if _chasing: break
			_chasing = true
			locked_at = clock
			_plan_chase(run, clock, true)
		var from := path[-1]
		var way := _route[_next]
		var distance := from.distance_to(way)
		var stride := minf(distance, remaining)
		var to := from.move_toward(way, stride)
		var ground := ground_point(to)
		var safe: Vector2 = run.clip_to_cave(ground_point(from), ground) if ground_point(from) != ground else ground
		var blocked := not safe.is_equal_approx(ground)
		if blocked:
			var proportion := ground_point(from).distance_to(safe) / maxf(.001, ground_point(from).distance_to(ground))
			to = _lift(safe, lerpf(from.y, to.y, proportion))
		remaining -= stride
		var sample_at := clock - remaining / speed
		if not to.is_equal_approx(from):
			_heading = from.direction_to(to)
			_record(to, sample_at - launch_at)
		if blocked:
			arrived_at = clock
			return true
		if stride < distance: return false
		if not _chasing and _next == _reversal_index: turned_at = sample_at
		_next += 1
	if not _chasing or _next < _route.size(): return false
	arrived_at = clock
	return true


func _begin(run, clock: float) -> bool:
	origin = run.cast_origin(ID)
	if focus.hp <= 0.0:
		var replacement: Dictionary = run.target(origin, 546.0)
		if replacement.is_empty(): replacement = run._target_nest(origin, 546.0)
		if not replacement.is_empty(): focus = replacement
	if focus.hp > 0.0: _goal = focus.pos
	launch_at = clock
	bounds = Rect2(origin, Vector2.ZERO)
	_record(_lift(origin, START_HEIGHT), 0.0)
	var aim: Vector2 = run._shot_direction(origin, _goal)
	_speed = 303.0 + clampf((origin.distance_to(_goal) - 105.0) * .38, 0.0, 221.0)
	if _plan_departure(run, aim): return true
	path.clear()
	sample_ages.clear()
	return false


func _plan_departure(run, aim: Vector2) -> bool:
	var range_to_goal := origin.distance_to(_goal)
	var backward := (150.0 + grade * 5.0 + minf(96.0, range_to_goal) * .26) * _arc_scale.x
	var spread := (156.0 + grade * 5.0 + minf(300.0, range_to_goal) * .15) * _arc_scale.y
	var start := path[0]
	var end := _lift(_goal, FINISH_HEIGHT)
	for scale: float in [1.0, .70, .46, .28, .14]:
		for side: float in [_side, -_side]:
			# Both control points sit behind the muzzle relative to the target.
			var rear := origin - aim * (backward * scale)
			var wing := aim.orthogonal() * (spread * scale * side)
			var first := _lift(rear + wing * .12, 79.0 + grade * 3.4)
			var second := _lift(origin.lerp(rear, .61) + wing, 106.0 + grade * 4.4 + index * 8.0)
			var candidate := _curve(start, first, second, end, DEPARTURE_STEPS, CHASE_START)
			if not _open_route(run, candidate): continue
			_route = candidate
			departure = origin.direction_to(ground_point(first))
			_heading = start.direction_to(first)
			var farthest := 0.0
			for i in _route.size():
				var behind := (origin - ground_point(_route[i])).dot(aim)
				if behind <= farthest: continue
				farthest = behind
				_reversal_index = i
				reversal = _route[i]
			return true
	return false


func _open_route(run, candidate: PackedVector3Array) -> bool:
	var from := origin
	for sample in candidate:
		var at := ground_point(sample)
		if not run.line_clear(from, at): return false
		from = at
	return run.line_clear(from, _goal)


func _plan_chase(run, clock: float, start_chase: bool) -> void:
	_next_lock = clock + LOCK_INTERVAL
	var from := path[-1]
	var start := ground_point(from)
	var heading := ground_point(_heading).normalized()
	if focus.hp <= 0.0:
		var replacement: Dictionary = run.target(start, 340.0, {}, false, -heading)
		if replacement.is_empty(): replacement = run._target_nest(start, 340.0)
		if not replacement.is_empty(): focus = replacement
	var live: Vector2 = focus.pos
	var changed: bool = focus.hp > 0.0 and live.distance_squared_to(_goal) >= 8.0 * 8.0 \
		and start.direction_to(live).dot(heading) > .35 and run.line_clear(start, live)
	if changed: _goal = live
	if not start_chase and not changed: return
	var end := _lift(_goal, FINISH_HEIGHT)
	var span := from.distance_to(end)
	# Carry the incoming tangent into the replacement curve so aiming never snaps the rocket.
	var first := from + _heading * minf(span * .35, 94.0)
	var second := end - _lift(start.direction_to(_goal) * (span * .27), -minf(span * .07, 17.0))
	_route = _curve(from, first, second, end, CHASE_STEPS, 1.0)
	_next = 0


static func _curve(start: Vector3, first: Vector3, second: Vector3, end: Vector3, steps: int, through: float) -> PackedVector3Array:
	var samples := PackedVector3Array()
	for i in range(1, steps + 1):
		samples.append(start.bezier_interpolate(first, second, end, through * float(i) / steps))
	return samples


func _record(at: Vector3, age: float) -> void:
	path.append(at)
	sample_ages.append(age)
	bounds = bounds.expand(ground_point(at))
