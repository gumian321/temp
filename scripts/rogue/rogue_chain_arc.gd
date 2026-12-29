extends RefCounted

const Catalog := preload("res://scripts/rogue/rogue_catalog.gd")
const LIFT := [10.0, 13.0, 16.0, 19.0, 22.0, 25.0, 29.0, 33.0, 37.0, 41.0]
const DISCHARGE_TIME := .208
const FINISHER_TIME := .292


static func describe(level: int, branch: int, aim: Vector2, origin_height: float, mounted: bool) -> Dictionary:
	return {"rank": clampi(level, 1, Catalog.MAX_LEVEL), "branch": branch, "aim": aim,
		"origin_height": origin_height, "mounted": mounted}


static func contact_height(actor: Dictionary) -> float:
	var size: float = actor.get("visual_extent", float(actor.get("radius", 21.0)) * 2.8 + 10.0)
	if actor.get("kind", "") == "nest": return 23.0
	return clampf(size * .39, 19.0, 72.0)


static func contact_socket(actor: Dictionary, impact: Vector2) -> Dictionary:
	var center: Vector2 = actor.pos
	return {"point": center.lerp(impact, .28), "center": center, "height": contact_height(actor), "actor": actor}


static func socket_position(socket: Dictionary) -> Vector2:
	var actor: Dictionary = socket.actor
	return Vector2(socket.point) + (Vector2(actor.get("pos", socket.center)) - Vector2(socket.center))


static func discharge_path(shot: Dictionary, clear_line: bool) -> PackedVector2Array:
	var arc: Dictionary = shot.chain_arc
	var origin: Vector2 = arc.origin_socket.point if arc.has("origin_socket") else shot.origin
	var contact: Vector2 = arc.contact_socket.point
	if not clear_line and shot.path.size() > 2:
		# Keep the travelled corners when a moving target led the shot around a wall.
		var path: PackedVector2Array = shot.path.duplicate()
		path[0] = origin
		path[-1] = contact
		return path
	return PackedVector2Array([origin, contact])


static func height(arc: Dictionary, span: float, progress: float) -> float:
	var base := lerpf(float(arc.origin_height), float(arc.contact_socket.height), progress)
	var crown: float = LIFT[int(arc.rank) - 1] * clampf(span / 165.0, 0.0, 1.0)
	return base + sin(PI * progress) * crown
