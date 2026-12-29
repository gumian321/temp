extends RefCounted
## 网页和第一关共用一份参数表。只接受规定的字段和有界数值，存档与此文件无关。
const PATH := "res://data/four_pillars_balance.json"
const LIMIT := 65536
static var book: Dictionary = {}

static func spec() -> Dictionary:
	if book.is_empty():
		book = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return book

static func defaults() -> Dictionary:
	return spec().values.duplicate(true)

static func defense_points(kind: String, values: Dictionary) -> float:
	var base := float(values.foes.get(kind, {}).get("defense", 0.0))
	return base * float(values.global.defense) * 0.01

static func directory() -> String:
	var override := OS.get_environment("FOUR_PILLARS_LAB_DIR")
	if override.is_absolute_path(): return override
	var local := OS.get_environment("LOCALAPPDATA")
	if local.is_empty(): local = OS.get_user_data_dir()
	return local.path_join("Ironjaw-Four-Pillars")

static func _validate(row: Variant, template: Dictionary, fields: Dictionary) -> bool:
	if not row is Dictionary or row.size() != template.size(): return false
	var total := 0
	for key in template:
		if not row.has(key): return false
		if key=="pool":
			if not row.pool is Dictionary or row.pool.size()!=template.pool.size(): return false
			for id in template.pool:
				var weight = row.pool.get(id)
				if not _number_ok(weight,fields.weight): return false
				total += int(weight)
			if total<=0: return false
		elif not _number_ok(row[key], fields[key]): return false
	return true

static func _number_ok(value: Variant, field: Array) -> bool:
	if typeof(value) not in [TYPE_INT,TYPE_FLOAT]: return false
	if not is_finite(value) or value<field[1] or value>field[2]: return false
	var units: float = (float(value)-field[1])/field[3]
	return absf(units-roundf(units))<0.0001

static func valid(data: Variant) -> bool:
	var layout: Dictionary = spec().values
	var fields: Dictionary = spec().fields
	if not data is Dictionary or data.size()!=layout.size(): return false
	if not _validate(data.get("global"),layout.global,fields.global): return false
	if not data.get("foes") is Dictionary or data.foes.size()!=layout.foes.size(): return false
	for id in layout.foes:
		if not _validate(data.foes.get(id),layout.foes[id],fields.foes): return false
	if not data.get("skills") is Dictionary or data.skills.size()!=layout.skills.size(): return false
	for id in layout.skills:
		if not _validate(data.skills.get(id),layout.skills[id],fields.skills): return false
	if not data.get("waves") is Array or data.waves.size()!=layout.waves.size(): return false
	for i in layout.waves.size():
		if not _validate(data.waves[i],layout.waves[i],fields.waves): return false
	return true

# 旧方案没有防御字段。只在内存里补齐，保留原方案和修订号。
static func prepare_profile(blob: Dictionary) -> bool:
	var data = blob.get("values")
	if blob.get("version") == 1:
		if not data is Dictionary or not data.get("global") is Dictionary or not data.get("foes") is Dictionary:
			return false
		if data.global.has("defense") or not data.get("skills") is Dictionary:
			return false
		var layout: Dictionary = spec().values
		data.global.defense = layout.global.defense
		for id in layout.foes:
			if layout.foes[id].has("defense"):
				var row = data.foes.get(id)
				if not row is Dictionary or row.has("defense"):
					return false
				row.defense = layout.foes[id].defense
				if not layout.foes[id].has("edible"):
					row.erase("edible")
		if data.global.has("maw_power") and layout.global.has("active_power"):
			data.global.active_power = data.global.maw_power
			data.global.erase("maw_power")
			for key in ["maw_cannon", "maw_spit", "maw_chomp"]:
				data.skills.erase(key)
			for key in layout.skills:
				if key.begins_with("active_") and not data.skills.has(key):
					data.skills[key] = layout.skills[key].duplicate()
		blob.version = spec().version
	return blob.get("version") == spec().version and valid(data)

static func read_active() -> Dictionary:
	var path := directory().path_join("active.json")
	var fallback := {"name":"标准","revision":0,"values":defaults(),"error":false}
	if not FileAccess.file_exists(path): return fallback
	var source := FileAccess.open(path,FileAccess.READ)
	if source and source.get_length()<=LIMIT:
		var blob = JSON.parse_string(source.get_as_text())
		if blob is Dictionary and prepare_profile(blob):
			var label = blob.get("name")
			var rev = blob.get("revision")
			if label is String and label.strip_edges().length() in range(1, 21) and typeof(rev) in [TYPE_INT, TYPE_FLOAT]:
				if rev >= 0 and rev < (1 << 52) and rev == floorf(rev) and label == label.strip_escapes():
					return {"name":label.strip_edges(),"revision":int(rev),"values":blob.values,"error":false}
	fallback.error = true
	return fallback

static func write_result(summary: Dictionary):
	var folder := directory()
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return
	var path := folder.path_join("result.json")
	var stream := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if stream:
		stream.store_string(JSON.stringify(summary))
		stream.close()
		DirAccess.rename_absolute(path+".tmp",path)
