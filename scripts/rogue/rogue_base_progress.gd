extends RefCounted

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")

const SAVE_PATH = "user://ironjaw-base.cfg"
const SAVE_VERSION = 2
const LEGACY_STARTER_REFUND = 30
const STARTER_PRICE = 200
const STARTER_RANK = 2
const SPIDER_PRICE := 60
const UPGRADES = {
	"health": {"category": "survival", "title": "头部生命", "effect": "头部生命上限", "icon": "vitality",
		"prices": [20, 45, 80], "values": [8, 16, 24], "format": "+%d"},
	"defense": {"category": "survival", "title": "全身减伤", "effect": "头部与体节所受伤害", "icon": "carapace",
		"prices": [30, 60, 100], "values": [4, 8, 12], "format": "−%d%%"},
	"dash": {"category": "mobility", "title": "冲刺距离", "effect": "单次冲刺距离", "icon": "stride",
		"prices": [25, 50, 85], "values": [5, 10, 15], "format": "+%d%%"},
	"coin_range": {"category": "logistics", "title": "拾金范围", "effect": "金币吸附半径", "icon": "magnet",
		"prices": [15, 35, 60], "values": [15, 30, 45], "format": "+%d"},
	"crystal_repair": {"category": "logistics", "title": "晶片修复", "effect": "修复甲片对体节的耐久回复量", "icon": "salve",
		"prices": [20, 45, 75], "values": [10, 20, 30], "format": "+%d%%"}
}

var gold = 0
var spider_unlocked := false
var selected_character := "centipede"
var specializations: Array[String] = []
var selected_starter = ""
var ranks: Dictionary = {}
var stage_checkpoint: Dictionary = {}
var carried_loadout: Dictionary = {}
var stage_scores: Dictionary = {}
var furthest_stage := 0
var path: String
var readable = true
var _legacy_save = false
var _reset_id = ""
var _price_multiplier: int

func _init(save_path: String = SAVE_PATH, migrate_legacy: bool = true, price_multiplier: int = 1):
	path = save_path
	_price_multiplier = price_multiplier
	readable = _reload()
	if readable and _legacy_save and migrate_legacy:
		_write_transaction(func():
			return not _legacy_save or _commit(gold, specializations, selected_starter, ranks, stage_checkpoint))

func _reload(require_same_reset: bool = false) -> bool:
	if not FileAccess.file_exists(path):
		if DirAccess.dir_exists_absolute(path) or (require_same_reset and not _reset_id.is_empty()): return false
		gold = 0
		spider_unlocked = false
		selected_character = "centipede"
		specializations.clear()
		selected_starter = ""
		ranks.clear()
		stage_checkpoint = {}
		carried_loadout = {}
		stage_scores = {}
		furthest_stage = 0
		_legacy_save = false
		_reset_id = ""
		return true
	var profile = ConfigFile.new()
	if profile.load(path) != OK: return false
	var reset_id = profile.get_value("base", "reset_id", "")
	if not reset_id is String or (require_same_reset and reset_id != _reset_id): return false
	var balance = profile.get_value("base", "gold", -1)
	if not (balance is int and balance >= 0): return false
	var version = profile.get_value("base", "version", 1)
	if version == 1:
		var rank = profile.get_value("base", "starter_rank", 0)
		if not (rank is int and rank in [1, 2]): return false
		gold = balance + (LEGACY_STARTER_REFUND if rank == 2 else 0)
		spider_unlocked = false
		selected_character = "centipede"
		specializations.clear()
		selected_starter = ""
		ranks.clear()
		stage_checkpoint = {}
		carried_loadout = {}
		stage_scores = {}
		furthest_stage = 0
		_legacy_save = true
		_reset_id = reset_id
		return true
	if version != SAVE_VERSION: return false
	var owned = profile.get_value("base", "specializations", [])
	var starter = profile.get_value("base", "selected_starter", "")
	var levels = profile.get_value("base", "ranks", {})
	if not (owned is Array and starter is String and levels is Dictionary): return false
	for id in owned:
		if not (id is String and id in Catalog.ACTIVES): return false
	for id in levels:
		if not UPGRADES.has(id) or not levels[id] is int: return false
		if levels[id] < 1 or levels[id] > UPGRADES[id].prices.size(): return false
	gold = balance
	spider_unlocked = profile.get_value("base", "spider_unlocked", false) == true
	selected_character = "spider" if spider_unlocked and profile.get_value("base", "character", "centipede") == "spider" else "centipede"
	specializations.assign(owned)
	selected_starter = starter if starter in specializations else ""
	ranks = levels
	var checkpoint = profile.get_value("expedition", "stage_entry", {})
	stage_checkpoint = checkpoint if checkpoint is Dictionary else {}
	var loadout = profile.get_value("expedition", "loadout", {})
	carried_loadout = loadout if loadout is Dictionary else {}
	var scores = profile.get_value("expedition", "scores", {})
	stage_scores = scores if scores is Dictionary else {}
	if profile.has_section_key("expedition", "furthest_stage"):
		furthest_stage = clampi(int(profile.get_value("expedition", "furthest_stage")), 0, 3)
	else:
		# Older profiles tracked chapter entries and clear scores, but had no map unlock field.
		furthest_stage = clampi(maxi(stage_checkpoint.get("stage", 0), carried_loadout.get("armory_stage", 0)), 0, 3)
		for chapter in 3:
			for difficulty in 3:
				if best_stage_score(chapter, difficulty) > 0: furthest_stage = maxi(furthest_stage, chapter + 1)
	_legacy_save = false
	_reset_id = reset_id
	return true

