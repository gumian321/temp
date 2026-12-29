extends RefCounted
## 选牌权重和卡面都从当前挂载及真实蜕变配方推算。背包中的体节需要装上才计入。
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const MAX_LV := Catalog.MAX_WEAPON_LEVEL

static func _route(wid: String, level: int) -> Dictionary:
	var info := Catalog.weapon_info(wid)
	return {"weapon": wid, "level": level, "passive": info.evolve_passive, "evo": info.evolve_id}

static func _matches(cent, pid: String) -> Array[Dictionary]:
	var routes: Array[Dictionary] = []
	for wid in Catalog.WEAPONS:
		if Catalog.WEAPONS[wid].evolve_passive != pid:
			continue
		var highest := 0
		var evolved := false
		for seg in cent.segments:
			if seg.id != wid:
				continue
			if seg.evolved == "":
				highest = maxi(highest, seg.level)
			else:
				evolved = true
		var route := _route(wid, highest)
		route.evolved = evolved and highest == 0
		routes.append(route)
	routes.sort_custom(func(a, b): return a.level > b.level)
	return routes

static func describe(cent, card: Dictionary) -> Dictionary:
	var result := {"routes": [], "priority": 0, "hint": "", "ready": false}
	if card.kind == "evolve":
		var seg: Dictionary = cent.segments[card.segment_index]
		var evo_base: Dictionary = Catalog.weapon_info(seg.id)
		var evo_zone: String = str(evo_base.get("preferred_zone", "mid"))
		result.family = str(evo_base.get("family", ""))
		result.zone = evo_zone
		result.zone_tag = str(Catalog.ZONE_META[evo_zone].short) + "段专精"
		result.routes = [_route(seg.id, seg.level)]
		result.priority = 100
		result.ready = true
		result.hint = "立即蜕变"
	elif card.kind == "weapon":
		var slot: int = cent.upgrade_target(card.id)
		var lv := int(cent.segments[slot].level) if slot >= 0 else 0
		var winfo: Dictionary = Catalog.weapon_info(card.id)
		var wzone: String = str(winfo.get("preferred_zone", "mid"))
		result.family = str(winfo.get("family", ""))
		result.zone = wzone
		result.zone_tag = str(Catalog.ZONE_META[wzone].short) + "段专精"
		result.cur_level = lv
		var route := _route(card.id, lv)
		result.routes = [route]
		var paired: bool = cent.passives.has(route.passive)
		var missing := MAX_LV - lv - 1
		if not paired and cent.passives.size() >= Catalog.MAX_PASSIVES:
			result.hint = "被动槽已满，无法配齐"
			return result
		if lv > 0:
			result.priority = lv * 2 + int(paired)
		else:
			var family: String = Catalog.WEAPONS[card.id].family
			for seg in cent.segments:
				if seg.family == family:
					result.resonance = true
					continue
				var shared: bool = Catalog.weapon_info(seg.id).evolve_passive == route.passive
				for reaction in Catalog.all_reactions().values():
					if family in reaction.pair and seg.family in reaction.pair and (shared or not result.has("combo")):
						result.combo = "与%s触发%s" % [Catalog.weapon_display_name(seg), reaction.name]
						result.shared = shared
		if not cent.auto_assembly and lv == 0 and cent.segments.size() >= Catalog.MAX_SEGMENTS:
			result.hint = "体节已满，需先换下其他武器"
		elif missing == 0 and paired:
			result.ready = cent.auto_assembly
			result.hint = "选后配齐蜕变条件" if cent.auto_assembly else "叠到同名体节后配齐"
		elif missing == 0:
			result.hint = "还缺「%s」" % Catalog.passive_info(route.passive).name
		elif paired:
			result.hint = "已配对，武器还差 %d 级" % missing
		else:
			result.hint = "武器还差 %d 级和被动" % missing
	elif card.kind == "passive":
		var routes := _matches(cent, card.id)
		result.routes = routes
		if routes.is_empty():
			result.hint = "通用强化，无蜕变配方"
		elif cent.passives.has(card.id):
			result.hint = "已有催化，升级仅增强属性"
		elif routes[0].level == 0:
			result.hint = "当前无待蜕变的配对武器"
		else:
			var lv := int(routes[0].level)
			result.priority = lv * 2 - 1
			result.ready = lv == MAX_LV
			var weapon: String = Catalog.weapon_info(routes[0].weapon).name
			result.hint = "%s已满级，选后配齐" % weapon if result.ready else "%s还差 %d 级" % [weapon, MAX_LV - lv]
	elif card.kind == "active":
		result.cur_level = card.rank
		result.active = true
		result.hint = "Lv.3  " + Catalog.active_mastery(card.id)
	return result

