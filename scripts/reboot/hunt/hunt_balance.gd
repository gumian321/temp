extends RefCounted
## 金牙加 10 / 20 件的历史配置保留自定义值，新增器官从末尾补齐。
const Base = preload("res://scripts/four_pillars/pillar_balance.gd")
const FILE := "hunt.json"
static var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hunt_balance.json"))

static func defaults() -> Dictionary:
	return {"global":spec.presets["标准"].duplicate(),"gear":spec.gear.duplicate(true)}

static func valid(row: Variant) -> bool:
	if not row is Dictionary or row.get("version")!=spec.version: return false
	var rev = row.get("revision")
	if typeof(rev) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(rev) or rev!=floorf(rev) or rev<0 or rev>=(1<<52): return false
	var v = row.get("values")
	if not v is Dictionary or v.size()!=2: return false
	if not Base._validate(v.get("global"),spec.presets["标准"],spec.fields): return false
	if not v.get("gear") is Array or v.gear.size() not in [11,21,spec.gear.size()]: return false
	for item in v.gear:
		if not Base._validate(item,spec.gear[0],spec.fields): return false
	return true

static func profile(external := false) -> Dictionary:
	var values := Base.defaults()
	var custom := defaults()
	var path := Base.directory().path_join(FILE)
	var invalid := false
	var revision := 0
	if external and FileAccess.file_exists(path):
		var source := FileAccess.open(path,FileAccess.READ)
		var row: Variant = JSON.parse_string(source.get_as_text()) if source and source.get_length()<=Base.LIMIT else null
		if valid(row):
			custom = row.values
			custom.gear.append_array(spec.gear.slice(custom.gear.size()).duplicate(true))
			revision = int(row.revision)
		else:
			invalid = true
	var label := "自定义"
	for key in spec.presets:
		if spec.presets[key]==custom.global: label=key
	values.global.merge(custom.global,true)
	values.global.safe = 0.62
	values.gear = custom.gear
	return {"name":"猎器 · "+label,"values":values,"revision":revision,"error":invalid}
