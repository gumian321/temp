extends "res://scripts/reboot/hunt/hunt_kit.gd"
## live 记录已装上的材料和等级。wielded / hotbar 才是挂件、出招、快捷键共用的清单。
const Data = preload("res://scripts/reboot/survival/survival_evo_data.gd")
const Adult = preload("res://scripts/reboot/survival/adult_weapon.gd")
var groups := {}
var adults := {} # 三个材料编号指向同一个成体，含背包中的成体。
var cores := 0
var forged := 0
var spent_cores := 0
var grade := PackedInt32Array()
var anchors := PackedInt32Array()
var target := -1
var route: Array = []
var wish := 0
var desired := 0
var acquired := 0
var mutations := 0
var tyrants := 0
var ascended: Array[int] = []
var eggs := 0
var attack_scale := PackedFloat32Array()
var speed_scale := PackedFloat32Array()
var size_scale := PackedFloat32Array()
var conduction := PackedInt32Array()
var revision := 0
var samples := false
var picker := 0

func _init():
	for arr in [grade,anchors,attack_scale,speed_scale,size_scale,conduction]:
		arr.resize(31)
	anchors.fill(-1)
	attack_scale.fill(1.0)
	speed_scale.fill(1.0)
	size_scale.fill(1.0)

func setup(_camp, seed_hint: int, _trial := -1, _stage := 3):
	rng.seed=seed_hint
	starter=17
	# 本局独立抽取。营地解锁、交易、断节保险没有对应目标，不能污染这副牌。
	for key in Book.info.cards:
		if key[0] in ["B","N","R"] and key not in ["N09","N11","R01","R05","R09","R10"]:
			deck.append(key)

func root_of(n: int) -> int:
	if n in adults: return adults[n].root
	for root in groups:
		if n in groups[root]: return root
	return n

func original(n: int) -> bool:
	return n not in adults and n in live

func wielded() -> Array[int]:
	return hotbar

func count() -> int:
	return hotbar.size()

func weapon(n: int) -> int:
	return adults[n].root if n in adults else n

func weapon_name(n: int) -> String:
	return adults[n].title if n in adults else Book.name_of(n)

func weapon_grade(n: int) -> int:
	return 6+adults[n].excess if n in adults else grade[n]

func pack(n: int) -> Array:
	if not n: return []
	return groups.get(root_of(n),[n])

func at(socket: int) -> Array:
	return pack(slots[socket]) if socket>=0 and socket<slots.size() else []

func mount_index(n: int) -> int:
	return anchors[n] if n>0 and n<anchors.size() else -1

func in_bag(n: int) -> bool:
	return n in durability and mount_index(n)<0

func free_socket(n: int) -> int:
	if n<=0 or mount_index(n)>=0: return -1
	var i:=slots.find(0)
	if i>=0: return i
	return slots.size() if slots.size()<Data.LIMIT else -1

func position_ok(n: int, i: int) -> bool:
	if n<0 or n>30 or (n and not n in durability) or i<0 or i>slots.size() or i>=Data.LIMIT: return false
	if i==slots.size(): return n>0 and mount_index(n)<0
	if not n and live.size()==at(i).size(): return false
	return root_of(n)!=slots[i]

func wear(n: int, socket := -1) -> bool:
	var i:=socket if socket>=0 else free_socket(n)
	if not position_ok(n,i): return false
	var src:=mount_index(n)
	var key:=root_of(n)
	if i==slots.size():
		worn.append(i+1)
		slots.append(0)
	if src>=0: slots[src]=slots[i]
	slots[i]=key
	if n: focus=n
	refresh()
	return true

func refresh():
	live.clear()
	hotbar.clear()
	anchors.fill(-1)
	for i in slots.size():
		for n in at(i):
			live.append(n)
			if weapon(n)==n: hotbar.append(n)
			anchors[n]=i
	focus=weapon(focus)
	if focus not in hotbar: focus=hotbar.front() if hotbar else 0
	charge=mini(charge,3+int(add("W06a"))) if original(6) else 0
	conduction.fill(0)
	for i in slots.size():
		var cur:=at(i)
		for n in cur:
			if cur.size()>1: conduction[n]=2
			for other in at(i+1):
				if Data.reaction(n,other)==Data.UNISON:
					conduction[n]=maxi(1,conduction[n])
					conduction[other]=maxi(1,conduction[other])
	for n in live:
		if grade[n]==5 and resonant(n):
			grade[n]=6
			tyrants+=1
			ascended.append(n)
		var lv:=grade[n]
		var count:=at(anchors[n]).size()
		attack_scale[n]=(1.0+0.30*mini(lv-1,3)+maxi(0,lv-6)*0.20)*(1.0 if count==1 else (1.35 if count==2 else 1.65))
		speed_scale[n]=(1.0+0.10*mini(lv-1,3))*(1.25 if conduction[n] else 1.0)
		# 保留无限伤害和连击成长，模型外沿和交互半径有上限，避免遮住首领前摇。
		size_scale[n]=Data.base_size(lv)*(1.18 if conduction[n] else 1.0)
	for n in groups:
		if n in adults: adults[n].refresh(self,groups[n])
	revision+=1

func advance(n: int, levels := 1) -> int:
	if n<1 or n>30 or levels<1: return -1
	if grade[n]==0:
		acquired+=1
		durability[n]=3
	var was:=grade[n]
	grade[n]+=levels
	for j in 2:
		var key: String=Book.specific(n)[j]
		var rank:=mini(int(Book.card(key).max),maxi(0,grade[n]-1))
		if rank: ranks[key]=rank
	if grade[n]>=5:
		ranks["A%02d"%n]=1
		if was<5: mutations+=1
	if grade[n]>=6 and was<6: tyrants+=1
	if wish==n: wish=0
	if was==0 and free_socket(n)>=0:
		var keep:=focus
		wear(n)
		if keep in live: focus=keep
	else:
		refresh()
	return grade[n]

