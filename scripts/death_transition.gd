extends RefCounted
## Real-time presentation of the fatal impact, after the result is recorded once.
## No global Engine.time_scale: menus and the next run never inherit slow motion.
const DURATION=1.15
const Motion=preload("res://scripts/viscous_projectile_motion.gd")
const Soft=preload("res://scripts/soft_insect.gd")
const Art=preload("res://scripts/centipede_art.gd")
const CombatArt=preload("res://scripts/combat_art.gd")
const SpiderArt=preload("res://scripts/spider_art.gd")
const Branches=preload("res://scripts/mutation_branches.gd")
var active=false
var elapsed=0.0
var base_zoom=1.0
var previous:Dictionary={}
var velocities:Dictionary={}
var particle_speeds:Array=[]
var character=""
var origin=Vector2.ZERO
var facing=Vector2.RIGHT
var impact=Vector2.LEFT
var body_points=PackedVector2Array()
var fragments:Array=[]

func observe(enemies:Array,view:Rect2):
	previous.clear()
	for e in enemies:
		if view.has_point(e.position):previous[e.uid]=e.position

func begin(game,combat_dt:float=0.0):
	if active:return
	active=true;elapsed=0;base_zoom=game.zoom
	game.radar_mode=false;game.camera_focus.clear()
	var player=game.player
	character=player.character_id
	origin=player.head
	facing=player.facing
	impact=Vector2(player.parts[0].get("impact_direction",-facing))
	if character=="centipede":
		for i in range(player.segment_count()+1):
			body_points.append(player.segment_pose(i).point)
	for i in player.parts.size():
		var at:Vector2=player.weapon_origin(i)
		if not game.body_point_visible(game.world(at),100*game.zoom):continue
		var part:Dictionary=player.parts[i]
		var core:Dictionary=game.db.asset(player.hq_weapon if i==0 else part.id)
		var texture:Texture2D=Branches.core_texture(player,core)
		if texture!=null:
			fragments.append({"at":at,"angle":float(part.angle)+PI*.5,"texture":texture,"size":player.module_size(i)})
	velocities.clear()
	if combat_dt>0:
		for e in game.combat.enemies:
			if previous.has(e.uid):velocities[e.uid]=((Vector2(e.position)-Vector2(previous[e.uid]))/combat_dt).limit_length(700)
	previous.clear()
	game.audio_system.sync_loops([])
	game.audio_system.play_event({"type":22,"position":origin,"pitch":.76,"feedback":"impact","strength":1.5,"flesh":true,"flesh_strength":1.3})
	particle_speeds.clear()
	for node in game.particle_effects.get_children():
		if node is GPUParticles2D or node is CPUParticles2D:
			particle_speeds.append({"node":weakref(node),"speed":node.speed_scale});node.speed_scale*=.14

func reset(game):
	if not character.is_empty():game.zoom=base_zoom
	active=false;elapsed=0;previous.clear();velocities.clear()
	character="";body_points.clear();fragments.clear()
	restore_particles()

func restore_particles():
	for item in particle_speeds:
		var node=item.node.get_ref()
		if is_instance_valid(node):node.speed_scale=item.speed
	particle_speeds.clear()

func advance(game,real_dt:float)->bool:
	elapsed+=maxf(0,real_dt)
	var progress=clampf(elapsed/DURATION,0,1)
	var dt=minf(real_dt,.1)*lerpf(.22,.055,progress)
	# Visual aftermath only: no new attacks, rewards, spawning or score changes.
	for e in game.combat.enemies:
		if not velocities.has(e.uid):continue
		var desired=Vector2(e.position)+Vector2(velocities[e.uid])*dt
		if desired!=e.position:
			e.position=game.combat.terrain.move(e.position,desired,float(e.get("ground_radius",e.radius))) if game.combat.terrain!=null else desired
		e.feedback_left=maxf(0,float(e.get("feedback_left",0))-dt)
		Soft.step(e,dt)
	for b in game.combat.bullets:
		b.previous=b.position;b.position+=Vector2(b.velocity)*dt;b.life-=dt;b.age+=dt
	game.combat.bullets=game.combat.bullets.filter(func(b):return b.life>0)
	for effect in game.combat.effects:
		effect.life-=dt
		if effect.kind in ["viscous_contact","egg_burst"]:Motion.advance_contact(effect,dt)
	game.combat.effects=game.combat.effects.filter(func(e):return e.life>0)
	for burst in game.combat.death_splatters:burst.life-=dt
	game.combat.death_splatters=game.combat.death_splatters.filter(func(e):return e.life>0)
	game.test_time+=dt
	game.zoom=lerpf(base_zoom,base_zoom*1.045,smoothstep(0,1,progress))
	game.camera=game.camera.lerp(game.player.head,1-exp(-3*real_dt))
	game.sync_camera_layers();game.insect_layer.sync(game,dt);game.queue_redraw()
	if elapsed<DURATION:return false
	active=false
	velocities.clear()
	restore_particles()
	return true

