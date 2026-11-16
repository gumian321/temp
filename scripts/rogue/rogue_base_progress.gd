extends RefCounted

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")

const SAVE_PATH = "user://ironjaw-base.cfg"
const SAVE_VERSION = 2
const LEGACY_STARTER_REFUND = 30
const STARTER_PRICE = 200
const STARTER_RANK = 2
const UPGRADES = {
	"health": {"category": "survival", "title": "头部生命", "effect": "头部生命上限", "icon": "vitality",
		"prices": [20, 45, 80], "values": [8, 16, 24], "format": "+%d"},
	"defense": {"category": "survival", "title": "全身减伤", "effect": "头部与体节所受伤害", "icon": "carapace",
		"prices": [30, 60, 100], "values": [4, 8, 12], "format": "−%d%%"},
	"dash": {"category": "mobility", "title": "冲刺恢复", "effect": "冲刺冷却时间", "icon": "stride",
		"prices": [25, 50, 85], "values": [5, 10, 15], "format": "−%d%%"},
	"coin_range": {"category": "logistics", "title": "拾金范围", "effect": "金币吸附半径", "icon": "magnet",
		"prices": [15, 35, 60], "values": [15, 30, 45], "format": "+%d"},
	"crystal_repair": {"category": "logistics", "title": "晶片修复", "effect": "治疗晶片对体节的修复量", "icon": "salve",
		"prices": [20, 45, 75], "values": [10, 20, 30], "format": "+%d%%"}
}

var gold = 0
var specializations: Array[String] = []
var selected_starter = ""
var ranks: Dictionary = {}
var path: String
var _legacy_save = false

func _init(save_path: String = SAVE_PATH):
	path = save_path
	if _reload() and _legacy_save:
		_write_transaction(func():
			return not _legacy_save or _commit(gold, specializations, selected_starter, ranks))

func _reload() -> bool:
	if not FileAccess.file_exists(path):
		if DirAccess.dir_exists_absolute(path): return false
		gold = 0
		specializations.clear()
		selected_starter = ""
		ranks.clear()
		_legacy_save = false
		return true
	var profile = ConfigFile.new()
	if profile.load(path) != OK: return false
	var balance = profile.get_value("base", "gold", -1)
	if not (balance is int and balance >= 0): return false
	var version = profile.get_value("base", "version", 1)
	if version == 1:
		var rank = profile.get_value("base", "starter_rank", 0)
		if not (rank is int and rank in [1, 2]): return false
		gold = balance + (LEGACY_STARTER_REFUND if rank == 2 else 0)
		specializations.clear()
		selected_starter = ""
		ranks.clear()
		_legacy_save = true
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
	specializations.assign(owned)
	selected_starter = starter if starter in specializations else ""
	ranks = levels
	_legacy_save = false
	return true

func deposit(amount: int) -> bool:
	if amount == 0: return true
	return amount > 0 and _write_transaction(func():
		return _commit(gold + amount, specializations, selected_starter, ranks))

func can_buy_specialization(id: String) -> bool:
	return id in Catalog.ACTIVES and id not in specializations and gold >= STARTER_PRICE

func buy_specialization(id: String) -> bool:
	return _write_transaction(func():
		if not can_buy_specialization(id): return false
		var owned = specializations.duplicate()
		owned.append(id)
		return _commit(gold - STARTER_PRICE, owned, selected_starter, ranks))

func choose_starter(id: String) -> bool:
	return _write_transaction(func():
		if not id.is_empty() and id not in specializations: return false
		return id == selected_starter or _commit(gold, specializations, id, ranks))

func upgrade_rank(id: String) -> int:
	return ranks.get(id, 0)

func upgrade_cost(id: String) -> int:
	if not UPGRADES.has(id): return 0
	var prices: Array = UPGRADES[id].prices
	var rank = upgrade_rank(id)
	return prices[rank] if rank < prices.size() else 0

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
		return _commit(gold - cost, specializations, selected_starter, levels))

func _write_transaction(action: Callable) -> bool:
	var guard = path + ".lock"
	if not _claim_guard(guard): return false
	var saved = _reload() and bool(action.call())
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

func _commit(balance: int, owned: Array[String], starter: String, levels: Dictionary) -> bool:
	var profile = ConfigFile.new()
	profile.set_value("base", "version", SAVE_VERSION)
	profile.set_value("base", "gold", balance)
	profile.set_value("base", "specializations", owned)
	profile.set_value("base", "selected_starter", starter)
	profile.set_value("base", "ranks", levels)
	var file = path + ".tmp"
	if profile.save(file) != OK: return false
	if DirAccess.rename_absolute(file, path) != OK:
		DirAccess.remove_absolute(file)
		return false
	gold = balance
	specializations = owned
	selected_starter = starter
	ranks = levels
	_legacy_save = false
	return true
