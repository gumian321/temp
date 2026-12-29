extends "res://scripts/reboot/survival/apex_arsenal.gd"
## 领域独立计时，奥义在成体的落点帧触发。即便倒序嵌合，所有效果仍只记到这一件兵器上。
var pulses:={}
var finishers:={}
var web_count:=0
var feast:=0
var towers:=[]
var total_fired:=0

func domain(n: int,i: int,target: Vector2,ult: bool):
	var p:=origin(n)
	var d:=p.direction_to(target)
	if d==Vector2.ZERO: d=cent.facing
	var q:=target if ult else nearest_point(p,388,d)
	var strength: float=(3.65 if ult else 1.0)*(1.0+run.survival.slain*0.12)
	if ult:
		finishers[i]=int(finishers.get(i,0))+1
		total_fired+=1
		run.clear_enemy_bullets_in_radius(q,375.0)
	else:
		pulses[i]=int(pulses.get(i,0))+1
	match i:
		-1:
			# 自由奥义强化自身动作，第二因子在连续命中的第一段发动。
			return
		0:
			for e in around(q,528 if ult else 277):
				push(e,Vector2(e.pos).direction_to(q),q.distance_to(e.pos)*0.72,0.31)
				strike_target(n,e,q,strength,Data.CRUSH)
				if e.hp<=0: web_count+=1
			if ult or web_count>=3:
				web_count=0
				for j in (3 if ult else 1): defer_projection(n,q,strength*1.3,0.28+0.24*j)
				_spiral(n,q,12,430,34,strength,0.0,Data.DISCHARGE)
		1:
			for j in 4: _hook_row(n,p,d.rotated(PI*j/2),581,103)
			for e in around(p,518 if ult else 340):
				if not e.has("prey") and e.tier=="fodder" and e.hp<e.max_hp*0.5:
					strike_target(n,e,p,8.0+e.hp/20.0,Data.CRUSH)
			if ult:
				defer_projection(n,p,strength*1.5,0.28)
				defer_projection(n,p,strength*1.5,0.59)
				_spiral(n,p,8,497,81,strength,0.0,Data.CRUSH)
		2:
			var caught:=0
			for j in range(run.enemy_mgr.enemy_bullets.size()-1,-1,-1):
				var b: Dictionary=run.enemy_mgr.enemy_bullets[j]
				if b.get("piercing",false) or p.distance_squared_to(b.pos)>(610.0 if ult else 275.0)**2: continue
				caught+=1
				run.enemy_mgr.enemy_bullets.remove_at(j)
			if caught:
				run.evolution.charge(run,mini(54,caught*9))
				run.evolution.net.block(run,n,p)
				_spiral(n,p,mini(24,caught*4),462,21,1.8+0.12*caught,0.0,Data.REBOUND)
			if ult:
				for e in around(p,711):
					if e.tier not in ["guardian","boss"]: e.pinned_timer=maxf(e.pinned_timer,1.8)
				for k in 6: defer_projection(n,clip(p,p+d.rotated(k*TAU/6)*240),strength,1.47+k*0.059,Data.REBOUND)
				burst(n,p,strength,519,Data.REBOUND)
		3:
			for j in (8 if ult else 1):
				var point:=clip(p,p+d.rotated(j*TAU/8)*255) if ult else q
				defer_projection(n,point,strength,0.12*j)
				for k in 4:
					var end:=ray(n,point,point+Vector2.from_angle(k*PI/2)*277,1.23,41,Data.DISCHARGE)
					if ult: residue(n,end,88,1.95,0.89)
		4:
			residue(n,p,107,3.0,1.16)
			if ult:
				for j in range(-2,3):
					var center:=clip(p,q+d.orthogonal()*j*115)
					defer_projection(n,center,strength,0.21+0.06*absf(j))
					trail(n,p,center,0.37,0,96)
				for f in residues:
					if f.n==n: burst(n,f.p,2.7,f.r,Data.CONDUCT)
			else: conduit(n,q,1.5)
		5:
			var before:=feast
			for e in around(q,466 if ult else 201):
				push(e,Vector2(e.pos).direction_to(q),e.pos.distance_to(q)*0.90,0.20)
				strike_target(n,e,q,strength*(1.1+minf(2.0,0.012*feast)),Data.CRUSH)
				if e.hp<=0: feast+=1
			var limit:=minf(0.48,0.18+0.001*feast)
			if feast>before: cent.protect(minf(12.0,1.3*(feast-before)),1200.0,limit)
			if ult:
				for j in 2: defer_projection(n,q,strength*2.0,0.2+j*0.26)
				_spiral(n,q,16,485,22,strength,0.0,Data.CRUSH)
		6:
			var points: Array[Vector2]=[]
			for j in 3:
				var at:=clip(p,p+Vector2.from_angle(t*3.1+j*TAU/3.0)*196)
				points.append(at)
				var m:=_motor(n,at,d,0.78,"orbit",196,1.44,3)
				m.angle=t*3.1+j*TAU/3.0
			if ult:
				for j in 3: ray(n,points[j],points[(j+1)%3],strength*1.94,82,Data.CRUSH)
				for e in around(p,587): push(e,Vector2(e.pos).direction_to(p),209.0,0.23)
		7:
			# 虫母直接放出小型追猎虫。击杀处生出弩台，不再给原幼虫巢创建一次施放。
			var amount:=24 if ult else 6
			for j in amount:
				_motor(n,p,Vector2.from_angle(t+TAU*j/amount),1.83,"leaf",34,1.63,42)
			if ult:
				for j in 3:
					var center:=clip(p,p+d.rotated(TAU*j/3)*223)
					for e in around(center,222):
						push(e,Vector2(e.pos).direction_to(center),e.pos.distance_to(center)*0.92,0.22)
					defer_projection(n,center,strength*2.1,0.22,Data.CRUSH)
			for point in towers.duplicate(): _spiral(n,point,4,228,37,1.57,0.0,Data.RELAY)
			towers.clear()
		8:
			residue(n,q,171,2.4,1.43)
			for e in around(q,497):
				push(e,Vector2(e.pos).direction_to(q),97.0,0.18)
				e.moth_until=t+2.0
			if ult:
				for f in residues:
					if f.n==n: burst(n,f.p,3.19,f.r,Data.CONDUCT)
				for j in 20: _motor(n,p,Vector2.from_angle(TAU*j/20.0),1.33,"leaf",46,2.14,20)
				cent.protect(cent.max_hp*0.35,8)
		9:
			for j in (6 if ult else 3):
				var axis:=d.rotated(j*TAU/6.0)
				var a:=clip(q,q-axis*266)
				var b:=ray(n,a,q+axis*280,strength,71,Data.DISCHARGE)
				trail(n,a,b,0.42,0,129)
				_spiral(n,b,6 if ult else 2,352,24,strength*0.62,t+j,Data.DISCHARGE)

func strike_target(n: int,e: Dictionary,p: Vector2,strength: float,law:=0):
	if n not in forge.adults:
		super.strike_target(n,e,p,strength,law)
		return
	var w=forge.adults[n]
	if not available(w.root) or not live(e) or not run.active: return
	var before: float=e.hp
	var amount: float=BITE*strength*w.strength*cent.stats.damage*w.damage_scale
	var plate:=e.has("carapace")
	run.last_attack_origin=p
	run.damage_enemy(e,amount,"breakthrough" if law else "graft_adult",0,1.0,false)
	bonus_hits+=1
	if law:
		relay_damage+=before-maxf(0,e.hp)
		run.evolution.hits+=1
		if plate and not e.has("carapace"): run.evolution.hot_hits+=1
	n=w.root
	if n not in metrics: act(n)
	metrics[n].auto+=before-maxf(0,e.hp)
	metrics[n].hits+=1
	if e.hp<=0:
		metrics[n].kills+=1
		run.evolution.molt_kills+=1
		if w.secret==7 and towers.size()<8: towers.append(e.pos)
	elif law==Data.REBOUND: slow(e,0.68,1.1)
