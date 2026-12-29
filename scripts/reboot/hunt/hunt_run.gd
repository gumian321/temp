extends "res://scripts/reboot/reboot_run.gd"
## 共用四柱关卡、洞穴运动、生态、暗室和钳姬。猎器模式只替换武装、卡池与局外进度。
const Kit = preload("res://scripts/reboot/hunt/hunt_kit.gd")
const Camp = preload("res://scripts/reboot/hunt/hunt_camp.gd")
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const Arsenal = preload("res://scripts/reboot/hunt/hunt_arsenal.gd")
const Prey = preload("res://scripts/reboot/hunt/hunt_prey.gd")
const Fall = preload("res://scripts/reboot/hunt/hunt_fall.gd")
const Chain = preload("res://scripts/reboot/hunt/hunt_chain.gd")
const Tuning = preload("res://scripts/reboot/hunt/hunt_balance.gd")
var chain := Chain.new()
const KILL_OFFERS := 22
const HAND_GAP := 9.0
const FIRST_BREATH := 3.0
const NEST_INTERVAL := 1.6
var next_nest_at := INF
const Stage = preload("res://scripts/reboot/hunt/hunt_stage.gd")
var ink := Stage.new()
var arms := Arsenal.new()
var kit := Kit.new()
var evolution
var camp: Camp
var quarry := {}
var marked := 0
var ping := 0
var ping_until := 0.0
# 声呐的近景回波只负责画面。小地图、探洞奖励和指路时长继续用原来的探测范围。
const SONAR_LIFE := 1.46
const SONAR_REACH := 815.0
var sonar_from := Vector2.ZERO
var sonar_time := -10.0
var snares: Array[Dictionary] = []
var loot: Array[Dictionary] = []
var harvest := {}
var loot_history: Array[int] = []
const SHOW_DROP := 1.08
const DRAW_IN := 0.56
var offers: Array[Dictionary] = []
var overlay := ""
var reason := ""
var incoming := 0
var trial := -1
var no_wear_until := 0.0
var next_ordinary := 5
var copper_count := 0
var just_wore := -1
var equipped_at := -9.0
var wait_offer := 0.0
var last_card := ""
var report := {}
var bank := {}
var last_gain := ""
var tally := 0
var aim := Vector2.INF
var first_movement := false

class Hunter extends Centipede:
	var shields: Array[Dictionary] = []
	var duel := {}
	var guard_input := Vector2.ZERO
	var timed := false
	var struck := 0

	func move_head(desired: Vector2):
		if not duel.is_empty() and not is_dashing() and not was_dashing and not is_coiling():
			desired = Prey.front_contact(duel,head,desired,guard_input)
		super.move_head(desired)

	func overheat_segment(idx: int, duration: float = 2.5):
		super.overheat_segment(idx,duration)
		# 扫尾、刀光和挡弹的遍历结束后再处理断节，避免遍历中截短碰撞数组。
		if duration>=0.9 and idx>=0 and idx<segments.size() and segments[idx].organ:
			struck = segments[idx].organ

	func grow_hunt(terrain_ref,r):
		setup(Vector2.ZERO,"spine_lance",{},terrain_ref)
		segments.clear()
		motion.reset()
		_init_history()
		r.chain.fit(r)
		settle_at_entrance()
		stats.crit = 0.0

	func protect(amount: float, duration: float, cap := 1.0):
		var old := temp_shield
		super.add_temp_shield(amount, cap)
		if temp_shield>old:
			shields.append({"hp":temp_shield-old,"time":duration})
			shields.sort_custom(func(a,b): return a.time<b.time)

	func add_temp_shield(amount: float,limit_ratio: float = 0.34):
		protect(amount,8.0,limit_ratio)

	func absorb_shield(amount: float) -> float:
		if timed:
			return amount
		var rest := super.absorb_shield(amount)
		var used := amount - rest
		for shield in shields:
			var spend := minf(shield.hp,used)
			used -= spend
			shield.hp -= spend
			if used < 0.001: break
		return rest

	func step(dt: float, intent: Vector2, cave_ref, speed_scale: float = 1.0) -> Dictionary:
		for i in range(shields.size()-1,-1,-1):
			shields[i].time -= dt
			if shields[i].time<=0 or shields[i].hp<0.001:
				super.absorb_shield(shields[i].hp)
				shields.remove_at(i)
		timed = true
		if not duel.is_empty(): guard_input = intent.normalized()
		var moved := super.step(dt,intent,cave_ref,speed_scale)
		guard_input = Vector2.ZERO
		timed = false
		return moved

