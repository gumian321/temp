extends RefCounted
## 同一器官在装备、备用、损毁三个状态间流转。卡牌按器官编号归属，卸下只暂停效果。
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const SOLO := 100 # 单件试装预设为 SOLO + 器官编号。独立于原有三个搭配。
const MOLT := 200 # 蜕变试装预设为 MOLT + 首猎器官编号。
const Forms = preload("res://scripts/reboot/survival/molt_book.gd")
var rng := RandomNumberGenerator.new()
var sandbox := false
var sample_stage := 3
var cashout := false
var starter := 1
# 从金牙起步。worn 记录每一节由哪件武器长出，slots 记录现在挂着什么，0 表示卸下。
# 换位只改变 slots。断开时两表都保留后半串，重接后仍是原来的武器和空节。
var worn: Array[int] = []
var slots: Array[int] = []
var live: Array[int] = []
var hotbar: Array[int] = []
var cut := -1
var focus := 0
var durability := {}
var broken: Array[int] = []
var adrift: Array[int] = []
var ranks := {}
var spent := {}
var proc_count := {}
var found: Array[String] = []
var deck: Array[String] = []
var fresh: Array[int] = []
var misses := {}
var turn := 0
var rerolls := 1
var due := 0
var restore := 0
var bought := 0
var extra := 0
var exchange := false
var columns := 0
var reward_limit := 4
var hand: Array[String] = []
var guaranteed: Array[String] = []
var why := {}
var forced := 0
var history: Array[String] = []
var balance := 0
var charge := 0
var last_pick := ""
var last_change := -9.0

func setup(camp, seed_hint: int, trial := -1, stage := 3):
	rng.seed = seed_hint
	sandbox = trial >= 0
	starter = camp.first
	deck.assign(camp.deck)
	if not sandbox:
		return
	if trial>MOLT and trial<=MOLT+Book.info.bugs.size():
		starter=trial-MOLT
		balance=66
		sample_stage=clampi(stage,0,3)
		var options:=Forms.partners(starter)
		var members: Array=[starter,options[sample_stage]] if sample_stage<2 else [starter]+options
		for n in members:
			obtain(n)
			wear(n)
			ranks["W%02da"%n]=2 if n==starter and sample_stage>=2 else 1
			if sample_stage==3: ranks["W%02db"%n]=1
		focus=starter
		fresh.clear()
		refresh()
		return
	if trial>SOLO and trial<=SOLO+Book.info.bugs.size():
		var id := trial-SOLO
		starter=id
		balance=66
		obtain(id)
		wear(id)
		focus=id
		fresh.clear()
		refresh()
		return
	var recipe: Dictionary = Book.info.decks[trial % Book.info.decks.size()]
	deck.assign(recipe.deck)
	balance = 66
	for weapon in recipe.load:
		var n := int(weapon)
		if n == 0:
			continue
		obtain(n)
		wear(n)
		for id in Book.specific(n):
			ranks[id] = 1
	ranks.B01 = 1
	focus = live.back() if not live.is_empty() else 0
	fresh.clear()
	refresh()

func refresh():
	live.clear()
	hotbar.clear()
	for i in slots.size():
		var n := slots[i]
		if not n: continue
		hotbar.append(n)
		if i<connected() and durability.get(n,0)>0 and n not in adrift:
			live.append(n)
	if focus not in live: focus=0
	charge = mini(charge, 3 + int(add("W06a"))) if 6 in live else 0

func wielded() -> Array[int]:
	return live

func original(n: int) -> bool:
	return n in live

func weapon_name(n: int) -> String:
	return Book.name_of(n)

func count() -> int:
	return live.size()

func connected() -> int:
	return slots.size() if cut<0 else cut

# 首次吃下的武器直接挂到随它长出的新节。装回旧武器只能使用已有空节。
# 飞回预览、自动安装和背包按钮共用这个落点。
func free_socket(n: int) -> int:
	if n<=0 or n in slots or n in adrift: return -1
	if n not in worn: return connected()
	var empty := slots.find(0)
	return empty if empty<connected() else -1

func mount_index(n: int) -> int:
	return slots.find(n) if n>0 else -1

