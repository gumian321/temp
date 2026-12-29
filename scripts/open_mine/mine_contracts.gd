extends RefCounted

const Land = preload("res://scripts/open_mine/mine_terrain.gd")
const GRID := 96.0
const REACH := 86.0
const LAMP_RADIUS := 184.0
const JOBS := {
	"lamp":{"title":"工具库亮灯","brief":"从井口营地牵线到塌方工具库。沿东南铜脉挖过去，接通货架旁的灯。","from":"camp","to":"locker","wire":18,"copper":4,"rank":2,"gear":["lance"]},
	"bearings":{"title":"送一箱轴承","brief":"从工具库领轴承，送到断轨矿站的绞盘。货箱结实，铁轨拐角有铁背守卫。","from":"locker","to":"station","needs":"lamp","copper":8,"rank":2,"gear":["shell"]},
	"pump":{"title":"给废井排水","brief":"从修好的断轨矿站布线到废井水泵。共 44 格，两段各限 25 格。按 T 打下中继桩。","from":"station","to":"pump","needs":"bearings","rail":true,"wire":44,"copper":8,"rank":3,"gear":["lance"]},
	"split":{"title":"一卷线点两盏灯","brief":"从裂谷前哨取 32 格电缆。按 T 安装分线盒，共用主线，分别接通钻架和晶心洞口。","from":"camp","to":"locker","wire":32,"copper":8,"rank":3,"gear":["nest"]},
	"parcel":{"title":"易碎晶芯请签收","brief":"从晶心洞领取有三层保护壳的包裹，送到深层中转站。每保住一层多得 3 铜。","from":"vault","to":"station","needs":"split","copper":6,"rank":4,"gear":["shell","lance"]},
	"rig":{"title":"镜晶窖开机","brief":"从中转站运蓄电池到镜晶窖，启动矿机并守住 20 秒。修成的货梯可以往返两地。","from":"station","to":"seam","needs":"parcel","copper":12,"rank":5,"gear":["nest","shell","lance","pool"]},
	"freight":{"title":"返程捎货","brief":"从发货点领取零担货箱，捎回矿站。在收件处交付即可结算。","from":"smelter","to":"station","copper":6,"rank":2,"gear":["nest","lance"],"repeat":true},
	"crew":{"title":"给钻班接临时电","brief":"从已通电的钻具架牵一条支线到钻班标出的岩面。接通后，灯下的矿脉可以开挖。","from":"locker","to":"face","wire":12,"copper":4,"rank":1,"gear":["lance"],"repeat":true}
}
const FIXED := [["lamp","bearings","pump"],["split","parcel","rig"]]
const FREIGHT_DEPOTS := [["smelter","locker","sump"],["seam","vault","locker"]]
const SPECIAL_NAMES := {"pump":"废井水泵","face":"钻班岩面","junction":"分线盒","loose_end":"电缆线头"}

var host: WeakRef
var r:
	get: return host.get_ref()
var active: Dictionary
var completed: Dictionary
var circuits: Dictionary
var lamps: Dictionary
var faces: Array
var lit_revision := 0

func _init(owner_run, saved: Dictionary):
	host = weakref(owner_run)
	active = saved.get("active", {}).duplicate(true)
	completed = saved.get("completed", {}).duplicate()
	circuits = saved.get("circuits", {}).duplicate(true)
	lamps = saved.get("lamps", {}).duplicate()
	faces = saved.get("faces", []).duplicate()
	for face: Vector2 in faces: r.cave.expose_workface(face)

func snapshot() -> Dictionary:
	return {"active":active.duplicate(true),"completed":completed.duplicate(),"circuits":circuits.duplicate(true),
		"lamps":lamps.duplicate(),"faces":faces.duplicate()}

func list() -> Array:
	return FIXED[r.district] + ["freight","crew"]

func spec() -> Dictionary:
	return JOBS.get(active.get("id",""),{})

func source(id: String) -> String:
	if id != "freight": return JOBS[id].from
	if active.get("id","") == id and active.has("origin"): return active.origin
	var depots := []
	for key: String in FREIGHT_DEPOTS[r.district]:
		if r.charted_sites.has(key) or lamps.has(key) or (key == "seam" and r.flags.has("freight_lift")):
			depots.append(key)
	if depots.is_empty(): return FREIGHT_DEPOTS[r.district][0]
	return depots[int(completed.get(id,0)) % depots.size()]

