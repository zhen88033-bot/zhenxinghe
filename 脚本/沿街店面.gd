extends Node3D
## 沿街店铺里的人和事：离得最近的两家有店员、有顾客，货能拿起来结账，凳子能坐，饭能点，头能剪。
## 都是临时状态，不进存档。走到哪一步都能起身走人：没付钱的东西店员收回去，下了单的饭留在桌上。
## 位置全由 沿街陈设.gd 的 spot() 算，和家具对得上；改家具时一起改这里的 SEATS、GOODS。
const Devices := preload("res://脚本/数码设备.gd")
const PhoneBook := preload("res://脚本/手机账.gd")
const ResidentWork := preload("res://脚本/居民服务岗位.gd")
const Art := preload("res://脚本/沿街陈设.gd")
const Person := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Extra := preload("res://脚本/店铺添置.gd")
const Resident := preload("res://脚本/沿街居民.gd")
const LAYER := 1<<11      ## 店里的人单独一层，给店里那盏灯照
const FULL := 2            ## 同时有人的店最多几家
const NEAR := 15.0
const PACE := 1.25         ## 店员走路，米每秒
const HOME := Vector3(0,0.11,-7.48)

## [谁, 职业, 家境, 性子, 年纪]。做一身要两百来毫秒，所以就这十二身，加载时做好，大家轮着穿
const OUTFITS := [[1,"超市收银员",1,1,34],[1,"菜市场摊贩",0,1,46],[1,"药店店员",1,3,38],[1,"饭店服务员",0,1,27],[1,"开理发店的",1,1,33],[1,"商场导购",1,3,29],
	[1,"在自家店里帮忙",1,0,41],[0,"开五金店的",1,1,48],[0,"程序员",1,2,27],[0,"卖羊肉的",1,1,44],[1,"小学老师",1,2,31],[0,"大学老师",1,2,45]]
const STAFF := [0,1,2,7,6,3,6,3,5,4,5,8,5,6,5,6,10,10,10,7,9,6,7,6,8]
const GUESTS := [8,10,11,6]

## 能坐的地方：[右侧?, 沿墙, 离墙, 座高, 看向(沿墙, 离墙), 桌面高]
const SEATS := {
	5:Art.Bistro.SEATS,
	7:Art.Bistro.SEATS,
	6:[[false,-1.7,1.09,0.74,-1.7,0.4,1.09],[false,-0.85,1.09,0.74,-0.85,0.4,1.09],[false,0.0,1.09,0.74,0.0,0.4,1.09],[false,0.85,1.09,0.74,0.85,0.4,1.09],[false,1.7,1.09,0.74,1.7,0.4,1.09]],
	9:[[false,-1.45,0.95,0.54,-1.45,0.1,0.91],[false,0.0,0.95,0.54,0.0,0.1,0.91],[false,1.45,0.95,0.54,1.45,0.1,0.91]],
	8:[[false,0.22,1.99,0.43,0.22,3.4,0.0],[false,-0.78,1.99,0.43,-0.78,3.4,0.0]],
	16:[[false,0.93,1.99,0.46,-0.2,1.99,0.0],[false,-1.49,1.99,0.46,-0.2,1.99,0.0]],
	17:[[false,1.55,1.99,0.50,0.2,1.99,0.0]],
	14:[[false,-1.65,0.55,0.47,-1.65,1.6,0.0],[false,-1.05,0.55,0.47,-1.05,1.6,0.0]],
	18:[[false,-1.6,0.95,0.44,-1.6,0.35,0.67],[false,0.0,0.95,0.44,0.0,0.35,0.67],[false,1.6,0.95,0.44,1.6,0.35,0.67]],
	21:[[false,-0.8,1.08,0.45,-0.8,0.4,0.75],[false,0.8,1.08,0.45,0.8,0.4,0.75]]}

## 货：店名里带的字 -> [品名, 价钱, 给什么, 右侧?, 沿墙, 高, 离墙, 样子, 颜色]。食物、水、药进随身的包，别的让人高兴
const GOODS := {
	0:[["奶食",["奶豆腐",12,"food",false,0.7,1.25,0.45,"袋","efe9dc"]],["奶食",["酸奶",5,"water",true,-0.6,1.25,0.45,"瓶","e6dcc4"]],["",["锅巴",6,"food",false,0.7,1.25,0.45,"袋","d9a441"]],["",["矿泉水",2,"water",true,-0.6,1.25,0.45,"瓶","7fa6b0"]]],
	1:[["",["苹果",5,"food",false,-0.6,0.98,0.45,"果","c93a2c"]],["",["一袋小米",9,"food",true,0.4,0.95,0.45,"袋","e3c36a"]]],
	2:[["",["感冒药",8,"medicine",false,0.7,1.25,0.45,"盒","efe9dc"]]],
	3:[["",["地球仪",32,"心情12",false,-0.67,0.83,1.99,"球","3f7fb0"]],["体育",["乒乓球拍",18,"心情8",true,0.5,1.25,0.45,"盒","b8473a"]],["",["笔记本",4,"心情4",true,0.5,1.25,0.45,"书","3f6f8f"]]],
	4:[["",["玫瑰花束",22,"心情15",false,-0.25,0.36,1.68,"花","c2284a"]],["",["一束花",15,"心情12",false,0.3,0.95,0.4,"花","cb325e"]]],
	8:[["",["运动鞋",45,"心情14",true,0.4,1.3,0.35,"鞋","3f6f8f"]]],
	10:[["",["叠好的毛衣",36,"心情11",false,-0.23,0.83,1.82,"叠","b9785a"]],["",["外套",48,"心情15",true,0.9,1.3,0.4,"衣","b8473a"]]],
	11:[["",["耳机",28,"心情9",true,0.5,1.35,0.16,"盒","efe9dc"]]],
	12:[["珠宝",["银镯子",46,"心情14",true,0.4,1.0,0.36,"盒","8a4a3a"]],["",["墨镜",25,"心情8",true,0.4,1.27,0.13,"盒","44505c"]]],
	15:[["",["小鱼干",4,"鱼干",true,0.5,1.25,0.45,"袋","7fa6b0"]]],
	16:[["",["小说",16,"心情10",true,0.5,1.3,0.27,"书","8a4a3a"]]],
	20:[["豆腐",["豆腐干",6,"food",true,0.6,0.85,0.4,"盒","f0e6cc"]],["水产",["带鱼",16,"food",true,0.6,0.85,0.4,"盒","a9b6bc"]],["",["酱牛肉",18,"food",true,0.6,0.85,0.4,"盒","9a4a34"]]],
	21:[["",["茶叶",22,"心情9",true,0.5,1.25,0.2,"罐","3f6a5a"]]],
	22:[["",["灯泡",5,"心情3",false,1.95,1.2,0.3,"盒","efe9dc"]]],
	23:[["",["抱枕",20,"心情8",true,0.5,1.25,0.45,"枕","5a7f8a"]]],
	24:[["",["相册",12,"心情6",true,0.5,1.25,0.45,"书","5f8a5a"]]]}

## 坐下能点的：[品名, 价钱, 饱腹, 水分, 心情, 一口叫什么]
const MENU := {
	5:[["拉面",["牛肉面",12,36,18,6,"吃一口"]],["羊杂",["羊杂碎",15,38,20,7,"吃一口"]],["莜面",["莜面窝窝",14,40,8,7,"吃一口"]],["烧麦",["羊肉烧麦",14,38,4,8,"吃一个"]],["焙子",["焙子夹肉",9,32,2,6,"咬一口"]],["包子",["羊肉包子",8,30,4,6,"吃一个"]],
		["粥",["小米粥",5,20,22,5,"喝一口"]],["炒菜",["过油肉土豆片",18,42,6,8,"吃一口"]],["汉堡",["汉堡套餐",16,36,12,8,"咬一口"]],["",["家常面",11,34,16,5,"吃一口"]]],
	6:[["咖啡",["拿铁",16,4,20,12,"喝一口"]],["",["珍珠奶茶",10,8,22,12,"喝一口"]]],
	7:[["烤肉",["烤羊肉",36,52,4,14,"吃一口"]],["",["涮羊肉",38,54,10,14,"涮一片"]]],
	21:[["",["新茶",0,0,16,6,"抿一口"]]]}
const CHAT := {5:"里边坐，想吃啥坐下说。",6:"坐吧台那边，点好我给您端过去。",7:"几位？随便坐，锅子马上来。",9:"剪头发坐镜子跟前。",11:"样机随便玩，不买也没事。",13:"洗衣机空着呢，自己投就行。",
	14:"住店请到前台登记，退房时记得还卡。",15:"猫可以摸，手轻一点。",16:"书随便翻，站着看也行。",17:"钢琴能弹，试试音。",18:"孩子们放学才来，这会儿清静。",19:"节哀。需要什么跟我说。",20:"今早刚到的，新鲜。",21:"坐下喝泡茶，不收钱。",24:"复印一块一张，自己按就行。"}

class Spot extends StaticBody3D:
	var words: Callable
	var act: Callable
	func can_use() -> bool: return is_visible_in_tree() and words.call()!=""
	func prompt() -> String: return words.call()
	func use() -> void: if can_use(): act.call()

var city: City
var stream
var player: Player
var kept := []             # OUTFITS 做好的衣裳
var shops := {}
var hand := Node3D.new()
var carry := {}            # 手里拿的：{shop, good, paid}
var seat := {}             # 坐着的：{shop, i}
var here: Dictionary       # 人在哪家店里
var _look := 0.0
var _voice := AudioStreamPlayer3D.new()
var _notes := {}
var paint := {}