func in_bag(n: int) -> bool:
	return durability.get(n,0)>0 and n not in slots and n not in adrift

func spare() -> bool:
	for n in durability:
		if in_bag(n):
			return true
	return false

func eligible(key: String) -> bool:
	var c := Book.card(key)
	if c.is_empty() or (int(c.organ) > 0 and not int(c.organ) in live):
		return false
	match c.flag:
		"空": return count() == 0
		"任": return count() > 0
		"三": return count() >= 3
		"单": return count() == 1
		"双": return count() >= 2
		"目标": return durability.size() < Book.info.bugs.size()
		"余柱": return columns < reward_limit and count() > 0
		"持有": return not durability.is_empty()
		"控": return 1 in live or 7 in live or 8 in live or 14 in live or 17 in live or 22 in live or 27 in live or (29 in live and ranks.get("A29",0)>0)
		"替": return count() > 0 and spare()
	return true

func level(key: String) -> int:
	var lv := int(ranks.get(key, 0))
	if lv == 0 or spent.has(key) or (key=="R02" and not focus):
		return 0
	if (key.begins_with("W") or key.begins_with("A") or key in ["R01","R02","R04","R05","R08"]) and not eligible(key):
		return 0
	return lv

func val(key: String, index := 0) -> float:
	return float(Book.card(key).params[index]) if level(key) else 0.0

func add(key: String, index := 0) -> float:
	var lv := level(key)
	return float(Book.card(key).params[index]) * lv if lv else 0.0

func proc(key: String):
	if level(key):
		proc_count[key] = proc_count.get(key, 0) + 1

func obtain(n: int) -> int:
	var intact: bool = durability.get(n, 0) == 3
	var reward := (8 if intact else 0) if n in durability else 12
	durability[n] = 3
	broken.erase(n)
	if broken.is_empty():
		due = 0
	balance += reward
	refresh()
	return reward

func can_fit(n: int) -> bool:
	return not level("R01") and not level("R05") and free_socket(n)>=0

# 身上的武器挪到已占用甲节时两件互换。从包里明确指定已占用甲节才替换。
func wear(n: int, socket := -1) -> bool:
	if n<0 or n>Book.STYLE.size()-1 or n in adrift or (n and durability.get(n,0)<=0): return false
	var source := mount_index(n)
	var i := socket if socket>=0 else free_socket(n)
	var first := n>0 and n not in worn
	var end := connected()
	if i<0 or i>end or (source>=0 and source>=end): return false
	# 断口处只能自动长出新节。手动点到断节时，不能把它当成空位。
	if i==end and (not first or (cut>=0 and socket>=0)): return false
	var old := slots[i] if i<end else 0
	if old==n or old in adrift or (source>=0 and old in broken): return false
	if first:
		worn.insert(end,n)
		slots.insert(end,0)
		if cut>=0: cut+=1
		# 升级前又装上别的武器，也先给第一件仍在用的武器出专属。
		if turn==0 and not sandbox:
			fresh.append(n)
		else:
			fresh.push_front(n)

	if source>=0: slots[source]=old
	slots[i]=n
	if n: focus=n
	refresh()
	return true

func dent(n: int) -> String:
	if n <= 0 or not n in live:
		return ""
	durability[n] -= 1
	if durability[n]:
		return "磨损"
	if level("R10"):
		durability[n] = int(val("R10"))
		extra += int(val("R10",1))
		proc("R10")
		spent.R10 = true
		return "借蜕"
	if broken.is_empty():
		due = turn
	broken.append(n)
	refresh()
	return "损毁"

func donors() -> Array[int]:
	var out: Array[int] = []
	if level("R09") and exchange:
		for n in live:
			if n and durability[n] >= val("R09") and durability[n] > val("R09",1):
				out.append(n)
	return out

func cost(donor := 0) -> int:
	var original := mini(60, 36 + 12 * bought + extra)
	var saving := int(val("N11")) + (int(val("R09", 2)) if donor in donors() else 0)
	return maxi(int(val("N11",1)) if level("N11") else 12, original - saving)

