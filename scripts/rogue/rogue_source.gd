extends "res://scripts/source_db.gd"

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")

func _init():
	super()
	for id in Catalog.CARDS.keys() + Catalog.FUSED:
		var sprite_id = "rogue_" + id
		sprites[sprite_id] = {"insect_variant": Catalog.ORGAN_ART[id]}
		catalog[id] = {"id": id, "name": Catalog.name_of(id), "class": "RogueOrgan", "coreSprite": sprite_id}
