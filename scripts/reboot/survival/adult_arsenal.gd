extends "res://scripts/reboot/survival/domain_arsenal.gd"
## 成体占一个真实挂点。一次右键可以接管正在播放的普攻，冷却、主动命中和接力各计一次。
const Adult = preload("res://scripts/reboot/survival/adult_weapon.gd")
const Strike = preload("res://scripts/reboot/survival/adult_strike.gd")
var strokes:={}
var formed_at:={}
var swings:={}

func adult_scale(n: int) -> float:
	var value:=0.0
	for m in forge.pack(n): value+=run.hunt.tide.values.gear[m].damage
	return value/300.0

func transform(seq: Array):
	# 成型时一次性停止原件，包括正在蓄力的锤、返回中的锯和队列里的异化投影。
	for m in seq:
		super.unequip(m)
		for table in [ready,auto,next_find,casts,timers,extra_cd,pulse_cd]: table.erase(m)
		if last_organ==m: last_organ=0
	if last.get("n",0) in seq: last={}
	if 6 in seq: doors.clear()
	if 7 in seq: wires.clear()
	if 8 in seq: wax.clear()
	if 9 in seq: links.clear()
	if 18 in seq: spawns.clear()
	for items in [tasks,brood,bolts,origins,bloom,motors,residues,fx,beats]:
		for i in range(items.size()-1,-1,-1):
			var item: Dictionary=items[i]
			var c: Dictionary=item.get("c",item)
			if c.get("n",0) in seq and not c.has("foe") and not item.get("enemy",false): items.remove_at(i)
	formed_at[seq[0]]=t

func relocate(n: int):
	super.relocate(n)
	if n in strokes: strokes.erase(n)

func unequip(n: int):
	super.unequip(n)
	if n not in forge.adults or forge.weapon(n)!=n: return
	for items in [origins,bloom,motors,residues]:
		for j in range(items.size()-1,-1,-1):
			if items[j].n==n: items.remove_at(j)
	if forge.adults[n].kind==Adult.MOTHER: towers.clear()

func cooldown(n: int,view: Kit=null) -> float:
	if forge!=null and n in forge.adults: return Adult.Forms.SURGE_CD
	return super.cooldown(n,view)

func left(n: int) -> float:
	return super.left(forge.weapon(n) if forge!=null else n)

func cut(n: int,time: float,key: String):
	super.cut(forge.weapon(n),time,key)

func available(n: int) -> bool:
	return not n or n in kit.hotbar

func cast(aim: Vector2) -> bool:
	var n:=kit.focus
	if n not in forge.adults: return super.cast(aim)
	if not run.active or run.paused or not aim.is_finite() or cent.is_coiling() or cent.is_dashing() or not rush.is_empty(): return false
	var w: Adult=forge.adults[n]
	if not run.evolution.ultimate(run,n,aim):
		run.actives.denied_at=t
		run.announce("%s  ·  %.1f 秒后就绪"%[w.ult,left(n)],0.65)
		return false
	kit.focus=w.root
	run.actives.casts+=1
	run.actives.last_cast=t
	run.actives.last_axis=strokes[w.root].dir
	run.actives.denied_at=-1.0
	return true

func _auto_attack():
	super._auto_attack()
	if cent.is_dashing() or cent.is_coiling() or not rush.is_empty() or t<expiry.get("windup",0.0): return
	for n in run.evolution.terminal:
		if not available(n) or t<auto.get(n,0.0) or t<next_find.get(n,0.0): continue
		if n in strokes and strokes[n].phase<1.0: continue
		var w: Adult=forge.adults[n]
		# 不继承原件的正面限制与特殊索敌。整件成体只瞄准一次。
		var aim:=pack_aim(0,origin(n),heading(n),w.reach)
		if aim.is_finite():
			start_adult(w,aim,false)
		else: next_find[n]=t+0.083

func start_adult(w: Adult,aim: Vector2,manual: bool):
	var n:=w.root
	var stroke:=Strike.new()
	strokes[n]=stroke
	var pace:=tempo(n,not manual)*1.09
	stroke.begin(run,w,aim,manual,pace)
	auto[n]=t+stroke.life+0.095
	swings[n]=int(swings.get(n,0))+1
	run.evolution.casts+=1
	if w.secret>=0:
		var triggered: Dictionary=run.evolution.triggered
		triggered[w.secret]=int(triggered.get(w.secret,0))+1

func update(dt: float,state):
	super.update(dt,state)
	if strokes.is_empty(): return
	for n in strokes.keys():
		if n not in kit.hotbar or not strokes[n].advance(state,state.evolution): strokes.erase(n)

func project(n: int,source: int,p: Vector2,amp: float,law: int) -> Vector2:
	if n not in forge.adults: return super.project(n,source,p,amp,law)
	var w: Adult=forge.adults[n]
	if not available(w.root): return p
	# 接力、满热和过载都是成体自己的余击，绝不回调任一原件的投影。
	n=w.root
	var q:=p
	var z:=w.size
	if law==Data.CONDUCT: conduit(n,p,amp)
	match w.kind:
		Adult.SPIDER,Adult.HARPOON,Adult.ABYSS,Adult.EEL:
			for e in around(p,178*z):
				push(e,Vector2(e.pos).direction_to(p),p.distance_to(e.pos)*0.68,0.16)
			burst(n,p,amp*2.14,166*z,law)
		Adult.MIRROR,Adult.LANCE,Adult.MOTHER:
			var next:=nearest_point(p,317,Vector2.from_angle(heading(n)))
			var d:=p.direction_to(next)
			if d.is_zero_approx(): d=Vector2.from_angle(heading(n))
			q=ray(n,clip(p,p-d*125),p+d*267,amp*2.33,75*z,law)
		Adult.CANNON,Adult.POD,Adult.MOTH:
			burst(n,p,amp*1.80,158*z,law)
			if law: residue(n,p,117*z,1.4,0.63*amp)
		_:
			burst(n,p,amp*2.32,191*z,law)
	if law: trail(n,origin(n),p,0.24,2,28)
	return q
