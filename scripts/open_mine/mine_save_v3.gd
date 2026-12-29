extends RefCounted

const Stages = preload("res://scripts/open_mine/mine_stages.gd")

static func encode(runtime: Dictionary, edition: String = "p1") -> Dictionary:
	var stage_ids := Stages.ids(edition)
	if runtime.get("reset", false):
		return {"version":3, "edition":edition, "reset":true, "active_stage":stage_ids[0]}
	var stage_index: int = runtime.district
	var current: Dictionary = runtime.districts[stage_index]
	var chapter: Dictionary = runtime.chapter
	var abilities: Dictionary = chapter.abilities
	var wallet: Dictionary = runtime.bag
	var progression: Dictionary = runtime.p1
	var bank := {}
	for id: String in Stages.RESOURCE_META:
		if Stages.RESOURCE_META[id].act == 1 or edition == "act1_p4": bank[id] = wallet.get(id,0)
	bank.copper = runtime.currency
	bank.acid_sac = wallet.acid
	var unlocked := [stage_ids[0]]
	if edition.begins_with("act1"):
		for id: String in stage_ids.slice(1):
			if chapter.milestones.has("unlocked:" + id): unlocked.append(id)
	elif chapter.milestones.has("shaft") or stage_index == 1:
		unlocked.append(stage_ids[1])
	var profile := {
		"character_id":runtime.get("character_id","centipede"), "unlocked_forms":runtime.get("unlocked_forms",["centipede"]),
		"level":runtime.level, "xp":runtime.xp, "kills":runtime.kills,
		"talent_points":progression.talent_points, "talents":progression.talents,
		"hardware":{"acid_tier":abilities.get("acid", 0), "sonar_tier":abilities.get("sonar", 0)},
		"resources_bank":bank,
		"resource_reservations":progression.reservations, "reward_receipts":progression.receipts,
		"organs":runtime.organs, "reserve":runtime.reserve, "next_item_uid":progression.next_item_uid,
		"sockets":progression.sockets, "rune_inventory":progression.rune_inventory,
		"link_preferences":progression.link_preferences, "active_links":progression.active_links,
		"stone_feast":progression.stone_feast, "shrapnel_cells":progression.shrapnel_cells,
		"unlocked_stages":unlocked,
		"milestones":chapter.milestones, "codex":progression.get("codex",{}), "auto_equip_finds":runtime.auto_equip_finds,
		"rune_kills":progression.get("rune_kills",{}),
	}
	if edition == "act1_p4": profile.armory = runtime.armory
	var stages := {}
	for index: int in runtime.districts:
		var local: Dictionary = runtime.districts[index]
		var exploration: Dictionary = local.exploration
		var stage_data := {
			"seed":local.get("layout_seed",runtime.layout_seed), "layout_version":local.get("layout_version",1),
			"terrain":local.terrain, "survey":local.survey, "trail":local.trail, "charted_sites":local.charted_sites,
			"carried":{"copper":exploration.get("carried", 0)}, "pack":exploration.get("pack", {}),
			"echoes":exploration.get("echoes", {}), "events":exploration.get("events", {}),
			"finds":local.finds, "loot":local.loot, "residents":local.residents, "fragments":local.fragments,
			"encounters":exploration.get("encounters", {}), "respawn_dock":local.dock, "flags":local.flags,
			"deposited":exploration.get("deposited", 0),
			"player_state":local.get("player_state", {}),
		}
		stages[stage_ids[index]] = stage_data
	stages[stage_ids[stage_index]].player_state = current.player_state.merged({
		"position":runtime.pos, "facing":runtime.facing, "body_history":runtime.get("history", PackedVector2Array()),
		"hp":runtime.hp, "elapsed":runtime.elapsed,
	}, true)
	return {"version":3, "edition":edition, "active_stage":stage_ids[stage_index], "profile":profile, "stages":stages}

