extends "res://scripts/reboot/hunt/hunt_run.gd"
## 只共用 Hunt 的器官、操控和洞穴。直装、构筑、伤害反馈、猎物刷新与结算均限本局。
const Forge = preload("res://scripts/reboot/survival/chimera_forge.gd")
const Divinity = preload("res://scripts/reboot/survival/arcade_evolution.gd")
const ArsenalClass = preload("res://scripts/reboot/survival/adult_arsenal.gd")
const Data = Forge.Data
const Hunters = preload("res://scripts/reboot/survival/weapon_hunters.gd")
var hunters:=Hunters.new()
var forge:=Forge.new()
var trial_parts: Array=[]
var sample:=-1
var bounties:=0
var sampled_gear:=0
var last_egg:=0
var offers_taken:=0
var opening_choice:=0
var next_quarry:=Hunters.FIRST
var last_grade:={}
var began:=false
var blocked_hits:=0
var shield_damage:=0.0

func begin(_profile_camp: Camp, preset := -1, seed_hint := 0, balance := {}, _timed := true, sample_stage := 3):
	ink=preload("res://scripts/reboot/survival/arcade_stage.gd").new()
	arms=ArsenalClass.new()
	kit=forge
	# 单独的空营地只在内存中留存，不使用 Hunt 的卡牌或战绩。
	super.begin(Camp.new(""),-1,seed_hint,balance,true,sample_stage)
	survival.arcade=true
	hunt.tide.arcade=true
	survival.next_prey=INF
	evolution=Divinity.new()
	survival.links=evolution
	evolution.refresh(self)
	kit.rerolls=3
	sample=preset
	if preset>Kit.MOLT:
		trial=preset
		kit.sample_stage=sample_stage
		kit.starter=17 if sample_stage==4 else preset-Kit.MOLT
		kit.sandbox=true
		forge.samples=true
		start_first_hunt()
		_load_sample(sample_stage)
		# 实例用固定四件演示，切回单器时恢复用户原选择。
		kit.starter=preset-Kit.MOLT

func set_start(n: int):
	if began or n<1 or n>30: return
	kit.starter=n
	evolution.plan(n)

func start_first_hunt() -> bool:
	if began or not active or overlay!="intro": return false
	began=true
	_opening_route()
	forge.advance(kit.starter)
	kit.focus=kit.starter
	chain.fit(self,true)
	hunt.tide.open(enemy_mgr,cave,0.0,centipede.head)
	hunt.tide.buildup=21.0
	next_nest_at=INF
	cave.can_break_alarm_crystals=true
	survival.begin_watch(self)
	_sync_stats()
	resume()
	next_choice_at=10.0
	centipede.invuln_timer=1.0
	var buddy: int=forge.wish
	announce("%s已上身  ·  击杀%s，缴获%s"%[Book.name_of(kit.starter),Book.bug(buddy).bug,Book.name_of(buddy)],4.5)
	play_sfx("gem")
	return true

func _opening_route():
	evolution.plan(kit.starter)
	forge.wish=opening_choice if opening_choice else Data.NEXT[kit.starter]
	hunters.opening=forge.wish

func _load_sample(stage: int):
	var n:=kit.starter
	var other:=Data.Forms.partners(n)
	match stage:
		0: pass
		1: grant(n,4)
		2: grant(n,5)
		3,6:
			if stage==6: other.assign(trial_parts if trial_parts else Forge.Adult.sample(n))
			grant(n,5)
			for m in other: grant(m,6)
			forge.cores=1
			fuse(0,1)
			equip(other[1],1)
			fuse(0,1)
		4:
			for m in Data.FOUR:
				grant(m,3-forge.grade[m])
			for j in 4: equip(Data.FOUR[j],j)
			kit.focus=17
		5:
			grant(n,4)
			grant(other[0],5)
			fuse(0,1)
	kit.focus=n if stage!=4 else 17
	forge.wish=0
	floaters.clear()
	last_card=""
	arms.fx.clear()
	next_quarry=INF
	offers.clear()
	paused=true
	overlay="kit"
	announcement_timer=0.0
	for j in 6:
		var enemy:=enemy_mgr.spawn_enemy("nail_crawler",Vector2(213+32*(j%3),-88+57*(j/3)),1.0,{"carapace":6})
		enemy.hp=3400.0
		enemy.max_hp=enemy.hp

