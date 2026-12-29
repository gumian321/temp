extends "res://scripts/open_mine/mine_run.gd"

const Talents = preload("res://scripts/open_mine/mine_p1_talents.gd")
const BASE_OUTPUT := [1.0, 2.2, 3.4, 4.8]

var talents := Talents.new()
var next_item_uid := 1
var pair_preferences: Array = []
var active_edges: Array = []
var weapon_links := {}
var sockets := {}
var rune_inventory := {}

func mint_item() -> int:
	var result := next_item_uid
	next_item_uid += 1
	return result

func ensure_item(item: Dictionary):
	if int(item.get("item_uid", 0)) <= 0: item.item_uid = mint_item()
	item.weapon_id = item.get("id", item.get("kind", ""))
	next_item_uid = maxi(next_item_uid, int(item.item_uid) + 1)

func _make_mine_body(source) -> Body:
	var next := PlaytestBody.new("centipede", cave, source)
	next.organ_health_scale = 1.0 + .25 * talents.rank("tough_links")
	return next

func _restore_part(part: Dictionary, saved: Dictionary):
	part.item_uid = saved.get("item_uid", 0)
	ensure_item(part)

func _save_fragment(part: Dictionary) -> Dictionary:
	return super._save_fragment(part).merged({"item_uid":part.item_uid, "weapon_id":part.id})

func _mounted_weapon_item(part: Dictionary) -> Dictionary:
	return super._mounted_weapon_item(part).merged({"item_uid":part.item_uid, "weapon_id":part.id})

func _transfer_item_identity(part: Dictionary, item: Dictionary):
	part.item_uid = item.item_uid
	part.weapon_id = part.id

func carry_loadout() -> Dictionary:
	var saved := super.carry_loadout()
	for index: int in saved.organs.size():
		var part: Dictionary = body.parts[body.part_at(saved.organs[index].mount)]
		saved.organs[index].merge({"item_uid":part.item_uid, "weapon_id":part.id})
	saved.link_preferences = pair_preferences.duplicate(true)
	saved.links = active_edges.duplicate(true)
	return saved

func live_parts() -> Array:
	return body.parts.slice(1).filter(func(part): return part.hp > 0.0)

func role_for(part: Dictionary, parts: Array) -> String:
	if part not in parts: return ""
	# Dragging changes mount addresses. Array indices stay bound to combat owners.
	var ahead := 0
	for other: Dictionary in parts:
		if other.segment < part.segment: ahead += 1
	if ahead == 0 or ahead == 1 and parts.size() >= 3: return "vanguard"
	return "tail" if ahead == parts.size() - 1 else "resonance"

func role_rate(role: String) -> float:
	return (.35 if talents.rank("vanguard_edge") else .20) if role == "vanguard" else 0.0

func role_damage(role: String) -> float:
	return (.55 if talents.rank("venom_tail") else .35) if role == "tail" else 0.0

func _capacity_damage(parts: Array) -> float:
	return .15 * clampi(6 - parts.size(), 0, 4) if talents.rank("compact_core") else 0.0

func _edge_key(recipe: String, first: int, second: int) -> String:
	return "%s:%d:%d" % [recipe, mini(first, second), maxi(first, second)]

func _adjacent_pairs(parts: Array) -> Array:
	var pairs: Array = []
	# Never reorder the source, including virtual mounts used by molt and merge previews.
	var ordered := parts.duplicate()
	ordered.sort_custom(func(a,b): return int(a.segment) < int(b.segment))
	if body.character_id == "spider":
		var previous := {}
		for part: Dictionary in ordered:
			var leg: int = body.spider_leg_for_mount(part.segment)
			if leg < 0: continue
			if previous.has(leg): pairs.append([previous[leg],part])
			previous[leg] = part
	else:
		for index in range(ordered.size()-1): pairs.append([ordered[index],ordered[index+1]])
	return pairs

