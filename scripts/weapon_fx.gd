extends RefCounted
const CombatArt=preload("res://scripts/combat_art.gd")
## Organic projectile bodies, pollen trails, split husks, and directional ink VFX.
## Presentation only; no opaque particle billboards or factory ordnance art.
const AttackShaders = preload("res://scripts/attack_shader_layer.gd")
const Feedback = preload("res://scripts/weapon_feedback.gd")
const Organic = preload("res://scripts/insect_projectiles.gd")
const DeathSplatter=preload("res://scripts/enemy_death_splatter.gd")
const Viscous = preload("res://scripts/viscous_projectiles.gd")
const ProjectileTrails = preload("res://scripts/projectile_trails.gd")
const Blast = preload("res://scripts/blast_animation.gd")
const ViscousMotion = preload("res://scripts/viscous_projectile_motion.gd")
const SkillArt = preload("res://scripts/skill_effect_art.gd")
var halo_texture: Texture2D
var clock = 0.0
var draw_count = 0
const MAX_TRANSIENTS = 180
const MAX_PROJECTILES = 280
const MAX_DETAILED_TRAILS = 96
const MAX_DETAILED_BLASTS = 16
var detailed_trails_limit = 40 if OS.has_feature("web") else MAX_DETAILED_TRAILS
var detailed_blasts_limit = 6 if OS.has_feature("web") else MAX_DETAILED_BLASTS
var detailed_deaths_limit = 12 if OS.has_feature("web") else DeathSplatter.MAX_DETAILED
const MAJOR_EFFECTS = ["hit","shield_hit","viscous_contact","egg_burst","explosion","chain","hole_birth","hole_collapse"]
var hazard_effects:Array=[]
var contact_effects:Array=[]
var major_effects:Array=[]
var minor_effects:Array=[]
var flame_owners:Dictionary={}
var detailed_blasts_left := -1
var use_mine_batches=true
var egg_visuals=preload("res://scripts/egg_visual_batch.gd").new()

func paint_mine_sprites(canvas,battle,zoom:float):
	if use_mine_batches and egg_visuals.paint_sprites(canvas,battle,zoom):return
	for mine in battle.special.mines:
		canvas.skill_module_art("mine",canvas.db.sprite(mine.data.mineSprite),canvas.world(mine.position),Vector2(22,22)*zoom,0.0,not bool(mine.get("friendly",true)))

func _init():
	halo_texture=CombatArt.texture("haze")

func glow(canvas, at: Vector2, radius: float, color: Color, alpha: float):
	canvas.draw_texture_rect(halo_texture, Rect2(at-Vector2.ONE*radius, Vector2.ONE*radius*2), false, Color(color, clampf(alpha,0,1)*0.82))

func visible(canvas, at: Vector2, margin: float = 220.0) -> bool:
	return canvas.get_viewport_rect().grow(margin).has_point(canvas.world(at))

func effect_visible(canvas,effect:Dictionary,zoom:float)->bool:
	var margin=maxf(48,float(effect.get("radius",0))*zoom+24)
	var rect=canvas.get_viewport_rect().grow(margin)
	var start:Vector2=canvas.world(effect.position)
	if effect.has("curve") and not effect.curve.is_empty():
		var curve_bounds=Rect2(start,Vector2.ZERO)
		for point in effect.curve:curve_bounds=curve_bounds.expand(canvas.world(point))
		return rect.intersects(curve_bounds.grow(1))
	if effect.has("end"):
		var finish:Vector2=canvas.world(effect.end)
		# Beams can cross the viewport with both endpoints outside it.
		return rect.intersects(Rect2(start,Vector2.ZERO).expand(finish).grow(1))
	return visible(canvas,effect.position,maxf(440,margin))

# Pure geometry shared with regression checks: the tail always trails velocity.
static func gatling_geometry(bullet: Dictionary, zoom: float) -> Dictionary:
	var axis = Vector2(bullet.velocity).normalized()
	var travelled = Vector2(bullet.position).distance_to(bullet.get("origin",bullet.previous))
	var length = minf(30.0,travelled)*zoom
	return {"axis":axis,"tail":-axis*length,"tip":axis*3.5*zoom}

func paint_gatling(canvas, bullet: Dictionary, zoom: float):
	# Compatibility entrypoint shares the generated stinger route.
	paint_projectile(canvas,bullet,clock,zoom)