func current_loadout() -> Dictionary:
	return stage_checkpoint if carried_loadout.is_empty() else carried_loadout

func clear_progress() -> bool:
	# Old processes may still hold an open run for this file. Its next save must see the reset.
	var reset_id = "%d:%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	return _write_transaction(func():
		return _commit(0, [], "", {}, {}, {"loadout": {}, "scores": {}, "reset_id": reset_id, "furthest_stage": 0,
			"spider_unlocked": false, "character": "centipede"}), false)

func choose_character(id: String, purchase: bool = false) -> bool:
	if id not in ["centipede", "spider"]: return false
	return _write_transaction(func():
		var cost := SPIDER_PRICE if id == "spider" and not spider_unlocked else 0
		if cost > 0 and (not purchase or gold < cost): return false
		if selected_character == id and cost == 0: return true
		return _commit(gold - cost, specializations, selected_starter, ranks, stage_checkpoint,
			{"character": id, "spider_unlocked": spider_unlocked or id == "spider"}))

func best_stage_score(stage: int, intensity: int) -> int:
	var score = stage_scores.get("%d:%d" % [stage, intensity], 0)
	return score if score is int and score in range(1, 1001) else 0

func record_stage_clear(report: Dictionary) -> bool:
	return _write_transaction(func():
		if report.score <= best_stage_score(report.stage, report.intensity): return true
		return _commit(gold, specializations, selected_starter, ranks, stage_checkpoint, {"clear": report}))

func deposit(amount: int) -> bool:
	if amount == 0: return true
	return amount > 0 and _write_transaction(func():
		return _commit(gold + amount, specializations, selected_starter, ranks, stage_checkpoint))

func spend_gold(amount: int) -> bool:
	return amount > 0 and _write_transaction(func():
		if gold < amount: return false
		return _commit(gold - amount, specializations, selected_starter, ranks, stage_checkpoint))

func replace_stage_checkpoint(expected: Dictionary, checkpoint: Dictionary, banked_gold: int = 0, update: Dictionary = {}) -> bool:
	return banked_gold >= 0 and _write_transaction(func():
		if stage_checkpoint.is_empty() != expected.is_empty() or stage_checkpoint.get("id") != expected.get("id"):
			return false
		if update.has("expected_loadout") and current_loadout() != update.expected_loadout: return false
		return _commit(gold + banked_gold, specializations, selected_starter, ranks, checkpoint, update))

func save_base_refit(expected: Dictionary, loadout: Dictionary, gold_change: int) -> bool:
	return _write_transaction(func():
		if current_loadout() != expected or gold + gold_change < 0: return false
		var checkpoint = stage_checkpoint.duplicate(true)
		if not checkpoint.is_empty():
			checkpoint.merge(loadout, true)
			checkpoint.id = "%d:%d" % [OS.get_process_id(), Time.get_ticks_usec()]
		return _commit(gold + gold_change, specializations, selected_starter, ranks, checkpoint, {"loadout": loadout}))

func specialization_cost() -> int:
	return STARTER_PRICE * _price_multiplier

func can_buy_specialization(id: String) -> bool:
	return id in Catalog.ACTIVES and id not in specializations and gold >= specialization_cost()

func buy_specialization(id: String) -> bool:
	return _write_transaction(func():
		if not can_buy_specialization(id): return false
		var owned = specializations.duplicate()
		owned.append(id)
		return _commit(gold - specialization_cost(), owned, selected_starter, ranks, stage_checkpoint))

func choose_starter(id: String) -> bool:
	return _write_transaction(func():
		if not id.is_empty() and id not in specializations: return false
		return id == selected_starter or _commit(gold, specializations, id, ranks, stage_checkpoint))

func upgrade_rank(id: String) -> int:
	return ranks.get(id, 0)