func can_fuse(a: int,b: int) -> String:
	if absi(a-b)!=1 or at(a).is_empty() or at(b).is_empty(): return "请选择相邻的两个有武器的甲节"
	var both:=at(a)+at(b)
	if both.size()>3: return "一个器官最多嵌合三件"
	for n in both:
		if grade[n]<5: return "%s还需升到 5 级"%Book.name_of(n)
	if both.size()==3 and cores<1: return "击败首领获得蜕神晶核"
	return ""

func fuse(a: int,b: int) -> bool:
	if can_fuse(a,b)!="": return false
	var i:=mini(a,b)
	var both:=at(i)+at(i+1)
	groups.erase(slots[i])
	groups.erase(slots[i+1])
	groups[both[0]]=both
	slots[i+1]=0
	forged+=1
	if both.size()==3:
		var adult:=Adult.new(both)
		for id in both: adults[id]=adult
		if desired in both: desired=both[0]
		cores-=1
		spent_cores+=1
	focus=both[0]
	refresh()
	return true

func resonant(n: int) -> bool:
	var i:=mount_index(n)
	if i<0: return false
	for j in [i-1,i,i+1]:
		for m in at(j):
			if m==n or grade[m]<5: continue
			# 与串联的头尾顺序保持一致。嵌合后的同节可双向共鸣。
			if j>=i and Data.reaction(n,m): return true
			if j<=i and Data.reaction(m,n): return true
	return false

func label(n: int) -> String:
	if not n: return "金牙"
	if n in adults: return adults[n].title
	var seq:=pack(n)
	if seq.size()==1: return Data.APEX[n] if grade[n]>=6 else Book.name_of(n)
	var mask:=Data.mask(seq)
	if mask:
		var i:=Forms.group_of(n)
		return Forms.pair(i,mask).get_slice(" · ",0)
	return "共生 · "+Book.name_of(seq[0])

func shatter():
	columns+=1
	cores+=1
	balance+=30
	rerolls=mini(5,rerolls+1)

func route_missing() -> int:
	for n in route:
		if not grade[n]: return n
	return 0

func wished() -> int:
	if samples: return 0
	if wish and not grade[wish]: return wish
	var missing:=route_missing()
	if missing: return missing
	if target>=0:
		for n in Forms.TRIOS[target]:
			if not grade[n]: return n
	if focus and not grade[Data.NEXT[focus]]: return Data.NEXT[focus]
	for n in live:
		if not grade[Data.NEXT[n]]: return Data.NEXT[n]
	return 0

func pick_random(pool: Array) -> int:
	return 0 if pool.is_empty() else int(pool[rng.randi_range(0,pool.size()-1)])

func egg_weapon() -> int:
	if live.is_empty(): return starter
	var best:=wished()
	if best and free_socket(best)>=0 and (wish or best in route or rng.randf()<0.42): return best
	var eligible_pool:=live.filter(func(n): return grade[n]<5)
	return pick_random(eligible_pool if eligible_pool else live)

func deal(reroll := false) -> Array[String]:
	if reroll:
		if rerolls<=0: return hand
		rerolls-=1
	var old:=hand.duplicate()
	hand.clear()
	why.clear()
	var pool: Array=hotbar.duplicate()
	if not pool: pool.append(starter)
	var first:=focus if focus else int(pool.front())
	if desired in hotbar: first=desired
	elif target>=0 or not route.is_empty():
		var group: Array=Forms.TRIOS[target] if target>=0 else route
		for n in group:
			if n in live and grade[n]<6 and (not first in group or grade[first]>=6 or grade[n]<grade[first]): first=n
	if reroll or turn%3==2:
		var other:=pool.filter(func(n): return "H%d"%n not in old)
		if other: first=pick_random(other)
	hand.append("H%d"%first)
	var fresh_pool:=range(1,31).filter(func(n): return not grade[n] and (not reroll or not "H%d"%n in old))
	var next:=wished() if not reroll else 0
	if not next and fresh_pool: next=pick_random(fresh_pool)
	# 首手、主动追踪和重抽照常找搭档。普通升级以培养现有猎器为主，
	# 每三手再提供新器，让击杀武器虫成为另一条稳定的装配路线。
	var tracked: bool=next in route or (target>=0 and next in Forms.TRIOS[target])
	var offer_new:=reroll or turn%3==0 or tracked
	if next and offer_new and (free_socket(next)>=0 or tracked or turn%4==1):
		hand.append("H%d"%next)
	var options:=deck.filter(func(key): return eligible(key) and int(ranks.get(key,0))<int(Book.card(key).max) and (not reroll or key not in old))
	if options and (turn%2==1 or reroll or pool.size()==1 or not offer_new):
		hand.append(options.pop_at(rng.randi_range(0,options.size()-1)))
	while pool and hand.size()<3:
		var n:=pick_random(pool)
		pool.erase(n)
		if not "H%d"%n in hand: hand.append("H%d"%n)
	while hand.size()<3 and options:
		hand.append(options.pop_at(rng.randi_range(0,options.size()-1)))
	if hand.size()<3:
		for n in fresh_pool:
			if not "H%d"%n in hand: hand.append("H%d"%n)
			if hand.size()==3: break
	if hand.size()<3: hand.append("F2")
	return hand

func take(key: String, now: float) -> bool:
	if not key in hand: return false
	if not key.begins_with("H"): return super.take(key,now)
	var n:=int(key.substr(1))
	if advance(n)<0: return false
	history.append(key)
	last_change=now
	last_pick=key
	turn+=1
	hand.clear()
	return true
