extends RefCounted

const INTERVAL = .075
const ARRIVAL_FADE = .22

var next_spacing = 0.0
var gap: float

func _init(distance: float):
	gap = distance

func update(enemies: Array, elapsed: float):
	if elapsed < next_spacing: return
	next_spacing = elapsed + INTERVAL
	var cells: Dictionary = {}
	for enemy in enemies:
		if enemy.hp <= 0.0 or not enemy.has("swarm_push"): continue
		var cell = Vector2i((Vector2(enemy.pos) / gap).floor())
		if not cells.has(cell): cells[cell] = []
		cells[cell].append(enemy)
	var neighbors: Array = []
	for cell: Vector2i in cells:
		neighbors.clear()
		for y in range(-1, 2):
			for x in range(-1, 2):
				var nearby_cell = cell + Vector2i(x, y)
				if cells.has(nearby_cell): neighbors.append_array(cells[nearby_cell])
		for enemy in cells[cell]:
			var push = Vector2.ZERO
			var at: Vector2 = enemy.pos
			for other in neighbors:
				if other.uid == enemy.uid: continue
				var offset: Vector2 = at - other.pos
				var distance_squared = offset.length_squared()
				if distance_squared >= gap * gap: continue
				if distance_squared < .001:
					push += Vector2.from_angle(enemy.uid * 2.399963)
				else:
					var distance = sqrt(distance_squared)
					push += offset * (1.0 / distance - 1.0 / gap)
			enemy.swarm_push = (push * 4.2).limit_length(1.72)