class HunterActives extends Actives:
	func recover(state):
		var gap := 2.5
		if state.survival != null:
			gap += 3.0*smoothstep(180.0,970.0,state.hunt.tide.age(state.elapsed))
		if state.elapsed < recovered_at+gap: return
		recovered_at = state.elapsed
		var hero = state.centipede
		var gear = state.kit
		var values: Dictionary = state.hunt.tide.values.global
		var shield := 8.0 * float(values.shield)*0.01
		if gear.level("R07") and hero.hp < hero.max_hp*0.50:
			shield += gear.add("R07")
			gear.proc("R07")
		else:
			hero.heal(5.0*float(values.sustain)*0.01 + gear.add("N06"))
			gear.proc("N06")
		hero.protect(shield,8.0)
		state.arms.flash("ward",hero.head,0.38)

# 原战役的生命预算服务于十八节火力。这里以天然金牙的一口为单位，保留难度与各敌种比例。
static func tune_profile(original: Dictionary) -> Dictionary:
	var profile := original.duplicate(true)
	var values: Dictionary = profile.values
	if not values.has("gear"): values.gear=Tuning.spec.gear.duplicate(true)
	for id in ["qinglong","zhuque","baihu","xuanwu","boss_ironjaw","seal"]:
		var scale := 0.091 if id=="boss_ironjaw" else (0.62 if id=="seal" else 0.121)
		values.foes[id].hp = maxf(1.0,roundf(values.foes[id].hp*scale))
	return profile

func reload_balance(profile: Dictionary):
	var fractions := {}
	for i in arms.ready:
		fractions[i]=arms.left(i)/maxf(0.1,arms.cooldown(i))
	for row in chain.loose:
		if row.part.organ: row.manual/=maxf(0.1,arms.cooldown(row.part.organ))
	hunt.tide.reload(tune_profile(profile),self)
	for i in fractions: arms.ready[i]=elapsed+fractions[i]*arms.cooldown(i)
	for row in chain.loose:
		if row.part.organ: row.manual*=arms.cooldown(row.part.organ)
	for e in quarry.values():
		e.damage = 10.0*float(hunt.tide.values.global.harm)/80.0