func point(key: String) -> Vector2:
	match key:
		"pump": return Land.PUMP
		"face": return active.face
		"junction": return active.junction
		"loose_end": return active.line[-1]
	var site: Dictionary = r.cave.site_by_id(key)
	return site.get("pos",Vector2.INF)

func place_name(key: String) -> String:
	if SPECIAL_NAMES.has(key): return ExpeditionText.text(SPECIAL_NAMES[key])
	return ExpeditionText.text(r.cave.site_by_id(key).get("title",""))

func near(at: Vector2) -> bool:
	return r.pos.distance_squared_to(at) <= REACH * REACH and r.line_clear(r.pos,at)

func at_dispatch() -> bool:
	if r.at_board(): return true
	for key: String in ["locker","station","smelter","sump","seam","vault","pump"]:
		if key == "pump" and r.district != 0: continue
		if not point(key).is_finite() or not near(point(key)): continue
		if lamps.has(key) or (key == "station" and (completed.has("bearings") or completed.has("parcel"))): return true
		if available("freight") and key == source("freight"): return true
		if completed.has("rig") or completed.has("pump"): return true
	return false

func available(id: String) -> bool:
	if not id in list(): return false
	var job: Dictionary = JOBS[id]
	if completed.has(id) and not job.get("repeat",false): return false
	if job.has("needs") and not completed.has(job.needs): return false
	if job.get("rail",false) and not r.flags.has("rail"): return false
	if id == "crew": return lamps.has("locker")
	if id == "freight": return completed.has("rig") if r.district == 1 else completed.has("bearings") and r.flags.has("rail")
	return true

func accept(id: String) -> bool:
	if not active.is_empty() or not at_dispatch() or not available(id): return false
	var origin := source(id)
	active = {"id":id,"stage":"pickup","origin":origin,"paths":[],"line":PackedVector2Array(),"served":[],"shells":3,"safe_until":0.0}
	if id == "crew":
		var site: Dictionary = r.cave.next_workface(point("locker"),completed.get("crew",0))
		active.face = site.pos
		active.allowance = site.wire
	if near(point(source(id))): _pickup()
	r.report_task("accepted",spec().title,stage_hint())
	return true

func _pickup():
	if spec().has("wire"):
		active.stage = "wire"
		active.line = PackedVector2Array([point(source(active.id))])
	else: active.stage = "cargo"

func current_targets() -> Array:
	match active.get("stage",""):
		"pickup": return [source(active.id)]
		"junction": return ["junction"]
		"wire":
			if not can_follow(): return ["loose_end"]
			if active.id == "split":
				var remaining := []
				for key in ["locker","vault"]:
					if not key in active.served: remaining.append(key)
				return remaining
			return [spec().to]
		"cargo","defend": return [spec().to]
		"reward": return [active.hand_in]
	return []

func target() -> String:
	var targets := current_targets()
	for key: String in targets:
		if near(point(key)): return key
	return "" if targets.is_empty() else targets[0]

func action_label() -> String:
	if active.is_empty() or not near(point(target())): return ""
	match active.stage:
		"pickup": return "领取线卷" if spec().has("wire") else "挂上货箱"
		"wire": return "连接端子"
		"junction": return "接上另一支线"
		"cargo": return "插入蓄电池" if active.id == "rig" else "交付货物"
		"reward": return "领取委托报酬"
	return ""

func stage_hint() -> String:
	if active.is_empty(): return ""
	var dest := place_name(target())
	match active.stage:
		"pickup": return ExpeditionText.text("到%s领取物资。") % dest
		"wire":
			var distance: float = cable_length(active.line)
			var spare := (budget() - fixed_length() - distance) / GRID
			if not can_follow(): return ExpeditionText.text("返回线头继续，或在委托簿重新放线。")
			if active.id == "pump" and not active.has("junction"):
				return ExpeditionText.text("去%s · 余 %.1f 格 · T 立中继桩") % [dest,minf(spare,25.0-distance/GRID)]
			if active.id == "split" and not active.has("junction"):
				return ExpeditionText.text("去钻架附近按 T 分线 · 余 %.1f 格") % spare
			return ExpeditionText.text("去%s接线 · 余 %.1f 格") % [dest,spare]
		"junction": return ExpeditionText.text("回分线盒按 F 领取另一支线。")
		"cargo":
			if active.id == "parcel": return ExpeditionText.text("送到%s · 保护壳 %d/3") % [dest,active.shells]
			return ExpeditionText.text("将货箱送到%s。") % dest
		"defend":
			if r.pos.distance_to(point("seam")) > 6 * GRID:
				return ExpeditionText.text("回镜晶窖继续守机 · 剩余 %d 秒") % ceili(20.0-active.timer)
			return ExpeditionText.text("守住矿机 · 剩余 %d 秒 · 耐久 %d/100") % [ceili(20.0-active.timer),ceili(active.integrity)]
		"reward": return ExpeditionText.text("在%s按 F 领取报酬。") % dest
	return ""