func paint_projectile(canvas, bullet: Dictionary, time: float, zoom: float):
	if not visible(canvas,bullet.position):return
	canvas=AttackShaders.route(canvas,Organic.family(bullet),not bool(bullet.get("friendly",true)))
	var layer=canvas.owner_layer if canvas is AttackShaders.Painter else null
	if layer!=null and layer.use_flight_batch and layer.batch_flights_this_frame and not layer.trace_commands and bool(bullet.get("friendly",true)) and draw_count<detailed_trails_limit and not SkillArt.FLIGHT_WAKES.has(Organic.family(bullet)):
		var state:Dictionary=bullet.get("projectile_trail",{})
		var body=Organic.flight_stamp(bullet,zoom,time)
		if not state.is_empty() and not body.is_empty():
			var origin:Vector2=layer.flight_origin if layer.flight_projection_ready else canvas.world(Vector2.ZERO)
			var scale_factor:float=layer.flight_scale if layer.flight_projection_ready else origin.distance_to(canvas.world(Vector2.RIGHT))
			if scale_factor>.0001 and layer.flight_batch.enqueue(canvas,state,ProjectileTrails.prepare_gpu_mesh(state,zoom,scale_factor),origin,scale_factor,body,"projectile"):
				draw_count+=1;return
	if layer!=null and layer.use_flight_batch and layer.batch_flights_this_frame and bool(bullet.get("friendly",true)):layer.flight_batch.interrupt(canvas)
	# Draw the independent trail first so its head is tucked under the body.
	# Incoming hazards keep their direction cue even after the friendly FX cap.
	if not bool(bullet.get("friendly",true)) or draw_count<MAX_PROJECTILES:
		if bool(bullet.get("friendly",true)) and draw_count>=detailed_trails_limit:
			ProjectileTrails.paint_simple(canvas,bullet,zoom)
		else:ProjectileTrails.paint_shot(canvas,bullet,zoom,time)
		if bool(bullet.get("friendly",true)):draw_count+=1
	Organic.paint(canvas,bullet,zoom,time)

func paint_death_splatters(canvas, bursts: Array, zoom: float):
	var visible_deaths=0
	for burst in bursts:
		if visible(canvas,burst.position,float(burst.radius)*4.0*zoom):visible_deaths+=1
	# Older stains go underneath recent jets. Offscreen deaths spend no detail.
	for burst in bursts:
		if not visible(canvas,burst.position,float(burst.radius)*4.0*zoom):continue
		DeathSplatter.paint(canvas,burst,zoom,visible_deaths<=detailed_deaths_limit)
		visible_deaths-=1

func paint(canvas, battle, time: float, zoom: float):
	clock = time
	if battle.get("mutation_weapons")!=null:battle.mutation_weapons.paint(canvas,time,zoom)
	if "projectile_trails" in battle:
		for trail in battle.projectile_trails:
			if visible(canvas,trail.position,ProjectileTrails.MAX_DISTANCE*zoom):
				ProjectileTrails.paint(AttackShaders.route(canvas,str(trail.fx_family),not bool(trail.friendly)),trail,zoom,time)
	# Culling/budget only affects embellishment; gameplay bullets are always drawn.
	var drawn = 0
	detailed_blasts_left = detailed_blasts_limit
	flame_owners.clear()
	# Stable priority order without repeated filters or Dictionary membership
	# searches. Each effect is classified once, regardless of hostile beam count.
	order_effects(battle.effects)
	if canvas is Node2D:
		var layer=canvas.get_meta(&"attack_shader_layer",null)
		if layer!=null and layer.use_muzzle_batch:
			var muzzles=0
			for effect in minor_effects:
				if effect.kind=="muzzle" and visible(canvas,effect.position,440):muzzles+=1
				if muzzles>=12:break
			layer.batch_muzzles_this_frame=muzzles>=12
	for bucket in [hazard_effects,contact_effects,major_effects,minor_effects]:
		for effect in bucket:
			var hazard=not effect.get("friendly",true) and effect.kind in ["chain","flame"]
			if not hazard and drawn >= MAX_TRANSIENTS: break
			if not effect_visible(canvas,effect,zoom): continue
			if effect.kind not in ["stone_chips","muzzle","hit","shield_hit","explosion","chain","flame","emp","mine_arm","hole_birth","hole_collapse","viscous_contact","egg_burst"]: continue
			if effect.kind=="flame":
				var owner=str(effect.get("owner",""))
				if flame_owners.has(owner):continue
				flame_owners[owner]=true
			if not hazard:drawn += 1
			paint_effect(canvas,effect,zoom)
	detailed_blasts_left = -1
	for hole in battle.special.black_holes:
		if visible(canvas,hole.position,300): paint_hole(canvas,hole,zoom)
	if use_mine_batches and egg_visuals.paint_markers(canvas,battle,zoom,clock,halo_texture):return
	for mine in battle.special.mines:
		if not visible(canvas,mine.position): continue
		var at=canvas.world(mine.position)
		var pulse=0.5+0.5*sin(clock*6+mine.position.x)
		var mine_canvas=AttackShaders.route(canvas,"mine",not bool(mine.get("friendly",true)))
		CombatArt.stamp(mine_canvas,"skill_arm_c",at,SkillArt.MINE_MARKER_SIZE*zoom,
			clock*.42+mine.position.x*.02,Color(1,1,1,.42+pulse*.36))
		glow(mine_canvas,at,12*zoom,Feedback.PROFILES.mine.accent,0.55)

