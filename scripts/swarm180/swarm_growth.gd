extends RefCounted
## 同种体节共享阶数。长满时仍能补齐蜕变，不再往背包塞未装配的体节。
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const LENGTH := 8
const GEAR := {
	"pincer_cleave": ["双颚", "断月巨颚", "ffbd7b", "扫开近身的虫群", "双向开合，前后夹击", "巨颚合围，横扫整圈"],
	"spine_lance": ["骨矛", "血棘穿廊", "ffe8b7", "长矛连穿一排敌虫", "双矛齐射，穿透更深", "四矛扇射，贯穿虫阵"],
	"arc_chain": ["电须", "雷霆织网", "79e9ff", "闪电连跳 3 只虫", "连跳 5 只，射程增加", "连跳 8 只，末端落雷"],
	"fireball": ["焰囊", "熔日爆弹", "ff855b", "火球命中后炸开", "爆炸更大，射速更快", "火球炸开后再次分裂"],
	"acid_trail": ["毒腺", "碧蚀长河", "b8ed8b", "沿途流下腐蚀毒液", "毒池变宽，减速追兵", "剧毒翻涌，连成毒河"],
	"arc_orb": ["雷环", "风暴星环", "bfadff", "两颗雷珠环绕体节", "增加一颗，转速加快", "四珠环绕，脉冲清场"],
}
const EXTRA := {
	"magnet_feelers": ["采晶须", "80edee", "吸晶范围扩大 45%", "移动速度提高 5%"],
	"molt_heart": ["蜕壳心", "ffa397", "立刻恢复 32 生命", "最大生命增加 12"],
	"hyper_nerve": ["灵敏神经", "b7b1ff", "全身攻速提高 18%", "消化波传导更快"],
	"keen_eye": ["猎食本能", "ffe698", "全身伤害提高 23%", "吞噬时额外回血"],
}
var ranks := {}
var choices: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var evolutions := 0
var power := 1.0
var haste := 1.0
var healing := 0.0

func _init(seed_value: int):
	ranks.pincer_cleave = 1
	rng.seed = seed_value ^ 215983

func card(id: String, grows: bool) -> Dictionary:
	var rank := int(ranks.get(id, 0)) + 1
	if EXTRA.has(id):
		var info: Array = EXTRA[id]
		return {"id":id, "rank":rank, "name":info[0], "color":Color(info[1]), "effect":info[2],
			"note":info[3], "tag":"强化", "icon":id, "grow":false, "evo":false}
	var spec: Array = GEAR[id]
	var evo := rank == 3
	var name: String = spec[1] if evo else spec[0]
	var note := "再选 %d 次蜕变" % (3 - rank) if not evo else "全部%s同步蜕变" % spec[0]
	return {"id":id, "rank":rank, "name":name, "color":Color(spec[2]), "effect":spec[2+rank],
		"note":note, "tag":("蜕变" if evo else ("新体节" if rank==1 else "共鸣")),
		"icon":(Catalog.weapon_info(id).evolve_id if evo else id), "grow":grows, "evo":evo}

func draft(cent):
	choices.clear()
	var grows: bool = cent.segments.size() < LENGTH
	var fresh := []
	var owned := []
	var extras := []
	for id in GEAR:
		if not ranks.has(id):
			if grows:
				fresh.append(id)
		elif ranks[id] < 3:
			owned.append(id)
	if not grows:
		for id in EXTRA:
			if id == "magnet_feelers" and ranks.get(id, 0)>=2: continue
			if id != "molt_heart" or cent.hp<cent.max_hp*0.86 or owned.is_empty():
				extras.append(id)
	# The opening draft is three completely different ways of dealing with a crowd.
	# Later drafts always leave a route both to specialize and to branch out.
	var picks := []
	if cent.segments.size() == 1:
		picks = ["spine_lance", "arc_chain", "arc_orb" if rng.randi()%2 == 0 else "acid_trail"]
	else:
		if not owned.is_empty():
			var close := owned.filter(func(k): return ranks[k] == 2)
			var group: Array = close if not close.is_empty() else owned
			var id = group[rng.randi()%group.size()]
			picks.append(id)
			owned.erase(id)
		if not fresh.is_empty():
			picks.append(fresh.pop_at(rng.randi()%fresh.size()))
		if not grows and cent.hp <= cent.max_hp * 0.62:
			picks.append("molt_heart")
			extras.erase("molt_heart")
		var pool := fresh + owned + extras
		while picks.size() < 3 and not pool.is_empty():
			picks.append(pool.pop_at(rng.randi()%pool.size()))
	for key in picks:
		choices.insert(rng.randi_range(0, choices.size()), card(key, grows))

func apply(cent, chosen: Dictionary):
	var id: String = chosen.id
	ranks[id] = chosen.rank
	match id:
		"magnet_feelers":
			cent.stats.magnet *= 1.45
			cent.stats.speed *= 1.05
		"hyper_nerve":
			haste += 0.18
		"keen_eye":
			power += 0.23
			healing += 0.4
		"molt_heart":
			cent.max_hp += 12
			cent.heal(32)
		_:
			if chosen.grow:
				# Do not merge duplicates. Each one has its own muzzle and follows its predecessor.
				var seg: Dictionary = cent._new_segment(id)
				seg.cooldown = 0.06
				cent.segments.append(seg)
				cent.refresh_segment_poses()
			if chosen.evo:
				evolutions += 1
			for seg in cent.segments:
				if seg.id == id:
					seg.level = chosen.rank
					seg.pulse = 1.0
					if chosen.evo:
						seg.evolved = chosen.icon
	choices.clear()
