extends RefCounted

const Progress = preload("res://scripts/rogue/rogue_base_progress.gd")
const MineSave = preload("res://scripts/open_mine/mine_save.gd")
const DIRECTORY = "user://ironjaw-saves"
const SELECTION_FILE = "active.cfg"
const LANGUAGE_FILE = "language.cfg"
const MINE_V5_ARG = "--mine-v5-playtest"
const MINE_M2_ARG = "--mine-v5-m2"
const MINE_M3_ARG = "--mine-v5-m3"
const MINE_M4_ARG = "--mine-v5-m4"
const MINE_P1_ARG = "--mine-v11-p1"
const MINE_P1_DIRECTORY = "user://open-mine-v11-p1"
const MINE_P2_ARG = "--mine-v11-p2"
const MINE_ACT1_DIRECTORY = "user://open-mine-v11"
const MINE_P3_ARG = "--mine-v11-p3"
const MINE_P3_DIRECTORY = "user://open-mine-v11-p3"
const MINE_P4_ARG = "--mine-v11-p4"
const MINE_P4_DIRECTORY = "user://open-mine-v11-p4"
const MINE_COMBAT_ARG = "--mine-combat-overhaul"
const MINE_COMBAT_SHORTCUT = "--mine-v11-combat"
const MINE_COMBAT_DIRECTORY = "user://open-mine-combat-v2"

var active_slot = 1
var mine_v11_p4 := MINE_P4_ARG in OS.get_cmdline_user_args() or MINE_COMBAT_SHORTCUT in OS.get_cmdline_user_args()
var mine_v11_p3 := MINE_P3_ARG in OS.get_cmdline_user_args()
var mine_v11_p2 := MINE_P2_ARG in OS.get_cmdline_user_args()
var mine_v11_p1 := MINE_P1_ARG in OS.get_cmdline_user_args()
var mine_v11: bool:
	get: return mine_v11_p1 or mine_v11_p2 or mine_v11_p3 or mine_v11_p4
var mine_combat_overhaul: bool:
	get: return mine_v11 and (MINE_COMBAT_ARG in OS.get_cmdline_user_args() or MINE_COMBAT_SHORTCUT in OS.get_cmdline_user_args())
var mine_v5_playtest := MINE_V5_ARG in OS.get_cmdline_user_args()
var mine_v5_m2 := MINE_M2_ARG in OS.get_cmdline_user_args()
var mine_v5_m4 := OS.has_feature("mine_v5_m4") or MINE_M4_ARG in OS.get_cmdline_user_args()
var mine_v5_m3 := mine_v5_m4 or MINE_M3_ARG in OS.get_cmdline_user_args()
var directory: String
var first_save: String
var legacy_mine_directory: String
var _price_multiplier: int

func _init(save_directory: String = DIRECTORY, legacy_save: String = Progress.SAVE_PATH, price_multiplier: int = 1):
	directory = save_directory
	legacy_mine_directory = save_directory.get_base_dir()
	if save_directory == DIRECTORY and mine_v11:
		directory = MINE_ACT1_DIRECTORY if mine_v11_p2 else MINE_P1_DIRECTORY
		if mine_v11_p3: directory = MINE_P3_DIRECTORY
		if mine_v11_p4: directory = MINE_P4_DIRECTORY
		if mine_combat_overhaul: directory = MINE_COMBAT_DIRECTORY.path_join(mine_edition())
	first_save = directory.path_join("settings-only.cfg") if mine_v11 else legacy_save
	_price_multiplier = price_multiplier
	var selection = ConfigFile.new()
	if selection.load(directory.path_join(SELECTION_FILE)) != OK: return
	var slot = selection.get_value("saves", "active", 1)
	if slot is int and has_slot(slot): active_slot = slot

func slot_ids() -> Array[int]:
	var slots: Array[int] = [1]
	if not DirAccess.dir_exists_absolute(directory): return slots
	for folder in DirAccess.get_directories_at(directory):
		var slot = folder.to_int()
		if slot > 1 and str(slot) == folder: slots.append(slot)
	slots.sort()
	return slots

func has_slot(slot: int) -> bool:
	return slot == 1 or (slot > 1 and DirAccess.dir_exists_absolute(directory.path_join(str(slot))))

func mine_path(slot: int) -> String:
	if mine_v11: return directory.path_join("slot-%d.save" % slot)
	if mine_v5_m3: return directory.get_base_dir().path_join("open-mine-v5-m3-%d.save" % slot)
	if mine_v5_m2: return directory.get_base_dir().path_join("open-mine-v5-m2-%d.save" % slot)
	if mine_v5_playtest: return mine_m1_path(slot)
	return classic_mine_path(slot)