func begin(profile_camp: Camp, preset := -1, seed_hint := 0, balance := {}, timed := false, sample_stage := 3):
	camp = profile_camp
	trial = preset
	var seed_id := seed_hint if seed_hint else int(Time.get_ticks_usec() & 0x7fffffff)
	kit.setup(camp,seed_id,preset,sample_stage)
	if balance.is_empty():
		balance = Tuning.profile()
	var use_survival:=timed or trial>Kit.MOLT
	# 生存试装在器官、身体和武器绑定后开潮，避免先在旧角色上初始化首猎。
	super.start(null,seed_id,tune_profile(balance),not kit.sandbox or use_survival,use_survival)
	cave.can_break_alarm_crystals = hunt.tide.started()
	hunt.wave_start = 0.0
	hunt.wave_speed = 333.0
	sonar_time = -10.0
	centipede = Hunter.new()
	centipede.grow_hunt(cave,self)
	weapons = arms
	arms.bind(self)
	actives = HunterActives.new()
	gems.clear()
	xp_next = 58.0
	announcement_timer = 0.0
	evolution = survival.links if survival!=null else null
	if kit.sandbox and use_survival:
		hunt.tide.open(enemy_mgr,cave,0.0,centipede.head)
		survival.begin_watch(self)
		cave.can_break_alarm_crystals=true
	elif evolution!=null: evolution.refresh(self)
	_sync_stats()
	if kit.sandbox:
		if trial>Kit.MOLT:
			# 练习区保留正常虫潮。正面放一只铜甲虫，避免夺器掉落擅自改变正在对照的配方。
			var target:=enemy_mgr.spawn_enemy("nail_crawler",Vector2(229,-31),1.0,{"carapace":8})
			target.hp=1700
			target.max_hp=target.hp
		else:
			Prey.spawn(self)
		overlay = "kit"
		paused = true
		if trial>Kit.MOLT:
			var i:=Kit.Forms.group_of(kit.starter)
			var skill: String="完全变态  ·  使用同组任意武器的右键触发暴走"
			if sample_stage<2: skill=Kit.Forms.pair(i,evolution.masks[i])
			if sample_stage==2: skill=Kit.Forms.NAMES[i]+"  ·  "+Kit.Forms.ACTIONS[i]
			announce(skill,4.2)
		elif trial>Kit.SOLO:
			announce(Book.bug(kit.starter).get("play",Book.STYLE[kit.starter]),4.2)
		else:
			announce(["移动留下蓝蜡，右键让两端对燃，在中间引爆","选中牵丝双梭，向虫群放线后横移扫敌","向洞壁瞄准，沿光路预判反射落点"][preset%3],4.2)
	else:
		overlay = "intro"
		paused = true

func start_first_hunt() -> bool:
	if overlay!="intro" or not active: return false
	if evolution!=null and evolution.opening!=kit.starter: evolution.plan(kit.starter)
	Prey.spawn(self)
	centipede.duel = quarry[kit.starter]
	resume()
	play_sfx("gem")
	return true

func _trigger_story(beat_id: String, _blocking: bool = false):
	if beat_id == "boss_ironjaw_intro":
		dialogue_requested.emit(beat_id,false)

func _sync_stats():
	centipede.stats.magnet = 143.0 + kit.add("N05")*Arsenal.U
	centipede.stats.crit = 0.0
	centipede.dash_cooldown = 2.35 + kit.add("R03",1)
	centipede.stats.can_break_hard_gate = level>=6
	cave.can_break_vault_gates = level>=6
	if not kit.level("R04"):
		arms.beats.clear()
	if not kit.level("R08"):
		arms.expiry.R08 = 0.0

func _offer(title: String):
	if trial>Kit.MOLT: return
	offers.append({"kind":"cards","title":title})

func _awaiting_first_upgrade() -> bool:
	return level == 1 and not kit.sandbox

func _next():
	if not overlay.is_empty() or not active or offers.is_empty():
		return
	# 正式局的第一手留给升级。提前发现的额外奖励保留，穿戴确认仍可立即处理。
	if _awaiting_first_upgrade() and offers.front().kind=="cards":
		return
	var item: Dictionary = offers.pop_front()
	overlay = item.kind
	paused = true
	if overlay=="cards":
		reason = item.title
		kit.deal()
		if survival != null:
			survival.links.guide_hand(self)
		play_sfx("levelup")
	elif overlay=="drop":
		incoming = item.n
		play_sfx("chest")

func repeat_hand():
	if overlay=="cards" and kit.rerolls>0:
		kit.deal(true)
		if evolution!=null: evolution.guide_hand(self)
		play_sfx("gem")

