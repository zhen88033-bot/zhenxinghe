extends Node3D
## 星华商场里头：一楼百货、二楼美食街，中间两部真扶梯。铺子的壳由 店铺内景.gd 搭，正门朝 +Z。
## 货架上的东西拿在手里，到收银台付钱；餐端在手里，找张桌子坐下一口口吃。手里的都是临时的，不进存档。
const Spot := preload("res://脚本/沿街店面.gd").Spot
const Person := preload("res://脚本/旅人.gd")
const RISE := 3.6
const RUN := 6.24          ## 扶梯水平多长，正好三十度
const FOOT := 3.0          ## 扶梯脚下的 z
const LANE := 0.5          ## 净宽的一半
const LANES := [2.75,4.25] ## 上行、下行的 x
const EDGE := 1.95         ## 二楼楼板的边
const SPEED := 0.55
const STEPS := 20
const BITES := 4
const LIGHT := Color("fff1d2")
const INK := Color("2c3338")
const PALE := Color("ece5d9")
const OAK := Color("a97a52")
const PLUM := Color("7d3a55")
const GOLD := Color("c8a064")
const STEEL := Color("c6ccd0")
var street: Node3D
var player: Player
var belts := []
var treads: MultiMeshInstance3D
var chairs: StaticBody3D
var goods := []            # 货架上的货，顺序和补货时露出来的一样
var bag := 0               # 拿在手里没付钱的件数
var tray := 0              # 还剩几口
var hand := Node3D.new()
var dish: Node3D
var seat := {}
var bite: Node3D          # 坐下后跟着视线的那一口
var folk := []
var lights: Array[Light3D] = []
var turn := 0.0

func setup(room: Node3D,s: Node3D) -> void:
	name = "星华商场里头"
	street = s
	player = s.player
	room.add_child(self)
	_shell()
	_shelves()
	_escalators()
	_food()
	_people()
	add_child(hand)
	hand.hide()
	bite = _spot(Vector3.ZERO,Vector3.ONE*0.3,func() -> String: return _seat_words(seat.at) if seat else "",func(): if seat: _use_seat(seat.at,seat.yaw))
	bite.collision_layer = 0

func _put(s: Shaper,title: String,reach := 70.0) -> MeshInstance3D:
	var mi := s.build(title)
	mi.visibility_range_end = reach
	add_child(mi)
	return mi

## 灯：白天也亮着。造型.gd 的发光材质要在 UV 里写亮度，否则跟着路灯走，天黑才亮
func _lit(s: Shaper,draw: Callable,power := 1.6) -> void:
	var old: int = s.surf.solid.u.size() if s.surf.has("solid") else 0
	draw.call()
	var u: PackedVector2Array = s.surf.solid.u
	for i in range(old,u.size()): u[i] = Vector2(power,0)
	s.surf.solid.u = u

func _solid(body: StaticBody3D,at: Vector3,size: Vector3,tilt := 0.0) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = size
	cs.position = at
	cs.rotation.x = tilt
	body.add_child(cs)
	return cs

func _spot(at: Vector3,size: Vector3,words: Callable,act: Callable) -> Node3D:
	var q := Spot.new()
	q.collision_layer = 2
	q.collision_mask = 0
	q.words = func() -> String: return "" if player.baby or player.held or player.riding or player.flying else words.call()
	q.act = act
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = size
	q.add_child(cs)
	add_child(q)
	q.position = at
	return q

func _word(words: String,at: Vector3,size: float,color := LIGHT,yaw := 0.0) -> void:
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = words
	l.font_size = 72
	l.pixel_size = size/72.0
	l.outline_size = 0
	l.modulate = color
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 45
	add_child(l)

func _lamp(at: Vector3,reach: float,power: float) -> void:
	var o := OmniLight3D.new()
	o.position = at
	o.light_color = Color("ffeacb")
	o.omni_range = reach
	o.light_energy = power
	o.distance_fade_enabled = true
	o.distance_fade_begin = 30
	add_child(o)
	lights.append(o)