static func validate(data: Dictionary, edition: String = "p1") -> bool:
	var ids := Stages.ids(edition)
	if data.get("edition") != edition or data.get("active_stage") not in ids or not data.get("generation") is int:
		return false
	if data.generation < 0: return false
	if data.get("reset", false) == true: return true
	if not data.get("profile") is Dictionary or not data.get("stages") is Dictionary: return false
	var profile: Dictionary = data.profile
	for key in ["hardware","resources_bank","resource_reservations","reward_receipts","talents","sockets","rune_inventory","milestones","stone_feast"]:
		if not profile.get(key) is Dictionary: return false
	for key in ["organs","reserve","link_preferences","active_links"]:
		if not profile.get(key) is Array: return false
	for key in ["level","kills","talent_points","next_item_uid","shrapnel_cells"]:
		if not profile.get(key) is int: return false
	if not _finite_number(profile.get("xp")) or profile.level < 1 or not profile.get("auto_equip_finds") is bool: return false
	var item_ids := {}
	var cap := Stages.rank_cap(edition,profile.milestones)
	if not _valid_items(profile.organs,item_ids,cap) or not _valid_items(profile.reserve,item_ids,cap): return false
	if edition == "act1_p4":
		if not _valid_armory(profile,item_ids,cap): return false
		for id: String in Stages.RESOURCE_META:
			var quantity = profile.resources_bank.get(id)
			if not quantity is int or quantity < 0: return false
	for id in data.stages:
		if id not in ids or not data.stages[id] is Dictionary: return false
		var stage: Dictionary = data.stages[id]
		var stage_index := ids.find(id)
		if edition.begins_with("act1") and not Stages.playable(stage_index,edition): return false
		var expected_layout: int = Stages.stage(stage_index).layout_version if edition.begins_with("act1") else 1
		if not stage.get("seed") is int or stage.get("layout_version") != expected_layout or not stage.get("respawn_dock") is String: return false
		for key in ["terrain","survey","trail","charted_sites","carried","pack","echoes","events","residents","encounters","flags","player_state"]:
			if not stage.get(key) is Dictionary: return false
		for key in ["finds","loot","fragments"]:
			if not stage.get(key) is Array: return false
		for group in stage.fragments:
			if not group is Dictionary or not group.get("parts") is Array or not group.get("poses") is Array: return false
			if group.parts.size() != group.poses.size() or not _valid_items(group.parts,item_ids,cap): return false
		for item in stage.finds:
			if not item is Dictionary or not item.get("kind") is String or not item.get("pos") is Vector2: return false
			if item.kind not in ["pod","crystal","acid","rune"]:
				if not _claim_uid(item,item_ids) or not item.get("rank") is int or item.rank < 1 or item.rank > cap: return false
		if not _valid_player(stage.player_state): return false
	var active: Dictionary = data.stages.get(data.active_stage, {})
	if active.is_empty(): return false
	return item_ids.keys().all(func(item_uid): return item_uid < profile.next_item_uid)

static func _claim_uid(item: Dictionary, seen: Dictionary) -> bool:
	var item_uid = item.get("item_uid")
	if not item_uid is int or item_uid <= 0 or seen.has(item_uid): return false
	seen[item_uid] = true
	return true

static func _valid_items(items: Array, seen: Dictionary, cap: int) -> bool:
	for item in items:
		if not item is Dictionary or not item.get("id") is String or not _claim_uid(item,seen): return false
		if not item.get("rank") is int or item.rank < 1 or item.rank > cap: return false
		if item.has("integrity") and (not _finite_number(item.integrity) or item.integrity < 0.0 or item.integrity > 1.0): return false
	return true

static func _valid_armory(profile: Dictionary, seen: Dictionary, cap: int) -> bool:
	var forms := ["centipede","spider"] if profile.milestones.has("act2_armory") else ["centipede"]
	if profile.get("unlocked_forms") != forms or profile.get("character_id") not in forms: return false
	var armory = profile.get("armory")
	if not armory is Dictionary or not armory.get("stock") is Array or not armory.get("presets") is Dictionary or not armory.get("layouts") is Dictionary:
		return false
	if not _valid_items(armory.stock,seen,cap): return false
	for form in armory.layouts:
		if form not in forms or not _valid_layout(armory.layouts[form],form): return false
	for index in armory.presets:
		var preset = armory.presets[index]
		if not index is int or index < 0 or index >= 3 or not preset is Dictionary: return false
		if preset.get("form") not in forms or not _valid_layout(preset.get("mounts"),preset.form): return false
		if not preset.get("preferences",[]) is Array: return false
		for edge in preset.get("preferences",[]):
			if not edge is Dictionary or not edge.get("key") is String: return false
	if profile.character_id == "spider":
		var mounted: Array = profile.organs.map(func(item): return {"uid":item.item_uid,"mount":item.get("mount")})
		if not _valid_layout(mounted,"spider"): return false
	return true

