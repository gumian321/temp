extends "res://scripts/reboot/hunt/hunt_arsenal.gd"
## 武器仍使用原有实体、扫掠和落点。自动异化借用原动作，绝不花费右键或触发主动回复。
const Data = preload("res://scripts/reboot/survival/survival_evo_data.gd")
var forge
var awake:=false
var origins:=[]
var residues:=[]
var motors:=[]
var bloom:=[]
var mature:={}
var growth:=0
var bonus_hits:=0
var relay_damage:=0.0
var blocks:=0
var used_auto:={}
var pulse_cd:={}
var extra_cd:={}
var warm_pools:=0
var spark_cells:={}
var spark_tick:=-1

# 多段斩击在同一小块甲壳上只飞一簇火星。伤害、觉醒和接力都已单独结算。
func flash(kind: String, pos: Vector2, life: float, data := {}):
	if kind=="flint" and kit.live.size()>=7:
		var stamp:=floori(t*14.0)
		if stamp!=spark_tick:
			spark_cells.clear()
			spark_tick=stamp
		var cell:=Vector2i((pos/51.0).floor())
		var weight:=2 if data.get("strong",false) else 1
		if int(spark_cells.get(cell,0))>=weight: return
		spark_cells[cell]=weight
	super.flash(kind,pos,life,data)

func bind(r):
	forge=r.kit
	super.bind(r)

func tempo(n: int, record := true, view: Kit = null) -> float:
	var base:=super.tempo(n,record,view)
	if n<=0 or forge==null: return base
	# 同节两件齐用更快的基础节拍。武器自己的挥舞和收招仍要完成。
	var ratio:=1.0
	if forge.conduction[n]==2 and n not in forge.adults:
		for m in forge.pack(n): ratio=minf(ratio,float(Book.CADENCE[m])/Book.CADENCE[n])
	return maxf(0.21,base*ratio/forge.speed_scale[n])

func available(n: int) -> bool:
	return not n or n in kit.live

func cast(aim: Vector2) -> bool:
	if not run.active or run.paused or not aim.is_finite() or cent.is_coiling() or cent.is_dashing() or not rush.is_empty():
		return false
	var n:=kit.focus
	if n and (left(n)>0.001 or n==9 and around(origin(n),U*(6+kit.add("W09a"))).is_empty()):
		if run.evolution.ultimate(run,n,aim):
			run.actives.casts+=1
			return true
	return super.cast(aim)

func execute(c: Dictionary,aim: Vector2):
	var n: int=c.n
	if n in forge.adults: return
	var lv: int=forge.grade[n]
	var p:=origin(n)
	var dir:=p.direction_to(aim)
	if dir==Vector2.ZERO: dir=Vector2.from_angle(heading(n))
	c.axis=dir
	c.point=clip(p,p.move_toward(aim,440.0))
	if lv>=5 and not c.manual and not c.echo:
		used_auto[n]=int(used_auto.get(n,0))+1
		# 撞角、拖钩不能托管位移，冷蜡和棱光仍用各自的持久场地。
		c.awakened=true
		if n not in [2,3,8,10]: c.manual=true
	awake=c.get("awakened",false)
	super.execute(c,aim)
	awake=false
	if lv>=5 and not c.echo:
		kit.proc("A%02d"%n)
		grow(n,c,p,c.point,dir,lv)

func resin(c: Dictionary,p: Vector2,d: Vector2,aim: Vector2):
	super.resin(c,p,d,aim)
	if c.manual or c.get("volley",false) or c.echo or forge.grade[8]<5: return
	warm_pools+=1
	if warm_pools>=6:
		warm_pools=0
		var lit:=act(8)
		lit.manual=true
		lit.awakened=true
		super.resin(lit,p,d,p)
		kit.proc("A08")
	if forge.grade[8]>=6: residue(8,p,86,3.2,0.75)

func _event(c: Dictionary,kind: String,p: Vector2,q: Vector2,span: float,radius: float,power: float,delay:=0.0) -> Dictionary:
	if not c.has("foe") and kind not in ["blood","heel","stitch","chill"]:
		radius*=float(forge.size_scale[c.n])
		if c.n==30: radius*=1.0+minf(2.0,growth*0.01)
	return super._event(c,kind,p,q,span,radius,power,delay)