func _pair_edges(parts: Array, preferences: Array, previous: Array) -> Array:
	var candidates := {}
	var neighbors := _adjacent_pairs(parts)
	for recipe: String in link_recipes():
		var kinds: Array = Catalog.LINKS[recipe].parts
		for pair: Array in neighbors:
			var a: Dictionary = pair[0]
			var b: Dictionary = pair[1]
			if a.hp <= 0.0 or b.hp <= 0.0 or a.id == b.id or a.id not in kinds or b.id not in kinds: continue
			var ids := [a.item_uid, b.item_uid] if a.id == kinds[0] else [b.item_uid, a.item_uid]
			var key := _edge_key(recipe, ids[0], ids[1])
			candidates[key] = {"recipe_id":recipe, "item_uids":ids, "key":key}
	var result := []
	var used := {}
	var capacity := 1 + talents.rank("dual_resonance")
	var order := preferences.map(func(edge): return edge.key) + previous.map(func(edge): return edge.key) + candidates.keys()
	for key: String in order:
		if not candidates.has(key): continue
		var edge: Dictionary = candidates[key]
		var a: Array = used.get(edge.item_uids[0], [])
		var b: Array = used.get(edge.item_uids[1], [])
		if a.size() >= capacity or b.size() >= capacity or edge.recipe_id in a or edge.recipe_id in b: continue
		a.append(edge.recipe_id)
		b.append(edge.recipe_id)
		used[edge.item_uids[0]] = a
		used[edge.item_uids[1]] = b
		result.append(edge)
		candidates.erase(key)
	return result

func refresh_links(_automatic_for: String = ""):
	if body == null: return
	for part: Dictionary in body.parts.slice(1): ensure_item(part)
	var previous := active_edges.map(func(edge): return edge.key)
	active_edges = _pair_edges(body.parts.slice(1), pair_preferences, active_edges)
	weapon_links.clear()
	links.clear()
	for edge: Dictionary in active_edges:
		for item_uid: int in edge.item_uids:
			var recipes: Array = weapon_links.get(item_uid, [])
			recipes.append(edge.recipe_id)
			weapon_links[item_uid] = recipes
		for id: String in Catalog.LINKS[edge.recipe_id].parts:
			if not links.has(id): links[id] = edge.recipe_id
		if edge.key not in previous: assembly_flash_started_at[edge.recipe_id] = elapsed
	_refresh_auras()

func has_link(item_uid: int, recipe: String) -> bool:
	return recipe in weapon_links.get(item_uid, [])

func molt_link_preview(id: String) -> Dictionary:
	if reserve.size() >= reserve_capacity() or body.parts.size() - 1 + body.detached_module_count() >= body.module_cap():
		return {}
	if body.db.asset(id).is_empty() or _locked_by_fusion(id) or body.has_detached_organ(id): return {}
	if auto_equip_finds and live_parts().any(func(part): return part.id == id): return {}
	var spider: bool = body.character_id == "spider"
	var mounts: Array = []
	if spider:
		for leg in body.SPIDER_LEGS:
			var count: int = body.spider_leg_count(leg)
			if count >= body.SPIDER_LEG_CAP: continue
			for depth in count + 1: mounts.append(body.spider_mount(leg, depth))
	else:
		mounts = range(1, body.segment_count() + 2)
	if auto_equip_finds:
		mounts = [body.first_free_mount().x]
	const NEW_ITEM := -1
	var replacement := {}
	for mount: int in mounts:
		if mount < 1: continue
		var leg: int = body.spider_leg_for_mount(mount) if spider else -1
		var planned: Array = body.parts.slice(1).duplicate(true)
		for part: Dictionary in planned:
			if part.segment >= mount and (not spider or body.spider_leg_for_mount(part.segment) == leg):
				part.segment += body.SPIDER_LEGS if spider else 1
		planned.append({"id":id, "item_uid":NEW_ITEM, "segment":mount, "hp":1.0})
		var resulting := _pair_edges(planned, pair_preferences, active_edges)
		for edge: Dictionary in resulting:
			if NEW_ITEM not in edge.item_uids: continue
			var partner_uid: int = edge.item_uids[1] if edge.item_uids[0] == NEW_ITEM else edge.item_uids[0]
			var partner: Dictionary = part_with_uid(partner_uid)
			var planned_partner: Dictionary = planned[body.parts.find(partner) - 1]
			var gap: int = absi(int(planned_partner.segment) - mount)
			if gap != (body.SPIDER_LEGS if spider else 1): continue
			var remains := resulting.map(func(pair): return pair.key)
			var lost := active_edges.any(func(pair): return pair.key not in remains)
			var preview := {"recipe":edge.recipe_id, "partner":partner.id, "mount":mount, "leg":leg, "replaces":lost}
			if not lost: return preview
			if replacement.is_empty(): replacement = preview
	return replacement