static func _valid_layout(mounts, form: String) -> bool:
	if not mounts is Array: return false
	var occupied := {}
	var items := {}
	for row in mounts:
		if not row is Dictionary or not row.get("uid") is int or not row.get("mount") is int: return false
		if row.uid < 1 or row.mount < 1 or occupied.has(row.mount) or items.has(row.uid): return false
		if form == "spider" and row.mount > 32: return false
		occupied[row.mount] = true
		items[row.uid] = true
	if form == "spider":
		for mount: int in occupied:
			if mount > 8 and not occupied.has(mount-8): return false
	return true

static func _valid_player(player: Dictionary) -> bool:
	if not player.get("position") is Vector2 or not player.get("facing") is Vector2: return false
	if not player.position.is_finite() or not player.facing.is_finite(): return false
	if not player.get("body_history") is PackedVector2Array or not player.get("cooldowns") is Dictionary: return false
	return _finite_number(player.get("hp")) and _finite_number(player.get("stamina")) and _finite_number(player.get("elapsed")) \
		and _finite_number(player.cooldowns.get("dash")) and _finite_number(player.cooldowns.get("sonar"))

static func _finite_number(value) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value))

static func decode(data: Dictionary) -> Dictionary:
	var ids := Stages.ids(data.edition)
	var current: Dictionary = data.stages[data.active_stage]
	var profile: Dictionary = data.profile
	var player: Dictionary = current.player_state
	var districts := {}
	for id in data.stages:
		var stage: Dictionary = data.stages[id]
		districts[ids.find(id)] = {
			"terrain":stage.terrain, "survey":stage.survey, "trail":stage.trail, "charted_sites":stage.charted_sites,
			"flags":stage.flags, "loot":stage.loot, "finds":stage.finds, "residents":stage.residents,
			"fragments":stage.fragments, "dock":stage.respawn_dock, "player_state":stage.player_state,
			"layout_seed":stage.seed,"layout_version":stage.layout_version,
			"exploration":{"carried":stage.carried.get("copper", 0), "pack":stage.pack, "echoes":stage.echoes,
				"events":stage.events, "encounters":stage.encounters, "deposited":stage.get("deposited", 0),
				"sonar_ready":stage.player_state.get("elapsed", 0.0) + stage.player_state.get("cooldowns", {}).get("sonar", 0.0)},
		}
	var bag := {}
	for id: String in Stages.RESOURCE_META:
		if profile.resources_bank.has(id): bag["acid" if id == "acid_sac" else id] = profile.resources_bank[id]
	bag.erase("copper")
	return {
		"version":3, "edition":data.edition, "generation":data.generation, "district":ids.find(data.active_stage), "districts":districts,
		"layout_seed":current.seed, "pos":player.position, "facing":player.facing, "history":player.body_history,
		"hp":player.hp, "elapsed":player.elapsed, "kills":profile.kills, "xp":profile.xp, "level":profile.level,
		"organs":profile.organs, "reserve":profile.reserve, "auto_equip_finds":profile.auto_equip_finds,
		"character_id":profile.get("character_id","centipede"), "armory":profile.get("armory",{}),
		"currency":profile.resources_bank.get("copper", 0),
		"bag":bag,
		"chapter":{"abilities":{"acid":profile.hardware.get("acid_tier", 0), "sonar":profile.hardware.get("sonar_tier", 0)},
			"milestones":profile.milestones},
		"p1":{"talents":profile.talents, "talent_points":profile.talent_points, "reservations":profile.resource_reservations,
			"receipts":profile.reward_receipts, "next_item_uid":profile.next_item_uid,
			"link_preferences":profile.link_preferences, "active_links":profile.active_links,
			"stone_feast":profile.stone_feast, "shrapnel_cells":profile.shrapnel_cells,
			"sockets":profile.sockets, "rune_inventory":profile.rune_inventory,
			"rune_kills":profile.get("rune_kills",{}), "codex":profile.get("codex",{})},
	}