func pick_level_choice(index: int) -> bool:
	if overlay!="cards" or index<0 or index>=kit.hand.size():
		return false
	var key := kit.hand[index]
	var restored := kit.restore
	if not kit.take(key,elapsed): return false
	if key == "G":
		if restored==chain.root: chain.join(self,false)
		if restored in kit.live: chain.fit(self)
		no_wear_until = elapsed+3.2
		arms.flash("molt",arms.origin(restored),0.73,{"n":restored})
	elif key=="N10":
		arms.expiry.N10 = elapsed + kit.val("N10")
	elif key=="F2":
		var before := centipede.hp
		centipede.heal(12)
		centipede.protect(12.0-(centipede.hp-before),8)
	if key.begins_with("B") or Book.card(key).organ:
		var n := int(Book.card(key).organ)
		arms.flash("molt",arms.origin(n),0.72,{"n":n})
	last_card = ("重生 · "+Book.name_of(restored)) if key=="G" else Book.card(key).name
	announce("获得  "+last_card+("  ×%d" % kit.level(key) if kit.level(key)>1 else ""),1.8)
	_sync_stats()
	if evolution!=null: evolution.refresh(self)
	resume()
	play_sfx("gem")
	return true

func resume():
	if not active: return
	if overlay in ["intro","cards","drop"]:
		centipede.invuln_timer = maxf(centipede.invuln_timer,0.52)
		wait_offer = elapsed+1.45
		if overlay=="intro":
			next_choice_at = elapsed+HAND_GAP
		elif overlay=="cards":
			# 经验升级自己计时。猎获、破柱与暗室奖励只给一小段试招时间，
			# 避免连续奖励重置蜕壳倒计时，导致满经验后迟迟不能选牌。
			next_choice_at = maxf(next_choice_at, elapsed+3.0)
	overlay = ""
	paused = false
	if not offers.is_empty() and offers.front().kind=="drop":
		_next()

func equip(n: int, slot := -1, from_bag := true) -> bool:
	var i := slot if slot>=0 else kit.free_socket(n)
	if i<0 or i>kit.slots.size(): return false
	var old := kit.slots[i] if i<kit.connected() else 0
	var moving := n>0 and n in kit.live
	var was := centipede.segment_count()
	if not kit.wear(n,slot): return false
	if not moving:
		arms.unequip(old)
	else:
		# 挪位置不重置冷却、耐久或储能，也不让挥到一半的链锤横穿整个身体。
		arms.relocate(n)
		if old: arms.relocate(old)
	chain.fit(self,overlay!="kit")
	if old and n and from_bag and not moving and kit.level("N14") and elapsed>=arms.expiry.get("N14",0.0):
		centipede.protect(kit.add("N14"),kit.val("N14",1))
		kit.proc("N14")
		arms.expiry.N14 = elapsed+kit.val("N14",2)
	if n:
		if marked==n: marked=0
		if overlay!="kit": arms.flash("molt",arms.origin(n),0.83,{"n":n})
		just_wore = n
		equipped_at = elapsed
	if from_bag and not kit.sandbox:
		_show_gear_change(n if n else old,was,old if n else 0)
	_sync_stats()
	play_sfx("chest")
	return true

# 每次确认后按实际装备重新生成提示，避免沿用拾取时的「收入背包」。
func _show_gear_change(n: int, was: int, old := 0):
	harvest = {"n":n,"phase":"wear" if n in kit.live else "store","born":elapsed,"was":was,
		"now":centipede.segment_count(),"old":old,"kills":int(arms.metrics.get(n,{}).get("kills",0))}

func settle_drop(use: bool):
	if overlay!="drop": return
	var was := centipede.segment_count()
	if use: equip(incoming,-1,false)
	_show_gear_change(incoming,was)
	_finish_first_hunt(incoming)
	incoming = 0
	resume()

func purchase(n: int, donor := 0) -> bool:
	if not kit.buy(n,donor):
		return false
	if n==chain.root: chain.join(self,false)
	if evolution!=null: evolution.refresh(self)
	no_wear_until = elapsed+3.2
	arms.flash("molt",arms.origin(n),0.73,{"n":n})
	_sync_stats()
	play_sfx("chest")
	return true