func _combat_link(id: String) -> String:
	if casting_part.get("id") != id: return ""
	var recipes: Array = weapon_links.get(casting_part.get("item_uid", 0), [])
	return "" if recipes.is_empty() else recipes[0]

func _combat_has_link(id: String, recipe: String) -> bool:
	return casting_part.get("id") == id and has_link(casting_part.get("item_uid", 0), recipe)

func _combat_recipes(id: String) -> Array:
	return weapon_links.get(casting_part.get("item_uid",0),[]) if casting_part.get("id") == id else []

func _link_effect_key(recipe: String) -> String:
	var item_uid: int = casting_part.get("item_uid", 0)
	for edge: Dictionary in active_edges:
		if edge.recipe_id == recipe and item_uid in edge.item_uids: return edge.key
	return ""

func _accept_link_projectile(recipe: String, _shot: Dictionary) -> bool:
	return not _link_effect_key(recipe).is_empty()

func _combat_partner(recipe: String, id: String) -> Dictionary:
	var item_uid: int = casting_part.get("item_uid", 0)
	for edge: Dictionary in active_edges:
		if edge.recipe_id == recipe and item_uid in edge.item_uids:
			var other: int = edge.item_uids[0] if edge.item_uids[1] == item_uid else edge.item_uids[1]
			var index := _index_of_item(other)
			if index > 0 and body.parts[index].id == id: return body.parts[index]
	return {}

func _index_of_item(item_uid: int) -> int:
	return body.parts.find_custom(func(part): return part.get("item_uid", 0) == item_uid)

func assembly_edges() -> Array:
	var result := []
	for edge: Dictionary in active_edges:
		result.append({"recipe":edge.recipe_id,"indices":Vector2i(_index_of_item(edge.item_uids[0]),_index_of_item(edge.item_uids[1]))})
	return result

func possible_edges(part: Dictionary) -> Array:
	var index: int = body.parts.find(part)
	var result := []
	if index <= 0 or part.hp <= 0.0: return result
	for recipe: String in link_recipes():
		var kinds: Array = Catalog.LINKS[recipe].parts
		if part.id not in kinds: continue
		for adjacent: int in body.adjacent_part_indices(index):
			if adjacent < 1 or adjacent >= body.parts.size(): continue
			var other: Dictionary = body.parts[adjacent]
			if other.hp <= 0.0 or other.id == part.id or other.id not in kinds: continue
			var ids := [part.item_uid,other.item_uid] if part.id == kinds[0] else [other.item_uid,part.item_uid]
			result.append({"recipe_id":recipe,"item_uids":ids,"key":_edge_key(recipe,ids[0],ids[1])})
	return result

func part_with_uid(item_uid: int) -> Dictionary:
	var index := _index_of_item(item_uid)
	return body.parts[index] if index > 0 else {}

# Mirror prefer_edge's priority without changing the save or firing link feedback.
func link_preference_preview(edge: Dictionary) -> Dictionary:
	var priorities := pair_preferences.filter(func(item): return item.key != edge.key)
	priorities.push_front(edge)
	var next := _pair_edges(body.parts.slice(1), priorities, active_edges)
	return {
		"lost":active_edges.filter(func(item): return item not in next),
		"gained":next.filter(func(item): return item not in active_edges),
	}