# ───────── 地、楼板、墙面、栏杆 ─────────
func _shell() -> void:
	var s := Shaper.new(41)
	s.box(-5.34,0.006,-4.89,5.34,0.03,4.9,Shaper.TERRAZZO,Color("ecd3ac"))
	s.box(-5.34,2.72,4.80,5.34,7.1,4.84,Shaper.PLASTER,PALE)   # 门脸背后
	s.box(-5.34,7.04,-4.89,5.34,7.07,4.84,Shaper.PLASTER,Color("f4efe6"))
	for x: float in [-5.30,1.4]: s.box(x,0.03,-4.86,x+0.09,0.034,4.86,Shaper.METAL,GOLD)
	for z: float in [-4.86,4.74]: s.box(-5.3,0.03,z,1.49,0.034,z+0.09,Shaper.METAL,GOLD)
	s.box(-1.3,0.03,3.2,1.3,0.045,4.7,Shaper.WOOL,PLUM.darkened(0.2))
	# 楼板
	s.solid_box(-5.35,RISE-0.3,-4.9,EDGE,RISE,4.85,Shaper.PLASTER,Color("f1ebe0"))
	s.solid_box(EDGE,RISE-0.3,-4.9,5.35,RISE,FOOT-RUN-0.02,Shaper.PLASTER,Color("f1ebe0"))
	s.box(-5.35,RISE,-4.9,EDGE,RISE+0.012,4.85,Shaper.BOARD,OAK.lightened(0.12))
	s.box(EDGE,RISE,-4.9,5.35,RISE+0.012,FOOT-RUN-0.02,Shaper.BOARD,OAK.lightened(0.12))
	s.box(EDGE,RISE-0.34,FOOT-RUN,EDGE+0.06,RISE+0.05,4.85,Shaper.VENEER,OAK.darkened(0.2))
	_lit(s,func(): s.box(EDGE+0.06,RISE-0.27,FOOT-RUN,EDGE+0.075,RISE-0.23,4.85,Shaper.GLOW,LIGHT))
	# 一楼吊顶：灯槽和筒灯
	for q in [[-5.0,-4.6,1.6,-4.52],[-5.0,4.4,1.6,4.48],[-5.0,-4.52,-4.92,4.4],[1.52,-4.52,1.6,4.4]]: _lit(s,func(): s.box(q[0],RISE-0.325,q[1],q[2],RISE-0.302,q[3],Shaper.GLOW,LIGHT))
	for i in 3: for j in 4:
		var o := Vector3(-3.8+i*2.1,RISE-0.32,-3.2+j*2.2)
		s.tube(o,o+Vector3.UP*0.02,0.11,0.11,16,Shaper.METAL,STEEL)
		_lit(s,func(): s.tube(o-Vector3.UP*0.004,o,0.08,0.08,16,Shaper.GLOW,LIGHT,true))
	# 二楼的墙：左边木格栅，右边整面石材，都带一条灯
	for i in 48: s.box(-5.34,RISE+0.02,-4.8+i*0.2,-5.27,RISE+2.7,-4.69+i*0.2,Shaper.WOOD,OAK.darkened(0.12))
	_lit(s,func(): s.box(-5.33,RISE+2.74,-4.85,-5.24,RISE+2.79,4.85,Shaper.GLOW,LIGHT))
	s.box(5.29,0.03,-4.88,5.34,7.0,4.85,Shaper.QUARTZ,Color("d9d0c2"))
	for i in 6: s.box(5.27,0.03,-4.5+i*1.7,5.295,7.0,-4.46+i*1.7,Shaper.METAL,GOLD)
	for y: float in [2.35,5.9]: _lit(s,func(): s.box(5.25,y,-4.85,5.29,y+0.035,4.85,Shaper.GLOW,LIGHT))
	# 栏杆：玻璃、立柱、木扶手
	var rail := [[Vector3(EDGE-0.05,RISE,FOOT-RUN+0.1),Vector3(EDGE-0.05,RISE,4.82)],[Vector3(LANES[1]+LANE+0.2,RISE,FOOT-RUN-0.07),Vector3(5.27,RISE,FOOT-RUN-0.07)]]
	for q in rail:
		var a: Vector3 = q[0]
		var b: Vector3 = q[1]
		s.glass(a+Vector3.UP*0.08,b+Vector3.UP*0.08,b+Vector3.UP*0.98,a+Vector3.UP*0.98,(b-a).cross(Vector3.UP).normalized())
		s.tube(a+Vector3.UP*1.04,b+Vector3.UP*1.04,0.035,0.035,10,Shaper.WOOD,OAK)
		var n := maxi(1,roundi(a.distance_to(b)/1.3))
		for i in n+1:
			var p := a.lerp(b,i/float(n))
			s.tube(p,p+Vector3.UP*1.03,0.02,0.02,8,Shaper.METAL,STEEL)
		s.col(minf(a.x,b.x)-0.04,RISE,minf(a.z,b.z)-0.04,maxf(a.x,b.x)+0.04,RISE+1.1,maxf(a.z,b.z)+0.04)
	# 挑空上头的灯：长长短短垂着的玻璃球
	for i in 16:
		var o := Vector3(2.35+fmod(i*0.618,1.0)*2.4,6.5-1.25*fmod(i*0.387,1.0),0.6+fmod(i*0.271,1.0)*3.6)
		s.tube(o,Vector3(o.x,7.08,o.z),0.005,0.005,4,Shaper.METAL,GOLD)
		_lit(s,func(): s.ell(o,Vector3.ONE*(0.08+0.05*(i%3)),14,9,Shaper.GLOW if i%2 else Shaper.CHROME,LIGHT if i%2 else GOLD))
	_put(s,"内装")
	_word("1F  百 货　　2F  美 食 街",Vector3(EDGE+0.085,RISE-0.13,1.2),0.17,GOLD,PI/2)
	_lamp(Vector3(3.5,5.4,1.6),8.5,2.4)
	_lamp(Vector3(-2.0,6.4,0.2),7.5,2.2)
	_lamp(Vector3(-2.0,2.6,-1.6),6.5,1.6)

