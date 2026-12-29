extends "res://scripts/reboot/survival/link_slots.gd"
## 每件武器只占原本的甲节。组合按实际挂在身上的器官计算，形态附着于领头的器官。
const Forms = preload("res://scripts/reboot/survival/molt_book.gd")
const Strike = preload("res://scripts/reboot/survival/molt_attack.gd")
const Book = Forms.Book
const NAMES := Forms.NAMES
const COLORS := Forms.COLORS
const TRIOS := Forms.TRIOS
var levels := PackedInt32Array()
var masks := []
var leaders := []
var totals := []
var counts := []
var surge_at := []
var changed_at := []
var attacks: Array = []
var opening := 0
var partner := 0
var boss_won := false
var trial_group := -1
var overdrives := 0
var molt_kills := 0
var fragments := {}
var guard_at := 0.0
var parries := 0

func _init():
	super(TRIOS.size())
	levels.resize(Book.info.bugs.size()+1)
	for i in TRIOS.size():
		masks.append(0)
		leaders.append(0)
		totals.append(0)
		counts.append(0)
		surge_at.append(0.0)
		changed_at.append(-10.0)

static func group_of(n: int) -> int:
	return Forms.group_of(n)

func plan(starter: int, second := 0):
	opening = starter
	var options := Forms.partners(starter)
	partner = second if second in options else options[0]

func names() -> String:
	var labels := PackedStringArray()
	for i in highest.size():
		if highest[i]: labels.append(NAMES[i]+" · "+Forms.FORMS[highest[i]])
	return "、".join(labels)

func _tier(count: int, points: int) -> int:
	if count<2 or points<4: return 0
	if count==2 or points<7: return 1
	return 3 if points>=10 and boss_won else 2

func refresh(run):
	var kit = run.kit
	if opening!=kit.starter: plan(kit.starter)
	trial_group = group_of(kit.starter) if run.trial>run.Kit.MOLT else -1
	boss_won = kit.sandbox or (run.survival!=null and run.survival.slain>0)
	levels.fill(0)
	for n in kit.live:
		levels[n]=1
		for key in Book.specific(n): levels[n]+=int(kit.ranks.get(key,0))
	var born := []
	for i in TRIOS.size():
		var total := 0
		var parts := []
		for n in TRIOS[i]:
			if levels[n]>0:
				total+=levels[n]
				parts.append(n)
		totals[i]=total
		counts[i]=parts.size()
		var tier := _tier(parts.size(),total)
		# 三件还未蜕变时沿用最早猎获的一对，调整身体顺序不会意外换掉招式。
		if parts.size()>1:
			parts.sort_custom(func(a,b): return kit.worn.find(a)<kit.worn.find(b))
		if tier<2 and parts.size()==3: parts.pop_back()
		var mask := 0
		for n in parts: mask |= 1<<TRIOS[i].find(n)
		leaders[i]=parts[0] if parts else 0
		if tier!=ranks[i] or mask!=masks[i]: changed_at[i]=run.elapsed
		masks[i]=mask
		ranks[i]=tier
		if tier>highest[i]:
			highest[i]=tier
			born.append(i)
	peak=TRIOS.size()-highest.count(0)
	_equip()
	for j in range(attacks.size()-1,-1,-1):
		var shot = attacks[j]
		if not shot.kind in equipped or shot.mask!=masks[shot.kind] or shot.rank>ranks[shot.kind]:
			attacks.remove_at(j)
	if kit.sandbox: return
	for i in born:
		var name := form_name(i)
		if i not in equipped:
			run.announce("候补  ·  %s    C 可切换"%name,2.5)
			continue
		var stage: String = Forms.FORMS[ranks[i]]
		var hint: String = Forms.FINISH[i] if ranks[i]==3 else (Forms.ACTIONS[i] if ranks[i]==2 else Forms.pair(i,masks[i]).get_slice(" · ",1))
		run.announce("%s  ·  %s    %s"%[stage,name,hint],3.6)
		run.play_sfx("levelup")
		run.arms.flash("molt",run.arms.origin(leaders[i]),0.95,{"n":leaders[i]})

func form_name(i: int) -> String:
	if ranks[i]==1: return Forms.pair(i,masks[i]).get_slice(" · ",0)
	return NAMES[i]

func recommended() -> int:
	if trial_group>=0 and preferred.is_empty(): return trial_group
	for i in preferred:
		if ranks[i]<3: return i
	if equipped.size()==SLOTS and ranks[equipped[0]]==3 and ranks[equipped[1]]==3:
		return equipped[0]
	var first := maxi(0,group_of(opening))
	var best := first
	var high := -100
	for i in TRIOS.size():
		if ranks[i]==3: continue
		var score := int(counts[i])*12 + mini(10,totals[i]) + int(i==first)*3 + int(i in equipped)*4
		if score>high:
			high=score
			best=i
	return best

func missing(i: int) -> int:
	if partner and partner in TRIOS[i] and not levels[partner] and levels[opening]: return partner
	for n in TRIOS[i]:
		if not levels[n]: return n
	return 0

func progress(i: int) -> String:
	if counts[i]<2 or (counts[i]==2 and ranks[i]>0):
		return "缺"+Book.name_of(missing(i))
	if totals[i]>=10 and not boss_won: return "还需击败首领"
	if ranks[i]==3: return "完全变态"
	return "%d / %d 级"%[totals[i],[4,7,10][ranks[i]]]

func cycle(run):
	prioritize(((track if track>=0 else recommended())+1)%TRIOS.size())
	run.announce("优先  ·  %s   %s"%[NAMES[track],progress(track)],2.6)

