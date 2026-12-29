extends RefCounted
## 每个输入在命中时才开始串联。天然连击共享一个收据，动画和命中使用同一个落点。
const Data = preload("res://scripts/reboot/survival/survival_evo_data.gd")
var edges := {}
var sockets := []
var cooldown := {}
var pending := []
var charged := {}
var count := {}
var frost := {}
var traces := []
var links := 0
var strikes := 0
var max_depth := 0
var longest := PackedInt32Array()
var contacts := 0
var last_stamp := {}
var shortest := INF
var seen_rules := {}
var draw_until := {}
var last_name := ""
var name_until := -1.0
var sequence := 0

func rebuild(k):
	edges.clear()
	pending.clear()
	sockets.clear()
	links=0
	for i in k.slots.size():
		var local: Array=k.at(i)
		var adjacent: Array=k.at(i+1)
		if local.size()==3: local=local.duplicate(); local.sort()
		if adjacent.size()==3: adjacent=adjacent.duplicate(); adjacent.sort()
		var kind:=Data.IDLE
		for n in local:
			if local.size()==2:
				for m in local:
					if n!=m: _wire(n,m,true)
			for m in adjacent:
				# 三份材料都可与邻节匹配，接通后由唯一的成体收发，只占一个跳数。
				var result:=Data.reaction(n,m)
				if result:
					if not kind or kind==Data.REBOUND: kind=result
					_wire(k.weapon(n),k.weapon(m),false,result)
					if result not in [Data.CRUSH,Data.SOAK] and Data.reaction(m,n)==result:
						_wire(k.weapon(m),k.weapon(n),false,result)
		sockets.append(kind)
		if kind: links+=1
	for n in frost.keys():
		if n not in k.wielded(): frost.erase(n)

func _wire(n: int,m: int,internal: bool,rule:=Data.IDLE):
	if internal: rule=Data.reaction(n,m)
	if rule==0:
		# 自由嵌合强行接通原本顺序不合的两器，保留两件的本体攻击。
		rule=Data.UNISON
	if not edges.has(n): edges[n]=[]
	for edge in edges[n]:
		if edge.to==m:
			if rule==Data.REBOUND: edge.block=true
			if edge.law==Data.REBOUND and rule!=Data.REBOUND: edge.law=rule
			return
	edges[n].append({"to":m,"law":rule,"block":rule==Data.REBOUND,"internal":internal})

func block(run,n: int,p: Vector2):
	if run.evolution.disabled: return
	var a=run.arms
	for edge in edges.get(n,[]):
		if not edge.block: continue
		var m: int=edge.to
		a.auto[m]=maxf(run.elapsed,float(a.auto.get(m,0.0))-0.50)
		a.ready[m]=maxf(run.elapsed,float(a.ready.get(m,0.0))-0.50)
		frost[m]=mini(8,frost.get(m,0)+1)
		draw_until[n]=run.elapsed+0.32
		draw_until[m]=run.elapsed+0.32
		a.burst(m,p,0.67,88.0,Data.REBOUND)
		seen_rules[Data.REBOUND]=int(seen_rules.get(Data.REBOUND,0))+1

func contact(run,c: Dictionary,p: Vector2):
	var n: int=c.n
	if run.evolution.disabled or not n or c.get("derived",false) or c.get("fed",false): return
	c.fed=true
	contacts+=1
	if frost.get(n,0)>0:
		run.arms.burst(n,p,1.3+0.24*frost[n],138.0,Data.REBOUND)
		frost.erase(n)
	if not n in edges: return
	sequence+=1
	count[n]=int(count.get(n,0))+1
	var start:=PackedInt32Array([n])
	_forward(run,n,p,0,1<<n,start,sequence)

func _forward(run,n: int,p: Vector2,depth: int,mask: int,route: PackedInt32Array,id: int):
	if depth>=Data.HOPS: return
	for edge in edges.get(n,[]):
		var m: int=edge.to
		var kind: int=edge.law
		if mask & (1<<m): continue
		if kind==Data.REBOUND: continue
		if kind==Data.UNISON and not edge.internal and count.get(n,0)%3!=0: continue
		var delay:=0.10 if kind in [Data.CRUSH,Data.SOAK] else 0.065
		if n==17 and run.kit.original(n): delay=0.21
		var when: float=run.elapsed+delay
		if when<cooldown.get(m,-1.0)-0.00001: continue
		cooldown[m]=when+(0.20 if edge.internal else Data.DELAY)
		var next:=route.duplicate()
		next.append(m)
		pending.append({"from":n,"n":m,"p":p,"due":when,"depth":depth+1,"mask":mask|(1<<m),
			"route":next,"kind":kind,"internal":edge.internal,"id":id})

func step(run):
	var now: float=run.elapsed
	for j in range(traces.size()-1,-1,-1):
		if traces[j].until<now: traces.remove_at(j)
	if pending.is_empty(): return
	var batch:=pending
	pending=[]
	for ev in batch:
		if now<ev.due:
			pending.append(ev)
			continue
		var n: int=ev.n
		if n not in run.kit.wielded() or ev.from not in run.kit.wielded(): continue
		var gap: float=now-last_stamp.get(n,-100.0)
		var spacing:=0.2 if ev.internal else Data.DELAY
		if gap+0.0001<spacing:
			ev.due=last_stamp[n]+spacing
			pending.append(ev)
			continue
		last_stamp[n]=now
		shortest=minf(shortest,gap)
		cooldown[n]=maxf(float(cooldown.get(n,0.0)),now+spacing)
		var p: Vector2=ev.p
		var a=run.arms
		var boost:=pow(1.45,ev.depth)
		if ev.kind==Data.UNISON and not ev.internal: boost*=1.5
		var q: Vector2=a.project(n,ev.from,p,boost,ev.kind)
		strikes+=1
		seen_rules[ev.kind]=int(seen_rules.get(ev.kind,0))+1
		count[n]=int(count.get(n,0))+1
		draw_until[n]=now+0.35
		draw_until[ev.from]=now+0.35
		if traces.size()<28:
			traces.append({"n":n,"q":q,"p":a.origin(n),"born":now,"until":now+0.29,"law":ev.kind})
		if ev.depth>=max_depth:
			max_depth=ev.depth
			longest=ev.route
		if now>=name_until or ev.depth>=2:
			last_name=Data.LINK[ev.kind]+"  ·  "+run.kit.weapon_name(n)+"  ×%.2f"%boost
			name_until=now+1.2
		_forward(run,n,q,ev.depth,ev.mask,ev.route,ev.id)
