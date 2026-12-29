extends RefCounted

const LAUNCH_GAP := .24
const FLIGHT_LIMIT := 2.25
const CONTACT_HEIGHT := 24.0
const RELOCK_INTERVAL := .12

var launch_at: float
var arrived_at := INF
var rank: int
var index: int
var origin := Vector2.ZERO
var position := Vector2.ZERO
var departure := Vector2.RIGHT
var goal: Vector2
var bank := 0.0
var bounds := Rect2()
# Ground position uses X and Z. Y holds visual height in the same pixel units.
var path := PackedVector3Array()
var sample_ages := PackedFloat32Array()
var muzzle_offset := Vector3.INF

var target: Dictionary
var _next_relock := 0.0
var _spread_angle: float
var _spread_duration: float
var _heading := Vector2.RIGHT
var _height: float
var _cruise_speed: float
var _approach := 0.0


func _init(start_time: float, grade: int, shot_index: int, focus: Dictionary, spread_angle: float) -> void:
	launch_at = start_time
	rank = grade
	index = shot_index
	target = focus
	goal = focus.pos
	_spread_angle = spread_angle
	_spread_duration = .26 + (rank - 1) * .013 + index * .024
	_height = cruise_height()


func cruise_height() -> float:
	return 51.0 + rank * 2.2 + index * 7.0


func advance(run, dt: float) -> bool:
	var clock: float = run.elapsed
	if clock < launch_at: return false
	if path.is_empty():
		origin = run.cast_origin("sun_lance")
		position = origin
		bounds = Rect2(origin, Vector2.ZERO)
		launch_at = clock
		_track(run)
		departure = run._shot_direction(origin, goal).rotated(_spread_angle)
		_heading = departure
		_cruise_speed = (345.0 + clampf((origin.distance_to(goal) - 270.0) * .40, 0.0, 115.0)) * (1.0 - (rank - 1) * .010)
		_record(0.0)
		return false

	var age := clock - launch_at
	if age >= FLIGHT_LIMIT: return true
	var step := minf(dt, age - sample_ages[-1])
	if step <= 0.0: return false
	_track(run)
	var distance := position.distance_to(goal)
	var fan := 1.0 - smoothstep(.07, _spread_duration, age)
	var aim: Vector2 = run._shot_direction(position, goal)
	var desired := aim.slerp(departure, fan)
	var turn_rate := lerpf(11.5, 5.6, smoothstep(45.0, 160.0, distance))
	var turn := clampf(_heading.angle_to(desired), -turn_rate * step, turn_rate * step)
	var speed := _cruise_speed * lerpf(.93, 1.26, smoothstep(.14, .76, age))
	var ahead := position + _heading.rotated(turn * .5) * (speed * step)
	_heading = _heading.rotated(turn)
	bank = lerpf(bank, clampf(turn / step * -.11, -.72, .72), 1.0 - exp(-12.0 * step))

	# Hold a single cruising height. Once the missile closes in, keep its approach low.
	_approach = maxf(_approach, (1.0 - smoothstep(18.0, 126.0, distance)) * smoothstep(.20, .41, age))
	_height = move_toward(_height, lerpf(cruise_height(), CONTACT_HEIGHT, _approach), 145.0 * step)
	var contact := Geometry2D.get_closest_point_to_segment(goal, position, ahead)
	var tolerance := clampf(float(target.get("radius", 24.0)) * .42, 8.0, 22.0)
	if age > .23 and contact.distance_squared_to(goal) <= tolerance * tolerance and run.line_clear(contact, goal):
		position = contact
		arrived_at = clock
	else:
		position = ahead
	_record(age)
	return arrived_at < INF


func _track(run) -> void:
	if (target.is_empty() or target.hp <= 0.0) and run.elapsed >= _next_relock:
		_next_relock = run.elapsed + RELOCK_INTERVAL
		target = run.target(position, 420.0, {}, true)
		if target.is_empty(): target = run._target_nest(position, 420.0)
	if not target.is_empty() and target.hp > 0.0:
		goal = target.pos


func _record(age: float) -> void:
	path.append(Vector3(position.x, _height, position.y))
	sample_ages.append(age)
	bounds = bounds.expand(position)