func budget() -> float:
	return float(active.get("allowance",spec().get("wire",0))) * GRID

static func cable_length(line: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1,line.size()): total += line[i-1].distance_to(line[i])
	return total

func fixed_length() -> float:
	var total := 0.0
	for line: PackedVector2Array in active.paths: total += cable_length(line)
	return total

func cable_paths() -> Array:
	var result := []
	for lines: Array in circuits.values(): result.append_array(lines)
	if active.get("stage","") in ["wire","junction"]:
		result.append_array(active.paths)
		if active.line.size() > 1: result.append(active.line)
	return result

func can_follow() -> bool:
	if active.get("stage","") != "wire": return false
	var line: PackedVector2Array = active.line
	return r.pos.distance_to(line[-1]) <= 105.0

func spool(at: Vector2, precise := false) -> bool:
	var line: PackedVector2Array = active.line
	var last := line[-1]
	var gap := last.distance_to(at)
	if gap < .1 or (gap < 20 and not precise): return true
	if gap > 110 or not r.line_clear(last,at): return false
	# Walking back over the loose end winds it back onto the reel.
	while line.size() > 1:
		var previous := line[-2]
		if previous.distance_to(at) > 19.0 or previous.distance_to(at) >= last.distance_to(at): break
		line.resize(line.size()-1)
		last = previous
	var used := cable_length(line)
	var limit := budget() - fixed_length()
	if active.id == "pump": limit = minf(limit,25 * GRID)
	gap = last.distance_to(at)
	if used + gap > limit + .1:
		active.line = line
		return false
	if gap > .1: line.append(at)
	active.line = line
	return true

func set_junction() -> bool:
	if active.get("stage","") != "wire" or active.id not in ["pump","split"] or active.has("junction"): return false
	if not spool(r.pos,true) or cable_length(active.line) < GRID: return false
	active.junction = r.pos
	active.paths.append(active.line)
	active.line = PackedVector2Array([r.pos])
	return true

func restart_wire() -> bool:
	if active.get("stage","") not in ["wire","junction"]: return false
	_unplug_unfinished_lamps()
	active.stage = "pickup"
	active.erase("junction")
	active.served.clear()
	active.paths.clear()
	active.line = PackedVector2Array()
	if near(point(source(active.id))): _pickup()
	return true

func _unplug_unfinished_lamps():
	for key: String in active.get("provisional_lamps",[]):
		lamps.erase(key)
		lit_revision += 1
	active.erase("provisional_lamps")

func return_job() -> bool:
	if active.is_empty() or active.stage == "reward": return false
	if active.stage == "defend": r.clear_contract_defense()
	_unplug_unfinished_lamps()
	active = {}
	return true

func interact() -> bool:
	if action_label().is_empty(): return false
	var key := target()
	var previous: String = active.stage
	match active.stage:
		"pickup": _pickup()
		"junction":
			active.line = PackedVector2Array([point("junction")])
			active.stage = "wire"
		"wire":
			if active.id in ["pump","split"] and not active.has("junction"):
				r.announce("先按 T 放置中继桩或分线盒。",2.5)
				return false
			if not spool(r.pos,true) or not spool(point(key),true):
				r.announce("线长不足或线头脱开，沿电缆折返。",2.5)
				return false
			active.paths.append(active.line)
			active.line = PackedVector2Array()
			active.served.append(key)
			if active.id == "split" and active.served.size() == 1:
				if not lamps.has(key):
					active.provisional_lamps = [key]
					lamps[key] = point(key)
					lit_revision += 1
				active.stage = "junction"
			else: _finish_work()
		"cargo":
			if active.id == "rig":
				active.stage = "defend"
				active.timer = 0.0
				active.integrity = 100.0
				active.pulse = 0.0
				active.second_wave = false
				r.begin_contract_defense()
			else: _finish_work()
		"reward": return false
	if active.stage != previous and active.stage != "reward":
		r.report_task("progress",spec().title,stage_hint())
	return true