# ───────── 一楼：开架自选，拿了去收银台 ─────────
func _shelves() -> void:
	var s := Shaper.new(43)
	# 左墙一排亮着灯的壁柜
	s.solid_box(-5.3,0.03,-3.0,-4.75,0.42,3.6,Shaper.VENEER,OAK.darkened(0.15))
	s.box(-5.32,0.42,-3.0,-5.26,2.55,3.6,Shaper.PAINT,Color("efe6d6"))
	s.solid_box(-5.3,2.55,-3.0,-4.75,2.75,3.6,Shaper.VENEER,OAK.darkened(0.15))
	for i in 5: s.box(-5.3,0.42,-3.0+i*1.64,-4.77,2.55,-2.96+i*1.64,Shaper.VENEER,OAK.darkened(0.15))
	for y: float in [0.95,1.48,2.01]:
		s.box(-5.28,y,-2.96,-4.82,y+0.03,3.56,Shaper.WOOD,OAK)
		_lit(s,func(): s.box(-4.86,y-0.012,-2.94,-4.84,y,3.54,Shaper.GLOW,LIGHT))
	s.col(-5.3,0.4,-3.0,-4.75,2.6,3.6)
	# 中间一张矮台、两层
	s.solid_box(-3.35,0.03,-0.35,-1.85,0.10,1.75,Shaper.METAL,INK)
	s.solid_box(-3.25,0.10,-0.25,-1.95,0.72,1.65,Shaper.QUARTZ,PALE)
	s.box(-3.32,0.72,-0.32,-1.88,0.77,1.72,Shaper.WOOD,OAK)
	s.solid_box(-2.95,0.77,0.15,-2.25,1.02,1.25,Shaper.VENEER,PLUM)
	# 收银台
	s.solid_box(-3.7,0.03,-3.75,-1.2,0.98,-3.1,Shaper.VENEER,PLUM)
	s.box(-3.76,0.98,-3.82,-1.14,1.04,-3.03,Shaper.QUARTZ,PALE)
	_lit(s,func(): s.box(-3.66,0.10,-3.10,-1.24,0.13,-3.085,Shaper.GLOW,LIGHT))
	s.box(-1.75,1.04,-3.52,-1.69,1.22,-3.46,Shaper.METAL,INK)
	s.box(-1.98,1.20,-3.52,-1.46,1.54,-3.48,Shaper.GLOSS,INK)
	s.box(-5.3,2.0,-4.88,1.4,2.9,-4.84,Shaper.VENEER,OAK.darkened(0.25))
	_lit(s,func(): s.box(-5.2,2.04,-4.84,1.3,2.07,-4.82,Shaper.GLOW,LIGHT))
	# 门边的模特台：两身衣裳
	for k in 2:
		var x := -3.9+k*0.95
		var c: Color = [Color("a3483a"),Color("35566b")][k]
		s.tube(Vector3(x,0.03,3.95),Vector3(x,0.12,3.95),0.30,0.30,20,Shaper.QUARTZ,PALE,true)
		s.tube(Vector3(x,0.12,3.95),Vector3(x,0.95,3.95),0.015,0.015,6,Shaper.METAL,STEEL)
		s.lathe(Vector3(x,0.62,3.95),[[0.25,0],[0.19,0.30],[0.155,0.42],[0.19,0.66],[0.17,0.78],[0.05,0.86],[0.045,0.96]],18,Shaper.WOOL,c)
		s.ell(Vector3(x,1.69,3.95),Vector3(0.085,0.115,0.10),14,10,Shaper.GLOSS,PALE)
		for j: float in [-1,1]: s.tube(Vector3(x+j*0.17,1.36,3.95),Vector3(x+j*0.24,0.86,4.0),0.052,0.036,9,Shaper.WOOL,c)
	s.col(-4.2,0,3.65,-2.65,1.8,4.25)
	_put(s,"百货")
	_word("百 货 收 银",Vector3(-2.45,2.48,-4.83),0.30)
	# 货：礼盒、罐头、叠好的毛巾
	for y in 4: for i in 10: _good(Vector3(-5.03,[0.42,0.98,1.51,2.04][y],-2.66+i*0.655),i+y*3)
	for i in 8: _good(Vector3(-3.1+i%2*1.0,0.77,-0.1+i/2*0.5),i*2+1)
	goods.sort_custom(func(a,b): return hash(a.position.snapped(Vector3.ONE*0.01))<hash(b.position.snapped(Vector3.ONE*0.01)))
	for g in goods: street.display(g,"购物")
	for q in [[Vector3(-4.95,1.45,0.3),Vector3(0.62,2.2,6.5)],[Vector3(-2.6,0.85,0.7),Vector3(1.45,0.5,2.1)]]: _spot(q[0],q[1],_take_words,_take)
	_spot(Vector3(-2.45,0.85,-3.35),Vector3(2.5,1.4,0.75),func() -> String:
		var shut: String = street.unavailable("购物")
		if shut: return shut
		return "付钱 · %d 件 ¥%d" % [bag,bag*street.PRICE["购物"]] if bag else "先去架上挑，挑好拿来结账",_pay)

