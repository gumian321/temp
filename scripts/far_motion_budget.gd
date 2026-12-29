extends RefCounted
## Optional remote movement cadence. Combat timers, weapons and rendering keep
## their ordinary tick; remote trajectories are intentionally coarser.
const PERIOD=6
const MAX_FRAME_DT=.1
const MAX_PENDING_DT=PERIOD*MAX_FRAME_DT
const MAX_ENTRIES=4096
const KINDS=["AISwarmingUnit","AIFollowingUnit","AIPatrolUnit","TraderUnit","AIBossUnit"]
const EMPTY_GUNS:Array=[]
const EMPTY_MOVEMENT:Dictionary={}
var use_far_input_locals=OS.get_environment("RBPEW_ENABLE_FAR_INPUT_LOCALS")=="1"
var use_pending_navigation_guard=OS.get_environment("RBPEW_LEGACY_FAR_PENDING_NAV")!="1"
var _frame_reaches:Dictionary={}
var _frame_live:Dictionary={}
var frame_index=0
var period=PERIOD
var max_weapon_reach=0.0
var _view_valid=false
var _camera=Vector2.ZERO
var _player_head=Vector2.ZERO
var _view_rect=Rect2()
var _protected_hulls=Rect2()
var _zoom=1.0
var _pending:Dictionary={}
var _steps=0
var _skips=0
var _full_updates=0

func _init():
	var configured=OS.get_environment("RBPEW_FAR_MOTION_PERIOD")
	if configured in ["3","6"]:period=int(configured)

func reset():
	frame_index=0;max_weapon_reach=0;_view_valid=false;_pending.clear()
	_frame_reaches.clear();_frame_live.clear()
	_steps=0;_skips=0;_full_updates=0

func _finite_vector(value:Vector2)->bool:return is_finite(value.x) and is_finite(value.y)
func _valid_dt(dt:float)->bool:return is_finite(dt) and dt>0 and dt<=MAX_FRAME_DT

func begin_frame(camera:Vector2,view_size:Vector2,zoom:float,actors:Array,db,dt:float,player_head:Vector2=Vector2.INF,protected_hulls:Rect2=Rect2()):
	frame_index+=1;max_weapon_reach=0.0
	_view_valid=_finite_vector(camera) and _finite_vector(view_size) and view_size.x>0 and view_size.y>0 and is_finite(zoom) and zoom>0 and _valid_dt(dt)
	if not _view_valid:_pending.clear();return
	_camera=camera;_zoom=zoom;_player_head=player_head if _finite_vector(player_head) else camera
	var extent:Vector2=view_size/zoom
	_view_rect=Rect2(camera-extent*.5,extent).merge(Rect2(_player_head-extent*.5,extent))
	_protected_hulls=protected_hulls
	if not _finite_vector(extent) or not _finite_vector(_view_rect.position) or not _finite_vector(_view_rect.end) or not _finite_vector(protected_hulls.position) or not _finite_vector(protected_hulls.size) or not _finite_vector(protected_hulls.end) or protected_hulls.size.x<0 or protected_hulls.size.y<0:
		_view_valid=false;_pending.clear();return
	var prune_live:bool=frame_index%60==0
	var reaches:Dictionary=_frame_reaches if use_far_input_locals else {}
	var live:Dictionary=(_frame_live if prune_live else EMPTY_MOVEMENT) if use_far_input_locals else {}
	if use_far_input_locals:
		reaches.clear()
		if prune_live:live.clear()
	for actor:Dictionary in actors:
		if prune_live and float(actor.get("hp",0))>0 and not actor.get("despawn",false):live[int(actor.get("uid",-1))]=true
		var range_modifier:float=float(actor.get("range_modifier",0))
		if not is_finite(range_modifier):_view_valid=false;break
		var modifier:float=maxf(1.0,1.0+range_modifier)
		for gun:Dictionary in actor.get("guns",EMPTY_GUNS if use_far_input_locals else []):
			var id:String=str(gun.get("id",""))
			if not reaches.has(id):
				var core:Dictionary=db.asset(id)
				reaches[id]=float(db.range_units(core.get("turretRange",1)))*48.0
			var offset:Vector2=gun.get("offset",Vector2.ZERO)
			var reach:float=float(reaches[id])*modifier+offset.length()
			if not _finite_vector(offset) or not is_finite(reach) or reach<0:_view_valid=false;break
			max_weapon_reach=maxf(max_weapon_reach,reach)
		if not _view_valid:break
	if not _view_valid:_pending.clear();return
	if prune_live:
		for uid in _pending.keys():
			if not live.has(uid) or frame_index-int(_pending[uid].frame)>60:_pending.erase(uid)