func upgrade_cost(id: String) -> int:
	if not UPGRADES.has(id): return 0
	var prices: Array = UPGRADES[id].prices
	var rank = upgrade_rank(id)
	return prices[rank] * _price_multiplier if rank < prices.size() else 0

func upgrade_value(id: String, rank: int = -1) -> int:
	if not UPGRADES.has(id): return 0
	if rank < 0: rank = upgrade_rank(id)
	var values: Array = UPGRADES[id].values
	return 0 if rank == 0 else values[mini(rank, values.size()) - 1]

func buy_upgrade(id: String) -> bool:
	return _write_transaction(func():
		var cost = upgrade_cost(id)
		if cost == 0 or gold < cost: return false
		var levels = ranks.duplicate()
		levels[id] = upgrade_rank(id) + 1
		return _commit(gold - cost, specializations, selected_starter, levels, stage_checkpoint))

func _write_transaction(action: Callable, read_current: bool = true) -> bool:
	var guard = path + ".lock"
	if not _claim_guard(guard): return false
	var saved = (not read_current or _reload(true)) and bool(action.call())
	_release_guard(guard, str(OS.get_process_id()))
	return saved

func _claim_guard(guard: String) -> bool:
	if DirAccess.dir_exists_absolute(guard):
		var owners = DirAccess.get_files_at(guard)
		if owners.is_empty():
			DirAccess.remove_absolute(guard)
		elif owners.size() == 1 and owners[0].is_valid_int():
			var pid = int(owners[0])
			if pid > 0 and not OS.is_process_running(pid): _release_guard(guard, owners[0])
	# Install an already nonempty directory as the exclusive claim. A crashed writer leaves its PID.
	var owner = str(OS.get_process_id())
	var pending = "%s.%s.%d" % [guard, owner, Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(pending) != OK: return false
	var marker = FileAccess.open(pending.path_join(owner), FileAccess.WRITE)
	if marker == null:
		DirAccess.remove_absolute(pending)
		return false
	marker.close()
	if DirAccess.rename_absolute(pending, guard) == OK: return true
	_release_guard(pending, owner)
	return false

func _release_guard(guard: String, owner: String):
	if DirAccess.remove_absolute(guard.path_join(owner)) == OK:
		DirAccess.remove_absolute(guard)

func _commit(balance: int, owned: Array[String], starter: String, levels: Dictionary, checkpoint: Dictionary, update: Dictionary = {}) -> bool:
	var profile = ConfigFile.new()
	profile.set_value("base", "version", SAVE_VERSION)
	profile.set_value("base", "gold", balance)
	profile.set_value("base", "spider_unlocked", update.get("spider_unlocked", spider_unlocked))
	profile.set_value("base", "character", update.get("character", selected_character))
	profile.set_value("base", "specializations", owned)
	profile.set_value("base", "selected_starter", starter)
	profile.set_value("base", "ranks", levels)
	var reset_id: String = update.get("reset_id", _reset_id)
	if not reset_id.is_empty(): profile.set_value("base", "reset_id", reset_id)
	if not checkpoint.is_empty(): profile.set_value("expedition", "stage_entry", checkpoint)
	var reached := maxi(int(update.get("furthest_stage", furthest_stage)), int(checkpoint.get("stage", 0)))
	profile.set_value("expedition", "furthest_stage", reached)
	var loadout: Dictionary = update.get("loadout", current_loadout())
	if not loadout.is_empty(): profile.set_value("expedition", "loadout", loadout)
	var scores: Dictionary = update.get("scores", stage_scores).duplicate()
	var report: Dictionary = update.get("clear", {})
	if not report.is_empty() and report.score > best_stage_score(report.stage, report.intensity):
		scores["%d:%d" % [report.stage, report.intensity]] = report.score
	if not scores.is_empty(): profile.set_value("expedition", "scores", scores)
	var file = path + ".tmp"
	if profile.save(file) != OK: return false
	# Match the on-disk floats when a refit compares its starting loadout with a fresh read.
	var saved = ConfigFile.new()
	if saved.load(file) != OK:
		DirAccess.remove_absolute(file)
		return false
	if DirAccess.rename_absolute(file, path) != OK:
		DirAccess.remove_absolute(file)
		return false
	gold = balance
	spider_unlocked = saved.get_value("base", "spider_unlocked")
	selected_character = saved.get_value("base", "character")
	specializations = owned
	selected_starter = starter
	ranks = levels
	stage_checkpoint = saved.get_value("expedition", "stage_entry", {})
	carried_loadout = saved.get_value("expedition", "loadout", {})
	stage_scores = scores
	furthest_stage = reached
	_legacy_save = false
	_reset_id = reset_id
	readable = true
	return true
