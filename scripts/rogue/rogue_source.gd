extends "res://scripts/source_db.gd"

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Balance = preload("res://scripts/rogue/rogue_balance.gd")

signal gear_presentation_changed

var gear_icon_overrides: Dictionary[String, Texture2D] = {}
var _gear_presentation: Dictionary = {}
var ranked_penetration_copy := false

func _init():
	super()
	for id in Catalog.CARDS.keys() + Catalog.FUSED:
		var sprite_id = "rogue_" + id
		sprites[sprite_id] = {"insect_variant": Catalog.ORGAN_ART[id]}
		catalog[id] = {"id": id, "name": Catalog.name_key(id), "class": "RogueOrgan", "coreSprite": sprite_id}

func set_gear_presentation(entries: Dictionary) -> void:
	if _gear_presentation == entries: return
	_gear_presentation = entries
	gear_presentation_changed.emit()

func gear_name(id: String) -> String:
	if _gear_presentation.has(id): return ExpeditionText.text(_gear_presentation[id].get("name", Catalog.name_of(id)))
	return Catalog.name_of(id)

func gear_text(content: String) -> String:
	content = ExpeditionText.text(content)
	for id in _gear_presentation:
		content = content.replace(Catalog.name_of(id), gear_name(id))
	return content

func gear_effect(id: String, rank: int, expedition: bool = false) -> String:
	var ranked: bool = ranked_penetration_copy and _gear_presentation.get(id, {}).get("ranked_penetration", true)
	var content := gear_wording(id, Catalog.effect(id, rank, expedition, ranked))
	if ranked and id in Catalog.RANKED_PROJECTILE_CARDS:
		var extra := Balance.projectile_contact_limit(rank) - 1
		if extra == 0: content += ExpeditionText.text("\n单发只命中首个目标。")
		else:
			var step := roundi((Balance.projectile_contact_factor(0) - Balance.projectile_contact_factor(1)) * 100.0)
			content += ExpeditionText.text("\n单发最多再贯穿 %d 个，伤害每次减 %d 个百分点。") % [extra, step]
	return content

func gear_wording(id: String, content: String) -> String:
	var wording: Dictionary = _gear_presentation.get(id, {}).get("wording", {})
	for phrase in wording:
		content = content.replace(phrase, wording[phrase])
	return gear_text(content)

func title(item: Dictionary) -> String:
	if item.get("class", "") == "RogueOrgan": return gear_name(item.id)
	return super.title(item)

func bind_gear_text(control: Control, property: StringName, content: String) -> void:
	bind_gear_copy(control, property, gear_text.bind(content))

func bind_gear_copy(control: Control, property: StringName, content: Callable) -> void:
	var refresh := func(): control.set(property, content.call())
	refresh.call()
	gear_presentation_changed.connect(refresh)
	control.tree_exited.connect(func(): gear_presentation_changed.disconnect(refresh), CONNECT_ONE_SHOT)