func setup(c: City, s) -> void:
	city = c
	stream = s
	name = "店里的人"
	add_child(_voice)
	_voice.max_distance = 18
	hand.name = "手里的东西"

func _exit_tree() -> void:
	drop_all()

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(hand) and hand.get_parent()==null: hand.free()

static func outfit(i: int) -> Dictionary:
	var o: Array = OUTFITS[i]
	return Looks.look(o[0],o[1],o[2],o[3],o[4],7001+i*13)

func warm() -> void:
	for i in kept.size(): Person._wardrobe[outfit(i).hash()] = kept[i]
	while kept.size()<OUTFITS.size():
		var doll := Person.new()
		doll.look = outfit(kept.size())
		kept.append(doll._tailor())
		doll.free()

func person(i: int) -> Person:
	var p := Person.new()
	p.look = outfit(i)
	Person._wardrobe[p.look.hash()] = kept[i]
	return p

# ───────── 哪几家有人 ─────────
func _physics_process(dt: float) -> void:
	if city.travel: player = city.travel.player
	if not player or kept.is_empty() or not is_visible_in_tree(): return
	var p := city.to_local(player.global_position)
	_look -= dt
	if _look<=0:
		_look = 0.25
		choose(p)
		for s in shops.values(): _glow(s)
	var was := here
	here = {}
	for s in shops.values():
		if stream.inside(s.b,p) and not stream.in_front(s.b,p): here = s
	# 门口的感应铃：进门响两声，柜台里的人抬头（见 _tick）
	if here and not (was and was.b.key==here.b.key) and here.clerk and Time.get_ticks_msec()-here.get("rang",-9000)>8000:
		here.rang = Time.get_ticks_msec()
		_ring(1318,0.7,here.root.to_global(Vector3(0,2.3,-0.5)),0.18)
		get_tree().create_timer(0.24).timeout.connect(_ring.bind(1046,0.9,here.root.to_global(Vector3(0,2.3,-0.5)),0.18))
	_leave()
	if seat: _sitting(dt)
	for s in shops.values(): _tick(s,dt)
	if carry: _hold()

func choose(p: Vector3) -> void:
	var list := []
	if not stream.fast:
		for b in stream.near_shops():
			if not b.near: continue
			var d: float = b.face.origin.distance_to(p)
			var inside: bool = stream.inside(b,p) and not stream.in_front(b,p)
			if not inside and d>(NEAR+3 if shops.has(b.key) else NEAR): continue
			list.append([-1.0 if inside else d-(2.0 if shops.has(b.key) else 0.0),b])
	list.sort_custom(func(a,c): return a[0]<c[0])
	list.resize(mini(list.size(),FULL))
	var keep := {}
	for q in list: keep[q[1].key] = q[1]
	for key in shops.keys():
		if not keep.has(key) or shops[key].open!=_open(shops[key].b) or not is_same(shops[key].b,keep[key]): close(shops[key])
	for key in keep:
		if shops.has(key): continue
		open(keep[key])
		return   # 一次只布置一家

func _glow(s: Dictionary) -> void:
	var sun: float = city.travel.day_night.sun_height if city.travel else 30.0
	s.spill.light_energy = 0.9*(1-smoothstep(-5.0,4.0,sun))*float(s.open)
	s.spill.visible = s.spill.light_energy>0.01

func _open(b: Dictionary) -> bool: return false if stream.alight(b) else stream.hour>=10 and stream.hour<22 if b.has("mall") else b.layout==14 or stream.business(b.seed_id,b.index,stream.hour)

func drop_all() -> void:
	for s in shops.values(): close(s)
	shops.clear()

func close(s: Dictionary) -> void:
	if is_instance_valid(s.get("hospitality")): s.hospitality.unmount()
	if is_instance_valid(s.get("resident_work")): s.resident_work.retire()
	if seat and seat.shop==s: stand()
	if carry and carry.shop==s and not carry.paid: _clear_hand()
	if is_instance_valid(s.root):
		s.root.hide()
		s.root.queue_free()
	shops.erase(s.b.key)

func open(b: Dictionary) -> void:
	var s := {b=b,open=_open(b),root=Node3D.new(),people=[],clerk={},orders={},drum={},phones={},rng=RandomNumberGenerator.new(),todo=[],seats=SEATS.get(b.layout,[]),taken={}}
	if b.has("hotel_floors"):s.seats=[]
	s.rng.seed = hash([b.seed_id,b.index,floori(stream.hour/2)])
	s.root.name = "人·"+b.title
	s.root.transform = b.face
	add_child(s.root)
	# 陈设自带亮度，人没有。这盏灯只照 LAYER 这一层，不漏到隔壁和街上
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0,2.7,-4)
	lamp.omni_range = 7
	lamp.omni_attenuation = 0.6
	lamp.light_energy = 0.6
	lamp.light_color = Color("fff1dc")
	lamp.light_specular = 0.2
	lamp.light_cull_mask = LAYER
	s.root.add_child(lamp)
	# 天黑以后店里的光洒到门口的台阶和人行道上
	var spill := OmniLight3D.new()
	spill.position = Vector3(b.door*0.5,1.9,0.75)
	spill.omni_range = 5.5
	spill.omni_attenuation = 1.1
	var tint: Vector3 = Extra.MOOD[b.layout][1]
	spill.light_color = Color(tint.x,tint.y,tint.z)*(1.0/tint.x)
	spill.light_specular = 0.3
	s.root.add_child(spill)
	s.spill = spill
	_glow(s)
	shops[b.key] = s
	if stream.alight(b): return   # 着火了，人都跑出去了
	# 先把活儿列出来，_tick 里一帧做一件，走过店门口不卡
	if s.open:
		s.todo.append(_hire.bind(s))
		if b.layout==7 or (b.layout==5 and is_instance_valid(city.travel)): s.taken[3]=true # 营业工单专座
		if b.layout!=7: _guests(s)
	s.todo.append(_seats.bind(s))
	if b.layout==6 and "奶茶" in b.title:
		s.todo.append(_tea_case.bind(s))
	var rows: Array = GOODS.get(b.layout,[])
	var own := rows.filter(func(g): return g[0]!="" and g[0] in b.title)   # 店名对得上的优先，没有才摆通用的
	for g in (own if own else rows.filter(func(g): return g[0]=="")): s.todo.append(_shelf.bind(s,g[1]))
	match b.layout:
		8: s.todo.append(_mirror.bind(s,false,-1.95))
		10: s.todo.append(_mirror.bind(s,false,-0.95))
		12: s.todo.append(_mirror.bind(s,false,1.6))
		11: s.todo.append(_phones.bind(s))
		13: s.todo.append(_washers.bind(s))
		15: s.todo.append(_cats.bind(s))
		16: s.todo.append(_reading.bind(s))
		17:
			s.todo.append(_piano.bind(s))
			s.todo.append(_drums.bind(s))
		24: s.todo.append(_copier.bind(s))
	if s.open and ResidentWork.supports(b): s.todo.append(_resident_work.bind(s))

func _resident_work(s: Dictionary) -> void:
	var u = ResidentWork.new()
	s.resident_work = u
	u.attach(self,s)

func _hire(s: Dictionary) -> void:
	var b: Dictionary = s.b
	var p := person(STAFF[b.layout])
	s.root.add_child(p)
	_lit(p)
	p.position = Vector3(-1.25,.11,-3.16) if b.has("hotel_floors") else HOME
	var pick := absi(hash([b.seed_id,b.index]))
	s.clerk = {node=p,name=Resident.SURNAMES[pick%20]+Resident.LAST[pick/20%20],path=[],yaw=PI,phase=0.0,job={},dish=null}
	if b.layout==5:
		s.clerk.home=Vector3(1.26*(b.w-.08)/4.2,.11,-4.32)
		p.position=s.clerk.home
	if is_instance_valid(city.travel):
		s.hospitality = load("res://脚本/餐旅岗位.gd").shop(city.travel,s)
		if is_instance_valid(s.hospitality): s.hospitality.boss = s.clerk.name
		if b.layout==7 and is_instance_valid(s.hospitality): s.hospitality.service.connect_shop(s,self)
	_spot(s,p,Vector3.ZERO,Vector3(0.62,1.85,0.62),func(): return _clerk_words(s),func(): _clerk_use(s))

static func _pick(rows: Array,title: String) -> Array:
	for q in rows: if q[0]=="" or q[0] in title: return q[1]
	return []

func at(s: Dictionary,right: bool,x: float,y: float,z: float) -> Vector3: return Art.spot(s.b,right,x,y,z)

func _spot(s: Dictionary,parent: Node3D,pos: Vector3,size: Vector3,words: Callable,act: Callable) -> Spot:
	var q := Spot.new()
	q.collision_layer = 2
	q.collision_mask = 0
	q.words = func() -> String: return "" if not player or player.baby or player.held or player.riding or player.flying else words.call()
	q.act = act
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = size
	cs.position.y = size.y/2
	q.add_child(cs)
	parent.add_child(q)
	q.position = pos
	return q

func _yaw(a: Vector3,b: Vector3) -> float: return atan2(a.x-b.x,a.z-b.z)

func say(words: String) -> void: if player: player.notice.emit(words)