func classic_mine_path(slot: int) -> String:
	return directory.get_base_dir().path_join("open-mine-%d.save" % slot)

func mine_m1_path(slot: int) -> String:
	return directory.get_base_dir().path_join("open-mine-v5-m1-%d.save" % slot)

func mine_store(slot: int) -> MineSave:
	var version := 3 if mine_v11 else (2 if mine_v5_m2 or mine_v5_m3 else 1)
	return MineSave.new(mine_path(slot),version,mine_edition())

func mine_edition() -> String:
	if mine_v11_p4: return "act1_p4"
	if mine_v11_p3: return "act1_p3"
	return "act1" if mine_v11_p2 else "p1"

func legacy_mine_path(slot: int) -> String:
	if mine_v11: return ""
	if mine_v5_m4: return classic_mine_path(slot)
	if mine_v5_m2 and not mine_v5_m3: return mine_m1_path(slot)
	return ""

func mine_needs_start_confirmation(slot: int) -> bool:
	if mine_combat_overhaul or mine_v11_p3 or mine_v11_p4: return false
	if mine_v11_p2:
		return not FileAccess.file_exists(mine_path(slot)) and not act1_legacy_sources(slot).is_empty()
	var legacy := legacy_mine_path(slot)
	return not legacy.is_empty() and not FileAccess.file_exists(mine_path(slot)) \
		and not MineSave.new(legacy).load_world().is_empty()

func act1_legacy_sources(slot: int) -> Array[Dictionary]:
	var sources: Array[Dictionary] = []
	if mine_combat_overhaul: return sources
	for name in ["open-mine-%d.save","open-mine-v5-m1-%d.save","open-mine-v5-m2-%d.save","open-mine-v5-m3-%d.save"]:
		var path := legacy_mine_directory.path_join(name % slot)
		var version := 2 if name.contains("-m2-") or name.contains("-m3-") else 1
		if not MineSave.new(path,version).load_world().is_empty(): sources.append({"path":path,"version":version})
	return sources

func prepare_v2_mine(slot: int, backup_legacy: bool) -> String:
	var store := mine_store(slot)
	if FileAccess.file_exists(store.path): return ""
	var fresh := {"version":2, "district":0, "districts":{}, "layout_seed":randi() & 0x7fffffff}
	if backup_legacy: store.start_with_backup(fresh, legacy_mine_path(slot))
	else: store.write_world(fresh)
	return store.problem

func preferred_language() -> String:
	var config := ConfigFile.new()
	if config.load(directory.path_join(LANGUAGE_FILE)) == OK:
		if config.get_value("interface", "locale", "") == ExpeditionText.ENGLISH:
			return ExpeditionText.ENGLISH
	return ExpeditionText.CHINESE

func save_language(locale: String) -> bool:
	if locale not in [ExpeditionText.ENGLISH, ExpeditionText.CHINESE]: return false
	if DirAccess.make_dir_recursive_absolute(directory) != OK: return false
	var config := ConfigFile.new()
	config.set_value("interface", "locale", locale)
	var temporary := directory.path_join("language.%d.%d.tmp" % [OS.get_process_id(), Time.get_ticks_usec()])
	if config.save(temporary) != OK: return false
	if DirAccess.rename_absolute(temporary, directory.path_join(LANGUAGE_FILE)) == OK: return true
	DirAccess.remove_absolute(temporary)
	return false

func open_slot(slot: int, migrate_legacy: bool = true) -> Progress:
	if not has_slot(slot): return null
	if mine_v11: return Progress.new("", false, _price_multiplier)
	var path = first_save if slot == 1 else directory.path_join(str(slot)).path_join("progress.cfg")
	return Progress.new(path, migrate_legacy, _price_multiplier)

func create_slot() -> int:
	if DirAccess.make_dir_recursive_absolute(directory) != OK and not DirAccess.dir_exists_absolute(directory):
		return 0
	var slot = maxi(2, int(slot_ids().back()) + 1)
	# The directory reserves this slot number even when two games create one at once.
	while true:
		var path = directory.path_join(str(slot))
		if DirAccess.make_dir_absolute(path) == OK: return slot
		if not DirAccess.dir_exists_absolute(path): return 0
		slot += 1
	return 0

func select_slot(slot: int) -> bool:
	if slot == active_slot: return true
	if not has_slot(slot): return false
	var selection = ConfigFile.new()
	selection.set_value("saves", "active", slot)
	var temporary = directory.path_join("active.%d.%d.tmp" % [OS.get_process_id(), Time.get_ticks_usec()])
	if selection.save(temporary) != OK: return false
	if DirAccess.rename_absolute(temporary, directory.path_join(SELECTION_FILE)) != OK:
		DirAccess.remove_absolute(temporary)
		return false
	active_slot = slot
	return true