func _full(uid:int,dt:float)->float:
	_pending.erase(uid);_full_updates+=1;return dt

func consume(actor:Dictionary,dt:float,speed_hint:float=0.0)->float:
	var uid:int=int(actor.get("uid",-1))
	if not _view_valid or not _valid_dt(dt) or uid<0 or not is_finite(speed_hint):return _full(uid,dt)
	if not is_finite(float(actor.get("hp",0))) or not is_finite(float(actor.get("stun",0))) or not is_finite(float(actor.get("warp",0))) or not is_finite(float(actor.get("boost_left",0))):return _full(uid,dt)
	# Cave requests expire after two unseen navigation frames. Keep a pending
	# request on the normal tick until it is served; a six-frame motion cohort
	# would otherwise lose its FIFO turn before the next scheduled update.
	if use_pending_navigation_guard and actor.has("cave_ticket"):return _full(uid,dt)
	if int(actor.get("parent",0))!=0 or actor.get("mission_controlled",false) or actor.get("target_mission",false) or actor.get("role","")=="friendly" or actor.get("kind","") not in KINDS or float(actor.get("hp",0))<=0 or actor.get("despawn",false) or float(actor.get("stun",0))>0 or float(actor.get("warp",0))>0 or actor.has("knockback_velocity") or actor.has("insect_control"):return _full(uid,dt)
	if actor.get("kind","")=="AIBossUnit" and (actor.get("active",false) or float(actor.get("boost_left",0))>0):return _full(uid,dt)
	var at:Vector2=actor.get("position",Vector2.INF)
	var radius:float=float(actor.get("ground_radius",actor.get("radius",0)))
	var distance_squared:float=at.distance_squared_to(_player_head)
	if not _finite_vector(at) or not is_finite(radius) or radius<0 or not is_finite(distance_squared):return _full(uid,dt)
	var elapsed:float=float(_pending[uid].dt)+dt if _pending.has(uid) else dt
	if not is_finite(elapsed) or elapsed<dt or elapsed>period*MAX_FRAME_DT:return _full(uid,dt)
	var movement=actor.get("movement",EMPTY_MOVEMENT if use_far_input_locals else {})
	if not movement is Dictionary:return _full(uid,dt)
	var reverse:float=float(movement.get("movingBackSpeedPercent",.6))
	var speed_bound:float=absf(speed_hint)
	if actor.get("kind","")=="AIPatrolUnit" or actor.has("patrol"):
		var moving_speed:float=float(actor.get("moving_speed",0.0))
		if not is_finite(moving_speed):return _full(uid,dt)
		speed_bound=maxf(speed_bound,absf(moving_speed))
	if not is_finite(reverse):return _full(uid,dt)
	speed_bound*=maxf(1.0,absf(reverse))
	# Ground radius encloses the root and attached children. Add the current
	# pending+dt travel bound on EVERY tick, including ticks between cohorts.
	var motion_margin:float=64.0+speed_bound*elapsed
	var visible_margin:float=maxf(2.0*radius,radius+250.0/_zoom)+motion_margin
	var weapon_radius:float=max_weapon_reach+radius+motion_margin
	if not is_finite(motion_margin) or not is_finite(visible_margin) or not is_finite(weapon_radius):return _full(uid,dt)
	var visible:Rect2=_view_rect.grow(visible_margin)
	if not _finite_vector(visible.position) or not _finite_vector(visible.end) or visible.has_point(at) or distance_squared<=weapon_radius*weapon_radius:return _full(uid,dt)
	if _protected_hulls.has_area():
		var hulls=_protected_hulls.grow(radius+motion_margin)
		if not _finite_vector(hulls.position) or not _finite_vector(hulls.end) or hulls.has_point(at):return _full(uid,dt)
	if not _pending.has(uid) and _pending.size()>=MAX_ENTRIES:return _full(uid,dt)
	if posmod(uid,period)==posmod(frame_index,period):
		_pending.erase(uid);_steps+=1;return elapsed
	if _pending.has(uid):
		_pending[uid].dt=elapsed;_pending[uid].frame=frame_index
	else:_pending[uid]={"dt":elapsed,"frame":frame_index}
	_skips+=1;return 0.0

func stats()->Dictionary:
	return {"view_valid":_view_valid,"period":period,"steps":_steps,"skips":_skips,"entries":_pending.size(),"max_weapon_reach":max_weapon_reach,"full_updates":_full_updates}