func _brood_burst(f: Dictionary,p: Vector2,r: float,power: float,draw_in:=false):
	if not f.c.has("foe"):
		f.c.impact_pos=p
	super._brood_burst(f,p,r,power,draw_in)

func _strike(f: Dictionary,e: Dictionary,power: float):
	if not f.c.has("foe"):
		f.c.impact_pos=f.q if f.kind in ["sand","gullet","froth","mortar","magnet","lure"] else f.pos
	super._strike(f,e,power)

func hit(e: Dictionary,c: Dictionary,power: float,stun:=-1.0,direct:=true):
	if not run.active or not live(e): return
	var n: int=c.n
	if c.get("adult",false):
		if n not in kit.hotbar: return
		var at: Vector2=c.impact_pos
		super.hit(e,c,power*forge.adults[n].strength,stun,direct)
		run.evolution.net.contact(run,c,at)
		return
	var lv: int=forge.grade[n]
	var is_awake: bool=c.get("awakened",false)
	var hand: bool=c.manual
	if n==30 and c.get("swallow",false):
		power*=1.0+minf(2.0,0.01*growth)
		if lv>=6 and not e.has("prey") and (e.tier=="fodder" and e.hp<0.40*e.max_hp or e.tier=="elite" and e.hp<0.20*e.max_hp):
			power+=e.hp/BITE*6.0
	if is_awake: c.manual=false
	if n and lv>=6 and n==22 and e.has("carapace"):
		run.survival.pierce(run,e,0.0,"breakthrough",false,false)
	var pos: Vector2=e.pos
	if n and c.get("linked",false) and e.has("carapace"):
		run.survival.pierce(run,e,0.0,"breakthrough",false,false)
	super.hit(e,c,power*float(forge.attack_scale[n])*float(c.get("amp",1.0)),stun,direct)
	c.manual=hand
	if not n: return
	if not c.get("derived",false):
		run.evolution.net.contact(run,c,c.get("impact_pos",pos))
		if lv>=5: evolve_hit(n,e,c,pos)
	if n==30 and e.hp<=0 and c.get("swallow",false):
		growth+=1

func intercept(b: Dictionary,p: Vector2,q: Vector2) -> bool:
	if b.get("piercing",false): return false
	var source:=0
	if super.intercept(b,p,q):
		source=26 if kit.original(26) and gap(origin(26),p,q)<185 else 6 if kit.original(6) else 4
	else:
		for n in [26,4,6,14]:
			if not kit.original(n): continue
			var dist:=gap(origin(n),p,q)
			if (n==26 and forge.grade[n]>=6 and dist<156.0) or (n==4 and forge.grade[n]>=6 and dist<117.0) or (n==6 and forge.grade[n]>=6 and dist<123.0) or (n==14 and forge.grade[n]>=5 and dist<78.0):
				source=n
				break
	if not source: return false
	blocks+=1
	run.evolution.charge(run,9)
	run.evolution.net.block(run,source,q)
	if forge.grade[source]>=6: counter(source,q)
	return true

func nearest_point(p: Vector2,r: float,dir: Vector2) -> Vector2:
	var best:=INF
	var target:=Vector2.INF
	for e: Dictionary in run.enemy_mgr.enemies:
		var d:=p.distance_squared_to(e.pos)
		var reach: float=r+e.radius
		if d>reach*reach or d>=4.0*best or not live(e): continue
		if heavy(e): d*=0.25
		if d<best and clear_line(p,e.pos):
			target=e.pos
			best=d
	return target if target.is_finite() else clip(p,p+dir*minf(165.0,r))

func trail(n: int,p: Vector2,q: Vector2,span: float,kind:=0,width:=68.0):
	if bloom.size()>=66: bloom.pop_front()
	bloom.append({"n":n,"p":p,"q":q,"born":t,"life":span,"kind":kind,"size":width})

