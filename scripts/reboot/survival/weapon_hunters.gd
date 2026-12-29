extends RefCounted
## 生存局一次只追来一只武器虫。突进与走位由这里控制，猎器本身的动作、预警、
## 命中和掉落仍由 Hunt 同一只虫完成。刷新读生存时钟，出招读战斗时钟。
const Prey = preload("res://scripts/reboot/hunt/hunt_prey.gd")
const Survival = preload("res://scripts/reboot/survival/survival.gd")
const Book = Prey.Book
const FIRST := 18.0
const SIZE := 1.24
const RADIUS := 37.0
const LANE := 48.0
const LOCK := 0.45
const DUEL := [1,2,4,6,11,13,15,20,21,23,26,30]
const SHOOT := [3,8,9,10,12,14,18,19,25,28,29]
var opening:=0
var encounters:=0
var previous:=0

# 先让首领出场。错过的追猎不累积，最后二十秒不再开新战。
static func slot(at: float) -> float:
	if at>=Survival.DURATION-20.0: return INF
	var round_start:=floorf(at/Survival.PERIOD)*Survival.PERIOD
	var phase:=at-round_start
	if phase>=Survival.PERIOD-26.0 and round_start<Survival.PERIOD*Survival.ROUNDS:
		return round_start+Survival.PERIOD+22.0
	if round_start>0 and phase<22.0: return round_start+22.0
	# 普通精英在整分钟出现。
	for minute: float in [60.0,120.0]:
		if absf(phase-minute)<6.0: return round_start+minute+6.0
	return at

func choose(k) -> int:
	var goal: int=k.wished()
	var tracked: bool=goal and (goal in k.route or (k.target>=0 and goal in k.Forms.TRIOS[k.target]))
	if tracked: return goal
	if encounters==0: return opening
	# 先给新搭档，再让已装武器冲到异化。满身时不强塞背包，允许同种虫再次来袭。
	var fresh: Array=range(1,31).filter(func(n): return not k.grade[n])
	if encounters%2 and fresh and k.free_socket(fresh[0])>=0:
		return goal if goal else k.pick_random(fresh)
	var pool: Array=k.live.filter(func(n): return n!=previous)
	var young:=pool.filter(func(n): return k.grade[n]<6)
	if young: return k.pick_random(young)
	if pool: return k.pick_random(pool)
	return k.focus if k.focus else opening

func _entry(r) -> Vector2:
	var spot: Vector2=r.survival._approach(r,RADIUS+3.0,394.0,false)
	if not spot.is_finite() or not r.arms.clear_line(spot,r.centipede.head,5.0):
		return Vector2.INF
	return spot

func advance(r,now: float):
	if now<r.next_quarry or not r.quarry.is_empty() or not r.loot.is_empty(): return
	r.next_quarry=slot(now)
	if now<r.next_quarry: return
	var spot:=_entry(r)
	if not spot.is_finite():
		r.next_quarry=slot(now+1.0)
		return
	var n:=choose(r.kit)
	var e:=Prey.spawn_at(r,n,spot,false,SIZE,r.centipede.head)
	e.weapon_hunter=true
	e.body_scale=SIZE
	e.radius=RADIUS
	e.tier="elite"
	e.arrival=now
	e.state="chase"
	e.attack_at=r.elapsed+(0.54 if encounters==0 else 0.31)
	e.guard_back=e.attack_at+2.75
	e.poise_window=2.7
	e.front_armor=0.68
	e.guard=5.0+minf(12.0,now/75.0)
	e.sturdy=e.guard
	e.lost=0.0
	e.bind_end=-10.0
	e.combo=0
	e.opener=false
	e.close_by=r.elapsed+1.35
	e.flank=1.0 if encounters%2==0 else -1.0
	tune(r,e)
	if now>=Survival.Director.ARMOR_START: e.carapace=5+floori(now/100.0)
	encounters+=1
	previous=n
	r.marked=n
	r.next_quarry=slot(now+(54.0 if now<360.0 else (43.0 if now<900.0 else 37.0)))
	# 经验照收，第一轮交手不被三选一截断。久战时仍可在两轮招式之间升级。
	r.wait_offer=maxf(r.wait_offer,r.elapsed+6.5)
	r.announce("精英  ·  "+e.name+"来袭     击杀缴获 "+Book.name_of(n),2.7)
	r.play_sfx("sonar")

