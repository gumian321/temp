extends RefCounted
## One cache and one meaning for menu, armory and combat pictograms.
const CHARACTER_KEYS = ["health", "speed", "body", "coil", "silk", "timer", "lock", "inspect", "centipede", "spider", "back", "confirm"]
const BATTLE_KEYS = ["drone", "fuel", "gear", "threat", "loot", "scrap"]
const CHARACTER_ATLAS = "res://assets/ui_field/character_symbols.png"
const BATTLE_ATLAS = "res://assets/ui_field/battle_symbols.png"
static var cache: Dictionary = {}

static func prepare(atlas_path: String, regions_path: String):
	var data = JSON.parse_string(FileAccess.get_file_as_string(regions_path))
	var source: Texture2D = load(atlas_path)
	if not data is Dictionary or source == null: return
	for key in data.regions:
		var region: Array = data.regions[key]
		var texture = AtlasTexture.new(); texture.atlas = source
		texture.region = Rect2(region[0], region[1], region[2], region[3])
		texture.filter_clip = true; cache[key] = texture

static func texture(key: String) -> Texture2D:
	if cache.has(key): return cache[key]
	if key in CHARACTER_KEYS: prepare(CHARACTER_ATLAS, "res://data/character_ui_regions.json")
	elif key in BATTLE_KEYS: prepare(BATTLE_ATLAS, "res://data/battle_ui_regions.json")
	return cache.get(key)
