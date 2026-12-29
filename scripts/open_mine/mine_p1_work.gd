extends RefCounted

const THRESHOLD := .22
const FADE := .25
const JOBS := {
	"deliver":{"name":"交付招财大晶核","duration":1.2,"priority":0},
	"deposit":{"name":"卸矿入库","duration":.9,"priority":0},
	"repair":{"name":"修复矿站","duration":1.6,"priority":1},
	"drill":{"name":"启动失落钻机","duration":1.8,"priority":1},
	"shaft":{"name":"钻穿废井","duration":1.5,"priority":1},
	"supply":{"name":"开启轨旁补给箱","duration":1.2,"priority":1},
	"molt":{"name":"破封古代遗蜕","duration":1.2,"priority":2},
	"crystal":{"name":"采集晶心","duration":1.2,"priority":2},
	"cargo":{"name":"挂载招财大晶核","duration":1.2,"priority":2},
	"acid":{"name":"剥离完整酸囊","duration":1.2,"priority":2},
	"nest_core":{"name":"剥离精英巢心","duration":1.2,"priority":2},
	"pack":{"name":"拾回遗落矿包","duration":0.0,"priority":3},
	"dock":{"name":"查看补给","duration":0.0,"priority":4},
}

var _owner: WeakRef
var run:
	get: return _owner.get_ref()
var target := {}
var last_target := {}
var held := false
var wait_release := false
var time_held := 0.0
var progress := 0.0
var last_progress := 0.0
var cancel_left := 0.0
var hit_flash := 0.0
var hint := ""
var hint_left := 0.0

func _init(owner):
	_owner = weakref(owner)

func _make(job: String, site: Dictionary, dock := false) -> Dictionary:
	var spec := _job_spec(job)
	return {"id":site.id, "site":site, "pos":site.pos, "job":job, "dock":dock,
		"name":spec.name, "duration":spec.duration, "priority":spec.priority}

func _job_spec(job: String) -> Dictionary:
	return JOBS[job]

func _choices() -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var chapter = run.chapter
	for site: Dictionary in run.cave.sites:
		if not run.site_in_reach(site): continue
		if chapter.dock_available(site):
			var job := "dock"
			if site.id == "station_outer" and chapter.encounters.cargo_carried(): job = "deliver"
			elif chapter.carried > 0: job = "deposit"
			choices.append(_make(job, site, true))
		elif site.kind == "station" and chapter.can_restore(site): choices.append(_make("repair",site))
		elif site.kind == "drill" and not chapter.encounters.drill_action(site).is_empty(): choices.append(_make("drill",site))
		elif site.kind == "molt" and not chapter.molt_choices(site.id).is_empty() and not chapter.claimed(site.id):
			choices.append(_make("molt",site))
		elif site.kind == "crystal":
			if site.id == "crystal_core" and chapter.encounters.cargo.is_empty(): choices.append(_make("cargo",site))
			elif P1Crystal.RIFT_CRYSTALS.has(site.id) and not chapter.claimed(site.id): choices.append(_make("crystal",site))
		elif site.kind == "supply" and not run.flags.has("opened_rift_supply"): choices.append(_make("supply",site))
		else:
			var action := _extra_site_action(site)
			if not action.is_empty(): choices.append(action)
	var shaft: Dictionary = chapter.shaft_site()
	if not shaft.is_empty(): choices.append(_make("shaft",shaft))
	for item: Dictionary in run.finds:
		if item.kind not in ["acid","crystal"]: continue
		var site := {"id":item.work_id, "pos":item.pos, "kind":"find"}
		if run.site_in_reach(site, 94.0):
			var action := _make("acid" if item.kind == "acid" else "nest_core", site)
			action.item = item
			choices.append(action)
	if chapter.pack_in_reach():
		choices.append(_make("pack",{"id":"lost_pack","pos":chapter.pack.pos,"kind":"pack"}))
	return choices

func _extra_site_action(_site: Dictionary) -> Dictionary:
	return {}

const P1Crystal = preload("res://scripts/open_mine/mine_v5_chapter.gd")