func tune(r,e: Dictionary):
	var values: Dictionary=r.hunt.tide.values.global
	var minute: float=e.arrival/60.0
	var life: float=e.hp/e.max_hp
	var bulk:=910.0+1580.0*minute+400.0*minute*minute
	bulk*=1.0+smoothstep(0.3,2.0,minute)*lerpf(0.72,0.36,smoothstep(9,24,minute))
	e.max_hp=bulk*maxf(0.55,values.health*0.01)
	e.hp=life*e.max_hp
	e.damage=(15.0+0.87*minute)*float(values.harm)/80.0
	e.defense=(21.0+minute)*float(values.defense)*0.01
	e.speed=(203.0+minf(115.0,minute*5.0))*float(values.pace)*0.01

func _aim(r,e: Dictionary) -> bool:
	var p: Vector2=e.pos
	var head: Vector2=r.centipede.head
	var lead: Vector2=r.centipede.velocity.limit_length(270.0)
	var goal: Vector2=r.arms.clip(head,head+lead*(0.49 if e.prey in DUEL else 0.57),5.0)
	var dir:=p.direction_to(goal)
	if dir.is_zero_approx(): dir=Vector2.from_angle(e.angle)
	# 近战穿身后回斩，射手掠过侧翼拉开射距，封路型截到移动方向前方。
	var over:=clampf(Prey.REACH[e.prey]*0.60,106.0,156.0) if e.prey in DUEL else (179.0 if e.prey in SHOOT else 128.0)
	var to: Vector2=r.arms.clip(p,p+dir*minf(545.0,p.distance_to(goal)+over),RADIUS)
	if p.distance_to(to)<55.0: return false
	e.rush_from=p
	e.rush_to=to
	e.angle=dir.angle()
	e.aim=e.angle
	return true

func _rush(r,e: Dictionary) -> bool:
	if not _aim(r,e): return false
	e.state="aim_rush"
	e.wind=0.0
	e.wind_time=0.81-0.21*smoothstep(0.0,1200.0,e.arrival)
	e.attack_at=r.elapsed+e.wind_time
	e.struck=false
	r.wait_offer=maxf(r.wait_offer,e.attack_at+0.43)
	r.play_sfx("pin")
	return true

func _race(r,e: Dictionary):
	var now: float=r.elapsed
	if e.state=="aim_rush":
		# 起手跟人，边线转亮后锁定原路线，最后一段绝不追着闪避转弯。
		if e.attack_at-now>LOCK: _aim(r,e)
		if now<e.attack_at: return
		e.state="rush"
		e.hit_at=now
		e.ends=now+clampf(e.rush_from.distance_to(e.rush_to)/1440.0,0.16,0.37)
		r.play_sfx("boss_dash")
	var p: Vector2=e.pos
	var next: Vector2=e.rush_from.lerp(e.rush_to,clampf((now-e.hit_at)/(e.ends-e.hit_at),0,1))
	e.pos=r.cave.move(p,next,RADIUS)
	var head: Vector2=r.centipede.head
	if not e.struck and r.arms.gap(head,p,e.pos)<=LANE and r.arms.clear_line(p,head):
		e.struck=true
		r.hit_player(e.damage*1.38,p,"quarry")
	if now>=e.ends or e.pos.distance_to(next)>3.0:
		e.state="pursuit"
		e.combo=2 if e.hp<=e.max_hp*0.5 or e.arrival>=540.0 else 1
		e.attack_at=now+0.15

