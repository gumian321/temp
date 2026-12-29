extends "res://scripts/reboot/survival/hunt_evolution.gd"
## 百节蜕神的串联、嵌合和秘传。图谱追踪引导武器虫、选牌与虫卵，不挤掉已经成形的器官。
const Chain = preload("res://scripts/reboot/survival/segment_chain.gd")
const Data = Chain.Data
var net:=Chain.new()
var gear
var last_revision:=-1
var heat:=0
var flare_at:=0.0
var flares:=0
var next_domain:={}
var terminal:=[]
var secret_count:=0
var best_forms:=[]
var hot_hits:=0
var disabled:=false # 仅供实战基准隔离组合收益

func refresh(run):
	gear=run.kit
	boss_won=run.survival.slain>0
	if last_revision==gear.revision: return
	last_revision=gear.revision
	net.rebuild(gear)
	levels.fill(0)
	for n in gear.live: levels[n]=gear.grade[n]
	terminal.clear()
	secret_count=0
	equipped.clear()
	var pairs:={}
	for i in gear.slots.size():
		var seq: Array=gear.at(i)
		if not seq: continue
		if seq.size()==3:
			terminal.append(seq[0])
			gear.adults[seq[0]].damage_scale=run.arms.adult_scale(seq[0])
			if gear.label(seq[0]) not in best_forms: best_forms.append(gear.label(seq[0]))
		var mask:=Data.mask(seq)
		if mask and seq.size()>1:
			pairs[group_of(seq[0])]=seq
		if seq.size()==2 and mask:
			for j in [i-1,i+1]:
				if gear.at(j).size()!=1: continue
				var joined: Array=seq+gear.at(j)
				if Data.secret(joined)>=0: pairs[group_of(seq[0])]=joined
	for i in TRIOS.size():
		var seq: Array=pairs.get(i,[])
		var tier:=0
		var mark:=0
		if seq.size()>=2:
			tier=1 if seq.size()==2 else (3 if gear.pack(seq[0]).size()==3 else 2)
			mark=Data.mask(seq)
			if tier==3: secret_count+=1
		if tier!=ranks[i] or masks[i]!=mark: changed_at[i]=run.elapsed
		ranks[i]=tier
		highest[i]=maxi(highest[i],tier)
		masks[i]=mark
		leaders[i]=seq[0] if tier else 0
		totals[i]=0
		counts[i]=0
		for n in TRIOS[i]:
			totals[i]+=levels[n]
			if levels[n]: counts[i]+=1
		if tier: equipped.append(i)
	for j in range(attacks.size()-1,-1,-1):
		var shot=attacks[j]
		if shot.mask!=masks[shot.kind] or shot.rank>ranks[shot.kind] or shot.source in gear.adults:
			attacks.remove_at(j)
	peak=maxi(peak,net.links+_mounted_groups())
	power=1.0

func _mounted_groups() -> int:
	var amount:=0
	for n in gear.groups:
		if n in gear.live: amount+=1
	return amount

func active_count() -> int:
	return net.links+_mounted_groups()

func paired() -> bool:
	return false

func prioritize(i: int):
	preferred.clear()
	if i>=0: preferred.append(i)
	track=i
	gear.target=i
	gear.desired=0
	gear.wish=0
	gear.route=[]

func follow(weapons: Array):
	prioritize(-1)
	gear.route=weapons.duplicate()

func recommended() -> int:
	if track>=0: return track
	if gear and gear.focus: return group_of(gear.focus)
	return maxi(0,group_of(opening))

func cycle(run):
	prioritize(posmod(recommended()+1,10))
	run.announce("追踪秘传  ·  "+NAMES[track],1.8)

func preferred_prey(run,options: Array[int]) -> int:
	var goal: int=gear.wished()
	if goal in options: return goal
	for n in options:
		if gear.grade[n]<5 and n in gear.live: return n
	for n in options:
		if not gear.grade[n]: return n
	return options.front()

func guide_hand(_run):
	pass

func names() -> String:
	return "、".join(best_forms) if best_forms else "%d 次接力"%net.strikes

func missing(i: int) -> int:
	for n in TRIOS[i]:
		if not levels[n]: return n
	return 0

func progress(i: int) -> String:
	if ranks[i]==3: return "完全变态"
	for n in TRIOS[i]:
		if gear.in_bag(n): return "从背包装上"
		if gear.grade[n]>0 and not Data.mask(gear.pack(n)): return "已另行嵌合"
	var need:=missing(i)
	if need: return "缺"+Book.name_of(need)
	for n in TRIOS[i]:
		if levels[n]<5: return Book.name_of(n)+"升至5级"
	if not ranks[i]: return "E 相邻嵌合"
	if gear.cores==0: return "待晶核"
	return "E 喂晶核" if ranks[i]==2 else "移近第三件"

func cast(run,n: int,aim: Vector2,manual: bool):
	if disabled or not n: return
	if n in gear.adults:
		if manual: ultimate(run,n,aim)
		return
	super.cast(run,n,aim,false)

func ultimate(run,n: int,aim: Vector2) -> bool:
	if disabled or not aim.is_finite() or n not in gear.adults or n not in gear.live: return false
	var weapon=gear.adults[n]
	var root: int=weapon.root
	if run.arms.left(root)>0.001: return false
	run.arms.ready[root]=run.elapsed+run.arms.cooldown(root)
	overdrives+=1
	run.arms.start_adult(weapon,aim,true)
	run.add_floater(run.arms.origin(root)-Vector2(0,58),weapon.ult,weapon.tint,true)
	return true

func charge(run,amount: int):
	if not gear or run.elapsed<flare_at or disabled: return
	heat=mini(100,heat+amount)

func _flare(run):
	heat=0
	flares+=1
	flare_at=run.elapsed+6.0
	var p: Vector2=run.centipede.head
	run.clear_enemy_bullets_in_radius(p,570.0)
	run.centipede.invuln_timer=maxf(0.8,run.centipede.invuln_timer)
	for e in run.arms.around(p,335):
		run.arms.push(e,p.direction_to(e.pos),150,0.28)
	# 由各节的实际齐射表现反爆。勿调用砸地演出，放大的裂纹会盖住玩家和来袭弹道。
	run.shake(0.39)
	run.play_sfx("rock")
	run.trigger_hitstop(0.039)
	run.add_floater(p-Vector2(0,96),"过热反爆 · 全身齐射",Color("#ffa476"),true)
	var j:=0
	for n in gear.wielded():
		var target: Vector2=run.arms.nearest_point(p,470.0,Vector2.from_angle(j*2.4))
		run.arms.defer_projection(n,target,2.1,j*0.022)
		j+=1
	run.play_sfx("fireball")

func step(run, dt: float):
	if gear==null: return
	clock=run.elapsed
	if last_revision!=gear.revision: refresh(run)
	if disabled: return
	if heat>=100: _flare(run)
	net.step(run)
	for key in terminal:
		var seq: Array=gear.pack(key)
		var idx:=Data.secret(seq)
		if idx<0 or clock<next_domain.get(key,-1.0): continue
		next_domain[key]=clock+float([1.7,2.4,0.5,1.6,0.8,1.7,0.57,2.2,1.3,1.7][idx])
		run.arms.domain(key,idx,run.centipede.head,false)
	for j in range(attacks.size()-1,-1,-1):
		var shot=attacks[j]
		if shot.kind not in equipped or not shot.advance(run,self): attacks.remove_at(j)
