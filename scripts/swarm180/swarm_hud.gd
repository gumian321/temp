extends Node2D
## 标题、战斗界面、进化三选一和结算共用同一套缩放与点击坐标。
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Specimen = preload("res://scripts/reboot/reboot_title_specimen.gd")
const Art = preload("res://scripts/combat_art.gd")
const Growth = preload("res://scripts/swarm180/swarm_growth.gd")
const FILL = preload("res://assets/reboot/folio/floor.png")
const GOLD := Color("#efc683")
const LIGHT := Color("#fff0d4")
const TEAL := Color("#66ebcf")
const CRIMSON := Color("#ff8678")
const INK := Color("#101617")
const DIM := Color("#b5b6a8")
const BLACK := Color("#080c0df3")
const SOOT := Color("#0b1011cc")
const CHOICE_W := 314.0
const PITCH := 340.0

var font: Font = preload("res://scripts/game_ui.gd").font()
var specimen := Specimen.new()
var run
var mode := "title"
var focus := 0
var muted := false
var hot := ""
var clock := 0.0
var age := 0.0
var w := 1440.0
var h := 900.0
var mid := Vector2(720,450)
var buttons := {}
var volume_notice := -5.0

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	specimen.modulate = Color("#fff2dc")
	add_child(specimen)
	get_viewport().size_changed.connect(resize)
	resize()

func resize():
	var vp := get_viewport_rect().size
	var factor := maxf(0.1,minf(vp.x/1440.0,vp.y/840.0))
	scale = Vector2.ONE*factor
	w = vp.x/factor
	h = vp.y/factor
	mid = Vector2(w,h)*0.5
	specimen.position = mid + Vector2(-168,-295)
	specimen.scale = Vector2.ONE*1.01
	queue_redraw()

func switch(page: String):
	mode = page
	age = 0.0
	focus = 0
	hot = ""
	buttons.clear()
	specimen.visible = mode=="title"
	queue_redraw()

func advance(dt: float):
	clock += dt
	age += dt
	queue_redraw()

func action_at(point: Vector2) -> String:
	var local := to_local(point)
	for action in buttons:
		if buttons[action].has_point(local): return action
	return ""

func hover(point: Vector2):
	hot = action_at(point)
	if hot.begins_with("pick"):
		focus = int(hot.right(1))

func _text(s: String, x: float, y: float, sz: int, ink := LIGHT, center := false, edge := 0):
	var p := Vector2(x,y)
	if center: p.x -= font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*0.5
	if edge>0: draw_string_outline(font,p.round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,edge,Color("#080c0d",ink.a*0.93))
	draw_string(font,p.round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,ink)

func _icon(key: String, x: float, y: float, span: float, tint := Color.WHITE):
	Folio.fit(self,key,Vector2(x,y),span,0,tint)

func _diamond(x: float, y: float, r: float, tint: Color):
	draw_colored_polygon(PackedVector2Array([Vector2(x-r,y),Vector2(x,y-r),Vector2(x+r,y),Vector2(x,y+r)]),tint)

func _rule(x: float, y: float, span: float, ink := GOLD):
	draw_line(Vector2(x-span/2,y),Vector2(x+span/2,y),Color(ink,0.5),1)
	_diamond(x-span/2,y,3,ink)
	_diamond(x+span/2,y,3,ink)

func _plate(r: Rect2, tint: Color, edge: Color, cut := 10.0):
	var x := r.position.x
	var y := r.position.y
	var x2 := r.end.x
	var y2 := r.end.y
	var p := PackedVector2Array([Vector2(x+cut,y),Vector2(x2-cut,y),Vector2(x2,y+cut),Vector2(x2,y2-cut),Vector2(x2-cut,y2),Vector2(x+cut,y2),Vector2(x,y2-cut),Vector2(x,y+cut),Vector2(x+cut,y)])
	draw_colored_polygon(p,tint)
	draw_polyline(p,edge,1.6,true)

func _button(id: String, r: Rect2, label: String, key: String, primary := false):
	buttons[id] = r
	var active := hot==id
	var fg := INK if primary else (LIGHT if active else GOLD)
	var bg := (LIGHT if active else GOLD) if primary else (Color("#513c29") if active else INK)
	var rim := (Color("#ffdf9b") if active else GOLD) if primary else Color(GOLD,0.76)
	_plate(r,bg,rim,9)
	if primary:
		_plate(r.grow(-5),Color.TRANSPARENT,Color(INK,0.46),7)
	var center := r.get_center()
	_text(label,center.x-33, center.y+9,25,fg,true)
	var keypos := Vector2(r.end.x-53,center.y)
	_plate(Rect2(keypos-Vector2(29,15),Vector2(58,30)),Color(fg,0.09),Color(fg,0.62),4)
	_text(key,keypos.x,keypos.y+6,16,fg,true)

