extends RefCounted

const ID := "slipstream"
const VISUAL := "wind_spirit_summon"
const CONTACT := "wind_spirit_contact"
const FOLLOW_THROUGH := .19
const SLOTS := [-.62, 1.0, -1.14, 1.21, -1.31]
const TURN_OFFSETS := [.18, -.22, -.31, -.24, -.35]

class Spirit:
	var order: int
	var lane: float
	var appears: float
	var releases: float
	var position: Vector2
	var height: float
	var start: Vector2
	var start_height: float
	var aim: Vector2
	var launch_offset := Vector3.ZERO
	var turn_offset := Vector3.ZERO
	var turn_tangent := Vector3.ZERO
	var approach_offset := Vector3.ZERO
	var turn_fraction: float
	var bend := 1.0
	var direction := Vector3.ZERO
	var speed := 0.0
	var launched := false
	var finished := INF
	var trail := PackedVector3Array()
	var times := PackedFloat32Array()

	func _init(index: int, side: float, grade: int, origin: Vector2) -> void:
		order = index
		lane = side
		releases = .176 + index * (.152 + grade * .0028)
		appears = releases - (.152 + index * .006)
		turn_fraction = .35 + index * .019
		position = origin
		height = 30.0

	func point() -> Vector3:
		return Vector3(position.x, height, position.y)


var grade: int
var strength: float
var finishing_strike: bool
var started: float
var axis: Vector2
var focus: Dictionary
var spirits: Array[Spirit] = []
var remaining: int

var _flight_time: float
var _reach: float
var _next_search := 0.0


func _init(clock: float, tier: int, origin: Vector2, direction: Vector2,
		target: Dictionary, reach: float, amount: float, strong_finish: bool, hand: float) -> void:
	started = clock
	grade = tier
	axis = direction
	focus = target
	strength = amount
	finishing_strike = strong_finish
	_reach = reach
	_flight_time = .52 + minf(origin.distance_to(target.pos) / 1800.0, .26)
	remaining = count(grade)
	for i in remaining:
		spirits.append(Spirit.new(i, SLOTS[i] * hand, grade, origin))


static func count(tier: int) -> int:
	return 2 + int(tier >= 3) + int(tier >= 6) + int(tier >= 9)


static func tail_time(tier: int) -> float:
	return .182 + tier * .008


func lifetime() -> float:
	return spirits[-1].releases + _flight_time + FOLLOW_THROUGH + tail_time(grade) + .1


func is_finisher(spirit: Spirit) -> bool:
	return finishing_strike and spirit.order == spirits.size() - 1


func damage(spirit: Spirit) -> float:
	if not finishing_strike: return strength / spirits.size()
	return strength if is_finisher(spirit) else strength * .78 / (spirits.size() - 1)


func cancel(clock: float) -> void:
	for spirit in spirits:
		if is_inf(spirit.finished): spirit.finished = clock - started
	remaining = 0


func advance(run, dt: float) -> Array[Spirit]:
	var age: float = run.elapsed - started
	var hits: Array[Spirit] = []
	if (focus.is_empty() or focus.hp <= 0.0) and age >= _next_search:
		_next_search = age + .12
		focus = run.target(run.pos, _reach)
		if focus.is_empty(): focus = run._target_nest(run.pos, _reach)
	var locked: bool = not focus.is_empty() and focus.hp > 0.0
	for spirit in spirits:
		if age < spirit.appears or not is_inf(spirit.finished): continue
		var previous := spirit.point()
		if not spirit.launched:
			_gather(run, spirit, age)
			_steer(spirit, previous, dt)
			_record(spirit, age)
			if age < spirit.releases: continue
			if not locked:
				_finish(spirit, age)
				continue
			_release(spirit, focus.pos)
			previous = spirit.point()
		var flight := age - spirit.releases
		var contact := _fly(run, spirit, flight, dt, locked)
		_steer(spirit, previous, dt)
		if contact or flight >= _flight_time + FOLLOW_THROUGH:
			_finish(spirit, age)
			if contact: hits.append(spirit)
		_record(spirit, age)
	return hits


func _gather(run, spirit: Spirit, age: float) -> void:
	var origin: Vector2 = run.pos
	var wakeup := smoothstep(spirit.appears, spirit.releases, age)
	var setback := lerpf(5.0, 12.0, wakeup)
	if spirit.order == 0: setback = lerpf(4.0, -5.0, wakeup)
	var offset := -axis * setback + axis.orthogonal() * spirit.lane * lerpf(5.0, 18.0, wakeup)
	spirit.position = run.clip_to_cave(origin, origin + offset)
	spirit.height = lerpf(29.0, 40.0 + grade * .72 + spirit.order * 2.4, wakeup)