func order_effects(effects:Array):
	hazard_effects.clear();contact_effects.clear();major_effects.clear();minor_effects.clear()
	for effect in effects:
		if not effect.get("friendly",true) and effect.kind in ["chain","flame"]:
			hazard_effects.append(effect)
		elif effect.kind in ["hit","shield_hit"]:
			contact_effects.append(effect)
		elif effect.kind in MAJOR_EFFECTS:
			major_effects.append(effect)
		else:
			minor_effects.append(effect)

func take_blast_detail() -> bool:
	if detailed_blasts_left == 0:
		return false
	if detailed_blasts_left > 0:
		detailed_blasts_left -= 1
	return true

func paint_effect(canvas, effect: Dictionary, zoom: float):
	if effect.kind=="stone_chips":
		var age=.38-float(effect.life)
		var fade=clampf(float(effect.life)/.16,0,1)
		for i in 5:
			var seed=int(effect.seed)+i*31
			var speed=35.0+float(seed%47)
			var direction=Vector2(effect.direction).rotated(float(seed%21-10)*.12)
			var point=canvas.world(effect.position)+(direction*speed*age+Vector2(0,90*age*age))*zoom
			var size=float(effect.size)*(0.7+float(seed%5)*.15)*zoom
			var axis=Vector2.from_angle(seed+age*7)*size
			var triangle=PackedVector2Array([point+axis,point+axis.rotated(2.2),point+axis.rotated(4.1)*.7])
			CombatArt.stamp(canvas,"rock_chip",point,Vector2.ONE*size*3.0,seed+age*7,Color(1,1,1,fade))
		return
	canvas=AttackShaders.route(canvas,str(effect.get("fx_family","tesla" if effect.kind=="chain" else ("emp" if effect.kind in ["emp","shield_hit"] else "impact"))),not bool(effect.get("friendly",true)))
	if effect.kind=="muzzle" and canvas is AttackShaders.Painter and canvas.owner_layer!=null and canvas.owner_layer.use_muzzle_batch and canvas.owner_layer.batch_muzzles_this_frame and not canvas.owner_layer.trace_commands:
		if canvas.owner_layer.muzzle_batch.enqueue(canvas,effect,zoom,halo_texture):return
	var key = str(effect.get("fx_family", "tesla" if effect.kind=="chain" else ("emp" if effect.kind in ["emp","shield_hit"] else "impact")))
	var style = Feedback.profile(key)
	if not effect.get("friendly",true):
		style=style.duplicate();style.color=Organic.DANGER;style.accent=Organic.DANGER_EDGE
	var at = canvas.world(effect.position)
	var duration := float(effect.get("fx_duration", 0.65 if effect.kind in ["explosion", "hole_collapse"] else 0.15))
	var age := clampf(duration-float(effect.life),0,duration)
	var progress := age/maxf(duration,0.001)
	var fade = pow(1-progress,1.3)
	var alpha = 1.0
	var origin := Vector2(effect.position)
	var seed := origin.x*0.03+origin.y*0.017
	match effect.kind:
		"viscous_contact":
			paint_viscous_contact(canvas,at,effect,progress,zoom)
		"explosion", "egg_burst":
			var phase := 1.0 - clampf(float(effect.life) / ViscousMotion.EGG_BURST, 0.0, 1.0) if effect.kind == "egg_burst" else progress
			Blast.paint(canvas, at, effect, phase, zoom, style.color, take_blast_detail())
		"muzzle":
			var muzzle_size=(24+style.weight*14)*clampf(float(effect.get("visual_scale",1.0)),.55,1.0)*zoom
			CombatArt.stamp(canvas,"streak",at+Vector2(effect.direction)*muzzle_size*.25,Vector2(muzzle_size,muzzle_size*.46),Vector2(effect.direction).angle(),Color(1,1,1,fade))
			return
		"chain":
			var reach := 1.0 if progress < .64 else pow((1.0 - progress) / .36, .75)
			var target: Vector2 = canvas.world(effect.end)
			SkillArt.beam(canvas, at, at.lerp(target, reach), zoom*float(effect.get("beam_scale",1.0)), progress, clock,
				key, bool(effect.get("friendly", true)))
		"flame": paint_flame(canvas,effect,style,alpha,zoom)
		"hit", "shield_hit":
			var layer=canvas.owner_layer if canvas is AttackShaders.Painter else null
			if layer==null or not layer.use_contact_stream or not layer.contact_stream.enqueue(layer.foreground_painter,effect,at,progress,fade,zoom):paint_contact(canvas,at,effect,style,progress,fade,zoom)
		"emp":
			CombatArt.stamp(canvas,"skill_wrap",at,Vector2(19,14)*zoom,seed,Color(style.color,fade*.65))
		"hole_collapse":
			SkillArt.vortex(canvas, at, clampf(float(effect.radius), 18.0, 180.0) * zoom,
				progress, clock, seed, bool(effect.get("friendly", true)), take_blast_detail())
		"mine_arm":
			SkillArt.arm(canvas, at, zoom, progress, seed, bool(effect.get("friendly", true)))
		"hole_birth":
			SkillArt.vortex_birth(canvas, at, float(effect.radius) * zoom, progress,
				seed, bool(effect.get("friendly", true)))

