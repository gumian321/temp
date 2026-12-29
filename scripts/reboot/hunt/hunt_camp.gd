extends RefCounted
## 营地收藏独立于旧战役。配方试战始终不结算，也不会重写正式卡池。
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const SAVE := "user://graft_camp_v1.json"
const PRICE := 4
var path := ""
var owned: Array[String] = []
var deck: Array[String] = []
var marks := 0
var runs := 0
var best := 0
var first := 5
var wins := 0
var error := ""

func _init(save_file := ""):
	path = save_file
	for id in Book.info.cards:
		if id.begins_with("B"):
			owned.append(id)
	if path.is_empty():
		return
	var saved: Variant = null
	for name in [path, path + ".bak"]:
		if not FileAccess.file_exists(name):
			continue
		var parser := JSON.new()
		saved = parser.data if parser.parse(FileAccess.get_file_as_string(name)) == OK else null
		if _valid(saved):
			break
		saved = null
		error = "营地存档有误，已尝试恢复副本"
	if not saved is Dictionary:
		return
	for key in saved.owned:
		if key is String and not key in owned and Book.card(key).get("type","") in ["N","W","A","R"]:
			owned.append(key)
	for key in saved.deck:
		if key is String and can_add(key):
			deck.append(key)
	marks = maxi(0, int(saved.get("marks", 0)))
	runs = maxi(0, int(saved.get("runs", 0)))
	best = clampi(int(saved.get("best", 0)), 0, 9)
	first = clampi(int(saved.get("first", first)), 1, Book.info.bugs.size())
	wins = maxi(0, int(saved.get("wins", 0)))

static func _valid(data: Variant) -> bool:
	if not data is Dictionary or data.get("version") != 1 or not data.get("owned") is Array or not data.get("deck") is Array:
		return false
	for field in ["marks","runs","best","first","wins"]:
		var n = data.get(field,0)
		if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(n):
			return false
	return true

func persist() -> bool:
	if path.is_empty():
		return true
	var tmp := path + ".writing"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if not file:
		error = "无法写入营地存档"
		return false
	file.store_string(JSON.stringify({"version":1, "owned":owned, "deck":deck, "runs":runs,
		"marks":marks, "best":best, "wins":wins, "first":first}))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		error = "营地存档写入不完整"
		return false
	if FileAccess.file_exists(path) and error.is_empty():
		if DirAccess.copy_absolute(path, path + ".bak") != OK:
			error = "未能备份营地存档"
			return false
	if DirAccess.rename_absolute(tmp, path) != OK:
		error = "未能保存营地进度"
		return false
	error = ""
	return true

func capacity() -> int:
	var available := 0
	for id in owned:
		if Book.card(id).type in ["N", "W"]:
			available += 1
	return mini(12, available)

func high_count() -> int:
	return deck.filter(Book.rare).size()

func can_add(id: String) -> bool:
	return id in owned and not id in deck and not id.begins_with("B") and deck.size() < capacity() and (not Book.rare(id) or high_count() < 4)

func toggle(id: String) -> bool:
	if id in deck:
		deck.erase(id)
	elif can_add(id):
		deck.append(id)
	else:
		return false
	return persist()

func craftable(id: String) -> bool:
	if not Book.rare(id) or id in owned or Book.card(id).is_empty():
		return false
	if id.begins_with("R"):
		return best > 0
	return "W%s" % id.substr(1) + "a" in owned

func craft(id: String) -> bool:
	if marks < PRICE or not craftable(id):
		return false
	marks -= PRICE
	owned.append(id)
	return persist()

func settle(kit, columns: int, win: bool) -> Dictionary:
	if kit.sandbox or kit.cashout:
		return {}
	kit.cashout = true
	var fresh: Array[String] = []
	for key in Book.info.cards:
		var c: Dictionary = Book.card(key)
		if key in owned:
			continue
		if (c.type == "W" and int(c.organ) in kit.durability) or (c.type == "N" and key in kit.found):
			fresh.append(key)
			owned.append(key)
	for key in fresh:
		if can_add(key):
			deck.append(key)
	var gain := columns + int(columns > 0 and best == 0) + (2 if win else 0)
	marks += gain
	best = maxi(best, columns)
	wins += int(win)
	runs += 1
	first = kit.starter
	persist()
	return {"cards":fresh, "marks":gain}