func _draw():
	if mode == "title":
		_title()
	else:
		if mode=="play" or mode=="pause": _combat()
		if mode in ["choose","pause","result"]:
			draw_rect(Rect2(0,0,w,h),Color("#060b0c",0.78 if mode=="choose" else 0.72))
			match mode:
				"choose": _choices()
				"pause": _pause()
				"result": _result()
	if clock-volume_notice<1.4 and mode!="title":
		_plate(Rect2(mid.x-89,h-84,178,44),BLACK,Color(GOLD,0.55))
		_text("声音已关" if muted else "声音已开",mid.x,h-55,19,LIGHT,true)

func _title():
	draw_rect(Rect2(0,0,w,h),Color("#0e1719"))
	draw_texture_rect(FILL,Rect2(0,0,w,h),false,Color("#49605f",0.30))
	var right := mid+Vector2(284,-18)
	Art.stamp(self,"haze",right,Vector2(1320,1020),0,Color("#b7894e",0.28))
	var ink := Color(GOLD,0.24)
	for r in [310,325,330]:
		draw_arc(right,r,-2.77,2.74,145,ink,1.5,true)
	for i in 108:
		var a := i*TAU/108
		if cos(a)<-0.908: continue
		var dir := Vector2.from_angle(a)
		draw_line(right+dir*332,right+dir*(345 if i%3==0 else 337),ink,1.4,true)
	for i in 49:
		var px := fmod(7747.53*i,w)
		var py := fposmod(3475.35*i-clock*(6.6+i%9),h)
		var a := 0.34 + 0.24 * sin(clock*2+i*4.25)
		_diamond(px,py,float(1+i%3),Color(GOLD,a))
	var x := mid.x-591.0
	var y := mid.y-223.0
	_icon("crown",x+22,y-9,48,GOLD)
	_text("蜕  壳  录",x+64,y,24,GOLD)
	draw_line(Vector2(x+192,y-9),Vector2(x+260,y-9),Color(GOLD,0.57),1.6)
	_text("限时狩猎",x+280,y-2,19,GOLD)
	_text("百足夜宴",x-6,y+111,96,LIGHT,false,5)
	_text("吞食虫群，长出利器。活过三分钟。",x+1,y+168,25,Color("#e5d9be"))
	draw_line(Vector2(x,y+206),Vector2(x+414,y+206),Color(GOLD,0.29),1)
	_icon("bite",x+16,y+249,31,GOLD)
	_text("触碰带金牙印的猎物，吞噬得双倍经验",x+50,y+257,20,LIGHT)
	_icon("crystal_5",x+16,y+299,30,TEAL)
	_text("收集晶体升级，同种武器升到三阶蜕变",x+50,y+307,20,LIGHT)
	_button("play",Rect2(x,y+361,310,68),"开始狩猎","空格",true)
	_text("WASD  /  方向键移动，自动攻击",x+1,y+474,20,DIM)
	var by := h-48
	draw_line(Vector2(58,by-32),Vector2(w-58,by-32),Color(GOLD,0.3),1.0)
	_text("03:00     /     试玩版",60,by+6,17,GOLD)
	_text("按住鼠标左键也可移动",mid.x,by+6,17,DIM,true)
	_text("F11  全屏",w-284,by+6,17,DIM)
	_text("M  "+("已静音" if muted else "声音开"),w-157,by+6,17,DIM)

static func time_text(seconds: int) -> String:
	return "%02d:%02d" % [seconds/60, seconds%60]

func _meter(at: Vector2, extent: Vector2, ratio: float, tint: Color):
	draw_rect(Rect2(at-Vector2.ONE,extent+Vector2(2,2)),Color("#0a1011"))
	draw_rect(Rect2(at,extent),Color("#293234"))
	var sz := Vector2(extent.x*clampf(ratio,0,1),extent.y)
	if sz.x<0.1: return
	draw_rect(Rect2(at,sz),tint)
	draw_line(at,at+Vector2(sz.x,0),tint.lightened(0.34),1.5)
	draw_line(at+Vector2(sz.x,0),at+sz,Color("#fffae3"),1.8)

