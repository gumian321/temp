extends RefCounted

const ID := "sanctuary"
const FIRST_BEAT := .24
const BEAT_INTERVAL := .395
const FOLD_TIME := .13
const BOLT_DELAY := .045
const RETURN_FLASH := .14

class Wave:
	var due: float
	var duration: float
	var reach: float
	var start_radius: float
	var finisher: bool
	var center := Vector2.INF
	var heading := 0.0
	var previous_edge := 0.0
	var hit := {}
	var finished := false
	var limits := PackedFloat32Array()

	func _init(at: float, radius: float, root_radius: float, last: bool) -> void:
		due = at
		duration = .32 if last else .29
		reach = radius * (1.20 if last else 1.0)
		start_radius = root_radius
		finisher = last

	func progress(clock: float) -> float:
		return clampf((clock - due) / duration, 0.0, 1.0)

	func edge(clock: float) -> float:
		return lerpf(start_radius, reach, 1.0 - pow(1.0 - progress(clock), 1.46))

	func contacts(run, clock: float) -> Array[Dictionary]:
		var victims: Array[Dictionary] = []
		var front := edge(clock)
		for enemy in run.nearby(center, front, run.MAX_TARGET_RADIUS) + run.nests:
			if enemy.hp <= 0.0 or hit.has(enemy.uid): continue
			var d := center.distance_to(enemy.pos)
			if d + enemy.radius < previous_edge or d - enemy.radius > front: continue
			if not run.line_clear(center, enemy.pos): continue
			hit[enemy.uid] = true
			victims.append(enemy)
		previous_edge = front
		finished = clock >= due + duration
		return victims

var grade: int
var born: float
var origin: Vector2
var goal: Vector2
var axis: Vector2
var waves: Array[Wave] = []
var previous_time: float
var previous_mount: Vector2
var bolt_duration: float
var bolt_previous: Vector2
var bolt_contacts: Dictionary
var bolt_finished := false
var muzzle_offset := Vector3.INF
var returned_from := Vector2.INF
var return_started := INF
var return_due := INF
var return_done := false
var return_path := PackedVector3Array()
var return_times := PackedFloat32Array()
var last_head: Vector2
var actual_gain := 0.0
var repair_spent := false


func _init(run, level: int, rank: int, start: Vector2, target: Vector2, direction: Vector2, count: int, radius: float) -> void:
	grade = level
	born = run.elapsed
	previous_time = born
	origin = start
	previous_mount = start
	axis = direction
	goal = run.clip_to_cave(start, target)
	bolt_previous = start
	bolt_duration = clampf(start.distance_to(goal) / 1070.0, .095, .34)
	bolt_contacts = {"hit": {}, "hit_radius": 12.0 + rank * 3.0}
	for i in count:
		waves.append(Wave.new(born + FIRST_BEAT + i * BEAT_INTERVAL, radius, 24.0 + grade * 1.1, rank == 4 and i == count - 1))


func bolt_progress(clock: float) -> float:
	return clampf((clock - born - BOLT_DELAY) / bolt_duration, 0.0, 1.0)


func open_amount(clock: float) -> float:
	var last: Wave = waves[-1]
	return smoothstep(0.0, FIRST_BEAT, clock - born) * (1.0 - smoothstep(0.0, FOLD_TIME, clock - last.due - last.duration))


func recoil(clock: float) -> float:
	var kick := 0.0
	for wave in waves:
		var t := clock - wave.due
		if t >= -.085 and t < .18:
			kick = smoothstep(-.085, -.005, t) * (1.0 - smoothstep(.012, .18, t))
	return kick


func recall(clock: float, contact: Vector2, head: Vector2) -> void:
	returned_from = contact
	return_started = clock
	return_due = clock + .30 + minf(contact.distance_to(head), 300.0) * .00045
	last_head = head
	return_path.append(Vector3(contact.x, 19.0, contact.y))
	return_times.append(0.0)


func trace_return(clock: float, head: Vector2) -> void:
	var start := return_times[-1]
	var end := clampf(clock - return_started, 0.0, return_due - return_started)
	if end <= start + .00001: return
	var samples := ceili((end - start) / .022)
	for i in range(1, samples + 1):
		var f := float(i) / samples
		var age := lerpf(start, end, f)
		var u := age / (return_due - return_started)
		var dest := last_head.lerp(head, f)
		var side := returned_from.direction_to(dest).orthogonal() * minf(36.0, returned_from.distance_to(dest) * .14)
		var point := returned_from.lerp(dest, u) + side * sin(u * PI)
		return_path.append(Vector3(point.x, lerpf(19.0, 38.0, u) + sin(u * PI) * 29.0, point.y))
		return_times.append(age)
	last_head = head


func ends_at() -> float:
	var last: Wave = waves[-1]
	var fold := last.due + last.duration + FOLD_TIME
	return maxf(fold, return_due + RETURN_FLASH) if is_finite(return_due) else fold