## 不开人生模式就不花钱，也不涨数值
func pay(cost: int) -> bool:
	var d: Dictionary = player.life.data
	if not d.enabled or cost==0: return true
	if d.cash<cost:
		say("钱不够，还差 ¥%d" % (cost-d.cash))
		return false
	d.cash -= cost
	Foley.play(player, Foley.COIN, -11.0)
	return true

func feel(i: int,n: float) -> void: if player.life.data.enabled: player.life.change(i,n)

# ───────── 店员 ─────────
func _clerk_words(s: Dictionary) -> String:
	if carry and not carry.paid: return "结账 · %s ¥%d" % [carry.good[0],carry.good[1]]
	if s.has("samples"):
		var job: Dictionary=s.clerk.job
		if job.get("kind")=="递杯": return "取%s · ¥%d" % [job.key,Tea.MENU[job.key][0]]
		if job.get("kind")=="调茶": return "正在调制"+job.key
		return "对准收银台绿牌点奶茶 · 甜点在玻璃柜里选"
	return "和%s说话" % s.clerk.name

func _clerk_use(s: Dictionary) -> void:
	if carry and not carry.paid:
		var g: Array = carry.good
		if carry.shop!=s: return say("这不是我们店的东西。")
		if carry.has("device"):
			var id: String = carry.device
			var book := PhoneBook.of(player.life.data)
			if not Devices.owned(book,id) and not pay(g[1]): return
			Devices.equip(book,id)
			_clear_hand()
			return say("已启用%s · "%id+("打开手机相机试试变焦" if id in Devices.PHONES else "打开手机相册，选照片交给电脑处理"))
		var what: String = g[2]
		var d: Dictionary = player.life.data
		var supply := what in preload("res://脚本/生存.gd").SUPPLIES
		if d.enabled and supply and d[what] >= 9: return say("背包这一格已满，先腾出位置再结账")
		if not pay(g[1]): return
		carry.paid = true
		if what=="鱼干": return say("%s：¥%d，拿好。去喂喂猫吧。" % [s.clerk.name,g[1]])
		if d.enabled:
			if supply: d[what] += 1
			else: feel(5,float(what.trim_prefix("心情")))
		_clear_hand()
		return say("%s：¥%d，慢走啊。　%s收进包里了" % [s.clerk.name,g[1],g[0]])
	if s.has("samples"):
		if s.clerk.job.get("kind")=="递杯": _collect_drink(s)
		else: say(_clerk_words(s))
		return
	say("%s：%s" % [s.clerk.name,CHAT.get(s.b.layout,"随便看，看好了拿到柜台来。")])

func _go(s: Dictionary,to: Vector3) -> void:
	var c: Dictionary = s.clerk
	if s.b.layout==5:
		c.path=[Vector3(0,.11,c.node.position.z),Vector3(0,.11,to.z),to]
		return
	var side: float = signf(at(s,false,0,0,0).x)*1.5*(s.b.w-0.08)/4.2
	var out := [Vector3(side,HOME.y,HOME.z),Vector3(side,HOME.y,-6.15),Vector3(0,HOME.y,-6.0)]
	var from: Vector3 = c.node.position
	c.path = []
	if from.z<-6.9 and to.z>-6.9: c.path.append_array(out)
	elif from.z>-6.9 and to.z<-6.9:
		c.path = [Vector3(0,HOME.y,from.z)]
		out.reverse()
		c.path.append_array(out)
	else: c.path.append(Vector3(0,HOME.y,from.z))
	if to.z>-6.9: c.path.append(Vector3(0,HOME.y,to.z))
	c.path.append(to)

func _tick(s: Dictionary,dt: float) -> void:
	if s.todo: s.todo.pop_front().call()
	for g in s.people: _guest(g,dt)
	for i in s.drum: _spin(s,i,dt)
	for cat in s.get("cats",[]): _purr(cat,dt)
	if s.has("refills"):
		for i in range(s.refills.size()-1,-1,-1):
			var row: Array=s.refills[i]
			row[1]-=dt
			if row[1]<=0:
				if is_instance_valid(row[0]): row[0].show()
				s.refills.remove_at(i)
	if s.clerk.is_empty(): return
	var c: Dictionary = s.clerk
	var p: Person = c.node
	if c.path:
		var to: Vector3 = c.path[0]
		var gap := to-p.position
		c.yaw = lerp_angle(c.yaw,_yaw(p.position,to),1-exp(-dt*10)) if gap.length()>0.05 else c.yaw
		p.position = p.position.move_toward(to,PACE*dt)
		c.phase += PACE*dt*3.85
		p.pose(c.yaw,0,c.phase,false,false,false,false,false,Vector3(0,0,-PACE))
		if c.dish: _bear(p,c.dish)
		if p.position.distance_to(to)<0.02: c.path.pop_front()
		return
	if c.job: return _work(s,dt)
	for i in s.orders:   # 该做的单子
		if s.orders[i].step=="下单":
			s.orders[i].step = "做"
			c.job = {kind="做",i=i,t=0.0}
			if s.b.layout==5:_go(s,Vector3(.93*(s.b.w-.08)/4.2,.11,-6.69))
			return
	if c.has("home") and p.position.distance_to(c.home)>.05:
		if s.b.layout==5:_go(s,c.home)
		else:c.path=[Vector3(0,.11,-4.32),c.home]
		return
	if not s.b.has("hotel_floors") and not c.has("home") and p.position.distance_to(HOME)>0.05: return _go(s,HOME)
	# 闲着：有人进来就看着他
	var look := PI
	if here==s: look = _yaw(p.position,s.root.to_local(player.global_position))
	c.yaw = lerp_angle(c.yaw,look,1-exp(-dt*4))
	p.pose(c.yaw,0,0,false,false)

func _bear(p: Person,dish: Node3D) -> void:
	dish.position = Vector3(0,1.0,-0.4)
	for k in 2: p.reach(k,Vector3((k*2-1)*0.14,1.0,-0.38))

func _work(s: Dictionary,dt: float) -> void:
	var c: Dictionary = s.clerk
	var p: Person = c.node
	var job: Dictionary = c.job
	job.t += dt
	match job.kind:
		"调茶","递杯": _mix(s,dt)
		"接菜":
			p.pose(0,-.2,0,false,false)
			p.reach(1,Vector3(.12,1,-.46))
			if job.t>.6:s.hospitality.service.collect()
		"做":   # 转过身在台面上忙活
			c.yaw = lerp_angle(c.yaw,0.0 if s.b.layout==5 else PI,1-exp(-dt*8))
			p.pose(c.yaw,0,0,false,false)
			for k in 2: p.reach(k,Vector3((k*2-1)*0.13+0.06*sin(job.t*7+k*2),1.08+0.03*sin(job.t*9+k),-0.4))
			if job.t<4.0: return
			var row: Array = s.seats[job.i]
			c.dish = _dish(s)
			p.add_child(c.dish)
			job.kind = "送"
			_go(s,_beside(s,row))
		"送":
			if s.b.layout==7 and not s.hospitality.service.settle():
				c.dish.queue_free()
				c.dish=null
				c.job={}
				return
			var order: Dictionary = s.orders.get(job.i,{})
			var q: Array = s.seats[job.i]
			if order:
				order.step = "吃"
				c.dish.reparent(s.root,false)
				order.dish = c.dish
				Foley.play(order.dish, Foley.PLATE, -12.0)
				order.dish.transform = Transform3D(Basis.IDENTITY,_plate(s,q))
				if seat and seat.shop==s and seat.i==job.i: say("%s：%s，趁热。" % [c.name,order.row[0]] if s.b.layout!=21 else "%s：小心烫，先闻闻香。" % c.name)
			elif c.dish: c.dish.queue_free()
			c.dish = null
			c.job = {}
		"剪":
			var q: Array = s.seats[job.i]
			var chair := at(s,q[0],q[1],0,q[2])
			c.yaw = lerp_angle(c.yaw,_yaw(p.position,chair),1-exp(-dt*8))
			p.pose(c.yaw,0,0,false,false)
			var snip := absf(sin(job.t*9))*0.03
			p.reach(0,Vector3(-0.12,1.3+0.03*sin(job.t*1.7),-0.42))
			p.reach(1,Vector3(0.12+snip,1.34+0.05*sin(job.t*1.3),-0.4))
			if fmod(job.t,0.42)<dt and job.t>1: Foley.play(p, Foley.SNIP, -13.0, 1.0 + snip * 3, Vector3.UP * 1.3)
			if not seat or seat.shop!=s or seat.i!=job.i:
				say("%s：哎，还没剪完呢！" % c.name)
				c.job = {}
			elif job.t>12:
				c.job = {}
				if pay(20):
					feel(4,24)
					feel(5,8)
					say("%s：好了，照照镜子。　¥20" % c.name)

## 店员站在客人哪一边：靠过道
func _beside(s: Dictionary,q: Array) -> Vector3:
	return at(s,q[0],q[1] if s.b.layout!=9 else q[1]+0.3,0,1.62)

func _plate(s: Dictionary,q: Array) -> Vector3:
	match s.b.layout:
		5,7: return at(s,q[0],lerpf(q[4],q[1],0.42),q[6],q[2])
		6: return at(s,q[0],q[1],q[6],0.6)
	return at(s,q[0],q[1],q[6],0.62)