var kinds := {}
func _good(at: Vector3,i: int) -> void:
	i %= 6
	if not kinds.has(i):
		var s := Shaper.new(60+i)
		var c: Color = [Color("a3483a"),Color("d8a63c"),Color("35706e"),Color("e8dcc8"),Color("35566b"),Color("8a4a6a")][i]
		match i%3:
			0:   # 礼盒带一条缎带
				s.box(-0.15,0,-0.17,0.15,0.20,0.17,Shaper.PAINT,c)
				s.box(-0.156,0.15,-0.176,0.156,0.215,0.176,Shaper.PAINT,c.lightened(0.12))
				s.box(-0.02,0,-0.18,0.02,0.219,0.18,Shaper.GLOSS,GOLD)
				for k: float in [-1,1]: s.ell(Vector3(0,0.235,k*0.045),Vector3(0.02,0.022,0.045),8,6,Shaper.GLOSS,GOLD)
			1:   # 三只罐子
				for j in 3:
					var o := Vector3(0.02,0,-0.15+j*0.15)
					s.tube(o,o+Vector3.UP*0.19,0.065,0.065,14,Shaper.GLOSS,c,true)
					s.tube(o+Vector3.UP*0.19,o+Vector3.UP*0.225,0.068,0.068,14,Shaper.METAL,GOLD,true)
					s.tube(o+Vector3.UP*0.06,o+Vector3.UP*0.13,0.0665,0.0665,14,Shaper.PAINT,PALE)
			2:   # 一摞毛巾
				for j in 4: s.box(-0.15,j*0.055,-0.18,0.15,j*0.055+0.05,0.18,Shaper.WOOL,c.lightened(0.10*(j%2)))
		kinds[i] = s.mesh()
	var g := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = kinds[i]
	mi.visibility_range_end = 30
	g.add_child(mi)
	add_child(g)
	g.position = at
	goods.append(g)

func _left() -> int: return street.player.life.data.shops.stores.m01.stock["购物"]-bag

func _refill() -> void:   # 架上露出来的 = 存货减去拿在手里的
	var full: int = street.Economy.SHOPS.m01.goods["购物"][1]
	var n := ceili(float(_left())*goods.size()/full)
	for i in goods.size(): goods[i].visible = i<n

func _take_words() -> String:
	var shut: String = street.unavailable("购物")
	if shut: return shut
	return "卖空了 · 清晨 5 点补货" if _left()<=0 else "拿一件 ¥%d · 手里 %d 件" % [street.PRICE["购物"],bag]

func _take() -> void:
	if player.locked or street.unavailable("购物") or _left()<=0: return
	if not player.life.data.enabled: return _say("按 I 开启生存玩法后使用服务")
	if tray: return _say("手里端着餐呢，先坐下吃完")
	if bag>=3: return _say("两只手抱满了，先去收银台结账")
	if player.life.data.food+bag>=9: return _say("背包装不下了")
	bag += 1
	_refill()
	_carry()

func _pay() -> void:
	if player.locked or street.unavailable("购物"): return
	if bag==0: return _say("收银员：架上随便挑，挑好拿过来")
	var n := bag
	var words := ""
	while bag:
		var cash: int = player.life.data.cash
		words = street.transact("购物")
		if player.life.data.cash==cash: break
		bag -= 1
	_refill()
	_carry()
	_say("收银员：%d 件，装好了。%s" % [n-bag,words] if bag==0 else words)

func _say(words: String) -> void: player.notice.emit(words)