func _release(spirit: Spirit, target: Vector2) -> void:
	spirit.launched = true
	spirit.start = spirit.position
	spirit.start_height = spirit.height
	spirit.aim = target
	var direction := spirit.position.direction_to(target)
	if direction.is_zero_approx(): direction = axis
	var distance := clampf(spirit.position.distance_to(target), 65.0, 425.0)
	var side := direction.orthogonal()
	var reach: float = TURN_OFFSETS[spirit.order] * distance * (.90 + grade * .019)
	var sweep := spirit.lane * (24.0 + distance * .104 + grade * 1.10)
	var turn := direction * reach + side * sweep
	var launch := direction * reach * .68 + side * sweep * .34
	var tangent := direction * clampf(distance * .087, 13.0, 28.0) + side * sweep * .11
	var approach := -direction * clampf(distance * .27, 18.0, 111.0) + side * sweep * .33
	var lift := 15.0 + grade * 1.15 + spirit.order * 4.0
	spirit.launch_offset = Vector3(launch.x, lift * .47, launch.y)
	spirit.turn_offset = Vector3(turn.x, lift, turn.y)
	spirit.turn_tangent = Vector3(tangent.x, 1.2 + spirit.order * .45, tangent.y)
	spirit.approach_offset = Vector3(approach.x, 10.0 + grade * .85 + spirit.order * 1.9, approach.y)


func _fly(run, spirit: Spirit, flight: float, dt: float, locked: bool) -> bool:
	if locked: spirit.aim = spirit.aim.move_toward(focus.pos, 760.0 * dt)
	var t := clampf(flight / _flight_time, 0.0, 1.0)
	var progress := t * lerpf(.81, 1.0, t)
	var height := clampf(float(focus.get("radius", 21.0)) + 7.0, 25.0, 41.0)
	var finish := Vector3(spirit.aim.x, height, spirit.aim.y)
	var curve := _course(spirit, finish, progress)
	var desired := Vector2(curve.x, curve.z)
	var pace := 1000.0 + spirit.start.distance_to(spirit.aim) * .70
	var next := spirit.position.move_toward(desired, pace * dt)
	var clear: Vector2 = run.clip_to_cave(spirit.position, next)
	if not clear.is_equal_approx(next):
		spirit.bend *= .74
		next = spirit.position.move_toward(spirit.aim, pace * dt)
		clear = run.clip_to_cave(spirit.position, next)
	spirit.position = clear
	spirit.height = curve.y
	if not locked or flight < _flight_time: return false
	var goal: Vector2 = focus.pos
	var tolerance := clampf(float(focus.get("radius", 21.0)) * .48, 9.0, 22.0)
	return spirit.position.distance_squared_to(goal) <= tolerance * tolerance and run.line_clear(spirit.position, goal)


static func _course(spirit: Spirit, finish: Vector3, progress: float) -> Vector3:
	var start := Vector3(spirit.start.x, spirit.start_height, spirit.start.y)
	var chord := finish - start
	chord.y = 0.0
	var bend := spirit.bend
	var turn := start + (chord * .29 + Vector3.UP * spirit.turn_offset.y).lerp(spirit.turn_offset, bend)
	var tangent := (chord * .10 + Vector3.UP * spirit.turn_tangent.y).lerp(spirit.turn_tangent, bend)
	var split := spirit.turn_fraction
	if progress < split:
		var opening := start + (chord * .07 + Vector3.UP * spirit.launch_offset.y).lerp(spirit.launch_offset, bend)
		return start.bezier_interpolate(opening, turn - tangent, turn, progress / split)
	# Match the tangents in time on the two sides of the turn.
	var leaving := turn + tangent * ((1.0 - split) / split)
	var approach := finish + (-chord * .25 + Vector3.UP * spirit.approach_offset.y).lerp(spirit.approach_offset, bend)
	return turn.bezier_interpolate(leaving, approach, finish, (progress - split) / (1.0 - split))


func _finish(spirit: Spirit, age: float) -> void:
	spirit.finished = age
	remaining -= 1


func _steer(spirit: Spirit, previous: Vector3, dt: float) -> void:
	var movement := spirit.point() - previous
	var blend := 1.0 - exp(-22.0 * dt)
	spirit.speed = lerpf(spirit.speed, movement.length() / maxf(dt, .001), blend)
	if movement.length_squared() > .01:
		spirit.direction = spirit.direction.lerp(movement.normalized(), blend)


func _record(spirit: Spirit, age: float) -> void:
	if spirit.times.is_empty() or age - spirit.times[-1] >= .014 or age == spirit.finished:
		spirit.trail.append(spirit.point())
		spirit.times.append(age)
	while spirit.times.size() > 3 and spirit.times[2] < age - tail_time(grade):
		spirit.trail.remove_at(0)
		spirit.times.remove_at(0)
