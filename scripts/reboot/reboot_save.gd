extends RefCounted
## 《铁颚洞穴 · 蜕壳录》独立存档（user://reboot_save.json），与旧版四关存档完全隔离。

const DEFAULT_PATH := "user://reboot_save.json"
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")

const DIFFICULTY_ORDER := ["easy", "standard", "fierce", "inferno"]
const DIFFICULTIES := {
	"easy": {
		"name": "轻松", "preset": "轻松", "copper_mult": 0.85,
		"summary": "虫潮稀疏 · 恢复充裕 · 结算铜币 ×0.85",
	},
	"standard": {
		"name": "标准", "preset": "标准", "copper_mult": 1.00,
		"summary": "均衡虫潮与武器成长 · 结算铜币 ×1.00",
	},
	"fierce": {
		"name": "猛烈", "preset": "猛烈", "copper_mult": 1.35,
		"summary": "高压虫潮 · 结算铜币 ×1.35",
	},
	"inferno": {
		"name": "炼狱", "preset": "炼狱", "copper_mult": 1.75,
		"summary": "极限虫海 · 严苛生存 · 结算铜币 ×1.75",
	},
}

const COMPENDIUM_CATEGORIES := ["enemies", "recipes", "evolutions", "discoveries"]
const CATEGORY_ALIASES := {
	"enemies": "enemies", "enemy": "enemies", "foe": "enemies", "foes": "enemies",
	"recipes": "recipes", "recipe": "recipes", "meal": "recipes", "meals": "recipes",
	"evolutions": "evolutions", "evolution": "evolutions", "evolve": "evolutions", "evo": "evolutions",
	"discoveries": "discoveries", "discovery": "discoveries", "relic": "discoveries", "relics": "discoveries", "hollows": "discoveries",
}
const DISCOVERY_ALIASES := {
	"0": "cart", "cart": "cart", "power": "cart", "遗失的铜斗": "cart", "copper_cart": "cart",
	"1": "fossil", "fossil": "fossil", "cannon": "fossil", "海龙遗骨": "fossil", "sea_dragon": "fossil",
	"2": "well", "well": "well", "life": "well", "菌髓活泉": "well", "mycelium_well": "well",
	"3": "idol", "idol": "idol", "haste": "idol", "窥渊石祠": "idol", "abyss_idol": "idol",
	"4": "cache", "cache": "cache", "caches": "cache", "vault": "cache", "coin_vault": "cache", "藏金窟": "cache", "古裂藏金窟": "cache",
	"5": "hive", "hive": "hive", "hives": "hive", "nest": "hive", "insect_nest": "hive", "虫巢": "hive", "暗层育王巢": "hive",
}
const ENEMY_ALIASES := {
	"grub": "shard_larva", "beetle": "nail_crawler", "flea": "vial_hopper", "spore": "vial_hopper",
	"sniper_moth": "lantern_moth", "web_spinner": "pin_mantis", "volatile_grub": "furnace_mite",
	"tail_biter": "shears_stalker", "iron_guard": "reliquary_warden", "shield_linker": "reliquary_warden",
	"ironback": "ram_colossus", "brood_sac": "belljar_matron",
	"azure_dragon": "qinglong", "vermilion_bird": "zhuque", "white_tiger": "baihu", "black_tortoise": "xuanwu",
	"ironjaw": "boss_ironjaw",
}
const ELITE_AND_GUARDIAN_ENEMIES := {
	"ram_colossus": true, "reliquary_warden": true, "belljar_matron": true,
	"qinglong": true, "zhuque": true, "baihu": true, "xuanwu": true,
}

var save_path := DEFAULT_PATH
var copper := 0
var starter_family := "bone"
var difficulty := "standard"
var upgrades := {}
var cleared_chapters := {}
var story_seen := {}
var compendium := {}
var total_runs := 0
var total_kills := 0
var best_time_ch1 := 0.0
var best_level_ch1 := 1

func _init(path: String = DEFAULT_PATH):
	save_path = path
	load_data()