func preferred_prey(run, options: Array[int]) -> int:
	# 追猎标记高于配方，优先补足当前组合，再补第二套。不会靠凑同一系的别件顶替。
	if run.marked in options: return run.marked
	var goal := recommended()
	var need := missing(goal)
	if need in options: return need
	var score := -INF
	var best := options[0]
	for n in options:
		var i := group_of(n)
		var value := 30.0*int(i==goal)+12.0*int(i in preferred)+float(counts[i])*3.0
		value+=run.hunt.tide.seed_rng.randf()
		if value>score:
			score=value
			best=n
	return best

func hunt_hint(run, key: String) -> String:
	var n := int(Book.card(key).get("organ",0))
	if not n or not levels[n]: return ""
	var i := group_of(n)
	if ranks[i]==3: return ""
	var next := int(totals[i])+1
	var stage := _tier(counts[i],next)
	if stage>ranks[i]: return "突破  ·  "+(Forms.pair(i,masks[i]).get_slice(" · ",0) if stage==1 else NAMES[i])+"  "+Forms.FORMS[stage]
	if counts[i]<2 or (counts[i]==2 and ranks[i]>0):
		var other := missing(i)
		return "再猎"+Book.bug(other).bug+"  ·  "+Book.name_of(other)
	if totals[i]>=10: return ""
	if next>=10 and not boss_won: return NAMES[i]+"  ·  还需击败首领"
	return "%s  ·  %d / %d 级"%[NAMES[i],next,[4,7,10][ranks[i]]]

func guide_hand(run):
	refresh(run)
	var kit = run.kit
	var goal := recommended()
	if ranks[goal]==3: return
	var options := []
	for key in kit.available():
		if not key.begins_with("W"): continue
		var n := int(Book.card(key).organ)
		if not n in TRIOS[goal] or levels[n]>=5: continue
		if key in kit.hand: return
		options.append(key)
	if not options.is_empty() and kit.hand.size()>kit.guaranteed.size():
		var pick: String = options[kit.rng.randi_range(0,options.size()-1)]
		kit.hand[-1]=pick
		kit.why[pick]="蜕变强化"

func step(run, _dt: float):
	clock=run.elapsed
	if clock>=next_check:
		refresh(run)
		next_check=clock+0.15
	for j in range(attacks.size()-1,-1,-1):
		var shot = attacks[j]
		if shot.kind not in equipped or not shot.advance(run,self):
			attacks.remove_at(j)

# 两套完全变态各打碎一次铜甲，长出一副能挡一次伤害的双生甲。
# 用套装编号记来源，同一套连破一群也不会单独充满。切换、断节和修复不刷新冷却。
func paired() -> bool:
	return equipped.size()==2 and ranks[equipped[0]]==3 and ranks[equipped[1]]==3

func _equip():
	super._equip()
	for i in fragments.keys():
		if i not in equipped or ranks[i]!=3: fragments.erase(i)
	if not paired(): fragments.clear()

func broken_plate(run, i: int):
	if not paired() or i not in equipped or fragments.has(i) or run.elapsed<guard_at: return
	fragments[i]=true
	if fragments.size()<2: return
	run.arms.flash("ward",run.centipede.head,0.52)
	run.add_floater(run.centipede.head-Vector2(0,60),"双生甲",Color("#ffe7a5"),true)

func parry(run, origin: Vector2) -> bool:
	if fragments.size()!=2 or not paired() or run.elapsed<guard_at: return false
	fragments.clear()
	guard_at=run.elapsed+Forms.GUARD_CD
	parries+=1
	var head: Vector2=run.centipede.head
	var target:=origin if origin.is_finite() else head
	var distance:=head.distance_to(target)
	if distance<1.0: target=head+run.centipede.facing*157.0
	elif distance<98.0: target=head+head.direction_to(target)*98.0
	run.centipede.invuln_timer=maxf(0.6,run.hunt.tide.values.global.safe)
	run.arms.flash("shed",head,0.50,{"n":leaders[equipped[0]],"a":head.angle_to_point(target)})
	run.add_floater(head-Vector2(0,68),"双生反扑",Color("#ffe7a5"),true)
	for i in equipped:
		# 反扑由头甲发出，不消耗武器自动攻击、主动招式或暴走的冷却。
		_launch(run,i,0,false,target)
	return true

func cast(run, n: int, aim: Vector2, manual: bool):
	var i := group_of(n)
	if i<0 or i not in equipped or (masks[i] & (1<<TRIOS[i].find(n)))==0: return
	for j in 3:
		if masks[i] & (1<<j) and not run.arms.available(TRIOS[i][j]): return
	var now: float = run.elapsed
	var rank: int = ranks[i]
	var surge: bool = manual and rank==3 and now>=surge_at[i]
	if not surge and now<ready[i]: return
	if surge:
		surge_at[i]=now+Forms.SURGE_CD
		overdrives+=1
		run.add_floater(run.arms.origin(n)-Vector2(0,64),NAMES[i]+" · 暴走",COLORS[i],true)
	ready[i]=now+float(Forms.INTERVAL[i])*(1.0-0.10*(rank-1))
	_launch(run,i,n,surge,aim)

func _launch(run,i: int,n: int,surge: bool,aim: Vector2):
	casts+=1
	triggered[i]=int(triggered.get(i,0))+1
	var shot = Strike.new()
	shot.launch(run,i,n,masks[i],ranks[i],surge,aim)
	attacks.append(shot)
