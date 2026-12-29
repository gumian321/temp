extends RefCounted

const Progress = preload("res://scripts/rogue/rogue_base_progress.gd")
const DIRECTORY = "user://ironjaw-saves"
const SELECTION_FILE = "active.cfg"
const LANGUAGE_FILE = "language.cfg"

var active_slot = 1
var directory: String
var first_save: String
var _price_multiplier: int

func _init(save_directory: String = DIRECTORY, legacy_save: String = Progress.SAVE_PATH, price_multiplier: int = 1):
	directory = save_directory
	first_save = legacy_save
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

func preferred_language() -> String:
	var config := ConfigFile.new()
	if config.load(directory.path_join(LANGUAGE_FILE)) == OK:
		if config.get_value("interface", "locale", "") == ExpeditionText.CHINESE:
			return ExpeditionText.CHINESE
	return ExpeditionText.ENGLISH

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