func _combat():
	var t: float = run.elapsed
	var cent = run.centipede
	var left := ceili(maxf(0,180-t))
	var center := mid.x
	var hungry: bool = run.digestion.has_overdrive(run)
	_meter(Vector2.ZERO,Vector2(w,9),float(run.xp)/run.xp_next,TEAL.lightened(0.28) if t-run.last_pickup<0.1 else TEAL)
	_plate(Rect2(20,23,312,59),SOOT,Color("#92816a91"))
	_text("Lv. %d"%run.level,64,60,23,TEAL,true)
	draw_line(Vector2(106,35),Vector2(106,70),Color(GOLD,0.28),1)
	_icon("molt_heart",130,52,33,CRIMSON)
	var hpcol := CRIMSON if cent.hp>cent.max_hp*0.38 else Color("#ff4646")
	_meter(Vector2(154,56),Vector2(156,9),cent.hp/cent.max_hp,hpcol)
	_text("%d / %d"%[ceili(cent.hp),int(cent.max_hp)],232,48,17,LIGHT,true)
	_plate(Rect2(center-92,9,184,63),BLACK,Color(GOLD,0.55))
	_text(time_text(left),center,55,38,CRIMSON if left<=15 else LIGHT,true)
	_plate(Rect2(w-318,23,235,59),SOOT,Color("#92816a91"))
	_icon("chitin",w-287,53,37,GOLD)
	_text("%d"%run.kills,w-261,61,22,LIGHT)
	draw_line(Vector2(w-189,35),Vector2(w-189,70),Color(GOLD,0.29),1)
	_text("%d 节"%cent.segments.size(),w-136,61,21,GOLD,true)
	var pause_box := Rect2(w-74,23,54,59)
	buttons.pause = pause_box
	_plate(pause_box,SOOT,Color(GOLD,1 if hot=="pause" else 0.49))
	for offset in [-8,3]: draw_rect(Rect2(w-47+offset,43,5,20),LIGHT)
	var major: Dictionary = run.enemy_mgr.major
	if not major.is_empty() and major.hp>0:
		var caption := "钳 姬" if major.tier=="boss" else "铁 砧 兽"
		if major.state=="stun": caption += "  ·  破绽"
		_plate(Rect2(center-225,h-76,450,60),BLACK,Color(CRIMSON,0.6))
		_text(caption,center,h-47,19,LIGHT,true)
		_meter(Vector2(center-198,h-36),Vector2(396,7),major.hp/major.max_hp,CRIMSON)
	var bite_count: int = run.digestion.swallowed_total%8
	_plate(Rect2(20,h-87,258,65),SOOT,Color(GOLD,0.49))
	_icon("bite",54,h-54,38,GOLD)
	if hungry:
		_text("饕餮   ·   全身急速",90,h-56,18,GOLD)
		_meter(Vector2(90,h-45),Vector2(166,6),(run.digestion.overdrive_until-t)/3.15,GOLD)
	else:
		_text("吞噬   %d / 8"%bite_count,90,h-56,18,LIGHT)
		for i in 8: _diamond(98+i*21,h-42,6,GOLD if i<bite_count else Color("#5b5040"))
	if run.chain>=10 and run.chain_until>t:
		var a := clampf((run.chain_until-t)*5,0,1)
		var punch := maxf(0,1-(t-run.last_thump)*5.25)
		_text("%d 连斩"%run.chain,w-140,h-42,26+roundi(punch*6),Color(GOLD.lightened(0.5*punch),a),true,6)
	if run.announcement_until>t:
		var a := clampf((run.announcement_until-t)*4,0,1)
		_text(run.announcement,center,119,25,Color(run.announcement_tint,a),true,7)
	elif t<6 and run.level==1:
		_text("追上金牙印，碰到就能吞",center,120,22,GOLD,true,6)