func prefer_edge(recipe: String, first: int, second: int) -> bool:
	var key := _edge_key(recipe, first, second)
	var candidates := _pair_edges(body.parts.slice(1), [{"key":key}], [])
	var index := candidates.find_custom(func(edge): return edge.key == key)
	if index < 0: return false
	pair_preferences = pair_preferences.filter(func(edge): return edge.key != key)
	pair_preferences.push_front(candidates[index])
	refresh_links()
	return true

func select_link(recipe: String) -> bool:
	var mounts := link_mounts(recipe)
	return mounts.x > 0 and prefer_edge(recipe, body.parts[mounts.x].item_uid, body.parts[mounts.y].item_uid)

func can_fuse_edge(edge: Dictionary) -> bool:
	if not can_refit() or edge.is_empty() or not edge in active_edges: return false
	if not Catalog.LINKS[edge.recipe_id].has("fusion"): return false
	for item_uid: int in edge.item_uids:
		var index := _index_of_item(item_uid)
		if index <= 0 or body.parts[index].fusion_level != 4 or body.parts[index].hp <= 0.0: return false
	return true

func fuse_edge(recipe: String, first: int, second: int, main: int) -> bool:
	var key := _edge_key(recipe, first, second)
	var edge_index := active_edges.find_custom(func(edge): return edge.key == key)
	if edge_index < 0 or main not in [first, second] or not can_fuse_edge(active_edges[edge_index]): return false
	var keep := _index_of_item(main)
	var donor := _index_of_item(second if main == first else first)
	var part: Dictionary = body.parts[keep]
	var other: Dictionary = body.parts[donor]
	var integrity: float = (float(part.hp) / part.max_hp + float(other.hp) / other.max_hp) * .5
	var product: String = Catalog.LINKS[recipe].fusion
	release_socket(first)
	release_socket(second)
	body.change_organ(keep, product, 4)
	part.item_uid = mint_item()
	part.hp = part.max_hp * integrity
	body.remove_parts([donor])
	body.step_flagella(0.0)
	_sync_attached_organs()
	assembly_flash_started_at[product] = elapsed
	return true

func release_socket(item_uid: int):
	var rune: String = sockets.get(item_uid, "")
	if rune.is_empty(): return
	rune_inventory[rune] = rune_inventory.get(rune, 0) + 1
	sockets.erase(item_uid)

func merge_preview(part: Dictionary, donor: Dictionary, mounted: bool) -> Dictionary:
	var rank := combined_organ_rank(part.fusion_level, donor.get("fusion_level", donor.get("rank", 0)))
	if rank <= 0 or part.id != donor.get("id") or part.hp <= 0.0: return {}
	var before: Array = body.parts.slice(1)
	var after: Array = before.duplicate()
	var result := part.duplicate()
	result.fusion_level = rank
	after[after.find(part)] = result
	var incoming := {}
	if mounted:
		after.erase(donor)
	elif body.first_free_mount().x > 0:
		incoming = {"id":donor.id,"item_uid":donor.get("item_uid",-1),"fusion_level":donor.rank,"hp":1.0,
			"segment":body.first_free_mount().x}
		before.append(incoming)
	var earlier := _pair_edges(before, pair_preferences, active_edges)
	var following := _pair_edges(after, pair_preferences, active_edges)
	var prior_keys := earlier.map(func(edge): return edge.key)
	var after_keys := following.map(func(edge): return edge.key)
	var broken := earlier.filter(func(edge): return edge.key not in after_keys)
	var added := following.filter(func(edge): return edge.key not in prior_keys)
	var live_before := before.filter(func(item): return item.hp > 0.0)
	var live_after := after.filter(func(item): return item.hp > 0.0)
	var before_output := _kind_output(part.id, live_before, earlier.size())
	var after_output := _kind_output(part.id, live_after, following.size())
	var changes: Array[String] = _rune_merge_notes(part,donor)
	for item: Dictionary in live_before:
		if (mounted and item == donor) or item == incoming:
			changes.append("%s · %s → %s" % [gear_name(item.id), role_title(role_for(item, live_before)), ExpeditionText.text("合入主件")])
			continue
		var old_role := role_for(item, live_before)
		var new_role := role_for(result if item == part else item, live_after)
		if old_role != new_role: changes.append("%s · %s → %s" % [gear_name(item.id), role_title(old_role), role_title(new_role)])
	return {"before":before_output,"after":after_output,"lost":broken,"gained":added,
		"safe":after_output + .0001 >= before_output and broken.is_empty(),"rank":rank,"roles":changes}

