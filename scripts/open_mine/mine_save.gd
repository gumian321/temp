extends RefCounted

const SaveV3 = preload("res://scripts/open_mine/mine_save_v3.gd")

const UNREADABLE := "矿区存档无法读取"
const CONFLICT := "另一个窗口已更新矿区，请重新载入"
const WRITE_FAILED := "矿区存档写入失败"
const BACKUP_FAILED := "旧矿区存档备份失败"
const RESET_RECORD := {"version":1, "district":0, "districts":{}, "reset":true}
# store_var prefixes its payload with four bytes. A revision may need 64 bits.
static var _max_reset_bytes := 4 + var_to_bytes(RESET_RECORD.merged({"generation": 0x7fffffffffffffff})).size()

var path: String
var version: int
var edition: String
var generation := 0
var problem := ""
var _loaded_unreadable := false

func _init(slot_path: String, save_version := 1, save_edition := "p1"):
	path = slot_path
	version = save_version
	edition = save_edition

func _read() -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var data := _decode(FileAccess.open(path, FileAccess.READ), version, edition)
	if data.is_empty(): problem = UNREADABLE
	return data

static func _decode(file: FileAccess, save_version: int, save_edition := "p1") -> Dictionary:
	if file == null or file.get_length() < 8: return {}
	var length := file.get_32()
	if length < 4 or length > file.get_length() - 4: return {}
	file.seek(0)
	return _valid_record(file.get_var(false),save_version,save_edition)

static func _valid_record(data, save_version: int, save_edition := "p1") -> Dictionary:
	if not data is Dictionary or data.get("version") != save_version: return {}
	if save_version == 3: return data if SaveV3.validate(data,save_edition) else {}
	if data.get("district") not in [0, 1]: return {}
	if not data.get("districts") is Dictionary or not data.get("generation", 0) is int: return {}
	if save_version == 2 and not data.get("reset", false) and not data.get("layout_seed") is int: return {}
	return data

func load_world() -> Dictionary:
	problem = ""
	var data := _read()
	generation = data.get("generation",0)
	_loaded_unreadable = problem == UNREADABLE
	if data.is_empty() or data.get("reset", false): return {}
	return SaveV3.decode(data) if version == 3 else data

func has_progress() -> bool:
	if not FileAccess.file_exists(path): return false
	var file := FileAccess.open(path, FileAccess.READ)
	# Menu labels only need to distinguish the small reset record from played maps.
	if file == null or file.get_length() > (192 if version == 3 else _max_reset_bytes): return true
	return not _decode(file, version, edition).get("reset", false)

func write_world(data: Dictionary) -> bool:
	return _replace_world(data, false)

func reset_world() -> bool:
	# Keep the revision after clearing so an older open window cannot restore this run.
	return _replace_world(RESET_RECORD.merged({"version": version}, true), true)

func start_with_backup(data: Dictionary, old_path: String) -> bool:
	if old_path.is_empty(): return _replace_world(data,false)
	return _replace_world(data, false, [{"path":old_path,"version":1}],false)

func start_with_backups(data: Dictionary, sources: Array[Dictionary]) -> bool:
	return _replace_world(data,false,sources,true)

func _replace_world(data: Dictionary, resetting: bool, sources: Array[Dictionary] = [], preserve_revisions := false) -> bool:
	# Serialize the compare-and-replace so two game windows cannot overwrite a newer map.
	problem = WRITE_FAILED
	if data.get("version") != version or (version == 2 and not resetting and not data.get("layout_seed") is int): return false
	if version == 3:
		var folder := ProjectSettings.globalize_path(path.get_base_dir())
		if DirAccess.make_dir_recursive_absolute(folder) != OK: return false
		data = SaveV3.encode(data,edition)
	var lock := path + ".writing"
	if not _take_writer_lock(lock): return false
	var success := _write_locked(data, resetting, sources, preserve_revisions)
	DirAccess.remove_absolute(lock)
	return success

static func _take_writer_lock(lock: String) -> bool:
	if DirAccess.make_dir_absolute(lock) == OK: return true
	# A stale empty lock can survive a terminated writer.
	return (Time.get_unix_time_from_system() - FileAccess.get_modified_time(lock) >= 90
		and DirAccess.remove_absolute(lock) == OK and DirAccess.make_dir_absolute(lock) == OK)

func _write_locked(data: Dictionary, resetting: bool, sources: Array[Dictionary], preserve_revisions: bool) -> bool:
	var before := _read()
	var unreadable := problem == UNREADABLE
	if unreadable and not (resetting and _loaded_unreadable): return false
	if unreadable != _loaded_unreadable or before.get("generation", 0) != generation:
		problem = CONFLICT
		return false
	if not sources.is_empty():
		if not before.is_empty():
			problem = CONFLICT
			return false
		for source: Dictionary in sources:
			if not _backup_legacy(source.path,source.version,preserve_revisions):
				problem = BACKUP_FAILED
				return false
	problem = WRITE_FAILED
	var temp := path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	# A damaged file has no reliable previous revision.
	data.generation = int(Time.get_unix_time_from_system() * 1000000) if unreadable else generation + 1
	file.store_var(data)
	file.flush()
	var valid := file.get_error() == OK
	file.close()
	if valid and version == 3:
		valid = not _decode(FileAccess.open(temp, FileAccess.READ), version, edition).is_empty()
	if not valid or DirAccess.rename_absolute(temp, path) != OK:
		DirAccess.remove_absolute(temp)
		return false
	generation = data.generation
	_loaded_unreadable = false
	problem = ""
	return true

func _backup_legacy(old_path: String, old_version: int, preserve_revisions: bool) -> bool:
	var suffix := ".v%d.bak" % old_version
	var backup := old_path + suffix
	var lock := backup + ".writing"
	if not _take_writer_lock(lock): return false
	var backed_up := _write_legacy_backup(old_path, old_version, backup, suffix, preserve_revisions)
	DirAccess.remove_absolute(lock)
	return backed_up

func _write_legacy_backup(old_path: String, old_version: int, backup: String, suffix: String, preserve_revisions: bool) -> bool:
	var existing := FileAccess.file_exists(backup)
	if existing and _decode(FileAccess.open(backup,FileAccess.READ),old_version).is_empty(): return false
	if existing and not preserve_revisions: return true
	var bytes := FileAccess.get_file_as_bytes(old_path)
	if not _legacy_snapshot_valid(bytes,old_version): return false
	if existing:
		if bytes == FileAccess.get_file_as_bytes(backup): return true
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(bytes)
		backup = old_path + "." + digest.finish().hex_encode() + suffix
		if FileAccess.file_exists(backup):
			return bytes == FileAccess.get_file_as_bytes(backup) and not _decode(FileAccess.open(backup,FileAccess.READ),old_version).is_empty()
	var temporary := backup + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null: return false
	file.store_buffer(bytes)
	file.flush()
	var okay := file.get_error() == OK
	file.close()
	okay = okay and FileAccess.get_file_as_bytes(temporary) == bytes
	okay = okay and not _decode(FileAccess.open(temporary,FileAccess.READ),old_version).is_empty()
	if okay and DirAccess.rename_absolute(temporary, backup) == OK: return true
	DirAccess.remove_absolute(temporary)
	return false

static func _legacy_snapshot_valid(bytes: PackedByteArray, old_version: int) -> bool:
	if bytes.size() < 8: return false
	var payload := bytes.decode_u32(0)
	if payload < 4 or payload + 4 > bytes.size(): return false
	var data := _valid_record(bytes_to_var(bytes.slice(4,payload+4)),old_version)
	return not data.is_empty() and not data.get("reset",false)
