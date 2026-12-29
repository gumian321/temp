extends "res://scripts/reboot/survival/survival_guide.gd"
## 同一个暂停层内查看方向、追踪搭档、秘传配方与本局已探索的地形。
const Data=preload("res://scripts/reboot/survival/survival_evo_data.gd")
const AdultArt=preload("res://scripts/reboot/survival/adult_art.gd")
const ROUTES:=Rect2(630,45,260,62)
const FOUR_ROUTE:=Rect2(1108,723,250,58)
var recipes:=false
var combos:=[]
var marked:=-1

func setup(game, which: String):
	recipes=game.run.evolution.track>=0
	super.setup(game,which)
	_collect()

func _collect():
	combos.clear()
	var pair: Array=r.forge.route
	for i in 8:
		var first: int=Data.GUIDE[i+1][0]
		var second: int=Data.GUIDE[i+1][1]
		var best:=0
		for a in r.kit.live:
			for b in range(1,31):
				if Data.reaction(a,b)!=i+1: continue
				var weight:=int(r.forge.mount_index(a)>=0)+int(r.kit.focus==a)*2+int(Data.NEXT[a]==b)
				if b in r.kit.live:
					weight+=4
					if r.forge.mount_index(b)==r.forge.mount_index(a)+1: weight+=10
				if r.forge.wish==b: weight+=6
				if weight>best:
					first=a
					second=b
					best=weight
		if pair.size()==2 and Data.reaction(pair[0],pair[1])==i+1:
			marked=i
			first=pair[0]
			second=pair[1]
		combos.append([first,second])

func _swap():
	recipes=not recipes
	selected=links.recommended() if recipes else 0
	queue_redraw()

func _choose(i: int):
	if recipes:
		marked=-1
		super._choose(i)
	elif i==8:
		marked=-1
		links.follow(Data.FOUR)
		queue_redraw()
	elif i>=0 and i<8:
		var a: int=combos[i][0]
		var b: int=combos[i][1]
		links.follow([a,b])
		marked=i
		selected=i
		queue_redraw()

func _row(i: int) -> Rect2:
	if recipes: return super._row(i)
	return Rect2(77,194+66*i,1284,64) if i>=0 and i<8 else Rect2()

func _input(event: InputEvent):
	if visible and page=="links" and event is InputEventKey and event.pressed and not event.echo:
		var code: Key=event.physical_keycode if event.physical_keycode else event.keycode
		if code==KEY_TAB or (not recipes and code in [KEY_UP,KEY_DOWN,KEY_T]):
			get_viewport().set_input_as_handled()
			if code==KEY_TAB: _swap()
			else: selected=posmod(selected+(-1 if code==KEY_UP else 1),8)
			queue_redraw()
			return
		if code==KEY_A: marked=-1
	super._input(event)

func _gui_input(event: InputEvent):
	if page=="links" and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p: Vector2=matrix.affine_inverse()*event.position
		if not recipes and FOUR_ROUTE.has_point(p):
			accept_event()
			_choose(8)
			return
		if ROUTES.has_point(p):
			accept_event()
			_swap()
			return
		if AUTO.has_point(p): marked=-1
	super._gui_input(event)