func _finish_work():
	active.stage = "reward"
	active.hand_in = active.served.back() if not active.served.is_empty() else spec().to
	var id: String = active.id
	if spec().has("wire"):
		# A rotating drill crew rolls up its previous temporary lead.
		circuits[id] = active.paths.duplicate(true)
		for key: String in active.served:
			lamps[key] = point(key)
		active.erase("provisional_lamps")
		lit_revision += 1
	if id == "pump": r.cave.drain_pump()
	if id in ["crew","pump"]:
		var face: Vector2 = Land.PUMP_FACE if id == "pump" else active.face
		if not faces.has(face):
			faces.append(face)
			r.cave.expose_workface(face)
	if id == "rig": r.flags.freight_lift = true
	r.report_task("progress",spec().title,stage_hint())

func earned_copper() -> int:
	return int(spec().copper) + (3 * int(active.shells) if active.id == "parcel" else 0)

func claim(gear: String) -> bool:
	if active.get("stage","") != "reward" or not near(point(target())) or not gear in spec().gear: return false
	var pay := earned_copper()
	if not r._award_organ(gear,spec().rank,spec().title,"ore",pay): return false
	r.report_task("complete",spec().title,ExpeditionText.text("%s %d 阶 · +%d 铜 · +%d XP") % [r.gear_name(gear),spec().rank,pay,24])
	r.currency += pay
	r.xp += 24.0
	completed[active.id] = int(completed.get(active.id,0))+1
	active = {}
	return true

func cargo_position() -> Vector2:
	var body = r.body
	var tail: Vector2 = body.parts.back().position if body.parts.size() > 1 else body.head
	var previous: Vector2 = body.parts[-2].position if body.parts.size() > 1 else tail + body.facing
	var direction := previous.direction_to(tail)
	if direction.is_zero_approx(): direction = -body.facing
	return r.clip_to_cave(tail,tail + direction * 44.0,9.0)

func cargo_hit() -> bool:
	if active.get("stage","") != "cargo" or active.id != "parcel" or active.shells <= 0 or r.elapsed < active.safe_until: return false
	active.shells -= 1
	active.safe_until = r.elapsed + 2.0
	r.emit_fx("impact",cargo_position(),Vector2.ZERO,24,Color("#82ded4"),.32)
	r.announce("晶芯保护壳 %d/3",2.0,[active.shells])
	return true

func in_transit() -> bool:
	return active.get("stage","") in ["wire","cargo"]

func tick(dt: float):
	match active.get("stage",""):
		"wire": spool(r.pos)
		"cargo":
			if active.id == "parcel" and active.shells > 0 and r.elapsed >= active.safe_until:
				var box := cargo_position()
				for enemy in r.enemies:
					if enemy.hp > 0 and enemy.get("emerging",0.0) <= 0 and Vector2(enemy.pos).distance_to(box) < enemy.radius + 15 and r.line_clear(enemy.pos,box):
						cargo_hit()
						break
		"defend":
			var rig := point("seam")
			if r.pos.distance_to(rig) > 6 * GRID: return
			active.timer += dt
			if active.timer >= 10 and not active.second_wave:
				active.second_wave = true
				r.contract_defense_wave()
			active.pulse -= dt
			if active.pulse <= 0:
				active.pulse = 1.0
				for enemy in r.enemies:
					if enemy.hp > 0 and enemy.get("rig_raider",false) and Vector2(enemy.pos).distance_to(rig) < 78 and r.line_clear(enemy.pos,rig):
						active.integrity = maxf(0,active.integrity - (12 if enemy.kind == "guard" else 7))
				if active.integrity <= 0:
					r.clear_contract_defense()
					active.stage = "cargo"
					r.announce("矿机停转 · 蓄电池可重新插入",3.0)
					return
			if active.timer >= 20:
				r.clear_contract_defense()
				_finish_work()
				r.announce("货梯已通电 · 可领取委托报酬",3.0)