func take_loot(n: int):
	var first_weapon := kit.durability.is_empty() and not kit.sandbox
	var first := not kit.durability.has(n)
	var auto_fit := kit.can_fit(n)
	var selected := kit.focus if kit.count() else -1
	var was := centipede.segment_count()
	var gain := kit.obtain(n)
	if n==chain.root: chain.join(self,false)
	if marked==n: marked=0
	centipede.heal(6.0)
	if gain:
		add_floater(centipede.head+Vector2(0,-44),"+%d 铜" % gain,Color("#ffce72"))
	if auto_fit and equip(n,-1,false):
		# 自动捡到第二件以后，不抢走玩家已经选好的右键招式。
		if selected>=0: kit.focus=selected
		no_wear_until = maxf(no_wear_until,elapsed+3.2)
	elif n not in kit.live:
		if kit.free_socket(n)>=0: offers.push_front({"kind":"drop","n":n})
		elif kit.in_bag(n): announce("可用的节已挂满，接回断节后按 E 装上"+Book.name_of(n),2.5)
	elif not first:
		announce(Book.name_of(n)+" · 耐久补满",1.6)
	loot_history.append(n)
	_show_gear_change(n,was)
	if n in kit.live:
		_finish_first_hunt(n)
	if first:
		centipede.invuln_timer = maxf(centipede.invuln_timer,1.25)
		# 首件只解锁专属牌，升到 2 级再抽，不额外排一手猎获奖励。
		if not first_weapon:
			_offer("猎获 · "+Book.name_of(n))
			wait_offer = maxf(wait_offer,elapsed+2.45)
	play_sfx("gem")

func hunting_starter() -> bool:
	return not hunt.tide.started()

func _finish_first_hunt(n: int):
	# 只在自动装上，或「独牙」玩家确认穿戴/收包后开潮。掉落和飞行期间仍是单挑。
	if not hunting_starter() or n != kit.starter or n not in quarry or quarry[n].hp > 0:
		return
	# 首件落位后留时间试招。用战斗时间计时，暂停期间不积攒刷怪。
	hunt.tide.open(enemy_mgr, cave, elapsed, centipede.head, 0)
	hunt.tide.buildup = 40.0
	hunt.tide.quiet_until = elapsed+FIRST_BREATH
	next_nest_at = elapsed + 16.0 if survival != null else hunt.tide.quiet_until
	cave.can_break_alarm_crystals = true
	if survival != null:
		survival.begin_watch(self)

func _advance_nests():
	if elapsed<next_nest_at: return
	Prey.spawn(self)
	var gap := NEST_INTERVAL if survival == null else (36.0 if quarry.size()<9 else 53.0)
	next_nest_at = elapsed+gap if quarry.size()<Book.info.bugs.size() else INF

func _catching_loot() -> bool:
	# 仅在器官正飞向玩家时让选卡稍候，远处未拾取的掉落不阻塞升级和破柱奖励。
	for drop in loot:
		if drop.starter or drop.get("auto_collect",false) or drop.pulled or (elapsed-drop.born<SHOW_DROP and centipede.head.distance_to(drop.p)<325):
			return true
	return false

func _step_loot():
	for i in range(loot.size()-1,-1,-1):
		var drop := loot[i]
		var age: float = elapsed-drop.born
		if not drop.pulled:
			var u := clampf(age/0.51,0.0,1.0)
			drop.p = Vector2(drop.source).lerp(drop.rest,1.0-(1.0-u)**2) - Vector2(0,48*sin(PI*u)+18.0*u+4.0*sin(age*5.4))
			if age<SHOW_DROP: continue
			var nearest := centipede.head
			for part in centipede.segment_positions:
				if part.distance_squared_to(drop.rest)<nearest.distance_squared_to(drop.rest): nearest=part
			if not drop.starter and not drop.get("auto_collect",false) and (nearest.distance_to(drop.rest)>centipede.stats.magnet+78.0 or not arms.clear_line(nearest,drop.rest)): continue
			drop.pulled=true
			drop.start=elapsed
			drop.from=drop.p
			harvest={"n":drop.n,"phase":"pull","born":elapsed}
			play_sfx("pin")
		var fraction := clampf((elapsed-drop.start)/DRAW_IN,0,1)
		drop.progress=fraction
		var target := chain.landing(self,drop.n)
		var point := Vector2(drop.from).lerp(target,smoothstep(0,1,fraction))
		drop.p = point-Vector2(0,sin(fraction*PI)*(56.0+minf(58.0,target.distance_to(drop.from)*0.15)))
		drop.path.append(drop.p)
		if drop.path.size()>12: drop.path.pop_front()
		if fraction>=1.0:
			loot.remove_at(i)
			take_loot(drop.n)

