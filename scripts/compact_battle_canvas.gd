extends Node2D
## H5 world submission. Terrain keeps its retained mesh, while sprites,
## effects and world instruments share one ordered atlas draw.
const Batch=preload("res://scripts/compact_canvas.gd")
const Art=preload("res://scripts/combat_art.gd")
const Brood=preload("res://scripts/brood_theme.gd")
const Encounters=preload("res://scripts/encounter_art.gd")
const Body=preload("res://scripts/centipede_art.gd")
const Spider=preload("res://scripts/spider_art.gd")
const Segments=preload("res://scripts/segment_feedback.gd")
const Ink=preload("res://scripts/blue_ink.gd")
const Branches=preload("res://scripts/mutation_branches.gd")
const Objects=preload("res://scripts/organic_world_objects.gd")
const Controls=preload("res://scripts/insect_attack_fx.gd")

class Painter extends Batch:
	var game
	var db:
		get:return game.db
	func world(at:Vector2)->Vector2:return game.world(at)
	func get_viewport_rect()->Rect2:return game.get_viewport_rect()
	func module_art(texture:Texture2D,at:Vector2,bounds:Vector2,angle:float=0.0,tint:Color=Color.WHITE):
		if texture==null:return
		var extent=Ink.fitted_size(texture,bounds)
		draw_set_transform(at,angle)
		draw_texture_rect(texture,Rect2(-extent*.5,extent),false,tint)
		draw_set_transform(Vector2.ZERO)
	func skill_module_art(_family:String,texture:Texture2D,at:Vector2,bounds:Vector2,angle:float=0.0,hostile:bool=false):
		module_art(texture,at,bounds,angle,Color("ff9aa9") if hostile else Color.WHITE)

var game
var painter=Painter.new()

func setup(owner_game):
	game=owner_game
	painter.game=game

func _draw():
	if game.run==null or game.radar_mode or game.screen not in ["game","pause","result","rewards"]:return
	painter.begin(self)
	var zoom:float=game.zoom
	var clock:float=game.test_time
	var view:Rect2=game.get_viewport_rect()
	var battle=game.combat
	battle.mutation_weapons.paint_ground(painter,clock,zoom)
	game.weapon_fx.paint_death_splatters(painter,battle.death_splatters,zoom)
	for node in game.run.map_director.nodes.values():
		if node.has("center_sprite"):Objects.nest(painter,node.position,zoom,clock)
	if game.run.mode.get("class") in ["SDestroyModeManager","SProtectModeManager"] and not game.run.director.station_destroyed:
		Objects.nest(painter,Vector2.ZERO,zoom,clock,game.run.mode.get("class")=="SProtectModeManager")
	for enemy:Dictionary in battle.enemies:
		paint_actor(enemy,view,zoom,clock)
	for pack in game.run.recycled_packs:
		Objects.pod(painter,game.world(pack.position),32*zoom*(1-clampf((float(pack.age)-1)/.25,0,1)),clock,Color("ff508d"),true)
	var radar=game.tactical_radar.map_bounds().grow(8)
	game.native_visuals.paint_ground_packs(painter,battle,clock,zoom)
	game.fragment_art.paint(game,painter)
	paint_player(view,zoom,clock)
	game.native_visuals.paint_drones(painter,battle,clock,zoom,game.db)
	game.weapon_fx.paint_mine_sprites(painter,battle,zoom)
	game.weapon_fx.draw_count=0
	for bullet:Dictionary in battle.bullets:
		if bullet.friendly:game.weapon_fx.paint_projectile(painter,bullet,clock,zoom)
	game.weapon_fx.paint(painter,battle,clock,zoom)
	Controls.paint(painter,battle.insect_controls,zoom)
	Controls.paint_released(painter,battle.insect_control_system.released,zoom)
	Segments.paint(painter,battle,zoom)
	game.native_visuals.paint_pickups(painter,battle,clock,zoom,radar)
	for bullet:Dictionary in battle.bullets:
		if not bullet.friendly:game.weapon_fx.paint_projectile(painter,bullet,clock,zoom)
	game.enemy_health_layer.paint(painter)
	game.segment_damage_layer.paint(painter)
	game.encounter_feedback.paint(painter)
	game.draw_objective_arrows(painter)
	game.death_transition.paint(game,painter)
	painter.finish()

