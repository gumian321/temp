extends RefCounted
## 探矿只强化当前一局。预告和结算共用数值，重算被动属性时不会丢失。
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const POWER := 6
const CANNON := 20
const LIFE := 8
const HASTE := 6
const NECTAR := 20
const SURPLUS := 12

var power := 0
var cannon := 0
var life := 0
var haste := 0
var ranks := 0
var evolutions := 0
var changed_at := -100.0
var improved: Dictionary = {}

func grant(cent, attribute: String, amount: int) -> String:
	set(attribute, int(get(attribute)) + amount)
	cent.recompute_stats()
	return benefit(attribute, amount)

static func benefit(attribute: String, amount: int) -> String:
	match attribute:
		"power": return "伤害 +%d%%" % amount
		"haste": return "攻速 +%d%%" % amount
		"cannon": return "主动招式威力 +%d%%" % amount
		"life": return "生命上限 +%d" % amount
	return ""

func summary() -> String:
	var changes := PackedStringArray()
	for attribute in ["power", "haste", "life", "cannon"]:
		if int(get(attribute)) > 0:
			changes.append(benefit(attribute, get(attribute)))
	if ranks > 0:
		changes.append("武器升级 %d 次" % ranks)
	if evolutions > 0:
		changes.append("蜕变 %d 次" % evolutions)
	return "   ·   ".join(changes)

# 优先完成已满足条件的蜕变，否则强化离满级最近的在用武器。同级优先靠近虫头的体节。
static func vault_target(cent) -> int:
	var target := -1
	for i in cent.segments.size():
		var s: Dictionary = cent.segments[i]
		if Catalog.can_evolve(s, cent.passives):
			return i
		if not s.evolved.is_empty() or s.level >= Catalog.MAX_WEAPON_LEVEL:
			continue
		if target < 0 or s.level > cent.segments[target].level:
			target = i
	return target

static func vault_hint(cent) -> String:
	if cent.has_method("grow_hunt"):
		return "发现新卡，额外三选一"
	var target := vault_target(cent)
	if target < 0:
		return benefit("power", SURPLUS)
	var s: Dictionary = cent.segments[target]
	if Catalog.can_evolve(s, cent.passives):
		return "蜕变为" + str(Catalog.evolution_info(Catalog.weapon_info(s.id).evolve_id).name)
	return "%s  %d → %d 级" % [Catalog.weapon_display_name(s), s.level, s.level + 1]

func open_vault(run) -> String:
	if run.has_method("open_hunt_cache"):
		return run.open_hunt_cache()
	var cent = run.centipede
	var target := vault_target(cent)
	changed_at = run.elapsed
	improved = {}
	if target < 0:
		return grant(cent, "power", SURPLUS)
	var s: Dictionary = cent.segments[target]
	var text := vault_hint(cent)
	if Catalog.can_evolve(s, cent.passives):
		cent.evolve_segment(target)
		evolutions += 1
		run._trigger_story("first_evolution", false)
	else:
		s.level += 1
		ranks += 1
	s.pulse = 1.0
	s.cooldown = minf(0.08, s.cooldown)
	improved = s
	return text
