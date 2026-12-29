extends RefCounted

const Roster = preload("res://scripts/character_roster.gd")
const Body = preload("res://scripts/rogue/rogue_body.gd")
const PRESET_COUNT := 3

var presets: Dictionary
var layouts: Dictionary
var stock: Array

func _init(saved: Dictionary = {}):
	presets = saved.get("presets",{}).duplicate(true)
	layouts = saved.get("layouts",{}).duplicate(true)
	stock = saved.get("stock",[]).duplicate(true)

func snapshot() -> Dictionary:
	return {"presets":presets.duplicate(true),"layouts":layouts.duplicate(true),"stock":stock.duplicate(true)}

func _layout(organs: Array) -> Array:
	return organs.map(func(item): return {"uid":item.item_uid,"mount":item.mount})

func _equipped(run) -> Array:
	var equipped: Array = run.carry_loadout().organs
	for item: Dictionary in equipped:
		var part: Dictionary = run.part_with_uid(item.item_uid)
		item.integrity = clampf(part.hp / part.max_hp,0.0,1.0)
	return equipped

func store_preset(run, index: int) -> bool:
	if not run.can_use_armory() or index < 0 or index >= PRESET_COUNT: return false
	presets[index] = {"form":run.form_id,"mounts":_layout(_equipped(run)),
		"preferences":run.pair_preferences.duplicate(true)}
	return true

func stow(run, index: int) -> bool:
	if not run.can_use_armory() or index < 0 or index >= run.reserve.size(): return false
	stock.append(run.reserve.pop_at(index))
	return true

func withdraw(run, index: int) -> bool:
	if not run.can_use_armory() or index < 0 or index >= stock.size() or run.reserve.size() >= run.reserve_capacity():
		return false
	run.reserve.append(stock.pop_at(index))
	return true

func missing(run, index: int) -> int:
	if not presets.has(index): return 0
	var owned := _inventory(run,_equipped(run))
	return presets[index].mounts.filter(func(mount): return not owned.has(mount.uid)).size()

func can_apply(run, index: int) -> bool:
	var preset: Dictionary = presets.get(index,{})
	return not preset.is_empty() and preset.mounts.size() <= _limit(run,preset.form)

func _inventory(run, equipped: Array) -> Dictionary:
	var owned := {}
	for item: Dictionary in equipped + run.reserve + stock: owned[item.item_uid] = item
	return owned

func _limit(run, form: String) -> int:
	if form != "spider": return 2147483647
	return maxi(0,int(Roster.config(form).slot_cap) - run.body.detached_module_count())

func change_form(run, form: String) -> Dictionary:
	if not run.can_use_armory() or form == run.form_id or form not in ["centipede","spider"]: return {}
	var equipped := _equipped(run)
	var wanted: Array = layouts.get(form,[])
	var ordered := _ordered_items(equipped,wanted)
	var fitted := ordered.slice(0,_limit(run,form))
	var saved: Dictionary = run.snapshot()
	for item: Dictionary in ordered.slice(fitted.size()): saved.armory.stock.append(_stored(item))
	return _rebuild(saved,run.form_id,equipped,form,fitted,wanted)

func apply_preset(run, index: int) -> Dictionary:
	if not run.can_use_armory() or not presets.has(index): return {}
	var preset: Dictionary = presets[index]
	if preset.mounts.size() > _limit(run,preset.form): return {}
	var equipped := _equipped(run)
	var owned := _inventory(run,equipped)
	var fitted: Array = []
	for mount: Dictionary in preset.mounts:
		if not owned.has(mount.uid): return {}
		fitted.append(owned[mount.uid])
	var used := fitted.map(func(item): return item.item_uid)
	var saved: Dictionary = run.snapshot()
	saved.reserve = saved.reserve.filter(func(item): return item.item_uid not in used)
	saved.armory.stock = saved.armory.stock.filter(func(item): return item.item_uid not in used)
	for item: Dictionary in equipped:
		if item.item_uid not in used: saved.armory.stock.append(_stored(item))
	var preferences: Array = preset.get("preferences",[]).duplicate(true)
	for edge: Dictionary in saved.p1.link_preferences:
		if not preferences.any(func(preferred): return preferred.key == edge.key): preferences.append(edge)
	saved.p1.link_preferences = preferences
	return _rebuild(saved,run.form_id,equipped,preset.form,fitted,preset.mounts)

func _ordered_items(equipped: Array, wanted: Array) -> Array:
	var ordered := []
	for mount: Dictionary in wanted:
		var index := equipped.find_custom(func(item): return item.item_uid == mount.uid)
		if index >= 0: ordered.append(equipped[index])
	for item: Dictionary in equipped:
		if item not in ordered: ordered.append(item)
	return ordered

func _stored(item: Dictionary) -> Dictionary:
	return {"id":item.id,"rank":item.rank,"item_uid":item.item_uid,"weapon_id":item.id,
		"integrity":item.get("integrity",1.0)}

func _rebuild(saved: Dictionary, from: String, equipped: Array, form: String, fitted: Array, wanted: Array) -> Dictionary:
	saved.armory.layouts[from] = _layout(equipped)
	saved.character_id = form
	saved.organs = _mount_items(fitted,form,wanted)
	saved.armory.layouts[form] = _layout(saved.organs)
	saved.erase("history")
	return saved

func _mount_items(items: Array, form: String, wanted: Array) -> Array:
	var result := []
	if form == "centipede":
		for index in items.size():
			result.append(items[index].merged({"mount":index+1},true))
		return result
	var legs: Array = []
	for leg in Body.SPIDER_LEGS: legs.append([])
	var mounts := {}
	for target: Dictionary in wanted: mounts[target.uid] = target.mount
	var pending := []
	for item: Dictionary in items:
		var mount: int = mounts.get(item.item_uid,-1)
		if mount < 1 or mount > Body.SPIDER_LEGS * Body.SPIDER_LEG_CAP:
			pending.append(item)
		else:
			var leg := (mount-1) % Body.SPIDER_LEGS
			legs[leg].append(item)
	for leg: Array in legs:
		leg.sort_custom(func(a,b): return int(mounts[a.item_uid]) < int(mounts[b.item_uid]))
	for item: Dictionary in pending:
		var selected := 0
		for leg in range(1,legs.size()):
			if legs[leg].size() < legs[selected].size(): selected = leg
		legs[selected].append(item)
	for leg in legs.size():
		for depth in legs[leg].size():
			var mount: int = 1 + leg + Body.SPIDER_LEGS * depth
			result.append(legs[leg][depth].merged({"mount":mount},true))
	result.sort_custom(func(a,b): return int(a.mount) < int(b.mount))
	return result