func candidate() -> Dictionary:
	var choices := _choices()
	if choices.is_empty(): return {}
	choices.sort_custom(_order)
	return choices[0]

func _order(a: Dictionary, b: Dictionary) -> bool:
	if a.priority != b.priority: return a.priority < b.priority
	var first: float = run.pos.distance_squared_to(a.pos)
	var second: float = run.pos.distance_squared_to(b.pos)
	return first < second if first != second else a.id < b.id

func _valid() -> bool:
	if target.is_empty(): return false
	for action: Dictionary in _choices():
		if action.id == target.id and action.job == target.job: return true
	return false

func begin() -> Dictionary:
	if held or wait_release: return {}
	held = true
	target = candidate()
	time_held = 0.0
	progress = 0.0
	cancel_left = 0.0
	if target.is_empty(): return {}
	if target.duration == 0.0: return _commit()
	return {}

func release() -> Dictionary:
	var result := {}
	if held and not wait_release and _valid() and time_held + .000001 < THRESHOLD:
		if target.dock: result = {"kind":"dock","site":target.site}
		else:
			hint = "按住 F 完成"
			hint_left = .8
	cancel(false)
	held = false
	wait_release = false
	return result

func cancel(require_release := true):
	if not target.is_empty() and time_held >= THRESHOLD - .000001:
		last_target = target
		last_progress = progress
		cancel_left = FADE
	target = {}
	progress = 0.0
	time_held = 0.0
	wait_release = require_release and held

func advance(dt: float) -> Dictionary:
	cancel_left = maxf(0.0, cancel_left - dt)
	hit_flash = maxf(0.0, hit_flash - dt)
	hint_left = maxf(0.0, hint_left - dt)
	if target.is_empty() or not held or wait_release: return {}
	if not _valid():
		cancel()
		return {}
	var previous := time_held
	time_held += dt
	var worked := dt if not target.dock else minf(dt, maxf(0.0, time_held - maxf(previous, THRESHOLD)))
	progress += worked / target.duration
	if progress >= 1.0 - .000001: return _commit()
	return {}

func struck():
	if not target.is_empty() and target.duration > 0.0:
		progress = maxf(0.0, progress - .15)
		hit_flash = .36

func _commit() -> Dictionary:
	var choice := target
	var okay := _valid()
	target = {}
	wait_release = true
	if not okay: return {}
	var result := {"kind":choice.job,"site":choice.site}
	var chapter = run.chapter
	run.committing_site = choice.site
	match choice.job:
		"deposit":
			var amount: int = chapter.carried
			chapter.bank_copper()
			run.on_mine_deposit(amount)
		"deliver":
			okay = chapter.encounters.deliver_cargo(choice.site)
			if okay: run.on_cargo_delivered()
		"repair": okay = chapter.restore_station(choice.site)
		"drill": okay = chapter.encounters.start_drill(choice.site)
		"crystal": okay = chapter.claim_crystal(choice.site)
		"cargo": okay = chapter.encounters.start_cargo(choice.site)
		"acid","nest_core": okay = run.settle_material(choice.item)
		"pack": okay = chapter.collect_pack()
		"supply": okay = run.open_supply()
		"dock","molt","shaft": pass
		_: okay = _commit_extra(choice)
	run.committing_site = {}
	if okay and choice.job not in ["dock","molt","shaft"]:
		run.emit_fx("ring", choice.pos, Vector2.ZERO, 65.0, Color("#ffdaa0"), .6)
	return result if okay else {}

func _commit_extra(_choice: Dictionary) -> bool:
	return false

func ring() -> Dictionary:
	if not target.is_empty() and time_held >= THRESHOLD - .000001:
		return {"pos":target.pos,"progress":clampf(progress,0,1),"alpha":1.0,"hit":hit_flash > 0.0,"job":target.job}
	if cancel_left > 0.0 and not last_target.is_empty():
		var fade := cancel_left / FADE
		return {"pos":last_target.pos,"progress":last_progress * fade,"alpha":fade,"hit":false,"job":last_target.job}
	return {}
