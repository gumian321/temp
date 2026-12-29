extends RefCounted
## Incremental A* over exact swept edges. A clear pair of endpoints alone
## does not guarantee clearance between them at a chipped corner.
const STEP = 12.0
const MARGIN = 144.0
const MAX_EXPANSIONS = 1800
const NEIGHBORS = [
	Vector2i(1,0), Vector2i(0,1), Vector2i(-1,0), Vector2i(0,-1),
	Vector2i(1,1), Vector2i(-1,1), Vector2i(-1,-1), Vector2i(1,-1),
]

var origin: Vector2
var target: Vector2
var radius: float
var revision: int
var last_frame: int
var bounds: Rect2
var route := PackedVector2Array()
var raw_route := PackedVector2Array()
var smooth_from: Vector2
var smooth_index := 0
var smooth_candidate := -1
var done := false
var expanded := 0
var frontier: Array = []
var cost := {Vector2i.ZERO: 0.0}
var parent: Dictionary = {}
var current := Vector2i.ZERO
var neighbor := NEIGHBORS.size()

func _init(start: Vector2, goal: Vector2, clearance: float, terrain_revision: int, frame: int):
	origin = start
	target = goal
	radius = clearance
	revision = terrain_revision
	last_frame = frame
	bounds = Rect2(start, Vector2.ZERO).expand(goal).grow(MARGIN)
	smooth_from = start
	push(Vector2i.ZERO, 0.0, start.distance_to(goal))

func advance(clear: Callable, deadline: int):
	if not raw_route.is_empty():
		smooth(clear, deadline)
		return
	while Time.get_ticks_usec() < deadline:
		if neighbor == NEIGHBORS.size():
			if frontier.is_empty() or expanded >= MAX_EXPANSIONS:
				done = true
				return
			var entry = pop()
			current = entry.cell
			if entry.travel > float(cost[current]): continue
			expanded += 1
			neighbor = -1
		var at = point(current)
		if neighbor == -1:
			neighbor = 0
			if at.distance_squared_to(target) <= 36.0 * 36.0 and clear.call(at, target, radius):
				reconstruct()
				smooth(clear, deadline)
				return
		else:
			var next: Vector2i = current + NEIGHBORS[neighbor]
			neighbor += 1
			var to = point(next)
			if not bounds.has_point(to): continue
			var travel = float(cost[current]) + at.distance_to(to)
			if travel >= float(cost.get(next, INF)) or not clear.call(at, to, radius): continue
			cost[next] = travel
			parent[next] = current
			push(next, travel, travel + to.distance_to(target))

func point(cell: Vector2i) -> Vector2:
	return origin + Vector2(cell) * STEP

func reconstruct():
	var reverse := PackedVector2Array([target])
	var node = current
	var previous_step = Vector2i.ZERO
	while node != Vector2i.ZERO:
		var before: Vector2i = parent[node]
		var step = node - before
		# Merge collinear verified edges. There is no need to brake at each
		# lattice sample in a straight section of a passage.
		if step != previous_step:
			reverse.append(point(node))
		previous_step = step
		node = before
	reverse.reverse()
	raw_route = reverse

func smooth(clear: Callable, deadline: int):
	# Pull a straight line across consecutive samples when it fits the same
	# hull. The fallback is the already swept edge, not a guessed shortcut.
	while smooth_index < raw_route.size() and Time.get_ticks_usec() < deadline:
		if smooth_candidate < smooth_index:
			smooth_candidate = mini(smooth_index + 5, raw_route.size() - 1)
		var next = raw_route[smooth_candidate]
		if smooth_candidate == smooth_index or (smooth_from.distance_squared_to(next) <= 112.0 * 112.0 and clear.call(smooth_from, next, radius)):
			route.append(next)
			smooth_from = next
			smooth_index = smooth_candidate + 1
		else:
			smooth_candidate -= 1
	done = smooth_index == raw_route.size()

func push(cell: Vector2i, travel: float, priority: float):
	var entry = {"cell": cell, "travel": travel, "priority": priority}
	var index = frontier.size()
	frontier.append(entry)
	while index > 0:
		var above = (index - 1) >> 1
		if frontier[above].priority <= priority: break
		frontier[index] = frontier[above]
		index = above
	frontier[index] = entry

func pop() -> Dictionary:
	var first: Dictionary = frontier[0]
	var last: Dictionary = frontier.pop_back()
	if frontier.is_empty(): return first
	var index = 0
	var child = 1
	while child < frontier.size():
		if child + 1 < frontier.size() and frontier[child + 1].priority < frontier[child].priority:
			child += 1
		if frontier[child].priority >= last.priority: break
		frontier[index] = frontier[child]
		index = child
		child = index * 2 + 1
	frontier[index] = last
	return first