func _draw():
	if r==null: return
	if page=="map":
		super._draw()
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#090b0a",0.978))
	draw_set_transform_matrix(matrix)
	_text("秘传图谱" if recipes else "甲节串联",84,74,305,40)
	_text("已暂停",300,81,168,18,SOFT)
	_button(ROUTES,"Tab   甲节串联" if recipes else "Tab   十套秘传")
	_button(TOGGLE,"M   探索地图")
	_button(CLOSE,"返回   Esc")
	if recipes:
		_text("两件 5 级相邻，按 E 嵌合。再接第三件 5 级猎器，喂一枚首领晶核即可完全变态。",86,132,1090,20,SOFT)
		_text("剩余晶核    × %d"%r.forge.cores,1142,132,213,20,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		_molt_rows()
		_text("点选或按 1 – 9、0 追踪秘传。下只武器虫、升级和虫卵优先补缺。多套秘传可同时发动。",91,777,980,17,SOFT)
		_text("秘传与自由组合都会蜕变为一件新武器，拥有自己的普攻和右键奥义。",91,813,965,17,GOLD)
		_text("每次融合只会腾出一个空节。把第三件拖到相邻的空节，或选择「空节挪到尾部」。",91,849,957,17,MINT)
	else: _routes()
	_button(AUTO,"A   自动推荐" if links.track>=0 or r.forge.wish or r.forge.desired or r.forge.route else "自动推荐中")
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _part(n: int,x: float,y: float):
	var img: Texture2D=Paint.crops[Forms.Book.symbol(n)]
	var span:=img.get_size()*(48.0/maxf(img.get_width(),img.get_height()))
	draw_texture_rect(img,Rect2(Vector2(x,y)-span*0.5,span),false)
	_text(Forms.Book.name_of(n),x+34,y,125,17,PAPER if n in r.kit.live else SOFT)

func _wired(n: int, m: int) -> bool:
	for arc in links.net.edges.get(r.forge.weapon(n),[]):
		if arc.to==r.forge.weapon(m): return true
	return false

func _routes():
	_text("从头向尾排好相邻两节，命中后后一节会在同一点出招。单次最多传 3 跳，双向箭头可以倒排。",87,129,1264,19,SOFT)
	for p in [[99,"反应"],[260,"因子顺序"],[460,"搭档示例"],[831,"如何联动"],[1215,"追踪"]]:
		_text(p[1],p[0],170,229,17,SOFT)
	for i in 8:
		var box:=_row(i)
		var y:=box.get_center().y
		var n: int=combos[i][0]
		var m: int=combos[i][1]
		var hot:=_wired(n,m)
		var col: Color=Data.HUE[Data.MAIN[n]]
		if i==selected or marked==i: _wash(box,col,0.39)
		draw_line(Vector2(87,box.end.y),Vector2(1332,box.end.y),Color("#eee3cb",0.14))
		_text(str(i+1),99,y,32,16,GOLD)
		_text(Data.LINK[i+1],130,y,127,18,col)
		_text(Data.LAW[i+1],260,y,202,16,SOFT)
		_part(n,477,y)
		_text("→",608,y,65,20,MINT if hot else SOFT)
		_part(m,666,y)
		_text(Data.WORK[i+1],831,y,384,17,PAPER)
		var label: String="已接通" if hot else ("追踪中" if i==marked else ("可换位" if n in r.kit.live and m in r.kit.live else "选搭档"))
		_text(label,1215,y,141,16,MINT if hot or i==marked else GOLD)
	var follow: bool=r.forge.route==Data.FOUR
	var next: int=r.forge.route_missing()
	var status:="聚成一团，再灌酸、导电、补刀"
	if follow:
		status="下次升级优先找"+Forms.Book.name_of(next) if next else "按 E 装上并排成左侧顺序"
		if _wired(17,22) and _wired(22,9) and _wired(9,23): status="已接通，聚怪后连传三跳"
	_button(FOUR_ROUTE,"9   四节追踪中" if follow else "9   追踪四节连招")
	var route_name:="四节    陷砂斗 → 蚀沫囊 → 雷枝冠 → 离枝剪     "
	_text(route_name+status,91,753,1001,18,MINT if follow else GOLD)
	_text("点击一行或按 1 – 8 追踪搭档。击杀武器虫可缴获它的猎器，按 E 换位。",91,798,982,17,SOFT)
	_text("受到攻击和成功挡弹都能蓄热。满热后清弹、短暂无敌，所有器官同时反击。",91,835,967,17,MINT)
	_text("本局接力 %d 次    ·    最长 %d 跳    ·    过热反爆 %d 次"%[links.net.strikes,links.net.max_depth,links.flares],91,868,972,16,SOFT)

func _where(n: int) -> String:
	return "背包 · %d 级"%r.forge.grade[n] if r.kit.in_bag(n) else "尚未获得"

func _molt_portrait(i: int,center: Vector2):
	AdultArt.icon(painter,AdultArt.W.new(Forms.TRIOS[i]),center,178.0)

func _molt_hints(i: int,col: Color):
	var hint: String=links.progress(i)
	if i==links.track: hint="正在追踪    ·    "+hint
	_text(hint,961,449,398,18,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(975,472),Vector2(1344,472),Color(col,0.3))
	for j in 3:
		var trio: Array=Forms.TRIOS[i]
		var a: int=trio[0 if j<2 else 1]
		var b: int=trio[1 if j==0 else 2]
		_text(Forms.Book.name_of(a)+" ＋ "+Forms.Book.name_of(b),975,495+j*32,201,16,PAPER)
		_text(Forms.PAIRS[i][j].get_slice(" · ",0),1177,495+j*32,162,16,col,HORIZONTAL_ALIGNMENT_RIGHT)
	_text("常驻能力",978,603,340,17,col)
	_text(Data.DOMAIN[i],978,633,375,17,PAPER)
	_text("右键奥义   ·   每 6 秒",978,675,361,17,col)
	_text(Data.ULT[i],978,705,375,18,PAPER)