# ───────── 扶梯 ─────────
func _escalators() -> void:
	var s := Shaper.new(47)
	var tilt := atan(RISE/RUN)
	var l := Vector2(RUN,RISE).length()
	var a: float = LANES[0]-LANE-0.17
	var b: float = LANES[1]+LANE+0.17
	var back := FOOT-RUN
	# 底下整个包起来：两侧不锈钢板，沿坡一条灯
	s.hexa([Vector3(a,0.03,back),Vector3(b,0.03,back),Vector3(b,0.03,FOOT),Vector3(a,0.03,FOOT),Vector3(a,RISE-0.25,back),Vector3(b,RISE-0.25,back),Vector3(b,0.04,FOOT),Vector3(a,0.04,FOOT)],Shaper.SATIN_STEEL,STEEL)
	s.push(Transform3D(Basis(Vector3.RIGHT,tilt),Vector3(0,RISE/2,FOOT-RUN/2)))
	for i in 2:
		for k: float in [-1,1]:
			var x: float = LANES[i]+k*(LANE+0.085)
			s.box(x-0.085,-0.30,-l/2,x+0.085,0.17,l/2,Shaper.SATIN_STEEL,STEEL)
			_lit(s,func(): s.box(x-k*0.092-0.004,0.09,-l/2,x-k*0.092+0.004,0.105,l/2,Shaper.GLOW,LIGHT))
			s.glass(Vector3(x,0.17,-l/2),Vector3(x,0.17,l/2),Vector3(x,0.86,l/2),Vector3(x,0.86,-l/2),Vector3.RIGHT*k)
			s.box(x-0.045,0.86,-l/2-0.02,x+0.045,0.92,l/2+0.02,Shaper.GLOSS,INK)
	_lit(s,func(): s.box(a-0.006,-0.16,-l/2,a,-0.13,l/2,Shaper.GLOW,LIGHT))
	s.pop()
	for i in 2: for end in 2:
		s.push(Transform3D(Basis(Vector3.UP,PI if end else 0.0),Vector3(LANES[i],RISE*end,FOOT-RUN*end)))
		s.box(-LANE,0.0 if end else 0.03,0,LANE,0.036,0.75,Shaper.METAL,Color("8d9599"))
		for j in 9: s.box((j-4)*0.11-0.025,0.036,0.0,(j-4)*0.11+0.025,0.042,0.30,Shaper.METAL,GOLD)
		for k: float in [-1,1]:
			var x: float = k*(LANE+0.085)
			s.box(x-0.085,0,0,x+0.085,0.19,0.62,Shaper.SATIN_STEEL,STEEL)
			s.glass(Vector3(x,0.19,-0.05),Vector3(x,0.19,0.55),Vector3(x,0.95,0.55),Vector3(x,0.95,-0.05),Vector3.RIGHT*k)
			s.box(x-0.045,0.95,-0.12,x+0.045,1.01,0.55,Shaper.GLOSS,INK)
			s.path([Vector3(x,0.98,0.55),Vector3(x,0.94,0.67),Vector3(x,0.80,0.74),Vector3(x,0.60,0.74),Vector3(x,0.42,0.66),Vector3(x,0.34,0.55)],0.042,8,Shaper.GLOSS,INK)
		s.pop()
	_put(s,"扶梯",90)
	var core := StaticBody3D.new()
	add_child(core)
	var wedge := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array([Vector3(a,0,back),Vector3(b,0,back),Vector3(a,0,FOOT-0.35),Vector3(b,0,FOOT-0.35),Vector3(a,RISE-0.25,back),Vector3(b,RISE-0.25,back)])
	wedge.shape = hull
	core.add_child(wedge)
	var up := Vector3(0,cos(tilt),sin(tilt))
	for i in 2:
		var mid := Vector3(LANES[i],RISE/2,FOOT-RUN/2)
		var belt := StaticBody3D.new()
		belt.name = "上行" if i==0 else "下行"
		add_child(belt)
		_solid(belt,mid-up*0.12,Vector3(LANE*2+0.08,0.24,l),tilt)
		belts.append(belt)
		for k: float in [-1,1]:
			_solid(core,mid+Vector3(k*(LANE+0.085),0,0)+up*0.36,Vector3(0.15,1.15,l),tilt)
			for end in 2: _solid(core,Vector3(mid.x+k*(LANE+0.085),RISE*end+0.5,FOOT+0.31 if end==0 else back-0.31),Vector3(0.15,1.0,0.7))
	# 踏步
	var step := Shaper.new(48)
	var w := RUN/STEPS
	step.box(-LANE+0.01,-RISE/STEPS-0.02,-w,LANE-0.01,0,0,Shaper.METAL,Color("4a5156"))
	for z: float in [-0.012,-w+0.012]: step.box(-LANE+0.015,0,z-0.011,LANE-0.015,0.004,z+0.011,Shaper.PAINT,Color("d8b23a"))
	for j in 8: step.box((j-3.5)*0.12-0.028,0,-w+0.03,(j-3.5)*0.12+0.028,0.006,-0.03,Shaper.METAL,Color("848d92"))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = step.mesh()
	mm.instance_count = STEPS*2
	treads = MultiMeshInstance3D.new()
	treads.name = "踏步"
	treads.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	treads.multimesh = mm
	treads.custom_aabb = AABB(Vector3(a,-0.3,back-0.4),Vector3(b-a,RISE+0.5,RUN+0.8))
	treads.visibility_range_end = 45
	add_child(treads)
	_roll(0)
	_word("上 行",Vector3(LANES[0],RISE-0.72,FOOT-RUN-0.02),0.2)