func paint_actor(enemy:Dictionary,view:Rect2,zoom:float,clock:float):
	var extent=Brood.extent(enemy)*zoom
	var flash=clampf(float(enemy.get("feedback_left",0))/.095,0,1)
	var position=Vector2(enemy.position)+Vector2(enemy.get("feedback_kick",Vector2.ZERO))*flash
	var at:Vector2=game.world(position)
	if not view.grow(extent+90).has_point(at):return
	if enemy.kind=="Asteroid":
		preload("res://scripts/charcoal_art.gd").rock(painter,enemy,at,zoom,game.db)
		return
	if enemy.kind=="ContainerObject":
		Objects.container(painter,enemy,at,zoom,clock)
		return
	var tint=Color.WHITE.lerp(Color("ff788b"),flash*.7)
	if enemy.get("role","")=="friendly":tint=tint.lerp(Color("81d8b6"),.35)
	if enemy.get("cloaked",false):tint.a=.3
	if float(enemy.get("warp",0))>0:tint.a*=.45
	if Brood.eligible(enemy):
		# Insect artwork faces up. Combat angles use right as zero.
		var heading=float(enemy.angle)+PI*.5+sin(clock*11.0+int(enemy.uid))*.035
		var texture=Encounters.actor_texture(enemy)
		if texture==null:texture=Brood.texture("enemy_"+Brood.species(enemy))
		painter.module_art(texture,at,Vector2.ONE*extent,heading,tint)
	else:Art.stamp(painter,"shard",at,Vector2.ONE*float(enemy.radius)*2*zoom,float(enemy.angle),tint)
	for gun:Dictionary in enemy.guns:
		var texture:Texture2D=game.db.core_sprite(game.db.asset(gun.id))
		var mount:Vector2=game.world(position+Vector2(gun.get("offset",Vector2.ZERO)).rotated(enemy.angle))
		var pulse=clampf(float(gun.get("organ_pulse",0))/.18,0,1)
		painter.module_art(texture,mount,Vector2(1.0+pulse*.08,1.0-pulse*.07)*42*zoom,float(gun.angle)+PI*.5,tint)

func paint_player(view:Rect2,zoom:float,clock:float):
	if game.death_transition.has_body():
		game.death_transition.paint_body(game,painter)
		return
	var player=game.player
	if player.character_id=="centipede":
		var count:int=player.segment_count()
		var tail:Dictionary=player.segment_pose(count)
		if game.body_point_visible(game.world(tail.point),80*zoom):
			Body.tail(painter,game.world(tail.point),Vector2(tail.direction).angle(),zoom,count==0)
		for segment in range(count,0,-1):
			var pose:Dictionary=player.segment_pose(segment)
			var at:Vector2=game.world(pose.point)
			var parent:Vector2=game.world(player.segment_pose(segment-1).point)
			if game.body_link_visible(at,parent):
				Art.stamp(painter,"connector",(at+parent)*.5,Vector2(at.distance_to(parent),22*zoom),(parent-at).angle(),Ink.INK)
			if not game.body_point_visible(at,96*zoom):continue
			var index:int=player.part_at(segment)
			var shell:Dictionary=player.parts[index] if index>0 else {}
			var angle=Vector2(pose.direction).angle()
			Body.segment(painter,at+Segments.offset(shell)*zoom,angle,zoom,game.leg_phase-segment*.8,false,index<0,false,0,-1,game.player_legs.poses(segment),[],Segments.tint(shell))
			if int(shell.get("fusion_level",1))>1:Body.Flagella.paint(painter,player.flagella.poses(int(shell.feedback_uid)),at,angle,zoom,shell.fusion_level)
		var head:Dictionary=player.parts[0]
		Body.segment(painter,game.world(player.head+Segments.offset(head)),player.facing.angle(),zoom,game.leg_phase,true,false,false,game.mouth_activity,clock,[],player.flagella.poses(int(head.feedback_uid)),Segments.tint(head))
	else:
		Spider.draw_body(painter,player,game.world(player.head),zoom,clock,game.combat.character_abilities.emitter_pose)
	for i in range(player.parts.size()-1,-1,-1):
		var part:Dictionary=player.parts[i]
		var tension:Dictionary=game.combat.insect_control_system.emitter_pose("player:"+str(i),int(part.get("insect_source_token",0)))
		var at:Vector2=game.world(player.weapon_origin(i)+Segments.offset(part)+Vector2(tension.get("offset",Vector2.ZERO)))
		var size:float=player.module_size(i)*zoom
		if not view.grow(size*1.5+40).has_point(at):continue
		var tint=Color(1,1,1,.3) if part.get("cloaked",false) else Color.WHITE
		if i>0:Art.line(painter,game.world(Vector2(part.position)+Segments.offset(part)),at,Color(Ink.INK,tint.a),5*zoom,true)
		var core:Dictionary=game.db.asset(player.hq_weapon if i==0 else part.id)
		var recoil=Vector2.from_angle(part.angle)*float(part.get("recoil",0))*zoom*minf(1,player.module_size(i)/35.0)
		var pulse=clampf(float(part.get("organ_pulse",0))/.18,0,1)
		painter.module_art(Branches.core_texture(player,core),at-recoil,Vector2(1.0+pulse*.12,1.0-pulse*.08)*size,part.angle+PI*.5+float(tension.get("twist",0)),Segments.tint(part,tint))
	preload("res://scripts/character_art.gd").draw_skill(painter,player,game.combat.character_abilities.state(),game.world(player.head),zoom,clock)
	game.passive_fx.paint(painter,player,game.combat,zoom,game.shield_presentation.sources)
