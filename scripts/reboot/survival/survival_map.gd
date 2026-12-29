extends RefCounted
## 探过的矿道永久保留到本局结束。路径按小段记录，不能因为走到路口就看见整条支路。
const GRID := 96.0
const SIGHT := 610.0
const ECHO := 2200.0
var seen := {}
var visited := PackedVector2Array()
var segments := PackedVector2Array()
var revealed := PackedVector2Array()
var last := Vector2.INF
var last_scan := Vector2.INF
var extent := Rect2(-960,-710,1920,1420)
var pending: Array[Vector2i] = []
var floor_plan: Image
var floor_texture: ImageTexture
var floor_bounds := Rect2()
var origin := Vector2i.ZERO
var dirty := false
const OPEN := Color("#59554b")
const WALL := Color("#211f1a")

func setup(cave):
	origin = Vector2i((cave.bounds.position / cave.CELL).floor()) - Vector2i(4,4)
	floor_bounds = Rect2(Vector2(origin)*cave.CELL,Vector2(-origin*2)*cave.CELL)
	for route in cave.routes:
		for i in range(1, route.size()):
			var a: Vector2 = route[i-1]
			var b: Vector2 = route[i]
			var steps := maxi(1, ceili(a.distance_to(b) / GRID))
			for j in steps:
				segments.append(a.lerp(b, float(j) / steps))
				segments.append(a.lerp(b, float(j+1) / steps))
	reveal(Vector2.ZERO)

func known(point: Vector2) -> bool:
	return point.is_finite() and seen.has(Vector2i((point / GRID).round()))

func reveal(p: Vector2, sonar := false):
	if not sonar and last.distance_squared_to(p) < 65.0 ** 2:
		return
	if sonar:
		last_scan = p
	else:
		last = p
		# 金色足迹保留最近一段长路，永久探明的地形单独记录。避免 30 分钟反复绕圈涂满整张图。
		if visited.size() >= 480:
			visited = visited.slice(120)
		visited.append(p)
	var reach := ECHO if sonar else SIGHT
	var cell_radius := ceili(reach / GRID)
	var cell := Vector2i((p / GRID).round())
	var changed := false
	for y in range(-cell_radius, cell_radius + 1):
		for x in range(-cell_radius, cell_radius + 1):
			var key := cell + Vector2i(x, y)
			if not seen.has(key) and p.distance_squared_to(Vector2(key) * GRID) <= reach * reach:
				seen[key] = true
				pending.append(key)
				extent = extent.expand(Vector2(key) * GRID)
				changed = true
	if not changed:
		return
	revealed.clear()
	for i in range(0, segments.size(), 2):
		if known(segments[i]) and known(segments[i+1]):
			revealed.append(segments[i])
			revealed.append(segments[i+1])

func excavate(opened: Array):
	if floor_plan == null: return
	for info in opened:
		var cell: Vector2i = info.cell
		var index := cell-origin
		if not Rect2i(Vector2i.ZERO,floor_plan.get_size()).has_point(index): continue
		if floor_plan.get_pixelv(index).a > 0:
			floor_plan.set_pixelv(index,OPEN)
			dirty = true

# 用实际岩层格画出洞厅和可通行的通道，记录玩家新凿出的路。不预热未探索块，不在每帧扫描全图。
func surface(cave) -> ImageTexture:
	if floor_plan == null:
		floor_plan = Image.create(-origin.x*2,-origin.y*2,false,Image.FORMAT_RGBA8)
		floor_plan.fill(Color.TRANSPARENT)
	if not pending.is_empty():
		var steps := int(GRID/cave.CELL)
		var half := Vector2i.ONE * (steps >> 1)
		for key in pending:
			var first := key*steps-half
			for y in steps:
				for x in steps:
					var cell := first+Vector2i(x,y)
					var where: Vector2 = cave.cell_center(cell)
					if not cave.bounds.has_point(where): continue
					var wall: bool = cave.solid(cell) if cave.chunks.has(cave.chunk_id(cell)) else cave.original_solid(cell)
					var color := WALL if wall else OPEN
					if wall and (cell.x+cell.y)%4==0: color=Color("#302b22")
					floor_plan.set_pixelv(cell-origin,color)
		pending.clear()
		dirty = true
	if dirty:
		if floor_texture == null: floor_texture=ImageTexture.create_from_image(floor_plan)
		else: floor_texture.update(floor_plan)
		dirty = false
	return floor_texture

func echo_target(run) -> Vector2:
	var head: Vector2 = run.centipede.head
	var closest := ECHO * ECHO
	var point := head
	for box in run.chests:
		if not box.opened and known(box.pos) and head.distance_squared_to(box.pos) < closest:
			closest = head.distance_squared_to(box.pos)
			point = box.pos
	for room in run.discoveries.hollows.rooms:
		if not room.opened and not room.retired and known(room.pos) and head.distance_squared_to(room.pos) < closest:
			closest = head.distance_squared_to(room.pos)
			point = room.pos
	for site in run.discoveries.sites:
		if not site.opened and known(site.pos) and head.distance_squared_to(site.pos) < closest:
			closest = head.distance_squared_to(site.pos)
			point = site.pos
	return point