func _on_enemy_died(e: Dictionary):
	if e.has("prey"):
		var n: int = e.prey
		if e.starter: centipede.duel={}
		kills += 1
		feedback.killed(elapsed)
		centipede.add_coil_charge(12.0)
		var kick := centipede.head.direction_to(e.pos)
		if kick.is_zero_approx(): kick = centipede.facing
		var rest := arms.clip(e.pos,e.pos+kick.rotated(-0.48)*91.0,12)
		loot.append({"n":n,"p":e.pos,"a":e.angle,"source":e.pos,"rest":rest,"born":elapsed,
			"fall":Fall.new(e,kick,rest,elapsed,cave),
			"starter":e.starter,"auto_collect":e.get("weapon_hunter",false),"pulled":false,"path":[],"progress":0.0})
		harvest={"n":n,"phase":"drop","born":elapsed}
		if e.starter or centipede.head.distance_to(e.pos)<245:
			centipede.invuln_timer=maxf(centipede.invuln_timer,SHOW_DROP+DRAW_IN+0.2)
		if not marked: marked=n
		arms.flash("shed",e.pos,0.58,{"n":n,"a":e.angle})
		trigger_hitstop(0.055)
		shake(0.43)
		play_sfx("kill")
		return
	super._on_enemy_died(e)
	if kills>=next_ordinary and active:
		next_ordinary += KILL_OFFERS
		_find_card()

func _find_card():
	if trial>Kit.MOLT: return
	var key := kit.discover()
	if not key.is_empty():
		last_gain = Book.card(key).name
		add_floater(centipede.head+Vector2(0,-88), "发现「"+last_gain+"」",Color("#90e8b9"),true)
		play_sfx("gem")

func _survey_chamber():
	var before := survey.size()
	super._survey_chamber()
	if survey.size()>before:
		_find_card()

func gain_xp(amount: float):
	if trial>Kit.MOLT: return
	xp += amount*float(hunt.tide.values.global.gain)*0.01
	if survival != null: xp = minf(xp, xp_next * 2.0)
	# 只有首次升级可以排到额外选牌前面，避免两边互相等待。
	if not offers.is_empty() and (not _awaiting_first_upgrade() or offers.front().kind=="drop"):
		return
	if xp>=xp_next and elapsed>=next_choice_at and not _catching_loot() and not paused:
		xp -= xp_next
		next_choice_at = elapsed + (survival.choice_gap(level) if survival != null else HAND_GAP)
		level += 1
		xp_next = survival.next_xp(level) if survival != null else minf(340.0,62.0+14.0*level)
		offers.push_front({"kind":"cards","title":"蜕壳 · 等级 %d" % level})
		_sync_stats()

func open_hunt_cache() -> String:
	_find_card()
	_offer("暗室馈赠")
	kit.rerolls = mini(kit.rerolls+1,5)
	return "发现新卡，额外三选一"

func _open_specimen_chest(_show_modal := true):
	if hunt.broken>kit.columns:
		kit.shatter()
		centipede.heal(18)
		centipede.protect(8,9)
		_offer("碎柱  %d / 4    ·    +30 铜    +1 重抽" % kit.columns)
	else:
		kit.balance += 12
		_find_card()
		_offer("标本箱  ·  +12 铜")
	play_sfx("chest")