static func draw(cent, pool: Array[Dictionary], reroll: bool) -> Array[Dictionary]:
	var picked: Array[Dictionary] = []
	var best := 0
	var candidates: Array[int] = []
	var ready_indices: Array[int] = []
	for i in pool.size():
		var card := pool[i]
		card.guide = describe(cent, card)
		var score := int(card.guide.priority)
		if bool(card.guide.get("ready", false)):
			ready_indices.append(i)
		if score > 0:
			# 将普通等级进度转为温和权重倾斜，不再每级 100% 死锁最高级武器喂饭。
			card.weight = float(card.weight) * (1.0 + float(mini(score, 12)) * 0.16)
		if score <= 0 or score < best:
			continue
		if score > best:
			candidates.clear()
			best = score
		candidates.append(i)
	var is_opener: bool = cent.segments.size() == 1 and int(cent.segments[0].level) == 1 and cent.reserve.is_empty() and cent.active_ranks.is_empty() and cent.passives.is_empty()
	# 仅在超武已解锁（best == 100）、临门一脚配齐蜕变条件（ready）、或开局首抽引导时保底留位。
	if best == 100:
		picked.append(pool.pop_at(candidates.pick_random()))
	elif not reroll and not ready_indices.is_empty():
		picked.append(pool.pop_at(ready_indices.pick_random()))
	elif not reroll and is_opener:
		var first_active := pool.find_custom(func(card): return card.kind == "active")
		if first_active >= 0:
			picked.append(pool.pop_at(first_active))
		elif best > 0:
			picked.append(pool.pop_at(candidates.pick_random()))
	# 只有一节武器时，给玩家一个能立即组成同系共振的扩展选项。
	if cent.segments.size() == 1 and cent.reserve.is_empty() and not reroll:
		var partners := pool.filter(func(card): return card.guide.get("resonance", false))
		if not partners.is_empty():
			var partner: Dictionary = partners.pick_random()
			picked.append(partner)
			pool.erase(partner)
	var repair := pool.find_custom(func(card): return card.kind == "heal")
	if repair >= 0:
		picked.append(pool.pop_at(repair))
	# 初次成形时，如果有既能连携又共用催化被动的武器，和同系共振并列供玩家比较。
	if picked.size() < 3 and not reroll and is_opener:
		var combos := pool.filter(func(card): return card.guide.get("shared", false))
		if not combos.is_empty():
			var linked: Dictionary = combos.pick_random()
			picked.append(linked)
			pool.erase(linked)
	# 装上新体节后还会有主动强化机会。优先给当前招式，但始终允许强化其他已装配招式。
	if picked.size() < 3 and not reroll and not picked.any(func(card): return card.kind == "active"):
		var skills := pool.filter(func(card): return card.kind == "active")
		if not skills.is_empty() and (cent.active_ranks.is_empty() or randf() < 0.38):
			var choice: Dictionary = skills.pick_random()
			if randf() < 0.55:
				for candidate in skills:
					if candidate.weight > choice.weight:
						choice = candidate
			picked.append(choice)
			pool.erase(choice)
	while picked.size() < 3 and not pool.is_empty():
		# 三个选项尽量涵盖多条成长路线。
		if picked.any(func(card): return card.kind == "active") and pool.filter(func(card): return card.kind != "active").size() >= 3 - picked.size():
			pool = pool.filter(func(card): return card.kind != "active")
		var total := 0.0
		for card in pool:
			total += float(card.weight)
		var roll := randf() * total
		for i in pool.size():
			roll -= float(pool[i].weight)
			if roll <= 0.0 or i == pool.size() - 1:
				picked.append(pool.pop_at(i))
				break
	picked.shuffle()
	return picked
