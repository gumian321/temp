extends TextureRect
## Generated mission paintings and transparent illustrated icons.
const NAMES = ["survive", "endless", "hunt", "escort", "siege", "defend"]
const DIRECTORY = "res://assets/expedition_ink/"
static var textures: Dictionary = {}
static var pending: Dictionary = {}
static var cache_generation := 0

static func release_cached_art():
	# Active TextureRects own their textures. Drop only this extra menu cache;
	# detached screens can release their bitmaps when their nodes are freed.
	textures.clear()
	cache_generation += 1

static func request_art(tree: SceneTree, path: String):
	if textures.has(path): return
	if pending.has(path):
		pending[path] = cache_generation
		return
	if ResourceLoader.load_threaded_request(path, "Texture2D") != OK: return
	pending[path] = cache_generation
	var status := ResourceLoader.load_threaded_get_status(path)
	while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
		status = ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var loaded := ResourceLoader.load_threaded_get(path) as Texture2D
		if pending[path] == cache_generation: textures[path] = loaded
	pending.erase(path)

static func prefetch_briefing(tree: SceneTree, index: int):
	request_art(tree, DIRECTORY + "scene-" + NAMES[index] + ".png")
	for name in NAMES:
		request_art(tree, DIRECTORY + "icon-" + name + ".png")

var mission_index = 0:
	set(value):
		mission_index = clampi(value, 0, NAMES.size() - 1)
		refresh_art()
var compact = false
var art_path := ""
var selected = false:
	set(value):
		selected = value
		self_modulate = Color.WHITE if not compact or selected else Color(.74, .74, .74)

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED if compact else STRETCH_KEEP_ASPECT_COVERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	self_modulate = Color.WHITE if not compact or selected else Color(.74, .74, .74)
	refresh_art()

func refresh_art():
	if not is_node_ready(): return
	var path = DIRECTORY + ("icon-" if compact else "scene-") + NAMES[mission_index] + ".png"
	if path == art_path: return
	art_path = path
	texture = textures.get(path)
	if texture == null:
		request_art(get_tree(), path)
	set_process(texture == null)

func _process(_delta: float):
	if pending.has(art_path): return
	texture = textures.get(art_path)
	set_process(false)
