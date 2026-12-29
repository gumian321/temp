extends RefCounted
## 百节蜕神。顺序与猎器编号一致。反应从头向尾传，双向组合也允许逆传。
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const Forms = preload("res://scripts/reboot/survival/molt_book.gd")
enum { NONE, PULL, EDGE, FIELD, RAY, WARD, LIFE }
enum { IDLE, CRUSH, SOAK, CONDUCT, DISCHARGE, REBOUND, CARRIER, RELAY, UNISON }
const FAC := ["金牙","聚控","锋重","场痕","电光","寒盾","活噬"]
const HUE := [Color("#FFD378"),Color("#78d8c1"),Color("#ff9e76"),Color("#b1df76"),Color("#e0bdff"),Color("#86d8ff"),Color("#fc8f9e")]
const MAIN := [0,1,2,1,2,2,5,1,3,4,4,3,6,4,5,2,3,1,6,4,6,2,3,2,1,1,5,3,6,1,2]
const SUB := [0,2,1,2,5,3,1,3,5,1,2,2,2,5,3,1,6,3,1,2,2,1,6,4,4,3,2,4,3,4,6]
const MUTATION := ["","挟尸撞阵","回钟反震","绞索连拖","逆风弹反","连星补砸","驻门壁垒","系身拖网","自燃冷焰","连环高压","分光折射","回犁双耕","透髓三穿","实心填震","碎霜飞霰","嗜血咬死","双生分裂","流砂余陷","复猎狂潮","四向斜织","三身合袭","猎跃追踏","连环鼓泡","双翼放刃","弧线易极","引渡护盾","六瓣飞棘","黑白反书","高空熔雨","倒抽死结","吞阵吐骨"]
const APEX := ["","镇狱龙钳","裂岳巨钟","千钩修罗索","万刃飓轮","陨星链枷","铜城天幕","天罗缚世网","冰火熔河","天雷枝狱","万花棱狱","九幽骨脊","血宴猩针","崩山九叠鼓","永冬霜暴","噬界锯阵","灾厄孢海","黑洞流砂渊","虫灾母巢","千弦裁决弩","百影分身阵","踏天蝗步","沸酸泡泡海","斩风千叶剪","电磁塌缩狱","冥火百灯祭","铁棘花神伞","狂草吞江山","焦土灭世炮","缝世肉球机","吞星古蠕"]
const ULT := ["雷网天坠","十字断头台","极寒堡垒反震","八方崩岳踏","焦土多米诺","深渊鲸吞","磁暴电锯阵","万针虫潮葬","焚墨化蛾","万花镜界"]
const DOMAIN := ["网中三杀再落雷锤","钩聚四方，半血斩首","霜盾吞弹，反射冰棘","踏出十字骨脊","点燃沿途蜡雷","砂涡噬髓，溢血转盾","磁轮绕体切割","群虫孵化活弩","引虫入墨，酸蚀增伤","镜像折光冲刺"]
const LINK := ["未接通","处决绞肉","陷阱灌注","导爆网","落点追击","反震过载","寄生载具","活体导体","同源谐振"]
const LAW := ["","聚控 → 锋重","聚控 → 场痕","场痕 ↔ 电光","锋重 ↔ 电光","寒盾 ↔ 任意","活噬 ↔ 锋重或场痕","活噬 ↔ 电光","同类 ↔ 同类"]
const WORK := ["","在聚怪中心投下后节重击","在聚怪中心铺设后节陷阱","连接地表残痕，沿路引爆","从落点放电，或沿电光补刀","每次挡弹加速相邻武器，附赠碎霜","让幼虫或空蜕带着邻节攻击","让幼虫或空蜕中继电光","加快攻击，每三击合力重击"]
const FOUR := [17,22,9,23]
const GUIDE := [[],[17,15],[25,16],[27,9],[5,19],[26,23],[18,16],[18,9],[5,30]]
# 没有指定目标时，优先推荐能演示当前武器特点的邻节。
const NEXT := [0,30,13,23,13,19,15,5,10,23,8,9,9,21,23,13,9,15,16,5,4,13,9,9,15,16,23,9,16,23,19]
const TRAIT := ["",
	"合钳挟起虫群，撞穿前排","宽波撞墙折返，沿路震散敌弹","三路倒钩同时回收","刀扇绕体旋切，急转加速",
	"三颗星锤绕节，落地连震","蓄满挡弹后向四面推墙","蛛丝交叉形成减速雷区","沿蜡路对燃，交汇迸发冰焰",
	"高压电桥分叉并传导伤害","五束折光，撞墙连续反射","三道骨脊留成棘墙","刺穿整列，带印猎物倒下时传染",
	"震波扩散三次，撞墙再震","霜晶破碎，连锁冻结邻敌","锯轮驻留，追击附近猎物","孢雷分裂三代，地面留毒",
	"吸住精英并卷回经验","幼虫击杀后分裂追猎","沿途命中变成四向弩架","残影交叉扑袭附近敌人",
	"跳向新目标，最多连踏十五次","酸泡传染，溶穿铜甲","六片飞刃追斩残敌","两极绕转，拉扯并切割夹缝",
	"三盏引魂灯连成火阵","伞面常驻，挡弹迸出十二棘","黑白墨交叠吞弹，墨流追敌","三炮齐发，空中洒落熔雨",
	"缝住整排，回抽挤压虫群","巨口两次合拢，吞吃后长大"]
const LIMIT := 10
const HOPS := 3
const DELAY := 0.40
const EXTRA_LIMIT := 6

static func base_size(lv: int) -> float:
	return minf(2.25,1.0+0.055*mini(lv-1,5)+0.12*maxi(0,lv-6))

static func overdrive_hits(lv: int) -> int:
	return maxi(0,floori((lv-6)/2.0))

static func rule(a: int,b: int) -> int:
	if not a or not b: return IDLE
	if a==b: return UNISON
	if a==WARD or b==WARD: return REBOUND
	if a==PULL and b==EDGE: return CRUSH
	if a==PULL and b==FIELD: return SOAK
	if a==RAY or b==RAY:
		match b if a==RAY else a:
			FIELD: return CONDUCT
			EDGE: return DISCHARGE
			LIFE: return RELAY
	if a==LIFE and b in [EDGE,FIELD] or b==LIFE and a in [EDGE,FIELD]: return CARRIER
	return IDLE

static func reaction(a: int,b: int) -> int:
	if a<=0 or b<=0 or a==b: return IDLE
	var kind:=rule(MAIN[a],MAIN[b])
	if kind!=IDLE: return kind
	# 逆序的聚控必须由玩家移到前面，否则副因子会把轮 → 斗误判为斗 → 轮。
	if MAIN[b]==PULL and MAIN[a] in [EDGE,FIELD]: return IDLE
	var alt:=rule(MAIN[a],SUB[b])
	return alt if alt else rule(SUB[a],MAIN[b])

static func secret(seq: Array) -> int:
	if seq.size()!=3: return -1
	var group:=Forms.group_of(seq[0])
	if group>=0 and seq[1] in Forms.TRIOS[group] and seq[2] in Forms.TRIOS[group]: return group
	return -1

static func mask(seq: Array) -> int:
	var group:=Forms.group_of(seq[0])
	var result:=0
	for n in seq:
		if group<0 or not n in Forms.TRIOS[group]: return 0
		result |= 1<<Forms.TRIOS[group].find(n)
	return result