func contact(e: Dictionary, damage: float):
	# 金牙与合钳需要贴脸。普通接触按猎场接触伤害计，带预警的冲锋仍吃全伤。
	if elapsed < e.get("stagger",-1.0) or e.state=="stun": return
	var force := 1.0 if e.state in ["charge","dash","pounce","leap"] else 0.45
	if survival != null and force<1.0 and not e.has("prey"):
		force = lerpf(force,1.0,smoothstep(180.0,1320.0,hunt.tide.age(elapsed)))
	hit_player(damage*force,e.pos,e.kind)

func hit_player(raw_damage: float, from_pos: Vector2, source := "other"):
	if hunt.tide.values.global.harm<=0.0: return
	if centipede.is_coiling() or centipede.is_dashing(): return
	if raw_damage<=0.0 or centipede.invuln_timer>0.0 or centipede.hp<=0.0:
		return
	if evolution!=null and evolution.parry(self,from_pos): return
	var before := centipede.hp
	var dir := centipede.head.direction_to(from_pos)
	var amount := raw_damage
	if kit.level("N03") and absf(dir.dot(centipede.facing))<=0.70711:
		var blocked := maxf(0.0,raw_damage-centipede.temp_shield)*minf(0.9,kit.add("N03")*0.01)
		amount -= blocked
		if blocked>0:
			kit.proc("N03")
			arms.flash("ward",centipede.head+dir*32.0,0.38)
	super.hit_player(amount,from_pos,source)
	centipede.invuln_timer = maxf(centipede.invuln_timer,float(hunt.tide.values.global.safe)*(0.58/0.45))
	if centipede.hp>=before: return
	arms.expiry.N10 = elapsed+kit.val("N10")
	if elapsed<no_wear_until or kit.count()==0:
		return
	var target := 0
	var closest := INF
	for n in kit.live:
		if n and from_pos.distance_squared_to(arms.origin(n))<closest:
			target = n
			closest = from_pos.distance_squared_to(arms.origin(n))
	_wear(target)

func _wear(target: int):
	if not target or target not in kit.live or elapsed<no_wear_until or not chain.loose.is_empty(): return
	chain.saved_focus = kit.focus
	var status := kit.dent(target)
	no_wear_until = elapsed+4.2
	if status=="损毁":
		chain.split(self,target)
	elif status=="借蜕":
		announce("借蜕 · "+Book.name_of(target)+"重生",2.0)
	else:
		add_floater(arms.origin(target)-Vector2(0,48),"耐久 %d / 3" % kit.durability[target],Color("#ffa574"))
	_sync_stats()

func guard_bullet(b: Dictionary,p: Vector2,q: Vector2) -> bool:
	return arms.intercept(b,p,q)

func step_prey(e: Dictionary, dt: float):
	Prey.step(e,dt,self)

func step(dt: float, intent: Vector2):
	if paused or not active: return
	var old := elapsed
	if not intent.is_zero_approx(): first_movement = true
	_sync_stats()
	super.step(dt,intent if arms.rush.is_empty() else Vector2.ZERO)
	if not active or paused: return
	# 落脚跟随这一帧最终的位移，包括不经过追击逻辑的拉拽和击退。
	for e: Dictionary in quarry.values():
		if e.hp>0 and e.state not in ["waiting","nest"]:
			e.footing.update(e,elapsed,elapsed-old)
	if centipede.struck:
		if not centipede.is_dashing() and not centipede.is_coiling(): _wear(centipede.struck)
		centipede.struck = 0
	chain.step(self,elapsed-old)
	if copper_earned>copper_count:
		kit.balance += copper_earned-copper_count
		copper_count = copper_earned
	Prey.traps(self)
	_step_loot()
	_advance_nests()
	if offers.is_empty(): return
	if offers[0].kind=="drop" or (elapsed>=wait_offer and not _catching_loot() and arms.rush.is_empty() and not centipede.is_dashing()):
		_next()

func trigger_active(world_point: Vector2) -> bool:
	return arms.cast(world_point)

