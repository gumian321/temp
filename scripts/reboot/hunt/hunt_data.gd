extends RefCounted
## 原画与数值同源。游戏运行时只读本地编译出的数据和图集。
const INDEX := "res://assets/reboot/hunt/hunt.json"
const TYPES := {"B":"天生金牙", "N":"通用", "W":"器官专属", "A":"异化", "R":"规则", "F":"补给", "G":"重生"}
const PAINT := {"B":Color("#ffcd6f"), "N":Color("#a0dfbc"), "W":Color("#ff9e6c"), "A":Color("#dbafff"), "R":Color("#8cd5f1"), "F":Color("#deccb0"), "G":Color("#94efc7")}
static var TINT := ["#ffc547", "#ff7353", "#ffbf5c", "#75e8c2", "#c1a2fa", "#ff7155", "#8dcbed", "#ff716a", "#ffb14a", "#bf9aff", "#72f1ff"]
static var CADENCE := [0.58,0.95,1.08,1.24,1.18,1.48,1.18,1.23,1.28,1.25,0.92]
static var STYLE := ["正面咬合","双钳横夹，聚拢前排","宽波开路，撞墙震地","甩出贯穿，回钩拖群","双刃环扫，转身加速","铁链抡圆，重锤砸群","正面挡弹，推开整排","双梭扫网，留丝断后","三团蜡弹，点燃整条蜡路","电弧分叉，贯穿虫群","扇形光束，撞墙折射"]
const BITE := {"gear":"金牙", "active":"凿咬", "cd":3.2, "role":"正面咬合",
	"auto":"自动咬合前方猎物，金牙始终保留。",
	"cast":"朝指针方向前探 2.32 节，咬中扇面内的猎物，造成 2.65 口伤害。"}
static var info: Dictionary = _load_book()

static func _load_book() -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	# 保留图集中的卡画、层数和参数，替换依赖旧触发条件的说明。
	data.cards.W02a.text="直走后冲击波变长。蓄力所需距离缩短 0.4 节。"
	data.cards.W04b.text="转弯能加快自动开扇。触发加速所需的转角减少 6°。"
	data.cards.W05b.text="抡锤和投锤都伸远 0.35 节，锤头打击半径加 0.2 节。"
	data.cards.A01.text="夹住一只小虫带行 1.2 秒，夹住、松开各 1 口。钳口内和沿途撞到的小虫各受 2 口，重敌仍受 4 口。"
	data.cards.A08.text="冷焰从两头对烧，每摊 1 口，交汇爆 3 口。连起至少 4 摊时，再向外迸射 7 团冰焰。"
	data.cards.N04.text="声呐额外标出最近一只未击败的特殊虫和它的武器。"
	data.cards.N09.text="每击败一名首领，给耐久最低的在用武器补 1 格。耐久相同则优先靠前的甲节。"
	data.cards.R09.text="每击败一名首领获得一次抵扣。买回时可让另一件耐久至少 2 格的武器失去 1 格，抵 12 铜。机会不叠加。"
	data.cards.A07.text="线的一端系在双梭所在的甲节。拖动也能扫敌，最长 5 节，超长即断，持续时间缩短 1 秒。"
	data.cards.A07.growth=["双梭长出牵丝结扣","双梭长出牵丝结扣"]
	data.cards.R02.name="偏锋"
	data.cards.R02.flag="任"
	data.cards.R02.text="选中武器的自动伤害提高 40%，其余武器自动攻击间隔延长 20%。选中金牙时暂停。"
	data.cards.R04.flag="三"
	data.cards.R04.text="6 秒内连续用三件不同武器右键命中，第三击追加 2 口。武器的主动基础冷却各加 1 秒。"
	data.cards.R08.flag="双"
	data.cards.R08.text="武器直击先少打 15%，1 秒内另一件武器接上，改为多打 1.3 口。"
	# 外环单独打图集，重建联合工坊的原始十件不会覆盖扩展。
	var brood: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/hunt_brood.json"))
	brood.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://data/hunt_deep.json")))
	for page in ["brood","grafts","symbols","deep","deep_cards","motion","imago"]:
		data.atlas.merge(JSON.parse_string(FileAccess.get_file_as_string("res://assets/reboot/hunt/%s.json"%page)))
	for gear in brood:
		var n := int(gear.n)
		assert(n==data.bugs.size()+1)
		data.bugs.append(gear)
		TINT.append(gear.tint)
		CADENCE.append(gear.tempo)
		STYLE.append(gear.style)
		for i in 3:
			var key: String = specific(n)[i]
			var item: Array = gear.traits[i]
			data.cards[key]={"id":key,"type":key.left(1),"name":item[0],"organ":n,"params":[item[1]],
				"max":1 if i==2 else 2,"weight":2,"boost":1 if i==2 else 2,"flag":"常",
				"text":item[2],"growth":[item[3],item[-1]]}
	return data