# ───────── 顾客 ─────────
func _guests(s: Dictionary) -> void:
	var rng: RandomNumberGenerator = s.rng
	var many := rng.randi_range(0,2)
	if s.b.layout in [5,7] and (stream.hour>11.3 and stream.hour<13.5 or stream.hour>17.3 and stream.hour<20): many = 2
	if s.seats: many = mini(many,s.seats.size()-1)   # 总给你留个座
	var chairs := range(s.seats.size()).filter(func(i):return not s.taken.has(i))
	for j in many:
		var g := {phase=rng.randf()*9,t=0.0,sit=false}
		var kind: int = GUESTS[(rng.randi()%2)*2+j]
		if chairs and s.b.layout!=18 and (j==0 or not s.b.layout in [8,16]):   # 鞋店、书店只一个人坐着，另一个照旧看货
			var i: int = chairs.pop_at(rng.randi()%chairs.size())
			var q: Array = s.seats[i]
			s.taken[i] = true
			g.sit = true
			g.at = at(s,q[0],q[1],q[3]-0.80,q[2])
			g.yaw = _yaw(at(s,q[0],q[1],0,q[2]),at(s,q[0],q[4],0,q[5]))
			g.eats = MENU.has(s.b.layout)
			if g.eats:
				var d := _dish(s)
				s.root.add_child(d)
				d.position = _plate(s,q)
		elif not s.b.layout in [14,18,9,17]:
			var right := bool(j%2)
			var x := rng.randf_range(-1.7,1.9)
			var deep: float = Art.widths[s.b.layout][int(right)]
			g.at = at(s,right,x,0,deep+0.34)
			g.yaw = _yaw(g.at,at(s,right,x,0,0))
		else: continue
		s.todo.append(_welcome.bind(s,g,kind))

func _welcome(s: Dictionary,g: Dictionary,kind: int) -> void:
	g.node = person(kind)
	s.root.add_child(g.node)
	_lit(g.node)
	g.node.position = g.at
	s.people.append(g)

func _lit(root: Node) -> void:
	for mi in root.find_children("*","MeshInstance3D",true,false): mi.layers |= LAYER

func _guest(g: Dictionary,dt: float) -> void:
	g.t += dt
	var p: Person = g.node
	var beat := fmod(g.t+g.phase,6.5)
	if g.sit:
		p.sit(g.yaw)
		if g.eats and beat<1.6: p.reach(1,Vector3(0.17,0.95,-0.42).lerp(Vector3(0.05,1.42,-0.24),sin(beat/1.6*PI)))
	else:   # 看货：隔一阵伸手摸一件
		p.pose(g.yaw,-0.25,0,false,false)
		if beat<2.4: p.reach(1,Vector3(0.27,0.75,-0.1).lerp(Vector3(0.16,1.24,-0.5),sin(beat/2.4*PI)))

# ───────── 坐 ─────────
func _seats(s: Dictionary) -> void:
	s.seat_spots = {}
	for i in s.seats.size():
		if s.taken.has(i): continue
		var q: Array = s.seats[i]
		var a := at(s,q[0],q[1],0,q[2])
		var spot := _spot(s,s.root,a,Vector3(0.52 if s.b.layout!=14 else 0.9,q[3]+0.3,0.52),func(): return _seat_words(s,i),func(): _seat_use(s,i))
		s.seat_spots[i] = spot
		if q[6]<=0: continue
		# 桌面那一截也算这个座：坐下后低头对着它点单、动筷子
		var top := CollisionShape3D.new()
		top.shape = BoxShape3D.new()
		top.shape.size = Vector3(0.62,0.56,0.62) if s.b.layout!=9 else Vector3(0.12,1.3,1.0)
		var over := _plate(s,q) if s.b.layout!=9 else at(s,q[0],q[4],0.85,0.14)
		top.position = over-a+Vector3.UP*(0.2 if s.b.layout!=9 else 0.65)
		if s.b.layout==6:
			top.shape.size.y=.09
			top.position.y=over.y-a.y+.04
		spot.add_child(top)

func _seat_words(s: Dictionary,i: int) -> String:
	if is_instance_valid(s.get("resident_work")) and s.resident_work.chair==i: return ""
	if not seat or seat.shop!=s or seat.i!=i: return "坐下" if not carry or carry.paid else ""
	var kind: int = s.b.layout
	if kind==7 and is_instance_valid(s.get("hospitality")):
		var kitchen=s.hospitality.service
		var order:Dictionary=s.orders.get(i,{})
		var selected:Array=kitchen.Food.MENU[kitchen.selected]
		if not order:return "点%s ¥%d · 收银台可换菜"%[selected[0],selected[1]]
		if order.step!="吃":return order.row[0]+" · "+order.step+" · 随时可起身"
		return "%s · %s · 还剩 %d 口"%[order.row[0],order.row[5],order.left]
	if MENU.has(kind):
		var o: Dictionary = s.orders.get(i,{})
		var row := _pick(MENU[kind],s.b.title)
		if o.is_empty():
			if s.clerk.is_empty(): return "店里打烊了"
			return "点一份%s ¥%d" % [row[0],row[1]] if row[1] else "尝一泡新茶"
		match o.step:
			"下单","做": return "正在做，稍等 · 随时能起身"
			"吃": return "%s · 还剩 %d 口" % [row[5],o.left]
	if kind==9:
		if s.clerk.is_empty(): return "店里打烊了"
		if s.clerk.job.get("kind","")=="剪": return "正在"+("修指甲" if "美甲" in s.b.title else "剪头发")+" · 随时能起身"
		return ("做个指甲" if "美甲" in s.b.title else "剪个头发")+" ¥20"
	if kind==18: return "在本子上画一笔"
	return "歇着 · 移动起身"

func _seat_use(s: Dictionary,i: int) -> void:
	if not seat or seat.shop!=s or seat.i!=i: return sit(s,i)
	var kind: int = s.b.layout
	if kind==7:
		if not is_instance_valid(s.get("hospitality")):return
		var order:Dictionary=s.orders.get(i,{})
		if order.is_empty():s.hospitality.service.request(i)
		elif order.step=="吃" and not seat.has("bite"):
			seat.bite=preload("res://脚本/堂食动作.gd").new()
			seat.bite.start(player,order)
		return
	if MENU.has(kind) and s.clerk:
		var o: Dictionary = s.orders.get(i,{})
		var row := _pick(MENU[kind],s.b.title)
		if o.is_empty():
			if pay(row[1]): s.orders[i] = {row=row,step="下单",left=4,dish=null}
		elif o.step=="吃":
			o.left -= 1
			for k in 3: feel([1,2,5][k],row[k+2]/4.0)
			o.dish.scale = Vector3.ONE*(0.76+0.06*o.left)
			Foley.play(player, Foley.SIP if kind == 21 else Foley.PLATE, -13.0)
			if o.left==0:
				o.dish.queue_free()
				s.orders.erase(i)
				say("%s见底了" % row[0])
	elif kind==9 and s.clerk and s.clerk.job.is_empty():
		s.clerk.job = {kind="剪",i=i,t=0.0}
		_go(s,_beside(s,s.seats[i]))
	elif kind==18: _draw(s,i)

func sit(s: Dictionary,i: int) -> void:
	stand()
	if not is_instance_valid(s.b.get("furniture")): return
	var q: Array = s.seats[i]
	var a := at(s,q[0],q[1],0,q[2])
	seat = {shop=s,i=i,body=s.b.furniture,at=s.root.to_global(a),t=0.0}
	player.add_collision_exception_with(seat.body)
	player.global_position = seat.at+Vector3.UP*0.02
	player.velocity = Vector3.ZERO
	player.shop_seated = true
	player.look_to(_yaw(a,at(s,q[0],q[4],0,q[5]))+s.root.global_rotation.y,-0.5 if MENU.has(s.b.layout) or s.b.layout==18 else -0.05)
	player.reset_physics_interpolation()

func stand() -> void:
	if not seat: return
	if not is_instance_valid(player):
		seat = {}
		return
	var s: Dictionary = seat.shop
	var q: Array = s.seats[seat.i]
	if seat.has("bite"):seat.bite.stop()
	player.shop_seated = false
	if is_instance_valid(seat.body): player.remove_collision_exception_with(seat.body)
	if is_instance_valid(s.root) and player.global_position.distance_to(seat.at)<1.5 and not player.riding:
		player.global_position = s.root.to_global(at(s,q[0],q[1],0.02,Art.widths[s.b.layout][int(q[0])]+0.36))
		player.reset_physics_interpolation()
	seat = {}

func _sitting(dt: float) -> void:
	seat.t += dt
	if seat.t<0.15: return
	if player.locked or player.flying or player.riding or player.held or Vector2(player.velocity.x,player.velocity.z).length()>0.4 or player.global_position.distance_to(seat.at)>0.5: return stand()
	if seat.has("bite"):
		var o:Dictionary=seat.shop.orders[seat.i]
		if seat.bite.tick(dt):
			seat.bite.stop()
			seat.erase("bite")
			for k in 3: feel([1,2,5][k],o.row[k+2]/4.0)
			Foley.play(player,Foley.PLATE,-13.0)
			if o.left==0:
				o.dish.queue_free()
				seat.shop.orders.erase(seat.i)
				say("%s见底了"%o.row[0])
	if seat.shop.b.layout==14: feel(3,dt*0.35)