func strike_target(n: int,e: Dictionary,p: Vector2,strength: float,law:=0):
	if n not in kit.live or not live(e) or not run.active: return
	var prev: float=e.hp
	run.last_attack_origin=p
	var amt:=BITE*strength*float(forge.attack_scale[n])*float(cent.stats.damage)
	amt*=float(run.hunt.tide.values.gear[n].damage)*0.01
	var was_plate:=e.has("carapace")
	run.damage_enemy(e,amt,"breakthrough" if law or forge.grade[n]>=6 and n==22 else "graft_%d"%n,0,1.0,false)
	bonus_hits+=1
	if law:
		relay_damage+=prev-maxf(0,e.hp)
		run.evolution.hits+=1
		if was_plate and not e.has("carapace"): run.evolution.hot_hits+=1
		if e.hp<=0: run.evolution.molt_kills+=1
	if not n in metrics: act(n)
	metrics[n].auto+=prev-maxf(0,e.hp)
	metrics[n].hits+=1
	if e.hp<=0:
		metrics[n].kills+=1
		return
	if law==Data.REBOUND or n in [14,26]:
		slow(e,0.68,1.1)
		e.pinned_timer=maxf(0.22,e.pinned_timer)
	if n in [8,16,22,27,28]:
		e.burn_s=maxf(1.25,float(e.get("burn_s",0.0)))
		e.burn_dps=maxf(amt*0.15,float(e.get("burn_dps",0.0)))

func burst(n: int,p: Vector2,strength: float,radius: float,law:=0):
	for e in around(p,radius): strike_target(n,e,p,strength,law)
	trail(n,p,p,0.34,1,radius)

func _piercing(p: Vector2, end: Vector2, width: float) -> Array:
	# 贯通光路命中段内全部目标，不需要为每束电光排序。先收集，避免击杀时增援加入当前一击。
	var hits:=[]
	var beam:=end-p
	var norm:=beam.length_squared()
	var inv:=1.0/norm if norm>0.000001 else 0.0
	var center:=(p+end)*0.5
	var reach:=sqrt(norm)*0.5+width
	for e: Dictionary in run.enemy_mgr.enemies:
		var pos: Vector2=e.pos
		var r: float=e.radius
		if center.distance_squared_to(pos)>(reach+r)*(reach+r): continue
		var rel:=pos-p
		var along_beam:=clampf(rel.dot(beam)*inv,0.0,1.0)
		if rel.distance_squared_to(beam*along_beam)>(width+r)*(width+r): continue
		if live(e) and clear_line(p,pos): hits.append(e)
	return hits

func ray(n: int,p: Vector2,q: Vector2,strength: float,width: float,law:=0) -> Vector2:
	var end:=clip(p,q)
	for e in _piercing(p,end,width): strike_target(n,e,p,strength,law)
	trail(n,p,end,0.26,2,width)
	return end

func residue(n: int,p: Vector2,r: float,span: float,power: float):
	if residues.size()>=54: residues.pop_front()
	residues.append({"n":n,"p":p,"r":r,"born":t,"until":t+span,"step":t+0.18,"power":power,"zap":-10.0})

func defer_projection(n: int,p: Vector2,strength: float,delay: float,law:=Data.DISCHARGE):
	if origins.size()>=84: return
	origins.append({"n":n,"p":p,"amp":strength,"due":t+delay,"law":law})

func conduit(n: int,p: Vector2,strength: float):
	# 距离和岩壁共同决定连通分量，同一残痕短时间内只爆一次。
	var field: Array=residues.duplicate()
	for w in wax:
		if not w.lit and t<w.until: field.append(w)
	for f in brood:
		if not f.c.has("foe") and f.kind in ["froth","spore","ink","lure"] and t>=f.start:
			field.append(f)
	for w in wires:
		if t<w.until:
			field.append({"p":w.a})
			field.append({"p":w.mark})
			field.append({"p":w.b})
	var work: Array[Vector2]=[p]
	var index:=0
	while index<work.size() and index<16:
		var a:=work[index]
		index+=1
		for spot in field:
			var q: Vector2=spot.get("pos",spot.p)
			if t-spot.get("zap",-5.0)<0.42 or q.distance_squared_to(a)>183.0**2 or not clear_line(a,q): continue
			spot.zap=t
			if spot.get("kind","")=="spore": spot.life=minf(spot.life,t-spot.start+0.02)
			ray(n,a,q,strength*0.54,35.0,Data.CONDUCT)
			burst(n,q,strength*0.77,86.0,Data.CONDUCT)
			work.append(q)
			if work.size()>=16: return