func role_title(role: String) -> String:
	match role:
		"tail": return ExpeditionText.text("尾刺位")
		"vanguard": return ExpeditionText.text("先锋位")
		_: return ExpeditionText.text("共鸣位")

func _kind_output(id: String, parts: Array, link_count: int) -> float:
	var result := 0.0
	var frequency := 1.0 + .08 * talents.rank("haste_nerve")
	var damage := 1.0 + _capacity_damage(parts) + .12 * talents.rank("link_amp") * link_count
	for part: Dictionary in parts:
		if part.id != id: continue
		var role := role_for(part, parts)
		var base: float = BASE_OUTPUT[Catalog.pattern_rank(part.fusion_level) - 1] * rank_damage_multiplier(part.fusion_level)
		result += base * (frequency + role_rate(role)) * (damage + role_damage(role)) * _rune_preview_multiplier(part)
	return result

func _rune_preview_multiplier(_part: Dictionary) -> float:
	return 1.0

func _rune_merge_notes(_part: Dictionary, _donor: Dictionary) -> Array[String]:
	return []

func _award_organ(id: String, rank: int, source: String, material := "", amount := 0, item := {}) -> bool:
	rank = clampi(rank, 1, weapon_level_cap)
	if item.is_empty(): item = {"id":id, "rank":rank}
	ensure_item(item)
	var merged := false
	var stowed := true
	if auto_equip_finds:
		var mount := _merge_mount(id, rank)
		if mount > 0 and merge_preview(body.parts[mount], item.merged({"id":id,"rank":rank}, true), false).get("safe", false):
			rank = _merge_organ(mount, rank)
			release_socket(item.item_uid)
			merged = true
			stowed = false
		elif not live_parts().any(func(part): return part.id == id) and _attach(id, rank, INF, false):
			_transfer_item_identity(body.parts.back(), item)
			_sync_attached_organs()
			stowed = false
	if stowed:
		if reserve.size() >= reserve_capacity():
			if announcement_left <= 0.0: announce("背包已满 · 按 E 装配腾出位置", 2.5)
			return false
		reserve.append({"id":id, "weapon_id":id, "rank":rank, "item_uid":item.item_uid})
	_set_organ_receipt(id, rank, source, merged)
	receipt.stowed = stowed
	if not material.is_empty(): receipt.merge({"material":material,"amount":amount}, true)
	return true

func _merge_organ(mount: int, incoming_rank: int, donor := -1) -> int:
	var donor_uid := int(body.parts[donor].item_uid) if donor > 0 else 0
	var result := super._merge_organ(mount, incoming_rank, donor)
	if result > 0 and donor_uid > 0: release_socket(donor_uid)
	return result

func mount_reserve(index: int, mount: int, replacing: bool) -> bool:
	var slot: int = body.part_at(mount) if replacing else -1
	var item := reserve_item(index)
	var consumed: bool = slot > 0 and not item.is_empty() and body.parts[slot].id == item.id
	if not super.mount_reserve(index, mount, replacing): return false
	if consumed: release_socket(item.item_uid)
	return true

func merge_mounted(source: Dictionary, target: Dictionary) -> bool:
	if mounted_merge_rank(source,target) <= 0: return false
	return _merge_organ(body.parts.find(target), source.fusion_level, body.parts.find(source)) > 0

func merge_reserve(source_index: int, target_index: int) -> int:
	var rank := reserve_merge_rank(source_index,target_index)
	if rank <= 0: return -1
	var source: Dictionary = reserve[source_index]
	var target: Dictionary = reserve[target_index]
	release_socket(source.item_uid)
	target.rank = rank
	reserve.remove_at(source_index)
	_record_acquired_organ(target.id,rank)
	return target_index - int(source_index < target_index)