func paint_contact(canvas, at: Vector2, effect: Dictionary, style: Dictionary, progress: float, fade: float, zoom: float):
	# Mandatory contact artwork is above friendly trails/muzzles and below hazards.
	if canvas is AttackShaders.Painter and canvas.owner_layer!=null:
		canvas=canvas.owner_layer.foreground_painter
	canvas.draw_set_transform(Vector2.ZERO)
	var key=str(effect.get("fx_family","impact"))
	var sprite="shield_impact" if effect.kind=="shield_hit" else {"rocket":"larva_impact","drone":"larva_impact","parasite":"parasite_impact","gatling":"slime_impact","shotgun":"slime_impact","cannon":"slime_impact","flame":"slime_impact","toxin":"slime_impact","boneblade":"slash","rail":"skill_discharge","tesla":"skill_discharge","emp":"skill_wrap","sonic":"sonic_wave","blackhole":"skill_void_b"}.get(key,"impact")
	var axis=Vector2(effect.get("direction",Vector2.RIGHT)).normalized()
	var normal=Vector2(effect.get("normal",-axis)).normalized()
	var size=maxf(44.0 if key in ["rocket","drone","parasite"] else 34.0,float(effect.radius)*2.8*zoom)
	var alpha=fade * (1.0 - smoothstep(0.18, 0.68, progress))
	var tint=Color.WHITE if effect.get("friendly",true) else Color("ffb1c3")
	tint.a=alpha
	# A brief contact mark stays on the hull. The longer motion comes from
	# the independent spray below, including contacts that also produce a blast.
	var shell_impact: bool = effect.kind!="shield_hit" and key in Blast.SHELL_FAMILIES
	if not shell_impact:
		CombatArt.stamp(canvas,sprite,at+normal*size*.12,Vector2.ONE*size*.77,axis.angle(),tint)
	if progress<.38:
		var flash_size := maxf(21.0,size*.60) if shell_impact else maxf(7.0,size*.22)
		CombatArt.stamp(canvas,"glint",at,Vector2.ONE*flash_size,axis.angle(),Color(1,1,1,1.0-progress/.38))
	paint_contact_particles(canvas,at,effect,style,progress,zoom)