func project(n: int,source: int,p: Vector2,amp: float,law: int) -> Vector2:
	if not n in kit.live: return p
	var l: int=forge.grade[n]
	var q:=nearest_point(p,263,Vector2.from_angle(heading(n)))
	var d:=p.direction_to(q)
	if d==Vector2.ZERO: d=Vector2.from_angle(heading(n))
	var spread:=float(forge.size_scale[n])*(1.30 if law==Data.UNISON else 1.0)
	var radius:=86.0*spread
	var hold:=p
	if law==Data.CONDUCT: conduit(n,p,amp)
	if law in [Data.CARRIER,Data.RELAY]:
		var transport:=0
		for f in brood:
			if f.c.has("foe") or f.kind not in ["shade","larva","blood"] or t<f.start: continue
			if transport>=6: break
			var pos: Vector2=f.pos
			if law==Data.RELAY and clear_line(hold,pos):
				ray(n,hold,pos,amp,29.0,law)
				hold=pos
			elif law==Data.CARRIER:
				var payload:=n if Data.MAIN[n]!=Data.LIFE else source
				var spot:=nearest_point(pos,156,d)
				burst(payload,spot,amp*0.60,74,law)
				trail(payload,pos,spot,0.33)
				if Data.MAIN[payload]==Data.FIELD: residue(payload,spot,68,1.1,0.61)
			transport+=1
	# 在触发地点重新出招，沿用本体的扫掠、落地、停驻和击中判定。
	match n:
		1,3,7,17,24,25,29:
			for e in around(p,183.0*spread):
				push(e,Vector2(e.pos).direction_to(p),Vector2(e.pos).distance_to(p)*0.88,0.17)
				strike_target(n,e,p,amp*0.78,law)
			if n in [7,17,25]: residue(n,p,128.0,1.8,0.55)
			trail(n,p-d*80,p,0.41,0,radius)
		8,11,16,22,27:
			var copies:=3 if n==16 else 1
			for j in copies:
				var at:=clip(p,p+d.rotated(j*TAU/3.0)*(66.0 if copies>1 else 0.0))
				residue(n,at,radius*1.36,2.2,amp*0.51)
				burst(n,at,amp*1.16,radius,law)
		9,10,13,19:
			var rays:=4 if n in [13,19] else 3
			for j in rays:
				ray(n,p,p+d.rotated(TAU*j/rays)*234,amp,37.0,law)
			burst(n,p,amp*0.88,radius,law)
		15:
			var c:=act(n)
			c.derived=true
			c.linked=law!=Data.IDLE
			c.awakened=true
			c.manual=true
			c.amp=amp
			cast_brood(c,p,clip(p,p+d*34))
			trail(n,p-d*48,p,0.35,0,94)
		18,20:
			var c:=act(n)
			c.derived=true
			c.linked=law!=Data.IDLE
			c.amp=amp
			cast_brood(c,p,q)
		2,4,12,23:
			for side in [-1,1]:
				var delta:=d.rotated(0.55*side)*175.0*spread
				ray(n,clip(p,p-delta),p+delta,amp*1.12,58.0,law)
			trail(n,p-d*68,p+d*45,0.27,0,108)
		_:
			burst(n,p,amp*(1.75 if n in [5,21,28,30] else 1.0),radius*1.33,law)
			trail(n,p-Vector2(0,128),p,0.27,0,radius*1.2)
	return p

func update(dt: float,state):
	super.update(dt,state)
	for j in range(bloom.size()-1,-1,-1):
		if t>=bloom[j].born+bloom[j].life: bloom.remove_at(j)
	for j in range(origins.size()-1,-1,-1):
		var order: Dictionary=origins[j]
		if t<order.due: continue
		origins.remove_at(j)
		project(order.n,0,order.p,order.amp,order.law)
	for j in range(residues.size()-1,-1,-1):
		var f: Dictionary=residues[j]
		if t>=f.until or f.n not in kit.live:
			residues.remove_at(j)
			continue
		if t<f.step: continue
		f.step=t+0.38
		for e in around(f.p,f.r):
			strike_target(f.n,e,f.p,f.power)
			if kit.original(f.n) and f.n in [7,17,25,27]: slow(e,0.69,0.6)
	tick_motors(dt)

# 仅复合猎器模式由下层实现。
func grow(_n: int,_c: Dictionary,_p: Vector2,_q: Vector2,_d: Vector2,_lv: int):
	pass

func evolve_hit(_n: int,_e: Dictionary,_c: Dictionary,_p: Vector2):
	pass

func counter(_n: int,_p: Vector2):
	pass

func tick_motors(_dt: float):
	pass
