extends RefCounted
## 经典组合和猎器蜕变共用两个生效位。换装不清除本局最高阶、冷却和优先顺序。
const SLOTS := 2
var ranks := []
var highest := []
var ready := []
var track := -1
var preferred: Array[int] = []
var equipped: Array[int] = []
var power := 1.0
var peak := 0
var casts := 0
var hits := 0
var triggered := {}
var clock := 0.0
var next_check := 0.0

func _init(count := 6):
	for i in count:
		ranks.append(0)
		highest.append(0)
		ready.append(0.0)

func active_count() -> int:
	return equipped.size()

func prioritize(i: int):
	if i < 0:
		preferred.clear()
	else:
		preferred.erase(i)
		preferred.push_front(i)
		if preferred.size() > SLOTS:
			preferred.pop_back()
	track = i
	_equip()

func _equip():
	# 未合成、断开的优先组合不会占用空槽。自动补位按阶数排序，同阶保留原有选择。
	var order := preferred.duplicate()
	for i in equipped:
		if not order.has(i): order.append(i)
	for i in ranks.size():
		if not order.has(i): order.append(i)
	equipped.clear()
	for i in preferred:
		if ranks[i] > 0: equipped.append(i)
	var total := 0
	for tier in [3,2,1]:
		for i in order:
			if equipped.size() >= SLOTS: break
			if ranks[i] == tier and not i in equipped:
				equipped.append(i)
	for i in equipped:
		total += ranks[i]
	power = 1.0 + 0.15 * total



func _strike(run, e: Dictionary, amount: float, pos: Vector2, kick := 0.0):
	run.last_attack_origin = pos
	run.damage_enemy(e,amount,"breakthrough",kick,1.0,false)
	hits += 1
