extends RefCounted
## 活着且仍带铜甲的先锋才能引爆地刺。共用首领地火的预警、命中边界和冲刺闪避。
const START:=720.0
var next:=START
var aimed:=0
var broken:=0
var released:=0
var hits:=0

func step(r,s,now: float):
	for j in range(s.hazards.size()-1,-1,-1):
		var h: Dictionary=s.hazards[j]
		if not h.has("plated") or h.fired: continue
		var foe: Dictionary=h.plated
		if foe.is_empty() or foe.hp<=0 or not foe.has("carapace") or foe.get("away",false):
			s.hazards.remove_at(j)
			broken+=1
		elif r.elapsed>=h.start+h.wind:
			released+=1
	if now<next or s.tide.resting>0 or r.forge.samples: return
	next=now+0.36
	var body=r.centipede
	var head: Vector2=body.head
	var closest:=535.0*535.0
	var owner:={}
	for e: Dictionary in r.enemy_mgr.enemies:
		if not e.has("carapace") or not r.arms.live(e) or e.has("prey"): continue
		var d:=head.distance_squared_to(e.pos)
		if d>=closest or not r.arms.clear_line(e.pos,head): continue
		closest=d
		owner=e
	if not owner: return
	var late:=smoothstep(START,1740.0,now)
	var velocity: Vector2=body.velocity.limit_length(274.0)
	var wind:=lerpf(1.06,0.76,late)
	var point: Vector2=r.arms.clip(head,head+velocity*wind*0.62,8.0)
	var arms:=2 if now>=1260 and head.distance_to(point)>66 else 1
	for i in arms:
		var spot:=point if i==0 else head
		s.hazards.append({"shape":"fire","a":spot,"b":spot,"index":1,"r":80.0+26.0*late,
			"source":"copper_spike","plated":owner,"power":28.0+29.0*late,
			"start":r.elapsed+0.12*i,"wind":wind,"duration":0.28,"fired":false,"hit":false,"hit_segs":{}})
		aimed+=1
	owner.spike_until=r.elapsed+wind
	if aimed==1:
		s.priority(r,"铜甲蓄刺  ·  击碎发亮的铜甲，或撤出红区",3.4)
	r.arms.flash("fork",owner.pos,0.35,{"n":9,"to":point,"seed":owner.uid})
	next=now+lerpf(4.9,2.65,late)