static func brood_values(k, n: int, echo := false) -> Vector2:
	var base: Array = bug(n).base
	var v := Vector2(base[0],base[1])
	if not echo:
		v += Vector2(k.add("W%02da"%n),k.add("W%02db"%n))
	return v

static func bug(n: int) -> Dictionary:
	return info.bugs[n-1] if n > 0 else BITE

static func symbol(n: int,cold := false) -> String:
	if n>=21: return part(n) # 老图集的第 21 格是冷焰。
	return "tusk" if n<=0 else "organ%d"%(21 if n==8 and cold else n)

static func part(n: int) -> String:
	return "pincer" if n == 1 else ("o%d" % n if n > 1 else "tusk")

static func card(key: String) -> Dictionary:
	return info.cards.get(key, {})

static func specific(n: int) -> Array:
	return ["W%02da" % n, "W%02db" % n, "A%02d" % n]

static func rare(key: String) -> bool:
	return key.begins_with("A") or key.begins_with("R")

static func tint(n: int, cold := false) -> Color:
	return Color("#92e5ff" if n == 8 and cold else TINT[n])

static func name_of(n: int) -> String:
	return bug(n).gear

static func number(v: float) -> String:
	return String.num(v, 2)

static func level_text(key: String, lv: int) -> String:
	var rule := card(key)
	if rule.is_empty() or rule.growth[0] == "":
		return ""
	return rule.growth[1 if lv > 1 else 0]