# 释放真正的猎器。连招之间重新找角度并完整预警，收招期可以安全抢攻。
func _cast(r,e: Dictionary,head: Vector2):
	e.state="windup"
	e.aim=e.pos.angle_to_point(head)
	e.angle=e.aim
	e.target=r.arms.clip(e.pos,e.pos.move_toward(head,Prey.REACH[e.prey]))
	e.wind=0.0
	e.attack_at=r.elapsed+Prey.WIND[e.prey]
	r.wait_offer=maxf(r.wait_offer,e.attack_at+0.23)

func step(r,e: Dictionary,dt: float):
	var now: float=r.elapsed
	if now<e.stagger: return
	if e.pinned_timer>0.0:
		# 高频霜棘可短暂拦停，不能让一只头目从进场到死都在原地刷新定身。
		# 定身解开时从脚下继续，不能跳过动画直接命中。
		if now>=e.bind_end+2.6: e.bind_end=now+0.42
		if now<e.bind_end:
			e.attack_at+=dt
			if now<e.guard_back: e.guard_back+=dt
			if now<e.close_by: e.close_by+=dt
			if e.state in ["rush","charge"]:
				e.hit_at+=dt
				e.ends+=dt
			return
		e.pinned_timer=0.0
	if e.state in ["aim_rush","rush"]:
		_race(r,e)
		return
	if e.state in ["windup","charge"]:
		Prey.step(e,dt,r)
		if e.state=="open":
			e.combo-=1
			e.flank=-e.flank
			if e.opener:
				e.opener=false
				e.state="flank"
				e.attack_at=now+(0.39 if e.prey in SHOOT else 0.16)
			elif e.combo>0:
				e.state="pursuit"
				e.attack_at=now+0.31
		return
	if e.state=="open" or e.state=="stun":
		if now<e.attack_at:
			if e.state=="open": e.armor_shred=maxf(e.armor_shred,0.10)
			return
		e.state="chase"
		e.combo=0
		e.opener=false
		e.close_by=now+0.8
	var p: Vector2=e.pos
	var head: Vector2=r.centipede.head
	var dist:=p.distance_to(head)
	var dir:=p.direction_to(head)
	var visible: bool=dist<610.0 and r.arms.clear_line(p,head,5.0)
	e.lost=0.0 if visible else e.lost+dt
	# 脱离视野或拐过厚墙后从通道再入场，保留残血和破甲，不补一只新的。
	if e.lost>1.8:
		var spot:=_entry(r)
		e.lost=0.0
		if spot.is_finite():
			e.pos=spot
			e.angle=spot.angle_to_point(head)
			e.state="chase"
			e.combo=0
			e.close_by=now+1.35
			e.attack_at=now+0.64
			r.play_sfx("sonar")
			return
	e.angle=rotate_toward(e.angle,dir.angle(),dt*9.5)
	var reach: float=Prey.REACH[e.prey]-4
	if visible and now>=e.attack_at:
		# 射手先开火、横移再交叉突进，布陷者先封路再扑击。拉出射程时直接追。
		var first_cast: bool=e.state=="chase" and e.prey not in DUEL and now<e.close_by
		if e.state=="flank" or (e.state=="chase" and not first_cast) or dist>reach+105.0:
			if _rush(r,e): return
		if dist<=reach and absf(angle_difference(e.angle,dir.angle()))<0.34:
			e.opener=first_cast
			if e.combo<=0: e.combo=1
			_cast(r,e,head)
			return
	var velocity:=dir
	if visible and e.state=="pursuit" and e.prey in DUEL and dist<reach*0.86:
		# 穿身后原地回头，不在转向途中倒走回虫头上，给双方的武器留出展开距离。
		velocity=Vector2.ZERO
	elif visible and e.prey in SHOOT and dist<reach*0.89:
		velocity=(dir*clampf((dist-reach*0.61)/72.0,-1,1)+dir.orthogonal()*e.flank).normalized()
	elif visible and e.prey not in DUEL and dist<reach:
		velocity=dir.orthogonal()*e.flank
	var speed: float=e.speed*(0.56 if e.slow_timer>0 else 1.0)
	e.pos=r.cave.move(p,p+velocity*speed*dt,RADIUS)