## 踏步顺着坡一格格挪，走满一格接回去；两头压平，钻进梳齿板底下
func _roll(dt: float) -> void:
	turn = fposmod(turn+dt*SPEED*STEPS/RUN,1.0)
	for i in 2: for j in STEPS:
		var k := j+(turn if i==0 else 1.0-turn)
		treads.multimesh.set_instance_transform(i*STEPS+j,Transform3D(Basis.IDENTITY,Vector3(LANES[i],clampf(k*RISE/STEPS,0.0,RISE-0.01),FOOT-minf(k,STEPS-1)*RUN/STEPS)))

# ───────── 二楼：端了餐自己找桌子 ─────────
func _food() -> void:
	var s := Shaper.new(53)
	# 档口
	s.solid_box(-4.6,RISE,-3.75,-0.6,RISE+0.95,-3.05,Shaper.WALL_TILE,Color("8f3f32"))
	s.box(-4.66,RISE+0.95,-3.82,-0.54,RISE+1.01,-2.98,Shaper.QUARTZ,PALE)
	_lit(s,func(): s.box(-4.55,RISE+0.86,-3.05,-0.65,RISE+0.89,-3.035,Shaper.GLOW,LIGHT))
	s.box(-5.3,RISE+2.25,-3.5,0.0,RISE+2.95,-3.38,Shaper.VENEER,OAK.darkened(0.3))
	_lit(s,func(): s.box(-5.3,RISE+2.22,-3.4,0.0,RISE+2.25,-3.36,Shaper.GLOW,LIGHT))
	s.box(-5.3,RISE+0.02,-4.88,0.6,RISE+2.6,-4.84,Shaper.WALL_TILE,Color("e9e0cf"))
	s.solid_box(-4.6,RISE,-4.84,-0.6,RISE+0.86,-4.4,Shaper.SATIN_STEEL,STEEL)
	for i in 3:
		var x := -3.9+i*1.2
		s.tube(Vector3(x,RISE+0.86,-4.62),Vector3(x,RISE+1.18,-4.62),0.19,0.20,18,Shaper.SATIN_STEEL,STEEL,true)
		s.box(x-0.28,RISE+1.02,-3.62,x+0.28,RISE+1.06,-3.2,Shaper.SATIN_STEEL,STEEL)
		for j in 22:
			var a := j*2.4
			s.ell(Vector3(x+cos(a)*0.045*sqrt(j),RISE+1.08,-3.41+sin(a)*0.033*sqrt(j)),Vector3(0.05,0.035,0.045),8,5,Shaper.GLOSS,[Color("b5542c"),Color("6f9a3a"),Color("e0b04c")][(i+j%4/3)%3])
	s.glass(Vector3(-4.6,RISE+1.01,-3.12),Vector3(-1.5,RISE+1.01,-3.12),Vector3(-1.5,RISE+1.36,-3.12),Vector3(-4.6,RISE+1.36,-3.12),Vector3.BACK)
	# 桌子和吊灯
	chairs = StaticBody3D.new()
	add_child(chairs)
	for x: float in [-3.9,-1.0]: for z: float in [-0.7,2.6]:
		s.tube(Vector3(x,RISE+0.012,z),Vector3(x,RISE+0.03,z),0.28,0.28,20,Shaper.METAL,INK,true)
		s.tube(Vector3(x,RISE+0.03,z),Vector3(x,RISE+0.72,z),0.035,0.035,10,Shaper.METAL,INK)
		s.box(x-0.5,RISE+0.72,z-0.4,x+0.5,RISE+0.76,z+0.4,Shaper.WOOD,OAK)
		s.box(x-0.5,RISE+0.715,z-0.4,x+0.5,RISE+0.722,z+0.4,Shaper.METAL,GOLD)
		s.box(x-0.09,RISE+0.76,z-0.05,x+0.09,RISE+0.86,z+0.05,Shaper.CERAMIC,PALE)
		s.col(x-0.5,RISE,z-0.4,x+0.5,RISE+0.76,z+0.4)
		s.tube(Vector3(x,RISE+2.05,z),Vector3(x,7.1,z),0.006,0.006,5,Shaper.METAL,INK)
		s.lathe(Vector3(x,RISE+1.80,z),[[0.27,0],[0.22,0.10],[0.10,0.20],[0.03,0.25]],20,Shaper.PAINT,PLUM)
		_lit(s,func(): s.ell(Vector3(x,RISE+1.84,z),Vector3.ONE*0.08,12,8,Shaper.GLOW,LIGHT))
		for k: float in [-1,1]:
			var at := Vector3(x,RISE,z+k*0.72)
			s.push(Transform3D(Basis(Vector3.UP,0.0 if k>0 else PI),at))
			s.box(-0.21,0.43,-0.21,0.21,0.475,0.21,Shaper.WOOL,PLUM)
			for q: Vector2 in [Vector2(-0.18,-0.18),Vector2(0.18,-0.18),Vector2(-0.18,0.18),Vector2(0.18,0.18)]: s.tube(Vector3(q.x,0.012,q.y),Vector3(q.x,0.43,q.y),0.014,0.017,7,Shaper.WOOD,OAK)
			for i: float in [-0.18,0.18]: s.tube(Vector3(i,0.45,0.19),Vector3(i,0.88,0.24),0.016,0.014,7,Shaper.WOOD,OAK)
			s.box(-0.20,0.68,0.205,0.20,0.88,0.235,Shaper.WOOD,OAK)
			s.pop()
			_solid(chairs,at+Vector3.UP*0.24,Vector3(0.42,0.46,0.42))
			if x<-2 and z>0 and k>0: continue   # 这把有人坐
			var yaw := 0.0 if k>0 else PI
			_spot(at+Vector3.UP*0.5,Vector3(0.46,0.95,0.46),_seat_words.bind(at),_use_seat.bind(at,yaw))
			if x<-2 or z<0: continue
	for z: float in [0.95]:   # 桌子之间一盆绿植
		var o := Vector3(-4.9,RISE,z)
		s.tube(o,o+Vector3.UP*0.42,0.17,0.23,18,Shaper.CERAMIC,PALE,true)
		for j in 26:
			var a := j*2.4
			s.leaf(o+Vector3(cos(a)*0.1,0.42,sin(a)*0.1),Vector3(cos(a),1.3-0.03*j,sin(a)).normalized(),0.55,0.13,Color("4f8246").lightened(j%4*0.05),0.05,3)
	s.col(-5.15,RISE,0.7,-4.65,RISE+0.9,1.2)
	_put(s,"美食街")
	_word("美  食  街",Vector3(-2.65,RISE+2.6,-3.36),0.42)
	_word("今 日 套 餐  ¥%d　·　自 己 端 　随 便 坐" % street.PRICE["美食街"],Vector3(-2.6,RISE+0.55,-3.03),0.13)
	_spot(Vector3(-2.6,RISE+0.75,-3.35),Vector3(4.0,1.5,0.8),func() -> String:
		if tray: return "餐在手里，找张桌子坐下"
		return street.prompt("美食街"),_order)
	dish = _meal()
	add_child(dish)
	dish.hide()