func _choices():
	var x := mid.x
	var y := mid.y
	var grows: bool = run.centipede.segments.size()<Growth.LENGTH
	_text("等级  %d     /     %s"%[run.level,time_text(ceili(180-run.elapsed))],x,y-317,20,TEAL,true)
	_text("长出新体节" if grows else "强化全身",x,y-249,46,LIGHT,true)
	_text("选择一种武器，接到尾端" if grows else "八节已满，继续强化现有体节",x,y-207,20,DIM,true)
	for i: int in run.growth.choices.size():
		var card: Dictionary = run.growth.choices[i]
		var cx := x+(i-1)*PITCH
		var by := y-155.0
		var active := focus==i
		var rect := Rect2(cx-CHOICE_W*0.5,by,CHOICE_W,376)
		buttons["pick%d"%i] = rect.grow_individual(0,8,0,0)
		var tint: Color = card.color
		var edge := tint if active or card.evo else Color(tint,0.56)
		var offset := -8.0 if active else 0.0
		rect.position.y += offset
		by += offset
		_plate(rect,INK.lerp(tint,0.11 if active else 0.033),edge,15)
		_plate(rect.grow(-6),Color.TRANSPARENT,Color(tint,0.48 if active else 0.12),11)
		_diamond(cx-118,by+39,19,tint if active else Color(tint,0.18))
		_text(str(i+1),cx-118,by+46,18,INK if active else LIGHT,true)
		_text(card.tag,cx,by+47,19,tint,true)
		Art.stamp(self,"haze",Vector2(cx,by+133),Vector2(206,172),0,Color(tint,0.32 if active else 0.18))
		draw_arc(Vector2(cx,by+132),64,0,TAU,60,Color(tint,0.28),1.5,true)
		var bob := sin(clock*3.0+i)*3.0 if active else 0.0
		Parts.fit(self,card.icon,Vector2(cx,by+131+bob),106 if active else 96,clock*1.1+i,0,Color.WHITE)
		_text(card.name,cx,by+237,30,tint if card.evo else LIGHT,true)
		if Growth.GEAR.has(card.id):
			for j in 3:
				_diamond(cx+(j-1)*20,by+262,5,tint if j<card.rank else Color("#515556"))
		else:
			_rule(cx,by+262,68,tint)
		_text(card.effect,cx,by+304,21,LIGHT,true)
		_text(card.note,cx,by+341,18,tint,true)
	_text("按 1 / 2 / 3 或点击选择     ·     选牌时暂停计时",x,y+284,20,DIM,true)

func _pause():
	var x := mid.x
	var y := mid.y
	_plate(Rect2(x-310,y-245,620,490),INK,Color(GOLD,0.7),20)
	_text("狩猎暂停",x,y-157,40,LIGHT,true)
	_rule(x,y-118,375)
	_text("方向键或 WASD 移动，武器自动攻击",x,y-68,21,LIGHT,true)
	_text("金牙印可吞噬，吃满 8 只会短暂加速攻击",x,y-25,21,GOLD,true)
	_text("避开红圈和红色冲撞路线",x,y+17,20,CRIMSON,true)
	_button("resume",Rect2(x-245,y+65,236,61),"继续","Esc",true)
	_button("restart",Rect2(x+9,y+65,236,61),"再来一局","R")
	_text("F11  全屏        M  "+("已静音" if muted else "声音开")+"        T  返回标题",x,y+191,17,DIM,true)

func _result():
	var x := mid.x
	var y := mid.y
	var win: bool = run.victory
	var col := GOLD if win else CRIMSON
	_plate(Rect2(x-366,y-323,732,646),INK,Color(col,0.83),20)
	_plate(Rect2(x-359,y-316,718,632),Color.TRANSPARENT,Color(col,0.23),17)
	_icon("crown" if win else "chitin",x,y-242,89,col)
	_text("熬过虫潮" if win else "止步虫潮",x,y-139,47,LIGHT,true)
	_text("存活  "+time_text(floori(run.elapsed))+"     ·     等级  %d     ·     %d 节"%[run.level,run.centipede.segments.size()],x,y-86,21,col,true)
	_rule(x,y-46,524,col)
	var scores := [run.kills, run.digestion.swallowed_total, run.best_chain, run.growth.evolutions]
	for i in 4:
		var cx := x+(i-1.5)*144
		_text(str(scores[i]),cx,y+16,34,LIGHT,true)
		_text(["击杀","吞噬","最高连斩","蜕变"][i],cx,y+52,18,DIM,true)
	var n: int = run.centipede.segments.size()
	for i in n:
		var seg: Dictionary = run.centipede.segments[i]
		var evo := not str(seg.get("evolved","")).is_empty()
		var key: String = seg.evolved if evo else seg.id
		var cx := x+(i-(n-1)*0.5)*62
		draw_circle(Vector2(cx,y+109),26,Color(col,0.16 if evo else 0.05))
		_icon(key,cx,y+109,45)
	_button("restart",Rect2(x-154,y+168,308,64),"再来一局","R",true)
	_text("T  返回标题",x,y+276,17,DIM,true)
