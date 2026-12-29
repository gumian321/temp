extends RefCounted
## 单个挂点的随动。读取实际甲节的速度和转角，所有位移均在甲节的局部坐标中。
## 一帧可能绘制多次。以游戏时间采样，暂停、预览和回营都不会推进战斗或消耗随机数。
var socket := Vector2.ZERO
var bearing := 0.0
var stamp := -100.0
var gear := -1
var owner_id := -1
var coast := 0.0
var bend := 0.0
var drag := 0.0
var dt := 0.0
var reset := true
var _last_speed := Vector2.ZERO
var _angle := {}
var _velocity := {}
var _goal := {}
var _sampled := {}
var _steering := {}

func follow(id: int, n: int, p: Vector2, a: float, now: float):
	var span := now-stamp
	if span==0.0 and id==owner_id and n==gear and p.is_equal_approx(socket) and is_equal_approx(a,bearing):
		return
	reset = id!=owner_id or n!=gear or span<=0.0 or span>0.20 or p.distance_squared_to(socket)>120.0**2
	dt = 0.0 if reset else span
	_sampled.clear()
	if reset:
		_angle.clear()
		_velocity.clear()
		_goal.clear()
		_steering.clear()
		_last_speed=Vector2.ZERO
		coast=0.0
		bend=0.0
		drag=0.0
	else:
		var speed := ((p-socket)/dt).limit_length(820)
		_last_speed=_last_speed.lerp(speed,1.0-exp(-dt*14.0))
		var local := _last_speed.rotated(-a)
		coast=clampf(_last_speed.length()/320.0,0,1)
		# 转身时根跟着身体，末端暂时保持原朝向。停下后过冲一次，然后收住。
		var spin := angle_difference(bearing,a)
		var target := clampf(-spin/dt*0.127+local.y/520.0,-0.94,0.94)
		bend=spring(&"turn",target,10.5,0.56)
		drag=spring(&"trail",clampf(local.x/320.0,-0.6,1.16),8.1,0.59)
	socket=p
	bearing=a
	stamp=now
	gear=n
	owner_id=id

# 不同质量的关节各有一个有阻尼的自由度。插值目标后分步积分，低帧时也不炸开。
func spring(id: Variant, target: float, speed: float, damping := 0.68) -> float:
	if _sampled.has(id): return _angle[id]
	var x: float = _angle.get(id,target)
	var v: float = _velocity.get(id,0.0)
	var start: float = _goal.get(id,target)
	var steps := maxi(1,ceili(dt*120))
	var h := dt/steps
	var decay := exp(-2.0*damping*speed*h)
	for i in steps:
		var q := lerpf(start,target,(i+0.5)/steps)
		v=v*decay+(q-x)*speed*speed*h
		x+=v*h
	_velocity[id]=v
	_angle[id]=x
	_goal[id]=target
	_sampled[id]=true
	return x

# 初次瞄准选择短弧。身体转过反方向后沿同一侧收招，不在正负半周之间跳变。
func steer(id: Variant, cast_at: float, idle: float, aim: float, amount: float, limit := INF) -> float:
	if amount<=0.0 or (amount>=1.0 and limit==INF):
		_steering.erase(id)
		return idle if amount<=0.0 else aim
	var delta := angle_difference(idle,aim)
	var prev: Dictionary=_steering.get(id,{})
	if prev.get("start",-INF)==cast_at:
		delta=prev.arc+angle_difference(prev.arc,delta)
	_steering[id]={"start":cast_at,"arc":delta}
	return idle+amount*clampf(delta,-limit,limit)

# 相位和周期都错开，偶尔稍停一下。对称器官共享一次呼吸，左右末端分别游动。
static func drift(t: float, phase: float) -> float:
	var angle := t+phase+0.48*sin(t*0.51-1.37*phase)
	return 0.68*sin(angle)+0.25*sin(t*1.71+phase*2.81)+0.125*sin(t*2.39-0.72*phase)