# ───────── 拿货 ─────────
func _shelf(s: Dictionary,row: Array) -> void:
	var a := at(s,row[3],row[4],0,row[6])
	var deep: float = Art.widths[s.b.layout][int(row[3])]
	var item := _thing(row)
	s.root.add_child(item)
	if row[6]>1.3:   # 摆在中岛上的，从两边过道都够得着
		item.position = at(s,row[3],row[4],row[5],row[6])
		_spot(s,s.root,item.position-Vector3.UP*0.04,Vector3(0.42,0.62,0.42),func(): return _shelf_words(s,row),func(): _shelf_use(s,row))
		return
	item.position = at(s,row[3],row[4],row[5]+0.02,minf(row[6]+0.12,deep-0.05))
	var face := at(s,row[3],row[4],0,deep/2+0.03)
	_spot(s,s.root,Vector3(face.x,row[5]-0.25,face.z),Vector3(deep*s.b.w/4.2+0.1,0.75,1.3),func(): return _shelf_words(s,row),func(): _shelf_use(s,row))

func _shelf_words(s: Dictionary,row: Array) -> String:
	if not carry: return "拿起%s ¥%d" % [row[0],row[1]] if s.open else ""
	return "放回"+row[0] if carry.shop==s and carry.good==row and not carry.paid else ""

func _shelf_use(s: Dictionary,row: Array) -> void:
	Foley.play(player, Foley.PAPER if row[7]=="书" else Foley.BAG, -12.0)
	if carry: return _clear_hand()
	if seat: stand()
	carry = {shop=s,good=row,paid=false}
	hand.add_child(_thing(row))
	_hold()

func _hold() -> void:
	var holder: Node3D = player._avatar if player.third_person else player.cam
	if hand.get_parent()!=holder:
		if hand.get_parent(): hand.reparent(holder,false)
		else: holder.add_child(hand)
	hand.position = Vector3(0.36,0.79,-0.24) if player.third_person else Vector3(0.24,-0.27,-0.5)
	hand.scale = Vector3.ONE*(1.0 if player.third_person else 0.55)
	hand.rotation = Vector3(0,PI-0.35,0) if player.third_person else Vector3(0.1,-0.35,0)

func _clear_hand() -> void:
	carry = {}
	if not is_instance_valid(hand): return
	for c in hand.get_children():
		c.hide()
		c.queue_free()

## 出了门还没付钱：店员追一句，东西收回去
func _leave() -> void:
	if not carry: return
	if carry.paid:
		if carry.shop!=here:   # 没喂出去的鱼干揣进包里
			_clear_hand()
		return
	if here==carry.shop: return
	var c: Dictionary = carry.shop.clerk
	say("%s还没付钱，放回去了" % carry.good[0] if c.is_empty() else "%s：哎，%s还没付钱呢！　店员收了回去" % [c.name,carry.good[0]])
	_clear_hand()