func trigger_dash(intent: Vector2) -> bool:
	if not arms.rush.is_empty() or centipede.is_coiling(): return false
	if not super.trigger_dash(intent): return false
	centipede.dash_recharge_timer += arms.dash_credit
	arms.dash_credit = 0.0
	return true

func trigger_coil() -> bool:
	if not arms.rush.is_empty() or centipede.is_dashing(): return false
	if not super.trigger_coil(): return false
	announce("百足盘绕  ·  围杀虫群",1.4)
	return true

func cycle_active(direction: int) -> bool:
	if paused or not active: return false
	var list: Array[int] = [0]
	for n in kit.wielded():
		if n: list.append(n)
	kit.focus = list[posmod(list.find(kit.focus)+direction,list.size())]
	actives.changed_at = elapsed
	return list.size()>1

func select_slot(i: int):
	if i<0:
		kit.focus = 0
		actives.changed_at = elapsed
		return
	if i>=kit.hotbar.size(): return
	var n := kit.hotbar[i]
	if n in kit.live:
		kit.focus=n
		actives.changed_at=elapsed
	elif n in kit.adrift:
		announce("这节断开了  ·  靠近亮起的断节接回",2.0)
	elif n in kit.broken:
		announce(Book.name_of(n)+"损毁了，按 E 买回",2.0)

func track_next():
	if trial>Kit.MOLT:
		announce("按 E 切换试装形态",1.6)
		return
	if hunting_starter() and marked: return
	var options: Array[int] = []
	for n in quarry:
		if prey_position(n).is_finite(): options.append(n)
	if options.is_empty():
		announce("猎物将陆续出现" if quarry.size()<Book.info.bugs.size() else "已收齐猎物  ·  E 查看背包",2)
		return
	options.sort_custom(func(x,y): return centipede.head.distance_squared_to(prey_position(x))<centipede.head.distance_squared_to(prey_position(y)))
	marked = options[(options.find(marked)+1)%options.size()]
	play_sfx("sonar")

func prey_position(n: int) -> Vector2:
	if n in quarry and quarry[n].hp>0: return quarry[n].pos
	for item in loot:
		if item.n==n: return item.p
	return Vector2.INF

func trigger_sonar(change_target := false):
	if paused or not active: return
	if survival != null and hunting_starter(): return
	if change_target and hunting_starter(): return
	if change_target and marked:
		marked = 0
		announce("已取消追猎" if survival != null else "切回镇柱指引",1.6)
		return
	super.trigger_sonar(change_target)
	if change_target and survival != null: return
	sonar_time=elapsed
	sonar_from=centipede.head
	if not change_target and kit.level("N04"):
		var closest := INF
		ping = 0
		for n in quarry:
			var e: Dictionary = quarry[n]
			if e.hp>0 and centipede.head.distance_to(e.pos)<closest:
				closest = centipede.head.distance_to(e.pos)
				ping = n
		if ping:
			ping_until = elapsed+7.0
			kit.proc("N04")

func interact_nearby() -> bool:
	if paused or not active or centipede.head.distance_to(Terrain.MERCHANT_POS)>130.0:
		return false
	overlay = "kit"
	paused = true
	return true

func nearby_interact_prompt() -> String:
	return "F  ·  查看背包与买回" if centipede.head.distance_to(Terrain.MERCHANT_POS)<=130.0 else ""

func _finish_run(did_win: bool):
	if overlay=="result": return
	kit.balance += maxi(0,copper_earned-copper_count)
	copper_count = copper_earned
	bank = camp.settle(kit,survival.slain if survival != null else hunt.broken,did_win)
	overlay = "result"
	paused = true
	report = {"victory":did_win,"retreat":false,"elapsed":elapsed,"kills":kills,"seals":hunt.broken,
		"level":level,"cards":kit.turn,"casts":actives.casts}
	if survival != null:
		report.merge(survival.summary(self), true)
	run_finished.emit(did_win,report)

func retire():
	if not active: return
	active = false
	_finish_run(false)
	report.retreat = true