func grant(n: int,amount:=1) -> bool:
	var old:=forge.grade[n]
	if forge.advance(n,amount)<0: return false
	_updated(n,old)
	return true

func _updated(n: int,old: int):
	if old==0 and n in kit.live: chain.fit(self,true)
	else: evolution.refresh(self)
	_sync_stats()
	var lv:=forge.grade[n]
	var title:=Book.name_of(n)
	if old<5 and lv>=5: title="异化 · "+Data.MUTATION[n]
	if old<6 and lv>=6: title="霸主 · "+Data.APEX[n]
	if lv>=7: title="过载 · "+Data.APEX[n]
	if n in forge.adults:
		title="完全变态 · "+forge.label(n)
		lv=6+forge.adults[n].excess
	if n not in kit.live: title+=" 已收进背包"
	last_card=title+"  Lv.%d"%lv
	last_grade[n]=elapsed
	if n in kit.live: arms.flash("molt",arms.origin(n),0.67,{"n":forge.weapon(n)})
	add_floater(centipede.head-Vector2(0,66),last_card,Data.HUE[Data.MAIN[n]],true)
	if old==0 and n in kit.live:
		var idx:=kit.mount_index(n)
		if idx>0 and evolution.net.sockets[idx-1]:
			announce("已接通  ·  "+Data.LINK[evolution.net.sockets[idx-1]]+"    E 调整顺序",2.5)

func egg():
	var n:=forge.egg_weapon()
	last_egg=n
	forge.eggs+=1
	grant(n)
	announce("猎器虫卵  ·  "+last_card,2.4)

func take_loot(n: int):
	if n<=0 or n>30: return
	var old:=forge.weapon_grade(n)
	grant(n,2)
	bounties+=1
	loot_history.append(n)
	quarry.erase(n)
	if marked==n: marked=0
	if ping==n: ping=0
	var result: String="Lv.%d → %d"%[old,forge.weapon_grade(n)] if old else "Lv.2  已装上"
	if forge.in_bag(n): result="Lv.%d  已入包 · E 整备"%forge.weapon_grade(n)
	if n in forge.adults: result=forge.weapon_name(n)+"  "+result
	announce("缴获  ·  "+Book.name_of(n)+"   "+result,2.55)
	wait_offer=maxf(wait_offer,elapsed+1.3)
	next_quarry=maxf(next_quarry,Hunters.slot(hunt.tide.age(elapsed)+14.0))
	play_sfx("chest")

func _advance_nests():
	# 满经验时由时钟兑现选牌，不要求玩家再碰一颗经验石。
	if not forge.samples and xp>=xp_next and elapsed>=next_choice_at: gain_xp(0.0)
	if not forge.samples: hunters.advance(self,hunt.tide.age(elapsed))

func step_prey(e: Dictionary,dt: float):
	if e.get("weapon_hunter",false): hunters.step(self,e,dt)
	else: super.step_prey(e,dt)

func reload_balance(profile: Dictionary):
	super.reload_balance(profile)
	for e: Dictionary in quarry.values():
		if e.get("weapon_hunter",false) and e.hp>0: hunters.tune(self,e)

func _find_card():
	# 虫卵、悬赏及升级选项直接改写局内猎器，没有营地发现池。
	pass

func open_hunt_cache() -> String:
	_offer("暗室馈赠")
	kit.rerolls=mini(kit.rerolls+1,5)
	return "额外三选一 · 重抽 +1"