func has_body()->bool:
	return not character.is_empty()

func paint_body(game,canvas=null):
	if canvas==null:canvas=game
	var zoom:float=game.zoom
	var side:float=-1.0 if facing.cross(impact)<0 else 1.0
	var recoil=smoothstep(0,.10,elapsed)-smoothstep(.10,.49,elapsed)*.63
	var collapse=smoothstep(.09,.66,elapsed)
	var twitch=sin(elapsed*49.0)*(1.0-smoothstep(.08,.42,elapsed))*recoil
	var tilt=side*(collapse*.72+twitch*.17)
	var at=origin+impact*(24*recoil)+Vector2.DOWN*(13*collapse)
	var tint=Color.WHITE.lerp(Color("ffaca2"),recoil).lerp(Color("85716c"),collapse*.88)
	if character=="centipede":
		var coiled=PackedVector2Array([at])
		for i in range(1,body_points.size()):
			var link=body_points[i]-body_points[i-1]
			var curl=side*collapse*minf(2.85,float(i)*.47)
			coiled.append(coiled[-1]+link.rotated(curl+twitch*.13)*(1.0-.31*collapse))
		var tail_index=coiled.size()-1
		var tail_angle=(coiled[tail_index-1]-coiled[tail_index]).angle() if tail_index>0 else facing.angle()+tilt
		if game.body_point_visible(game.world(coiled[-1]),80*zoom):
			Art.tail(canvas,game.world(coiled[-1]),tail_angle,zoom*(1.0-.16*collapse),tail_index==0,tint)
		for i in range(tail_index,0,-1):
			var point:Vector2=game.world(coiled[i])
			var parent:Vector2=game.world(coiled[i-1])
			var direction=parent-point
			if game.body_link_visible(point,parent):
				CombatArt.stamp(canvas,"connector",(point+parent)*.5,Vector2(direction.length(),22*zoom),direction.angle(),Color("302423"))
			if not game.body_point_visible(point,96*zoom):continue
			var legs:Array=[]
			for leg in Art.Legs.resting(game.leg_phase-i*.8):
				var foot:Vector2=leg.foot.lerp(leg.root+Vector2(-14,leg.side*5),collapse)
				legs.append(Art.Legs.solve(leg.root,foot,leg.side))
			Art.segment(canvas,point,direction.angle(),zoom*(1.0-.16*collapse),0,false,false,false,0,-1,legs,[],tint)
		Art.segment(canvas,game.world(at),facing.angle()+tilt,zoom,0,true,false,false,recoil*(1.0-collapse),game.test_time,[],[],tint)
	else:
		SpiderArt.draw_fallen(canvas,game.player,game.world(at),zoom,tilt,collapse,tint)

	# The actual installed organs fly loose and come to rest with the shell.
	var flight=smoothstep(.04,.65,elapsed)
	for i in fragments.size():
		var fragment:Dictionary=fragments[i]
		var axis=(impact+Vector2.from_angle(float(i)*2.399963)*.8).normalized()
		var point=Vector2(fragment.at).lerp(at,.16*collapse)+axis*(40+i%4*19)*flight
		point.y-=sin(flight*PI)*(26+i%3*13)
		var at_screen:Vector2=game.world(point)
		if game.body_point_visible(at_screen,90*zoom):
			canvas.module_art(fragment.texture,at_screen,Vector2.ONE*fragment.size*zoom,fragment.angle+side*flight*(1.3+i%3),tint)

	var burst=smoothstep(.035,.37,elapsed)
	var flash=1.0-smoothstep(.06,.37,elapsed)
	CombatArt.stamp(canvas,"haze",game.world(origin),Vector2.ONE*(100+90*burst)*zoom,0,Color(1,.21,.17,flash*.72))
	for i in 12:
		var axis=Vector2.from_angle(float(i)*2.399963)
		var chip=origin+(axis+impact*.6)*(18+(i%5)*13)*burst
		chip.y-=sin(burst*PI)*24
		CombatArt.stamp(canvas,"rock_chip",game.world(chip),Vector2(12+i%3*5,8)*zoom,axis.angle()+burst*3,Color(.57,.25,.19,1.0-smoothstep(.43,.91,elapsed)))

func paint(game,canvas=null):
	if canvas==null:canvas=game
	if not active:return
	var progress=clampf(elapsed/DURATION,0,1)
	var size:Vector2=game.get_viewport_rect().size
	canvas.draw_rect(Rect2(Vector2.ZERO,size),Color(.10,.015,.035,smoothstep(.35,1,progress)*.24))
	var edge=smoothstep(0,.8,progress)*24
	canvas.draw_rect(Rect2(0,0,size.x,edge),Color("080808"))
	canvas.draw_rect(Rect2(0,size.y-edge,size.x,edge),Color("080808"))