func reset_defaults():
	copper = 0
	starter_family = "bone"
	difficulty = "standard"
	upgrades = {}
	for row in Catalog.META_UPGRADES:
		upgrades[row.id] = 0
	cleared_chapters = {}
	story_seen = {}
	compendium = {
		"enemies": {},
		"recipes": {},
		"evolutions": {},
		"discoveries": {},
	}
	total_runs = 0
	total_kills = 0
	best_time_ch1 = 0.0
	best_level_ch1 = 1

func load_data():
	reset_defaults()
	if not FileAccess.file_exists(save_path):
		return
	var text := FileAccess.get_file_as_string(save_path)
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	copper = maxi(0, int(parsed.get("copper", 0)))
	var fam := str(parsed.get("starter_family", "bone"))
	if Catalog.FAMILIES.has(fam):
		starter_family = fam
	var diff := str(parsed.get("difficulty", "standard"))
	if DIFFICULTIES.has(diff):
		difficulty = diff
	var saved_up = parsed.get("upgrades", {})
	if saved_up is Dictionary:
		for row in Catalog.META_UPGRADES:
			upgrades[row.id] = clampi(int(saved_up.get(row.id, 0)), 0, int(row.max_rank))
	var saved_clear = parsed.get("cleared_chapters", {})
	if saved_clear is Dictionary:
		cleared_chapters = saved_clear.duplicate(true)
	var saved_story = parsed.get("story_seen", {})
	if saved_story is Dictionary:
		story_seen = saved_story.duplicate(true)
	var saved_comp = parsed.get("compendium", {})
	if saved_comp is Dictionary:
		for cat in COMPENDIUM_CATEGORIES:
			var sub = saved_comp.get(cat, {})
			if sub is Dictionary:
				for raw_id in sub:
					if bool(sub[raw_id]):
						var norm := normalize_compendium_id(cat, raw_id)
						if not norm.is_empty():
							compendium[cat][norm] = true
	total_runs = maxi(0, int(parsed.get("total_runs", 0)))
	total_kills = maxi(0, int(parsed.get("total_kills", 0)))
	best_time_ch1 = maxf(0.0, float(parsed.get("best_time_ch1", 0.0)))
	best_level_ch1 = maxi(1, int(parsed.get("best_level_ch1", 1)))