# 说明使用和命中判定相同的层数、距离单位与计时。异化生效时改写主动说明。
static func describe(k,n: int,interval := 1.0) -> Dictionary:
	var gear := bug(n)
	if n<=0: return BITE
	var brief := {"auto":"","active":str(gear.active),"cast":""}
	var row := specific(n)
	var a: String = row[0]
	var b: String = row[1]
	var x: String = row[2]
	var alt := bool(k.level(x))
	var cd := number(CADENCE[n]*interval)
	if alt: brief.active+=" · "+card(x).name
	match n:
		1:
			brief.auto="每 %s 秒合钳，把前方一片虫夹到一起，各受 1.5 口。"%cd
			if k.level(b): brief.auto+="减速 %s%%，持续 %s 秒。"%[number(k.val(b)),number(k.add(b,1))]
			brief.cast="钳口宽 %s 节，蓄力 0.32 秒。"%number(7.6+k.add(a))
			brief.cast+=("夹一只小虫带行 %s 秒。沿途各 %s 口，重敌 4 口。"%[number(k.val(x)),number(k.val(x,1))] if alt else "全体 4 口，小虫定住 0.65 秒。")
		2:
			brief.auto="每 %s 秒打出 4.55 节宽波，沿途 2.4 口。直走 %s 节后射程增至 6.1 节。"%[cd,number(2.5-k.add(a))]
			brief.cast="冲 %s 节，沿途 3 口。撞墙震 %s 节，追加 2 口。"%[number(3.0-k.add(x,2)),number(3.2+k.add(b))]
			if alt: brief.cast+="再弹回 %s 节，追加 %s 口。"%[number(k.val(x)),number(k.val(x,1))]
		3:
			brief.auto="每 %s 秒甩出 %s 节，穿过整排小虫再拉回，去回各 1.4 口。"%[cd,number(5.2+k.add(a))]
			brief.cast="甩出 %s 节，去回各 1.5 口，回钩拖 3 节。"%number(6.4+k.add(a))
			brief.cast+=("钩住重敌把自己拉近 %s 节，落地震 %s 口。"%[number(k.val(x)),number(k.val(x,1))] if alt else "重敌受 3 口。")
			if k.level(b): brief.cast+="每拖一节加 %s 口。"%number(k.add(b,1))
		4:
			brief.auto="每 %s 秒双刃环扫 %s 节，各 2 口。转过 %s° 后挥得更快。"%[cd,number(3.6+k.add(a)),number(maxf(12,40-k.add(b)))]
			brief.cast="双刃扫过周围 %s 节，各 3 口。"%number(4.8+k.add(a))
			brief.cast+=("朝指针方向反弹 %s 枚普通弹，每枚 %s 口。"%[number(k.val(x,1)),number(k.val(x))] if alt else "拨掉指针方向最多 4 枚普通弹。")
		5:
			brief.auto="每 %s 秒抡一圈，扫到 %s 节。锤头 %s 口，铁链 %s 口。转身更快。"%[cd,number(3.85+k.add(b,1)),number(3+k.add(a)),number(1.85+k.add(a))]
			brief.cast="抛出 %s 节，0.38 秒后砸向半径 %s 节的地面。"%[number(5.4+k.add(b,1)),number(2.7+k.add(b))]
			brief.cast+=("%s 秒后向前补砸，每次 %s 口。"%[number(k.val(x)),number((5+k.add(a))*k.val(x,2)*0.01)] if alt else "砸出 %s 口，内圈小虫浮空。"%number(5+k.add(a)))
		6:
			brief.auto="每 %s 秒拍开整排，各 1.75 口。拦截前方 %s° 的普通弹，已蓄 %d / %d。"%[cd,number(100+k.add(b)),k.charge,3+int(k.add(a))]
			brief.cast="双门前推 4.6 节，耗光储弹打 %s 口，推退 %s 节。"%[number(2+0.8*k.charge),number(1+k.add(b,1))]
			if alt: brief.cast+="双门留在前方挡弹 %s 秒，期间不蓄能。"%number(k.val(x))
		7:
			brief.auto="每 %s 秒横扫 %s 节长的丝线，过线受 1.55 口。留线 %s 秒，移动可加速。"%[cd,number(6+k.add(b)),number(3+k.add(a))]
			if alt:
				brief.cast="拖着双梭的线扫敌，超过 %s 节断开，最长 %s 秒。"%[number(k.val(x)),number(4+k.add(a)-k.val(x,1))]
			else:
				brief.cast="扫出一条 %s 节长的横线，留在地上 %s 秒。"%[number(8+k.add(b)),number(4+k.add(a))]
			brief.cast+="过线受 2 口，减速 40% 持续 1 秒。"
		8:
			brief.auto="每 %s 秒抛 3 团蜡弹，炸开各 1.85 口。移动铺蜡，最多 %d 摊，踩中减速。"%[cd,8+int(k.add(a))]
			if alt:
				brief.cast="从两头对烧，每摊 %s 口，交汇爆 %s 口。连起 4 摊再迸射 7 团冰焰。"%[number(k.val(x,1)),number(k.val(x))]
			else:
				brief.cast="点燃指针附近的蜡，间距 %s 节内接火，每摊 1.5 口，单只最多 3 次。"%number(1.24+k.add(b))
			brief.cast+="无蜡时喷 3 股。"
		9:
			brief.auto="每 %s 秒在 %s 节内连起电网，主桥分出最多 4 道电弧，各 1.6 口。"%[cd,number(6+k.add(a))]
			brief.cast="连锁放电 %s 秒，每半秒 %s 口。目标死后自动换虫。"%[number(2+k.add(b)),number(k.val(x,2) if alt else 0.9)]
			brief.cast+=("落单劈 %s 次，每次 %s 口。"%[number(k.val(x)),number(k.val(x,1))] if alt else "落单受 2.4 口。")
		10:
			brief.auto="每 %s 秒扇射 3 束光，各贯穿 %s 节。撞墙折射，单只受 1.6 口。"%[cd,number(7+k.add(a))]
			brief.cast="扇射 5 束，各贯穿 %s 节，直击 2.4 口。"%number(9+k.add(a))
			brief.cast+=("撞墙分成夹角 %s° 的两束，各 %s 口。"%[number(k.val(x)),number((3.5+k.add(b))*k.val(x,1)*0.01)] if alt else "折射后 %s 口。"%number(3.5+k.add(b)))
			brief.cast+="每只只中一次。"
		_:
			var v := brood_values(k,n)
			var nums := {"a":number(v.x),"b":number(v.y)}
			brief.auto="每 %s 秒"%cd + gear.auto.format(nums)
			brief.cast=gear.cast.format(nums)
			if alt: brief.cast+=" "+card(x).text
	return brief