func paint_contact_particles(canvas,at:Vector2,effect:Dictionary,style:Dictionary,progress:float,zoom:float):
	# A few moving atlas cutouts, shared by every projectile and beam contact.
	# Shell chips and sap travel out of the struck surface; no per-particle nodes.
	var key=str(effect.get("fx_family","impact"))
	var shielded=effect.kind=="shield_hit"
	var shell=key in ["rocket","drone","parasite","flak","nuke","mine","boneblade"] and not shielded
	var electric=key in ["rail","tesla","emp","sonic","blackhole"] or shielded
	var normal=Vector2(effect.get("normal",-Vector2(effect.get("direction",Vector2.RIGHT)))).normalized()
	if normal.length_squared()<.001:normal=Vector2.LEFT
	var origin := Vector2(effect.position)
	var seed=origin.x*.017+origin.y*.031+float(effect.get("target_id",0))*.73
	var fade=pow(maxf(0,1-progress),1.15)
	var travel=1-pow(1-progress,2)
	var extent=clampf(float(effect.get("radius",8))*2.4*zoom,18,46)
	var pigment=style.color.lerp(Color("e8e4d8"),.24)
	if shielded:pigment=Color("92d9e2")
	if not effect.get("friendly",true):pigment=Color("ed869e")
	var count=4 if shell else 3
	for i in count:
		var spread=lerpf(-1.2,1.2,float(i)/maxi(1,count-1))+sin(seed+i*2.7)*.16
		var direction=normal.rotated(spread)
		var reach=(4+extent*(.45+.3*sin(seed+i*4.1)**2)*travel)
		var point=at+direction*reach+normal.orthogonal()*sin(seed+i)*progress*5
		var chip_size=clampf((4.8 if shell else 3.8)*zoom,2.5,6.2)*(1-progress*.45)
		var tint=Color("e8e4d8") if shell and i%2==0 else pigment
		tint.a=fade
		CombatArt.stamp(canvas,"shard" if shell else "streak",point,Vector2(chip_size*1.55,chip_size*(.8 if shell else .5)),direction.angle()+progress*(2 if i%2==0 else -2),tint)
	# The initial pale pinprick reads on both charcoal bugs and grey rock.
	if progress<.3:
		var flash=1-progress/.3
		CombatArt.stamp(canvas,"glint",at,Vector2.ONE*clampf(extent*.52,10,20)*(.7+.3*flash),seed,Color(1,1,1,flash))
	if electric:
		var echo := "sonic_wave" if key == "sonic" and not shielded else "crescent"
		var center: Vector2 = at + normal * extent * (.15 + travel * .31)
		CombatArt.stamp(canvas, echo, center, Vector2(.47,.72)*extent,
			normal.angle()+PI, Color(pigment,fade*.65))
	elif shell:
		for i in 2:
			var direction=normal.rotated((-.65 if i==0 else .65)+sin(seed)*.12)
			var point=at+direction*(5+extent*travel*.65)
			CombatArt.stamp(canvas,"glint",point,Vector2.ONE*clampf(4*zoom,2.5,5.0),seed+i,Color(pigment,fade*.8))

func paint_flame(canvas, effect: Dictionary, style: Dictionary, alpha: float, zoom: float):
	var curve:PackedVector2Array=effect.get("curve",PackedVector2Array())
	if curve.is_empty():
		curve=preload("res://scripts/flame_whip.gd").advance({"clock":clock},effect.position,Vector2(effect.position).direction_to(effect.end),Vector2(effect.position).distance_to(effect.end),0)
	var release=clampf(float(effect.life)/.11,0,1)
	preload("res://scripts/flame_whip.gd").paint(canvas,curve,zoom,style.color,style.accent,alpha*release,lerpf(.2,1.0,release))
	return

func paint_hole(canvas, hole: Dictionary, zoom: float):
	canvas=AttackShaders.route(canvas,"blackhole",not bool(hole.get("friendly",true)))
	var at:Vector2=canvas.world(hole.position)
	var heading := Vector2(hole.position).x * .03 + Vector2(hole.position).y * .017
	SkillArt.vortex(canvas, at, clampf(float(hole.radius), 18.0, 180.0) * zoom,
		-1.0, clock, heading, bool(hole.get("friendly", true)))

func paint_viscous_contact(canvas,at:Vector2,effect:Dictionary,progress:float,zoom:float):
	var kind=str(effect.get("organic_family","mucus"))
	var heading=Vector2(effect.get("direction",Vector2.RIGHT)).angle()
	var size=clampf(float(effect.get("radius",8.0))*2.2,14.0,34.0)*zoom
	var fade=clampf(float(effect.life)/0.14,0.0,1.0)
	if kind=="egg":
		# The planted egg strains just before rupture.
		var strain := smoothstep(0.38, 0.74, progress) * sin(progress * 48.0)
		Viscous.stamp(canvas,"egg",at,Vector2(size*(.91+.07*strain),size*(1.10-.08*strain)),heading+strain*.09,1.0)
	elif kind=="larva":
		CombatArt.stamp(canvas,"puddle",at,Vector2(size,size*.55),heading,Color(1,1,1,fade*.65))
	elif kind!="tongue":
		Viscous.stamp(canvas,"mucus_splat",at,Vector2(size,size*0.72),heading,fade*0.84)