func save_data() -> bool:
	var dir := save_path.get_base_dir()
	if dir.begins_with("user://"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	elif not dir.is_empty():
		DirAccess.make_dir_recursive_absolute(dir)
	var payload := {
		"version": 2,
		"copper": copper,
		"starter_family": starter_family,
		"difficulty": difficulty,
		"upgrades": upgrades,
		"cleared_chapters": cleared_chapters,
		"story_seen": story_seen,
		"compendium": compendium,
		"total_runs": total_runs,
		"total_kills": total_kills,
		"best_time_ch1": best_time_ch1,
		"best_level_ch1": best_level_ch1,
	}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true

static func normalize_compendium_category(category: String) -> String:
	return str(CATEGORY_ALIASES.get(category.strip_edges().to_lower(), ""))

static func normalize_compendium_id(category: String, entry_id: Variant) -> String:
	var cat := normalize_compendium_category(category)
	var raw := str(entry_id).strip_edges()
	if cat.is_empty() or raw.is_empty():
		return ""
	match cat:
		"enemies":
			if raw == "seal":
				return ""
			return str(ENEMY_ALIASES.get(raw, raw))
		"discoveries":
			return str(DISCOVERY_ALIASES.get(raw, DISCOVERY_ALIASES.get(raw.to_lower(), raw)))
		"evolutions":
			if Catalog.EVOLUTIONS.has(raw):
				return raw
			if Catalog.WEAPONS.has(raw):
				return str(Catalog.WEAPONS[raw].get("evolve_id", ""))
			return raw
		"recipes":
			return raw
	return raw

static func compendium_reward_for(category: String, entry_id: String) -> int:
	match category:
		"enemies":
			if entry_id == "boss_ironjaw":
				return 15
			if ELITE_AND_GUARDIAN_ENEMIES.has(entry_id):
				return 12
			return 8
		"discoveries":
			return 10
		"recipes":
			return 12
		"evolutions":
			return 15
	return 10

func unlock_compendium(category: String, entry_id: Variant) -> int:
	var cat := normalize_compendium_category(category)
	var key := normalize_compendium_id(cat, entry_id)
	if cat.is_empty() or key.is_empty() or not compendium.has(cat):
		return 0
	var bucket: Dictionary = compendium[cat]
	if bool(bucket.get(key, false)):
		return 0
	bucket[key] = true
	var reward := compendium_reward_for(cat, key)
	copper += reward
	save_data()
	return reward

func is_compendium_unlocked(category: String, entry_id: Variant) -> bool:
	var cat := normalize_compendium_category(category)
	var key := normalize_compendium_id(cat, entry_id)
	if cat.is_empty() or key.is_empty() or not compendium.has(cat):
		return false
	return bool(compendium[cat].get(key, false))

func has_any_compendium_record() -> bool:
	for cat in COMPENDIUM_CATEGORIES:
		var bucket: Dictionary = compendium.get(cat, {})
		if not bucket.is_empty():
			return true
	return false

func compendium_unlocked_count(category: String = "") -> int:
	if not category.is_empty():
		var cat := normalize_compendium_category(category)
		return (compendium.get(cat, {}) as Dictionary).size()
	var total := 0
	# 历史收录保留在旧存档中，首页计数只统计当前的探索条目。
	for cat in ["enemies", "evolutions", "discoveries"]:
		total += (compendium.get(cat, {}) as Dictionary).size()
	return total

func set_difficulty(diff_id: String) -> bool:
	if not DIFFICULTIES.has(diff_id):
		return false
	if difficulty != diff_id:
		difficulty = diff_id
		save_data()
	return true

func difficulty_info(diff_id: String = "") -> Dictionary:
	var key := difficulty if diff_id.is_empty() else diff_id
	return DIFFICULTIES.get(key, DIFFICULTIES["standard"])

func difficulty_preset_name(diff_id: String = "") -> String:
	return str(difficulty_info(diff_id).preset)

func difficulty_copper_mult(diff_id: String = "") -> float:
	return float(difficulty_info(diff_id).copper_mult)

func rank_of(meta_id: String) -> int:
	return int(upgrades.get(meta_id, 0))

func buy_upgrade(meta_id: String) -> bool:
	for row in Catalog.META_UPGRADES:
		if row.id == meta_id:
			var cur := rank_of(meta_id)
			if cur >= int(row.max_rank):
				return false
			var cost := Catalog.upgrade_cost(meta_id, cur)
			if copper < cost:
				return false
			copper -= cost
			upgrades[meta_id] = cur + 1
			save_data()
			return true
	return false

func set_starter_family(family: String):
	if Catalog.FAMILIES.has(family):
		starter_family = family
		save_data()

func mark_story(beat_id: String) -> bool:
	if story_seen.get(beat_id, false):
		return false
	story_seen[beat_id] = true
	save_data()
	return true

func scale_copper_payout(earned_copper: int, apply_difficulty_mult: bool = true) -> int:
	var mult := difficulty_copper_mult() if apply_difficulty_mult else 1.0
	return roundi(float(maxi(0, earned_copper)) * mult)

func record_run(chapter_id: String, earned_copper: int, kills: int, survived: float, level: int, victory: bool, apply_difficulty_mult: bool = true):
	copper += scale_copper_payout(earned_copper, apply_difficulty_mult)
	total_runs += 1
	total_kills += maxi(0, kills)
	if chapter_id == "copper_pit":
		best_time_ch1 = maxf(best_time_ch1, survived)
		best_level_ch1 = maxi(best_level_ch1, level)
	if victory:
		cleared_chapters[chapter_id] = true
	save_data()

func has_cleared(chapter_id: String) -> bool:
	return bool(cleared_chapters.get(chapter_id, false))