func _meal() -> Node3D:
	var o := Node3D.new()
	var s := Shaper.new(57)
	s.box(-0.23,0,-0.16,0.23,0.018,0.16,Shaper.GLOSS,Color("8a5a3a"))
	for q in [[-0.10,0.0,0.095],[0.12,-0.05,0.06],[0.12,0.09,0.045]]: s.lathe(Vector3(q[0],0.018,q[1]),[[q[2]*0.5,0],[q[2]*0.85,0.02],[q[2],0.05],[q[2]*0.93,0.05],[q[2]*0.8,0.03]],18,Shaper.CERAMIC,PALE)
	for z: float in [-0.012,0.012]: s.tube(Vector3(-0.2,0.024,0.13+z),Vector3(0.03,0.024,0.13+z),0.004,0.003,5,Shaper.WOOD,OAK)
	o.add_child(s.build("托盘"))
	for b in BITES:   # 一口少一堆
		var f := Shaper.new(70+b)
		for j in 7:
			var a := b*TAU/BITES+j*0.21
			f.ell(Vector3(-0.10+cos(a)*(0.02+0.008*j),0.06+0.006*(j%3),sin(a)*(0.02+0.008*j)),Vector3(0.024,0.016,0.02),7,5,Shaper.GLOSS,[Color("b5542c"),Color("f1ead8"),Color("6f9a3a")][j%3])
		var mi := f.build("菜%d" % b)
		o.add_child(mi)
	return o

func _order() -> void:
	if player.locked or tray: return
	if bag: return _say("手里还抱着没结账的东西，先去楼下付钱")
	var cash: int = player.life.data.cash
	var words: String = street.transact("美食街",true)
	_say(words)
	if player.life.data.cash==cash: return
	tray = BITES
	_carry()

func _seat_words(at: Vector3) -> String:
	if seat and seat.at==at: return "吃一口 · 还剩 %d 口" % tray if tray else "坐着 · 移动起身"
	return "坐下吃" if tray else "坐下歇歇"

func _use_seat(at: Vector3,yaw: float) -> void:
	if player.locked: return
	if not (seat and seat.at==at): return _sit(at,yaw)
	if not tray: return
	tray -= 1
	player.life.change(1,65.0/BITES)
	player.life.change(2,35.0/BITES)
	player.life.change(3,25.0/BITES)
	_carry()
	if tray==0: _say("吃饱了，托盘有人来收")

func _sit(at: Vector3,yaw: float) -> void:
	stand()
	seat = {at=at,yaw=yaw,t=0.0}
	player.add_collision_exception_with(chairs)
	player.global_position = to_global(at+Vector3.UP*0.03)
	player.velocity = Vector3.ZERO
	player.shop_seated = true
	player.look_to(yaw+global_rotation.y,-0.45 if tray else -0.05)
	player.reset_physics_interpolation()
	_carry()

