extends RefCounted

const ROUTE_CLEARANCE := 5.0
const ROUNDING_ALLOWANCE := .28

var path := PackedVector2Array()
var bounds := Rect2()
var _half_depth: float
var _outlines: Dictionary = {}
var _detours: Dictionary = {}


func _init(points: PackedVector2Array, half_depth: float) -> void:
	_half_depth = half_depth
	if points.is_empty(): return
	bounds = Rect2(points[0], Vector2.ZERO)
	for point in points:
		if path.is_empty() or point.distance_squared_to(path[-1]) > .001:
			path.append(point)
			bounds = bounds.expand(point)


static func half_depth_at(grade: int) -> float:
	return (7.6 + grade * .74) * .5


func hit_time(start: Vector2, finish: Vector2, radius: float) -> float:
	var delta := finish - start
	var length_squared := delta.length_squared()
	if path.size() < 2 or length_squared < .000001: return INF
	var clearance := radius + _half_depth + ROUNDING_ALLOWANCE
	if not bounds.grow(clearance).intersects(Rect2(start, Vector2.ZERO).expand(finish).grow(.01)): return INF
	if not _outlines.has(radius):
		var polygon := _offset(clearance, false)
		var winding := 0.0
		for i in polygon.size():
			winding += (polygon[i] - polygon[0]).cross(polygon[(i + 1) % polygon.size()] - polygon[0])
		_outlines[radius] = {"points": polygon, "winding": signf(winding)}
	var shape: Dictionary = _outlines[radius]
	var outline: PackedVector2Array = shape.points
	var winding: float = shape.winding
	var earliest := INF
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		if (b - a).cross(delta) * winding <= 0.0: continue
		var point = Geometry2D.segment_intersects_segment(start, finish, a, b)
		if point != null: earliest = minf(earliest, (Vector2(point) - start).dot(delta) / length_squared)
	# A shield can rise under a creature. Let that body back out on its own side.
	if not outline.is_empty() and Geometry2D.is_point_in_polygon(start, outline):
		for i in range(1, path.size()):
			var point = Geometry2D.segment_intersects_segment(start, finish, path[i - 1], path[i])
			if point == null: continue
			var time := (Vector2(point) - start).dot(delta) / length_squared
			if time > .00001: earliest = minf(time, earliest)
	return earliest


func detour(start: Vector2, goal: Vector2, radius: float, cave) -> PackedVector2Array:
	if path.size() < 2: return PackedVector2Array()
	if not _detours.has(radius): _detours[radius] = _offset(radius + _half_depth + ROUTE_CLEARANCE, true)
	var outline: PackedVector2Array = _detours[radius]
	var count := outline.size()
	var graph := AStar2D.new()
	graph.add_point(count, start)
	graph.add_point(count + 1, goal)
	for i in count:
		if cave == null or not cave.wall_blocked(outline[i], radius): graph.add_point(i, outline[i])
	for i in count:
		if not graph.has_point(i): continue
		var point := outline[i]
		var next := (i + 1) % count
		if graph.has_point(next) and _terrain_clear(cave, point, outline[next], radius):
			graph.connect_points(i, next)
		if is_inf(hit_time(start, point, radius)) and _terrain_clear(cave, start, point, radius):
			graph.connect_points(count, i)
		if is_inf(hit_time(point, goal, radius)) and _terrain_clear(cave, point, goal, radius):
			graph.connect_points(i, count + 1)
	var route := graph.get_point_path(count, count + 1)
	return route.slice(1, route.size() - 1) if route.size() > 2 else PackedVector2Array()


func _offset(clearance: float, square: bool) -> PackedVector2Array:
	var join := Geometry2D.JOIN_SQUARE if square else Geometry2D.JOIN_ROUND
	var cap := Geometry2D.END_SQUARE if square else Geometry2D.END_ROUND
	var polygons := Geometry2D.offset_polyline(path, clearance, join, cap)
	return polygons[0] if not polygons.is_empty() else PackedVector2Array()


static func _terrain_clear(cave, a: Vector2, b: Vector2, radius: float) -> bool:
	return cave == null or cave.clear_segment(a, b, radius)