func _wear(_target: int):
	pass

func hit_player(raw_damage: float, from_pos: Vector2, source := "other"):
	var hp:=centipede.hp
	var shield:=centipede.temp_shield
	super.hit_player(raw_damage,from_pos,source)
	if centipede.temp_shield<shield:
		shield_damage+=shield-centipede.temp_shield
		blocked_hits+=1
	if centipede.hp<hp or centipede.temp_shield<shield:
		if source=="copper_spike": survival.siege.hits+=1
		evolution.charge(self,26)

func _sync_stats():
	super._sync_stats()
	if forge.samples: centipede.invuln_timer=2.0
	if not forge.ascended.is_empty():
		var names:=PackedStringArray()
		for n in forge.ascended:
			names.append(Book.name_of(n))
			last_grade[n]=elapsed
			arms.flash("molt",arms.origin(n),0.65,{"n":n})
		announce("相邻共鸣  ·  "+"、".join(names)+"  直升霸主",3.2)
		forge.ascended.clear()

func pick_level_choice(index: int) -> bool:
	if overlay!="cards" or index<0 or index>=kit.hand.size(): return false
	var key:=kit.hand[index]
	if not key.begins_with("H"):
		return super.pick_level_choice(index)
	var n:=int(key.substr(1))
	var prev:=forge.grade[n]
	if not kit.take(key,elapsed): return false
	_updated(n,prev)
	play_sfx("gem")
	resume()
	return true

func equip(n: int, slot := -1, from_bag := true) -> bool:
	var i:=slot if slot>=0 else kit.free_socket(n)
	if not forge.position_ok(n,i): return false
	var replace:=from_bag and not forge.at(i).is_empty() and forge.in_bag(n)
	var before: Array=forge.at(i)+forge.pack(n)
	if not kit.wear(n,i): return false
	for m in before:
		if m not in kit.live: arms.unequip(m)
		else: arms.relocate(m)
	chain.fit(self,overlay!="kit")
	if replace and kit.level("N14") and elapsed>=arms.expiry.get("N14",0.0):
		centipede.protect(kit.add("N14"),kit.val("N14",1))
		kit.proc("N14")
		arms.expiry.N14=elapsed+kit.val("N14",2)
	_sync_stats()
	play_sfx("chest")
	return true

func fuse(a: int,b: int) -> bool:
	if not forge.fuse(a,b): return false
	for m in forge.at(mini(a,b)): arms.relocate(m)
	chain.fit(self)
	var n:=kit.slots[mini(a,b)]
	var seq:=forge.pack(n)
	if seq.size()==3:
		arms.transform(seq)
		for m in seq:
			if forge.grade[m]==5: grant(m)
	evolution.refresh(self)
	_sync_stats()
	arms.flash("molt",arms.origin(n),0.98,{"n":n})
	announce(("完全变态  ·  " if seq.size()==3 else "器官嵌合  ·  ")+forge.label(n),3.1)
	play_sfx("levelup")
	return true

func _finish_run(did_win: bool):
	if overlay=="result": return
	# 最后一击已经打掉的武器，即使飞回途中结算也计入本局。
	for drop: Dictionary in loot:
		if drop.get("auto_collect",false): take_loot(drop.n)
	loot.clear()
	overlay="result"
	paused=true
	report={"victory":did_win,"retreat":false,"elapsed":elapsed,"kills":kills,"seals":0,"level":level,
		"cards":kit.turn,"casts":actives.casts,"cores":forge.cores,"terminals":forge.spent_cores,
		"assembled":forge.forged,"collected":forge.acquired,"bounties":bounties,"eggs":forge.eggs,
		"chains":evolution.net.strikes,"depth":evolution.net.max_depth,"heat":evolution.flares,
		"ultimates":evolution.overdrives,"apex":forge.tyrants,"arcade":true}
	report.merge(survival.summary(self),true)
	run_finished.emit(did_win,report)