func buy(n: int, donor := 0) -> bool:
	var price := cost(donor)
	if not n in broken or balance < price or (donor and not donor in donors()):
		return false
	if level("N11"):
		proc("N11")
		spent.N11 = true
	if donor:
		proc("R09")
		durability[donor] -= int(val("R09",1))
		exchange = false
	balance -= price
	bought += 1
	obtain(n)
	return true

func shatter():
	columns += 1
	balance += 30
	rerolls = mini(5, rerolls + 1)
	if level("R09"):
		exchange = true
		proc("R09")
	if level("N09"):
		var weakest := 0
		for n in live:
			if n and durability[n] < durability.get(weakest, 3):
				weakest = n
		if weakest:
			durability[weakest] = mini(3, durability[weakest] + int(add("N09")))
			proc("N09")
	discover("N09")

func discover(prefer := "") -> String:
	var pool: Array[String] = []
	for key in Book.info.cards:
		if key.begins_with("N") and not key in deck and not key in found:
			pool.append(key)
	if pool.is_empty():
		return ""
	var id := prefer if prefer in pool else pool[rng.randi_range(0, pool.size() - 1)]
	found.append(id)
	return id

func available() -> Array[String]:
	var pool: Array[String] = []
	for key in Book.info.cards:
		var c := Book.card(key)
		if c.max <= 0 or ranks.get(key, 0) >= c.max or not eligible(key):
			continue
		if c.type in ["B", "W"] or sandbox or key in deck or key in found:
			pool.append(key)
	return pool

func _weighted(pool: Array) -> String:
	var weights := PackedFloat32Array()
	for key in pool:
		var c := Book.card(key)
		var weight := float(c.weight)
		if c.type == "W" and key in deck:
			weight *= float(c.boost)
		weights.append(weight)
	return pool[rng.rand_weighted(weights)]

func _pin(key: String, reason: String):
	if not key in guaranteed:
		guaranteed.append(key)
		why[key] = reason

func deal(reroll := false) -> Array[String]:
	if reroll and (hand.is_empty() or rerolls < 1):
		return hand
	var pool := available()
	if reroll:
		rerolls -= 1
	else:
		forced = 0
		guaranteed.clear()
		why.clear()
		if not broken.is_empty() and due <= turn:
			restore = broken.front()
			_pin("G", "修复保底")
		for n in fresh:
			if not n in live:
				continue
			var options := Book.specific(n).slice(0,2).filter(func(key): return key in pool)
			if not options.is_empty():
				_pin(_weighted(options), "首装专属")
				forced = n
				break
		if forced == 0:
			for n in live:
				if not n or misses.get(n,0) < 3:
					continue
				var keys := Book.specific(n).slice(0,2)
				var missing := keys.filter(func(key): return not ranks.has(key) and key in pool)
				if missing.size() == 1:
					_pin(missing[0], "补齐专属")
					break
	var previous := hand.duplicate()
	hand.assign(guaranteed)
	while hand.size() < 3:
		var has_high := hand.any(Book.rare)
		var options := pool.filter(func(key): return not key in hand and not (has_high and Book.rare(key)))
		if options.is_empty():
			break
		var unseen := options.filter(func(key): return not key in previous)
		hand.append(_weighted(unseen if not unseen.is_empty() else options))
	for key in ["F1", "F2", "F3"]:
		if hand.size() < 3:
			hand.append(key)
	return hand

func take(key: String, now: float) -> bool:
	if not key in hand or (key == "G" and not restore in broken):
		return false
	for n in live:
		if n:
			var keys := Book.specific(n).slice(0,2)
			var missing := keys.filter(func(id): return not ranks.has(id))
			if missing.size() == 1:
				misses[n] = 0 if missing[0] in hand else misses.get(n,0) + 1
	if "G" in hand:
		due = turn + (1 if key == "G" else 2)
	if key == "G":
		obtain(restore)
	else:
		ranks[key] = int(ranks.get(key, 0)) + 1
	if key == "F3":
		balance += 8
	history.append(key)
	last_pick = key
	last_change = now
	fresh.erase(forced)
	turn += 1
	hand.clear()
	refresh()
	return true