# ───────── 小物件 ─────────
func _box(root: Node3D,pos: Vector3,size: Vector3,tint: Color,glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.mesh.size = size
	mi.material_override = _mat(tint,glow)
	root.add_child(mi)
	mi.position = pos
	return mi

func _mat(tint: Color,glow := false) -> StandardMaterial3D:
	var key := [tint,glow]
	if not paint.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		m.roughness = 0.6
		m.emission_enabled = true   # 屋里没有灯，跟陈设一样自带一点亮
		m.emission = tint
		m.emission_energy_multiplier = 1.1 if glow else 0.38
		paint[key] = m
	return paint[key]

func _shaped(key: String,draw: Callable) -> MeshInstance3D:
	if not paint.has(key):
		var s := Shaper.new()
		draw.call(s)
		var mesh := s.mesh()
		for j in mesh.get_surface_count(): if mesh.surface_get_name(j)=="实体": mesh.surface_set_material(j,stream.art.stuff)
		paint[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = paint[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## 单摆着的、拿在手里的，和架上的是同一件：有对应包装的直接用 沿街陈设.gd 的货
const LOOKS := {"锅巴":"袋·锅巴","矿泉水":"瓶·矿泉水","感冒药":"药·感冒灵","笔记本":"本0","小鱼干":"袋·小鱼干","小说":"封0","茶叶":"茶1","相册":"本4"}

func _thing(row: Array) -> MeshInstance3D:
	return _shaped("货"+row[0]+row[7]+row[8],_mould.bind(row[0],row[7],Color(row[8])))

func _mould(s: Shaper,what: String,shape: String,c: Color) -> void:
	var white := Art.CREAM
	var art = stream.art
	art.s = s
	art.fine = true
	if LOOKS.has(what): return art._goods(LOOKS[what],1.15)
	match shape:
		"果": return art._fruit(0)
		"花": return art.bouquet(0,0,0,0,false)
		"鞋": return art.shoe(0,0,0,4)
		"球": return Extra._globe(art,Vector3.ZERO,0.8)
		"叠": return art.folded(0,0,0,4,c)
	match shape:
		"袋":
			s.hexa([Vector3(-0.09,0,-0.05),Vector3(0.09,0,-0.05),Vector3(0.09,0,0.05),Vector3(-0.09,0,0.05),Vector3(-0.085,0.25,-0.008),Vector3(0.085,0.25,-0.008),Vector3(0.085,0.25,0.008),Vector3(-0.085,0.25,0.008)],Shaper.PLAIN,c)
			for k: float in [-1,1]: s.box(-0.055,0.08,k*0.04-0.012,0.055,0.15,k*0.04+0.012,Shaper.PLAIN,white)
		"瓶":
			s.lathe(Vector3.ZERO,[[0.04,0],[0.042,0.15],[0.018,0.2],[0.018,0.22]],14,Shaper.PLAIN,c)
			s.tube(Vector3(0,0.05,0),Vector3(0,0.12,0),0.044,0.044,14,Shaper.PLAIN,white)
			s.tube(Vector3(0,0.21,0),Vector3(0,0.24,0),0.022,0.022,12,Shaper.PLAIN,Color("3f6f8f"),true)
		"果":
			s.ell(Vector3(0,0.07,0),Vector3(0.075,0.07,0.075),18,10,Shaper.PLAIN,c)
			s.tube(Vector3(0,0.13,0),Vector3(0.01,0.17,0),0.006,0.005,6,Shaper.PLAIN,Art.INK)
			s.leaf(Vector3(0,0.14,0),Vector3(1,0.4,0).normalized(),0.06,0.03,Color("5f8a3a"),0,1)
		"书":
			s.box(-0.075,0,-0.014,0.075,0.21,0.014,Shaper.PLAIN,c)
			s.box(-0.07,0.004,-0.011,0.078,0.206,0.011,Shaper.PLAIN,white)
			for k: float in [-1,1]: s.box(-0.04,0.12,k*0.015-0.001,0.04,0.16,k*0.015+0.001,Shaper.PLAIN,white)
		"花":
			s.lathe(Vector3.ZERO,[[0.035,0],[0.05,0.1],[0.12,0.27]],14,Shaper.WOOL,white)
			for i in 9:
				var q := Vector3(cos(i*2.4),0,sin(i*2.4))*sqrt(i)*0.036+Vector3.UP*(0.3-i*0.005)
				s.ell(q,Vector3(0.042,0.036,0.042),10,5,Shaper.PLAIN,c if i%3 else Color("f2cc56"))
				s.leaf(q-Vector3.UP*0.04,Vector3(cos(i*2.4),0.6,sin(i*2.4)).normalized(),0.09,0.035,Color("5a8a4c"),0,1)
		"鞋":
			for k: float in [-1,1]:
				var x := k*0.055
				s.box(x-0.045,0,-0.13,x+0.045,0.03,0.13,Shaper.PLAIN,white)
				s.hexa([Vector3(x-0.04,0.03,-0.125),Vector3(x+0.04,0.03,-0.125),Vector3(x+0.035,0.03,0.125),Vector3(x-0.035,0.03,0.125),Vector3(x-0.03,0.13,-0.12),Vector3(x+0.03,0.13,-0.12),Vector3(x+0.028,0.055,0.115),Vector3(x-0.028,0.055,0.115)],Shaper.PLAIN,c)
				for m in 3: s.box(x-0.025,0.085-m*0.013,m*0.03-0.004,x+0.025,0.1-m*0.013,m*0.03+0.004,Shaper.PLAIN,white)
		"衣":
			s.hexa([Vector3(-0.15,0,-0.02),Vector3(0.15,0,-0.02),Vector3(0.15,0,0.02),Vector3(-0.15,0,0.02),Vector3(-0.12,0.36,-0.02),Vector3(0.12,0.36,-0.02),Vector3(0.12,0.36,0.02),Vector3(-0.12,0.36,0.02)],Shaper.WOOL,c)
			for k: float in [-1,1]: s.tube(Vector3(k*0.12,0.34,0),Vector3(k*0.2,0.06,0),0.035,0.028,10,Shaper.WOOL,c.darkened(0.08),true)
			for m in 4: s.box(-0.006,0.05+m*0.08,0.02,0.006,0.062+m*0.08,0.025,Shaper.PLAIN,white)
			s.path([Vector3(0,0.36,0),Vector3(0,0.41,0),Vector3(0.025,0.43,0)],0.005,6,Shaper.METAL,Art.STEEL)
		"罐":
			s.lathe(Vector3.ZERO,[[0.055,0],[0.075,0.05],[0.07,0.14],[0.045,0.17],[0.052,0.19],[0,0.21]],16,Shaper.PLAIN,c)
		"枕":
			s.ell(Vector3(0,0.13,0),Vector3(0.18,0.13,0.07),16,8,Shaper.WOOL,c)
		_:
			s.box(-0.08,0,-0.05,0.08,0.13,0.05,Shaper.PLAIN,c)
			for k: float in [-1,1]: s.box(-0.055,0.04,k*0.051-0.001,0.055,0.09,k*0.051+0.001,Shaper.PLAIN,Color("3f8f6a") if c.get_luminance()>0.7 else white)

func _dish(s: Dictionary) -> MeshInstance3D:
	var row := _pick(MENU[s.b.layout],s.b.title)
	var key: String = row[0]
	return _shaped("菜"+key,func(q: Shaper):
		var white := Art.CREAM
		if key in ["拿铁","珍珠奶茶"]:
			q.lathe(Vector3.ZERO,[[0.036,0],[0.048,0.13],[0.05,0.13],[0,0.125]],16,Shaper.PLAIN,Color("b98a5e") if key=="珍珠奶茶" else white)
			if key=="拿铁": q.tube(Vector3(0,0.03,0),Vector3(0,0.09,0),0.0455,0.0475,16,Shaper.PLAIN,Color("8a5a3a"))
			else:
				q.tube(Vector3(0.01,0.05,0),Vector3(0.03,0.22,0),0.007,0.007,8,Shaper.PLAIN,Color("c93a5c"),true)
				for i in 14: q.ell(Vector3(cos(i*2.4)*0.037,0.012+i%3*0.014,sin(i*2.4)*0.037),Vector3.ONE*0.009,6,4,Shaper.PLAIN,Color("33201a"))
		elif key=="新茶":
			q.lathe(Vector3.ZERO,[[0.02,0],[0.038,0.045],[0.034,0.045],[0,0.036]],14,Shaper.PLAIN,white)
			q.tube(Vector3(0,0.036,0),Vector3(0,0.038,0),0.033,0.033,14,Shaper.PLAIN,Color("b98a3c"),true)
		elif key in ["羊肉包子","汉堡套餐","烤羊肉","涮羊肉","过油肉土豆片","莜面窝窝"]:
			q.lathe(Vector3.ZERO,[[0.08,0],[0.16,0.022],[0.155,0.026],[0,0.012]],22,Shaper.PLAIN,white)
			for i in 9:
				var o := Vector3(cos(i*2.4),0,sin(i*2.4))*sqrt(i)*0.04+Vector3.UP*0.035
				match key:
					"羊肉包子": if i<4: q.ell(Vector3(cos(i*PI/2),0,sin(i*PI/2))*0.068+Vector3.UP*0.045,Vector3(0.05,0.037,0.05),12,6,Shaper.PLAIN,Color("f3ead6"))
					"汉堡套餐":
						if i==0:
							for m in 4: q.ell(Vector3(-0.04,0.03+m*0.02,0),Vector3(0.062,0.016,0.062),14,5,Shaper.PLAIN,[Color("d39a50"),Color("6f3d28"),Color("7aa04a"),Color("d39a50")][m])
						else: q.box(0.05+i%3*0.02,0.02+i/3*0.012,-0.05+i*0.011,0.062+i%3*0.02,0.032+i/3*0.012,0.03+i*0.011,Shaper.PLAIN,Color("e8c05a"))
					"莜面窝窝": q.tube(o-Vector3.UP*0.02,o+Vector3.UP*0.035,0.022,0.022,10,Shaper.PLAIN,Color("cbb288"))
					"过油肉土豆片": q.ell(o,Vector3(0.034,0.01,0.028),10,4,Shaper.PLAIN,[Color("e6c060"),Color("8f4a2c"),Color("5f8a3a")][i%3])
					_: q.ell(o,Vector3(0.036,0.012,0.02),10,4,Shaper.PLAIN,Color("a8483c") if key=="涮羊肉" else Color("8a4a2a"))
		else:
			q.lathe(Vector3.ZERO,[[0.05,0],[0.12,0.085],[0.114,0.087],[0.06,0.02]],22,Shaper.PLAIN,white)
			var soup := Color("e6cf8a") if key=="小米粥" else Color("c9793c")
			q.tube(Vector3(0,0.068,0),Vector3(0,0.07,0),0.106,0.106,22,Shaper.PLAIN,soup,true)
			if key!="小米粥":
				for i in 10: q.path([Vector3(-0.08+i*0.017,0.071,-0.05),Vector3(-0.07+i*0.015,0.079,0.0),Vector3(-0.08+i*0.017,0.071,0.05)],0.005,5,Shaper.PLAIN,Color("f0dfb0") if key!="羊杂碎" else Color("a87860"))
				for i in 7: q.ell(Vector3(cos(i*2.4),0,sin(i*2.4))*0.06+Vector3.UP*0.08,Vector3(0.02,0.006,0.014),8,3,Shaper.PLAIN,Color("6a9a48") if i%2 else Color("8a4630")))

# ───────── 各行当自己的事 ─────────
func _mirror(s: Dictionary,right: bool,x: float) -> void:
	_spot(s,s.root,at(s,right,x,0.4,0.3),Vector3(0.75,1.7,0.7),
		func(): return "对着镜子比一比" if carry and carry.shop==s else "照照镜子",
		func():
			if carry and carry.shop==s:
				say(("%s：" % s.clerk.name if s.clerk else "")+["这个颜色衬你。","挺合适的，显精神。","要不换个大一号的？"][randi()%3])
				if not carry.has("tried"): feel(5,2)
				carry.tried = true
			else: say("镜子里的人也在看你"))

func _display_words(s: Dictionary,id: String) -> String:
	if not s.open: return ""
	if carry: return "放回"+id if carry.shop==s and carry.get("device")==id else ""
	var book := PhoneBook.of(player.life.data)
	var action := "拿货 ¥%d"%Devices.ITEMS[id][1]
	if Devices.owned(book,id): action = "使用中" if book.get(Devices.slot(id))==id else "免费换回"
	return "%s · %s · %s"%[id,Devices.spec(id),action]

func _select_device(s: Dictionary,id: String) -> void:
	if carry: return _clear_hand()
	var book := PhoneBook.of(player.life.data)
	if Devices.owned(book,id):
		Devices.equip(book,id)
		return say("已启用"+id+" · "+Devices.spec(id))
	if seat: stand()
	carry = {shop=s,good=[id,Devices.ITEMS[id][1]],paid=false,device=id}
	var pack := _box(hand,Vector3.ZERO,Vector3(.19,.26,.07) if id in Devices.PHONES else Vector3(.42,.30,.13),Color("eceee8"))
	_box(pack,Vector3(0,0,pack.mesh.size.z/2),Vector3(.12,.17,.005),Color(Devices.ITEMS[id][3]))
	_hold()
	say("拿好%s，找店员结账 · 再按一次放回"%id)

func _devices(s: Dictionary) -> void:
	var models := Devices.PCS if "电脑" in s.b.title else Devices.PHONES
	for i in models.size():
		var id: String = models[i]
		var q: Array = Devices.ITEMS[id]
		var z := -2.95-i*.80
		for side: int in [-1,1]:
			var stand := Node3D.new()
			s.root.add_child(stand)
			stand.position = Vector3(side*.115,.951,z)
			stand.rotation.y = side*PI/2
			stand.add_child(_shaped("样机"+id,Devices.model.bind(id)))
			var card := _box(stand,Vector3(0,.038,.244),Vector3(.29,.079,.009),Color("162941"))
			card.rotation.x = -.62
			var label := Label3D.new()
			label.font = preload("res://资源/字体.tres")
			label.font_size = 38
			label.pixel_size = .00072
			label.outline_size = 0
			label.text = "%s %s  ¥%d"%[id,q[0],q[1]]
			label.position.z = .006
			label.visibility_range_end = 6
			card.add_child(label)
		_spot(s,s.root,Vector3(0,.93,z),Vector3(.85,.39,.73),_display_words.bind(s,id),_select_device.bind(s,id))

func _phones(s: Dictionary) -> void:
	_devices(s)
	if "电脑" in s.b.title: return
	for i in 9:
		var x := (i-4)*0.52
		var pad := Node3D.new()
		s.root.add_child(pad)
		var right := false
		pad.position = at(s,right,x,0.96,0.45)
		pad.rotation.y = _yaw(at(s,right,x,0,0),at(s,right,x,0,1))   # 本地 -Z 朝过道
		pad.rotate_object_local(Vector3.RIGHT,0.75)
		var glass := _box(pad,Vector3(0,0.005,-0.0125),Vector3(0.09,0.176,0.003),Color("5a8fc0"),true)
		glass.hide()
		var icons := Node3D.new()
		pad.add_child(icons)
		for k in 8: _box(icons,Vector3((k%4-1.5)*0.02,0.05-k/4*0.026,-0.0145),Vector3(0.014,0.014,0.002),Art.PACK[k],true)
		icons.hide()
		s.phones[i] = 0
		_spot(s,s.root,at(s,right,x,0.8,0.44),Vector3(0.62,0.42,0.48),func(): return ["点亮样机","划一下，换个应用","再划一下","按灭屏幕"][s.phones[i]],func():
			s.phones[i] = (s.phones[i]+1)%4
			var n: int = s.phones[i]
			glass.visible = n>0
			icons.visible = n==1
			glass.material_override = _mat([Color.BLACK,Color("34506a"),Color("d98a4a"),Color("4f9a7a")][n],true)
			_ring(900+n*180,0.05,glass.global_position,0.15))

func _washers(s: Dictionary) -> void:
	for i in 4:
		var x := (i-1.5)*1.0
		var drum := Node3D.new()
		s.root.add_child(drum)
		drum.position = at(s,false,x,0.47,0.742)
		drum.rotation.y = _yaw(at(s,false,x,0,0),at(s,false,x,0,1))
		var heap := _shaped("一筒衣服",func(q: Shaper): for k in 6: q.ell(Vector3(cos(k*1.05)*0.11,sin(k*1.05)*0.11,0),Vector3(0.09,0.06,0.012),10,4,Shaper.WOOL,Art.PACK[k]))
		drum.add_child(heap)
		heap.hide()
		s.drum[i] = {node=heap,t=-1.0}
		s.drum[i].spot = _spot(s,s.root,at(s,false,x,0.0,0.45),Vector3(0.95,1.2,0.95),func(): return _wash_words(s,i),func(): _wash(s,i))

func _wash_words(s: Dictionary,i: int) -> String:
	if is_instance_valid(s.get("resident_work")) and s.resident_work.washer==i: return ""
	var t: float = s.drum[i].t
	return "把外套扔进去洗 ¥6" if t<0 else ("洗着呢，还有 %d 秒" % ceili(20-t) if t<20 else "把洗好的外套拿出来")

func _wash(s: Dictionary,i: int) -> void:
	if is_instance_valid(s.get("resident_work")) and s.resident_work.washer==i: return
	var d: Dictionary = s.drum[i]
	if d.t<0:
		if not pay(6): return
		d.t = 0.0
		d.node.show()
	elif d.t>=20:
		d.t = -1.0
		d.node.hide()
		feel(4,18)
		feel(5,3)
		say("外套热乎乎的，一股皂香")

func _spin(s: Dictionary,i: int,dt: float) -> void:
	var d: Dictionary = s.drum[i]
	if d.t<0 or d.t>=20: return
	d.t = minf(20,d.t+dt)
	d.node.rotate_z(dt*(3.5 if d.t<15 else 12.0))
	if d.t>=20: _ring(1200,0.5,d.node.global_position,0.4)

func _cats(s: Dictionary) -> void:
	s.cats = []
	for q in [[0.98,0,0],[-0.98,1,1],[1.95,1,2],[0.20,-1,1]]:   # 最后一只睡在猫爬架顶上
		var cat := _shaped("猫%d" % q[2],func(m: Shaper):
			var c: Color = [Color("d9904a"),Color("e8e2d6"),Color("5a5a60")][q[2]]
			m.ell(Vector3(0,0.1,0),Vector3(0.18,0.1,0.11),18,9,Shaper.WOOL,c)
			m.ell(Vector3(-0.18,0.17,-0.03),Vector3(0.075,0.068,0.068),14,8,Shaper.WOOL,c)
			for k: float in [-1,1]:
				m.tube(Vector3(-0.19,0.21,-0.03+k*0.038),Vector3(-0.2,0.265,-0.03+k*0.045),0.026,0.002,8,Shaper.WOOL,c.darkened(0.1),true)
				m.ell(Vector3(-0.235,0.18,-0.03+k*0.028),Vector3(0.008,0.012,0.009),8,4,Shaper.PLAIN,Art.INK)
				m.ell(Vector3(-0.17,0.03,-0.02+k*0.05),Vector3(0.07,0.026,0.026),10,5,Shaper.WOOL,c.lightened(0.2))
			m.ell(Vector3(-0.255,0.16,-0.03),Vector3(0.01,0.007,0.01),8,4,Shaper.PLAIN,Color("c97a7a"))
			for k in 3: m.ell(Vector3(-0.04+k*0.08,0.17,0),Vector3(0.018,0.032,0.09),10,5,Shaper.WOOL,c.darkened(0.22)))
		var tail := _shaped("猫尾%d" % q[2],func(m: Shaper): m.path([Vector3.ZERO,Vector3(0.08,0.02,0.03),Vector3(0.13,0.06,0.09),Vector3(0.12,0.12,0.13)],0.02,8,Shaper.WOOL,[Color("c07c3a"),Color("d8d0c2"),Color("4a4a50")][q[2]]))
		s.root.add_child(cat)
		cat.position = at(s,false,q[0],0.24+q[1]*0.92,0.42) if q[1]>=0 else at(s,false,q[0],1.37,1.99)
		cat.rotation.y = _yaw(at(s,false,q[0],0,0),at(s,false,q[0],0,1))-0.5   # 脸斜朝着过道
		cat.add_child(tail)
		tail.position = Vector3(0.16,0.08,0.02)
		var one := {node=cat,tail=tail,t=0.0,happy=0.0}
		s.cats.append(one)
		_spot(s,s.root,at(s,false,q[0],0.18+q[1]*0.92,0.42) if q[1]>=0 else at(s,false,q[0],1.32,1.99),Vector3(0.85,0.88 if q[1]==0 else 0.72,0.85) if q[1]>=0 else Vector3(0.45,0.36,0.45),
			func(): return "喂小鱼干" if carry and carry.paid and carry.good[2]=="鱼干" else "摸摸猫",
			func():
				var fed: bool = carry and carry.paid and carry.good[2]=="鱼干"
				if fed: _clear_hand()
				if one.happy<=0: feel(5,8 if fed else 3)
				one.happy = 9.0 if fed else 4.0
				Foley.play(cat, Foley.CAT, -10.0, 1.09 if fed else .95)
				say("它叼住小鱼干，尾巴竖得老高" if fed else "它眯起眼，呼噜呼噜的"))

func _purr(cat: Dictionary,dt: float) -> void:
	cat.t += dt
	cat.happy = maxf(0,cat.happy-dt)
	var k := 1.0 if cat.happy>0 else 0.35
	cat.tail.rotation = Vector3(0,0.5*k*sin(cat.t*(4 if cat.happy>0 else 1.3)),0.5*float(cat.happy>4))
	cat.node.scale = Vector3(1,1+0.025*sin(cat.t*2.4),1)

func _reading(s: Dictionary) -> void:
	var lines := ["第一章写的是草原上的一场大雪。","主人公坐了三天绿皮火车。","有人在书页边上用铅笔写了“好”。","翻到一张夹着的旧车票。"]
	var n := [0]
	_spot(s,s.root,at(s,false,0.4,0.95,0.2),Vector3(0.6,0.9,1.4),func(): return "抽一本站着翻翻",func():
		Foley.play(player, Foley.PAPER)
		say(lines[n[0]%4])
		if n[0]<4: feel(5,2)
		n[0] += 1)

func _piano(s: Dictionary) -> void:
	# 两个八度白键，C4 起。键朝着过道，左边是低音
	var notes := [0,2,4,5,7,9,11,12,14,16,17,19,21,23]
	var flip := -1.0 if s.b.variant==1 else 1.0
	for i in 14:
		var x := -(i-6.5)*0.094*flip   # 面朝墙站着，左手边是低音；镜像的店里反过来
		var key := _box(s.root,at(s,false,x,0.722,0.6),Vector3(0.24*s.b.w/4.2,0.026,0.09),Color("f4efe2"))
		var home := key.position
		if not i%7 in [2,6] and i<13: _box(s.root,at(s,false,x-0.047*flip,0.742,0.55),Vector3(0.14*s.b.w/4.2,0.03,0.045),Color("1c1a1e"))
		_spot(s,s.root,at(s,false,x,0.70,0.58),Vector3(0.36,0.11,0.093),func(): return "按 "+"CDEFGAB"[i%7]+str(4+i/7),func():
			_ring(261.63*pow(2,notes[i]/12.0),1.4,key.global_position,0.6)
			key.position = home-Vector3.UP*0.012
			create_tween().tween_property(key,"position",home,0.25)
			if not s.has("tune"): s.tune = 0
			s.tune += 1
			if s.tune<=16: feel(5,0.5))

## 架子鼓：站着、坐着都能敲。鼓槌落一下，镲片跟着晃
func _drums(s: Dictionary) -> void:
	var q: Array = Extra.ISLE[17]
	var mid := Vector3(0,0.11,(q[1]+q[2])/2)
	var wide: float = (s.b.w-0.08)/4.2
	var flip := -1.0 if s.b.variant==1 else 1.0
	for one: Array in Extra.KIT:
		var top := mid+Vector3(one[1]*wide*flip,one[2],one[3])
		_spot(s,s.root,top-Vector3.UP*0.05,Vector3(one[4]*2,0.17,one[4]*2),func(): return "敲一下" if one[0]=="鼓" else "敲镲片",func():
			_ring(one[6],one[7],s.root.to_global(top),0.7,0.85 if one[0]=="镲" else (0.45 if one[6]>180 else 0.08))
			var stick := _shaped("鼓槌",func(m: Shaper):
				m.tube(Vector3(0,0,0),Vector3(0,0.05,-0.36),0.006,0.009,8,Shaper.WOOD,Color("d8b27a"),true)
				m.ell(Vector3.ZERO,Vector3(0.011,0.011,0.014),8,5,Shaper.WOOD,Color("e2c08c")))
			s.root.add_child(stick)
			stick.position = top+Vector3(0,0.012,0)
			var from: Vector3 = s.root.to_local(player.global_position)
			stick.rotation.y = atan2(top.x-from.x,top.z-from.z)
			stick.rotation.x = 0.7
			var move := stick.create_tween()
			move.tween_property(stick,"rotation:x",0.0,0.05)
			move.tween_property(stick,"rotation:x",0.6,0.14)
			move.tween_callback(stick.queue_free)
			s.beat = s.get("beat",0)+1
			if s.beat<=16: feel(5,0.5))

func _copier(s: Dictionary) -> void:
	for i in 3:
		var x := (i-1)*1.55
		var sheets := [0]
		_spot(s,s.root,at(s,false,x,0.75,0.45),Vector3(0.75,0.55,0.95),func(): return "复印一张 ¥1",func():
			if not pay(1): return
			var out := at(s,false,x-0.62,0.79+0.004*(sheets[0]%12),0.42)
			var paper := _box(s.root,at(s,false,x-0.3,0.80,0.42),Vector3(0.29,0.003,0.2),Color("fbfaf4"))
			sheets[0] += 1
			Foley.play(paper, Foley.PRINTER)
			create_tween().tween_property(paper,"position",out,0.9))

func _draw(s: Dictionary,i: int) -> void:
	var n: int = s.get_or_add("ink",{}).get(i,0)
	var q: Array = s.seats[i]
	var base := _plate(s,q)
	if n==0: _box(s.root,base+Vector3(0,0.008,0),Vector3(0.26,0.004,0.34),Color("fbfaf4"))
	if n>=14: return say("本子画满了")
	s.ink[i] = n+1
	Foley.play(player, Foley.PENCIL, -13.0)
	var stroke := _box(s.root,base+Vector3(cos(n*2.4)*0.03*sqrt(n),0.012,sin(n*2.4)*0.035*sqrt(n)),Vector3(0.05+n%3*0.02,0.002,0.007),Art.PACK[n%10].darkened(0.1))
	stroke.rotation.y = n*1.3
	if n<6: feel(5,1)

## 一声短音：琴键、剪刀、按键都用它，头一回算好就留着。rough 是掺多少沙沙声，鼓和镲用
func _ring(pitch: float,length: float,where: Vector3,loud: float,rough := 0.0) -> void:
	var key := [roundi(pitch),roundi(length*100),roundi(rough*100)]
	if not _notes.has(key):
		var bytes := PackedByteArray()
		var n := int(22050*length)
		bytes.resize(n*2)
		for i in n:
			var t := i/22050.0
			var body := sin(TAU*pitch*t)+0.45*sin(TAU*pitch*2*t)*exp(-t*3)+0.2*sin(TAU*pitch*3*t)*exp(-t*6)
			if rough>0: body = lerpf(body,randf_range(-1.6,1.6),rough)
			bytes.encode_s16(i*2,int(clampf(body*0.5*exp(-t*3.2/length)*minf(1,t*400),-1,1)*30000))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = 22050
		wav.data = bytes
		_notes[key] = wav
	_voice.max_polyphony = 6
	_voice.stream = _notes[key]
	_voice.global_position = where
	_voice.volume_db = linear_to_db(loud)
	_voice.play()

const Tea := preload("res://脚本/茶点.gd")

func _tea_menu(s: Dictionary) -> void:
	# 保留墙牌左边的杯子插画，覆盖旧的通用咖啡价目。
	var scale_x: float=(s.b.w-.08)/4.2
	var panel:=_box(s.root,Vector3(.433*scale_x,1.986,-7.852),Vector3(1.745*scale_x,.62,.018),Color("39241d"))
	for col in 2:
		var lines:=PackedStringArray()
		for i in 5:
			var key: String=Tea.MENU.keys()[col*5+i]
			lines.append("%s    ¥%2d" % [key,Tea.MENU[key][0]])
		var label:=Label3D.new()
		label.font=preload("res://资源/标牌字体.tres")
		label.font_size=56
		label.pixel_size=.00134
		label.scale.x=scale_x
		label.outline_size=0
		label.modulate=Color("ffebbf")
		label.text="\n".join(lines)
		panel.add_child(label)
		label.position=Vector3((col-.5)*.86*scale_x,0,.012)

func _tea_case(s: Dictionary) -> void:
	_tea_menu(s)
	s.samples={}
	s.trays=[]
	s.refills=[]
	for row in s.b.furniture.get_meta("甜点",[]):
		var tray: MeshInstance3D=row[1]
		var key: String=row[0]
		tray.show()
		if not s.open: continue
		var spot:=_spot(s,s.root,tray.position-Vector3.UP*.012,Vector3(.22,.19,.297),
			func(): return "买%s ¥%d · %s" % [key,Tea.MENU[key][0],Tea.effect(key)] if tray.visible else "",
			_take_pastry.bind(s,key,tray))
		s.trays.append(spot)
		s.samples[key]=spot
	for i in Tea.DRINKS.size():
		var key: String=Tea.DRINKS[i]
		var pos:=Vector3((i-1)*.34,1.042,-6.587)
		var board:=_box(s.root,pos,Vector3(.332,.14,.025),Color("235549"))
		var label:=Label3D.new()
		label.font=preload("res://资源/标牌字体.tres")
		label.font_size=60
		label.pixel_size=.00075
		label.modulate=Color("fff1cb")
		label.outline_size=0
		label.text="%s  ¥%d" % [key,Tea.MENU[key][0]]
		board.add_child(label)
		label.position.z=.015
		if s.open:
			s.samples[key]=_spot(s,s.root,pos-Vector3.UP*.077,Vector3(.333,.16,.06),
				func(): return "现做%s ¥%d · 取杯付款" % [key,Tea.MENU[key][0]],_order_drink.bind(s,key))

func _take_pastry(s: Dictionary,key: String,tray: MeshInstance3D) -> void:
	if not is_instance_valid(tray) or not tray.visible: return
	if not _sell(s,key,tray.global_position): return
	tray.hide()
	s.refills.append([tray,15.0])

func _can_buy(s: Dictionary,key: String,pos: Vector3) -> bool:
	if not s.open or not _open(s.b) or not is_instance_valid(s.root): return false
	if player.global_position.distance_to(pos)>3.2: return false
	var d: Dictionary=player.life.data
	if d.treats.get(key,0)>=9:
		say("这款已经装满了")
		return false
	if d.enabled and d.cash<Tea.MENU[key][0]:
		say("钱不够，还差 ¥%d" % (Tea.MENU[key][0]-d.cash))
		return false
	return true

func _sell(s: Dictionary,key: String,pos: Vector3) -> bool:
	if not _can_buy(s,key,pos) or not pay(Tea.MENU[key][0]): return false
	var d: Dictionary=player.life.data
	d.treats[key]=d.treats.get(key,0)+1
	if d.in_hand=="" and not carry and not player.life.held:
		d.in_hand=key
		say("拿好了%s · F2 整理背包" % key if player.secondary_keys.has(KEY_PERIOD) or player.secondary_keys.has(KEY_SLASH) else "拿好了%s · [.] %s   [/] 放下   F2 收起" % [key,"喝掉" if Tea.drink(key) else "吃掉"])
	else:
		say(key+"已放进背包 · F2 查看")
	return true

func _order_drink(s: Dictionary,key: String) -> void:
	var c: Dictionary=s.clerk
	if c.job or c.path or c.node.position.distance_to(HOME)>.06:
		say("请先取走做好的饮品" if c.job.get("kind")=="递杯" else "店员正忙，稍等一下")
		return
	if not _can_buy(s,key,s.samples[key].global_position): return
	c.job={kind="调茶",key=key,t=0.0}
	c.dish=preload("res://脚本/餐旅活计.gd")._model("空杯")
	c.node.add_child(c.dish)
	c.dish.position=Vector3(.16,1.06,-.36)
	say("正在做%s，做好后对准店员取杯" % key)

func _mix(s: Dictionary,dt: float) -> void:
	var c: Dictionary=s.clerk
	var job: Dictionary=c.job
	var p: Person=c.node
	c.yaw=lerp_angle(c.yaw,PI,1-exp(-dt*9))
	p.pose(c.yaw,-.15,0,false,false)
	if job.kind=="调茶":
		var shake:=smoothstep(.8,1.4,job.t)*(1-smoothstep(2.7,3.4,job.t))
		c.dish.position=Vector3(.16,1.08+shake*(.14+.065*sin(job.t*17)),-.38)
		c.dish.rotation.z=shake*.32*sin(job.t*17)
		p.reach(0,c.dish.position+Vector3(-.09,.12,.06))
		p.reach(1,c.dish.position+Vector3(.085,.04,.04))
		if job.t<3.6: return
		c.dish.queue_free()
		c.dish=Tea.model(job.key)
		p.add_child(c.dish)
		job.kind="递杯"
		job.t=0.0
		job.spot=_spot(s,c.dish,Vector3(0,-.02,0),Vector3(.26,.33,.25),
			func(): return _clerk_words(s),_collect_drink.bind(s))
		if here==s: say("%s好了，对准杯子或店员取走" % job.key)
	c.dish.position=Vector3(.215,1.19,-.53)
	p.reach(1,c.dish.position+Vector3(.06,.07,.06))
	if job.t>45.0: _clear_drink(c)

func _collect_drink(s: Dictionary) -> void:
	var c: Dictionary=s.clerk
	if c.job.get("kind")!="递杯": return
	if _sell(s,c.job.key,c.dish.global_position): _clear_drink(c)

func _clear_drink(c: Dictionary) -> void:
	c.job.spot.collision_layer=0
	c.dish.hide()
	c.dish.queue_free()
	c.dish=null
	c.job={}