func stand() -> void:
	if not seat: return
	var q := seat
	seat = {}
	player.shop_seated = false
	player.remove_collision_exception_with(chairs)
	if not player.riding and to_local(player.global_position).distance_to(q.at)<1.2:   # 从椅子旁边站起来
		player.global_position = to_global(q.at+Vector3(0.62,0.05,0))
		player.reset_physics_interpolation()
	_carry()

## 手里抱着的货、端着的餐；坐下时餐摆在桌上
func _carry() -> void:
	for c in hand.get_children():
		if c==dish: continue
		c.hide()
		c.queue_free()
	for i in BITES: dish.get_child(i+1).visible = i<tray
	dish.visible = tray>0
	if tray and seat:
		dish.reparent(self,false)
		dish.transform = Transform3D(Basis(Vector3.UP,seat.yaw),seat.at+Basis(Vector3.UP,seat.yaw)*Vector3(0,0.765,-0.50))
	else:
		dish.reparent(hand,false)
		dish.transform = Transform3D.IDENTITY
	for i in bag:
		var mi := MeshInstance3D.new()
		mi.mesh = kinds[i]
		mi.position = Vector3(0,0.2*i,0)
		mi.rotation.y = PI/2+i*0.12
		hand.add_child(mi)
	hand.visible = bag>0 or tray>0

func reset() -> void:   # 读档、换存档：手里的都不算
	bag = 0
	tray = 0
	stand()
	_carry()

# ───────── 人 ─────────
func _people() -> void:
	for q in [["超市收银员",true,8101,31,Vector3(-2.45,0.03,-4.2),PI],["饭店服务员",true,8102,27,Vector3(-2.2,RISE+0.012,-4.05),PI],["程序员",false,8103,34,Vector3(-3.9,RISE,3.32),0.0]]:
		var p := Person.new()
		p.grown(q[0],q[1],q[2],q[3],false)
		add_child(p)
		p.position = q[4]
		folk.append({node=p,yaw=q[5]})
	folk[2].node.position.y -= 0.36
	_spot(Vector3(-3.9,RISE+0.65,3.32),Vector3(0.5,1.25,0.5),func() -> String: return "和吃饭的人搭话" if folk[2].node.visible else "",func():
		if folk[2].node.visible: _say(["吃饭的人：这家炖菜够味，就是得自己端。","吃饭的人：坐这儿看扶梯上上下下，挺解闷。","吃饭的人：靠栏杆那张桌子没人，坐吧。"].pick_random()))

func open(on: bool) -> void:
	for l in lights: l.visible = on
	for f in folk: f.node.visible = on

func _pose(dt: float) -> void:
	var t := Time.get_ticks_msec()/1000.0
	for i in 2:
		var p: Person = folk[i].node
		if not p.visible: continue
		var to := to_local(player.global_position)-p.position
		var near := absf(to.y)<1 and to.length()<4
		p.pose(lerp_angle(p.rotation.y,atan2(-to.x,-to.z) if near else folk[i].yaw,minf(1,dt*4)),0,0,false,false)
		if not near:   # 没人时擦台面、颠勺
			p.reach(0,Vector3(-0.18+0.12*sin(t*2.4),1.08,-0.5))
			if i==1: p.reach(1,Vector3(0.18,1.12+0.05*sin(t*5),-0.48))
	var eater: Person = folk[2].node
	if eater.visible:
		eater.sit(0,0.1)
		var up := maxf(0,sin(t*1.1))
		eater.reach(1,Vector3(0.14,1.18+0.34*up,-0.42+0.2*up))

func _process(dt: float) -> void:
	if not player or not street.daily.world.in_city: return
	var p := to_local(player.global_position)
	if p.length_squared()<2000: _roll(dt)
	if p.length_squared()<330: _pose(dt)
	if hand.visible:
		var holder: Node3D = player._avatar if player.third_person else player.cam
		if hand.get_parent()!=holder: hand.reparent(holder,false)
		hand.position = Vector3(0,1.02,-0.40) if player.third_person else Vector3(0.0,-0.36,-0.55)
		hand.rotation = Vector3.ZERO
		hand.scale = Vector3.ONE*(1.0 if player.third_person else 0.8)
	if (bag or tray) and (absf(p.x)>5.6 or p.z>5.8 or p.z< -5.2 or p.y< -1 or p.y>7.3 or player.riding or player.flying):
		_say("没付钱的东西，店员接过去放回架上了" if bag else "托盘不外带，留在门口的回收架上了")
		reset()
		_refill()

func _physics_process(dt: float) -> void:
	if not player: return
	for i in 2: belts[i].constant_linear_velocity = global_basis*Vector3(0,RISE/RUN,-1)*SPEED*(1 if i==0 else -1)
	bite.collision_layer = 2 if seat and tray else 0
	if not seat: return
	bite.global_position = player.ahead()
	seat.t += dt
	if seat.t<0.15: return
	if player.locked or player.flying or player.riding or player.held or player.steering() or to_local(player.global_position).distance_to(seat.at)>0.6: stand()
