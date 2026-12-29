extends "res://脚本/站房.gd"
const Detail := preload("res://脚本/公用设施细部.gd")
## 城南供电所：公用事业园西半边。前头值班房，后头变电站；街边三只配电箱和两根变压器杆子归它管。
## 停电是真停：city.outage 是个圈，圈里的路灯、窗户、招牌都黑（着色器/楼房、街道、招牌），修好了再亮。
## 坐标是园子的（见 公用园.gd）：+Z 朝马路，院子 x -58 到 -10、z -50 到 -6，人行道在 z 2 到 6。
const Work := preload("res://脚本/水电活计.gd")
const Park := preload("res://脚本/公用园.gd")
const Climb := preload("res://脚本/爬梯.gd")
const NAME := "城南供电所"
const HOUSE := Vector3(-34,0,-10)
const TINT := Color("2f7a6a")
const CABINETS := [Vector3(-26,0.12,1.3),Vector3(27,0.12,1.3),Vector3(-50,0.12,1.3)]
const POLES := [Vector3(-39,0.12,3.0),Vector3(14,0.12,3.0)]
const FEEDS := ["路灯","早点铺","理发店","居民楼"]
const RISE := 5.0                     # 爬多高才够得着保险
const BALLS := 6                      # 变电站里要擦的瓷瓶
const BALL := Vector3(-53,F,-31)

class Cabinet:
	var at := Vector3.ZERO
	var root := Node3D.new()
	var door := Node3D.new()
	var open := false
	var main := true
	var on := [true,true,true,true]
	var bad := -1                     # 哪一路坏了
	var tag := -1                     # 检修牌挂在哪一路
	var levers := []                  # 总闸在头一个
	var lamps := []
	var card: Node3D
	func live() -> bool: return main

class Pole:
	var at := Vector3.ZERO
	var root := Node3D.new()
	var off := false                  # 底下的刀闸拉开了
	var lever: Node3D
	var tube: Node3D                  # 保险管
	var burnt := false
	var nest: Node3D

var display_service: Node3D
var travel: Travel                    # 爬梯.gd 要用
var climb := Climb.new()
var cabinets: Array[Cabinet] = []
var poles: Array[Pole] = []
var balls := []                       # [互动, 蒙着的灰, 擦了几成]
var earth: Node3D                     # 接地线
var earthed := false
var spark: CPUParticles3D
var _flash := 0.0
var _boom := OmniLight3D.new()
var _dark := Vector4.ZERO             # 要变成什么样：x、z、半径、黑几成
var _last := ""

func _init() -> void:
	name = NAME
	trade = "水电"
	boss = "佟所长"
	shift = Vector2(6.5,23)
	gate = Vector3(-24,0,-6)
	centre = Vector3(-30,0,-15)
	ASK = ["想干配电？以前摸过电没有？","那五条线你背得出来：停电、验电、挂地线。","能教。记死一条：没拉闸，手就揣兜里。","早七点到晚十一点，底薪四十五，一件二十多，当天结现钱。门口配电箱正好跳了，跟我去看看？"]
	PITCH = "查跳闸、爬杆换保险、擦瓷瓶。早七点到晚十一点，底薪四十五，一件二十多，当天结"
	folk = [["佟所长",true,"电力工",46,411,HOUSE+Vector3(4,F,-6.85),PI],
		["大林",false,"电力工",33,412,Vector3(-20.5,F,-27.5),PI*0.2,["变压器嗡嗡响是对的，不响才吓人","院里这电压，隔着一米都能打着你，黄线里头别伸手","最忙就是刮大风那几天，树枝子搭线上，一片一片地黑","上回换保险，杆子顶上蹲着只喜鹊，跟我大眼瞪小眼"]],
		["老雷",false,"电力工",57,413,Vector3(-13.6,F,-7.6),PI*0.9,["五路线我闭着眼都能摸出来","先拉闸，再验电，再动手，这三样倒过来就没命","这片的灯，一多半是我装的","你站路口往回看，灯一溜溜亮起来，那才叫舒坦"]]]
	transform = Park.SITE

func job_title() -> String: return "配电工"

# ───────── 外头 ─────────
func build() -> void:
	process_physics_priority = 5
	var s := Shaper.quick()
	house(s,HOUSE,TINT)
	# 变电站：铁网围着，黄线一圈
	for q in [[-58,-50,-10,-50],[-58,-24,-24,-24],[-19,-24,-10,-24]]: _fence(s,Vector2(q[0],q[1]),Vector2(q[2],q[3]))
	for x: float in [-58,-10]: _fence(s,Vector2(x,-50),Vector2(x,-24))
	for x: float in [-47,-33]: _transformer(s,Vector3(x,F,-40))
	# 门形架和母线
	for x: float in [-56,-40,-24]:
		for z: float in [-46]:
			s.solid_box(x-0.14,F,z-0.14,x+0.14,9,z+0.14,Shaper.METAL,STEEL)
	s.box(-56.2,8.7,-46.15,-23.8,9.0,-45.85,Shaper.METAL,STEEL)
	for k in 9:
		var x := -54.0+k*3.6
		for y in 4: s.lathe(Vector3(x,8.3-y*0.17,-46),[[0.03,0],[0.13,0.03],[0.03,0.12]],12,Shaper.CERAMIC,Color("8a4a34"))
	Detail.substation(s)
	# 擦瓷瓶的那排：矮架子上六只
	s.solid_box(BALL.x-0.8,F,BALL.z-0.2,BALL.x+BALLS*1.6-0.8,F+0.7,BALL.z+0.2,Shaper.CONCRETE,Color("a5a39a"))
	s.box(BALL.x-0.8,F+1.75,BALL.z-0.05,BALL.x+BALLS*1.6-0.8,F+1.82,BALL.z+0.05,Shaper.CHROME,Color("c9b27a"))
	# 抢修车
	_van(s,Vector3(-52,F,-13))
	_done(s,"供电所")
	_house_marks(HOUSE,"城 南 供 电 所","招 配 电 工","早七点到晚十一点\n底薪 45　一件 20 多块\n满十八　管教　当天结\n进门左手找佟所长")
	for x: float in [-47,-33]: _word("%d 号主变"%(1 if x<-40 else 2),Vector3(x,2.4,-38.05),0.4,DARK)
	_word("止步　高压危险",Vector3(-15,1.4,-23.93),0.34,Color("d2261c"))
	_word("止步　高压危险",Vector3(-42,1.4,-23.93),0.34,Color("d2261c"))
	_light(Vector3(-22,5,-27),16,2.4,true)
	_light(Vector3(-45,6,-33),20,2.4,true)
	for i in CABINETS.size(): cabinets.append(_cabinet(i))
	for i in POLES.size(): poles.append(_pole(i))
	climb.station = self
	add_child(climb)
	_boom.omni_range = 9
	_boom.light_color = Color("bcd8ff")
	_boom.hide()
	add_child(_boom)
	spark = CPUParticles3D.new()
	var bit := SphereMesh.new()
	bit.radius = 0.014
	bit.height = 0.028
	bit.radial_segments = 6
	bit.rings = 3
	bit.material = StandardMaterial3D.new()
	bit.material.emission_enabled = true
	bit.material.emission = Color("ffd27a")
	bit.material.emission_energy_multiplier = 6
	spark.mesh = bit
	spark.amount = 40
	spark.lifetime = 0.7
	spark.one_shot = true
	spark.explosiveness = 0.95
	spark.emitting = false
	spark.direction = Vector3(0,0.4,1)
	spark.spread = 60
	spark.initial_velocity_min = 1.5
	spark.initial_velocity_max = 4
	add_child(spark)
	_setup_tool()
	if world: _changed()

func _fence(s: Shaper, a: Vector2, b: Vector2) -> void:
	var n := maxi(1,roundi(a.distance_to(b)/2.5))
	for k in n+1:
		var p := a.lerp(b,k/float(n))
		s.box(p.x-0.04,F,p.y-0.04,p.x+0.04,2.2,p.y+0.04,Shaper.METAL,STEEL)
	for y: float in [0.3,0.7,1.1,1.5,1.9,2.15]: s.tube(Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),0.015,0.015,5,Shaper.METAL,STEEL)
	s.col(minf(a.x,b.x)-0.05,F,minf(a.y,b.y)-0.05,maxf(a.x,b.x)+0.05,2.2,maxf(a.y,b.y)+0.05)

func _transformer(s: Shaper, p: Vector3) -> void:
	s.solid_box(p.x-2.6,F,p.z-2.2,p.x+2.6,F+0.3,p.z+2.2,Shaper.CONCRETE,Color("a5a39a"))
	s.solid_box(p.x-1.7,F+0.3,p.z-1.0,p.x+1.7,F+2.7,p.z+1.0,Shaper.INDUSTRIAL_PANEL,Color("496161"))
	for k in 9:
		for side: float in [-1,1]: s.box(p.x-1.6+k*0.4,F+0.55,p.z+side*1.4-0.4,p.x-1.54+k*0.4,F+2.45,p.z+side*1.4+0.4,Shaper.INDUSTRIAL_PAINT,Color("638781"))
	s.tube(Vector3(p.x-1.5,F+3.2,p.z+0.6),Vector3(p.x+1.5,F+3.2,p.z+0.6),0.32,0.32,16,Shaper.INDUSTRIAL_PAINT,Color("638781"),true)
	for k in 3:
		for y in 6: s.lathe(Vector3(p.x-1+k,F+2.7+y*0.16,p.z-0.3),[[0.05,0],[0.17,0.03],[0.05,0.12]],14,Shaper.CERAMIC,Color("8a4a34"))
	for q in [[-3.4,-3,3.4,-2.92],[-3.4,2.92,3.4,3]]: s.box(p.x+q[0],F,p.z+q[1],p.x+q[2],F+0.006,p.z+q[3],Shaper.PLAIN,WARN)
	for x: float in [-3.4,3.32]: s.box(p.x+x,F,p.z-3,p.x+x+0.08,F+0.006,p.z+3,Shaper.PLAIN,WARN)

func _van(s: Shaper, p: Vector3) -> void:   # 车头朝 +X
	s.solid_box(p.x-2.4,0.45,p.z-0.95,p.x+1.5,2.3,p.z+0.95,Shaper.CAR_PAINT,Color("f2f2ec"))
	s.solid_box(p.x+1.5,0.45,p.z-0.95,p.x+2.6,1.25,p.z+0.95,Shaper.CAR_PAINT,Color("f2f2ec"))
	s.hexa([Vector3(p.x+1.5,1.25,p.z-0.9),Vector3(p.x+2.3,1.25,p.z-0.9),Vector3(p.x+2.3,1.25,p.z+0.9),Vector3(p.x+1.5,1.25,p.z+0.9),Vector3(p.x+1.5,2.2,p.z-0.85),Vector3(p.x+1.7,2.2,p.z-0.85),Vector3(p.x+1.7,2.2,p.z+0.85),Vector3(p.x+1.5,2.2,p.z+0.85)],Shaper.GLOSS,Color("2f4652"))
	for z: float in [-0.965,0.955]: s.box(p.x-2.4,1.0,p.z+z,p.x+2.6,1.18,p.z+z+0.01,Shaper.PLAIN,TINT)
	for x: float in [-1.6,1.7]:
		for z: float in [-0.98,0.76]: s.tube(Vector3(p.x+x,0.38,p.z+z),Vector3(p.x+x,0.38,p.z+z+0.22),0.38,0.38,18,Shaper.PLAIN,Color("1c1d1f"),true)
	s.at(p.x,0,p.z)
	s.box(2.59,0.62,-0.52,2.63,1.05,0.52,Shaper.PLAIN,Color("202932"))
	for i in 4: s.box(2.629,0.68+i*0.1,-0.48,2.65,0.705+i*0.1,0.48,Shaper.CHROME,STEEL)
	s.box(2.54,0.39,-0.95,2.7,0.55,0.95,Shaper.PLAIN,Color("202932"))
	for d: float in [-1,1]:
		var z := d*0.72
		s.box(2.592,0.73,z-0.155,2.64,0.97,z+0.155,Shaper.GLOSS,Color("ffe6ac"))
		s.box(0.58,1.28,d*0.95-0.01,1.48,2.1,d*0.95+0.01,Shaper.GLOSS,Color("2f4652"))
		s.box(1.31,1.33,d*1.025-0.12,1.46,1.56,d*1.025+0.12,Shaper.PLAIN,Color("202932"))
		for x: float in [-1.6,1.7]:
			var hub := Vector3(x,0.38,d*0.98)
			s.tube(hub,hub+Vector3.BACK*d*0.03,0.23,0.19,18,Shaper.CHROME,STEEL,true)
			s.tube(hub,hub+Vector3.BACK*d*0.055,0.09,0.07,10,Shaper.METAL,Color("202932"),true)
	s.pop()
	s.box(p.x-2.2,2.3,p.z-0.6,p.x+1.2,2.36,p.z+0.6,Shaper.METAL,STEEL)
	for z: float in [-0.35,-0.05]: s.box(p.x-2.4,2.36,p.z+z,p.x+1.4,2.42,p.z+z+0.05,Shaper.METAL,WARN)

func _cabinet(i: int) -> Cabinet:
	var c := Cabinet.new()
	c.at = CABINETS[i]
	c.root.position = c.at
	add_child(c.root)
	var s := Shaper.quick()
	s.solid_box(-0.62,-0.12,-0.3,0.62,0.12,0.3,Shaper.CONCRETE,Color("a5a39a"))
	var green := Color("5e7f73")
	s.box(-0.56,0.12,-0.25,0.56,1.75,-0.2,Shaper.PAINT,green)
	for x: float in [-0.56,0.52]: s.box(x,0.12,-0.25,x+0.04,1.75,0.25,Shaper.PAINT,green)
	s.box(-0.56,0.12,-0.25,0.56,0.16,0.25,Shaper.PAINT,green)
	s.box(-0.62,1.75,-0.3,0.62,1.82,0.32,Shaper.PAINT,green.darkened(0.15))
	s.box(-0.52,0.16,-0.2,0.52,1.75,-0.14,Shaper.PAINT,Color("d9ddd6"))
	s.col(-0.56,0.12,-0.25,0.56,1.75,0.0)
	c.root.add_child(s.build("配电箱"))
	s = Shaper.quick()
	s.box(0,0.14,0,1.12,1.74,0.035,Shaper.PAINT,green)
	s.box(1.0,0.85,0.035,1.05,1.05,0.07,Shaper.CHROME,STEEL)
	s.box(0.36,1.2,0.035,0.76,1.5,0.04,Shaper.PLAIN,WARN)
	c.door.add_child(s.build("门"))
	c.door.position = Vector3(-0.56,0,0.25)
	c.root.add_child(c.door)
	_word("有电\n危险",Vector3(0.56,1.35,0.045),0.1,DARK,0,c.door)
	var latch := Spot.make(c.root,Vector3(0,0.5,0.3),Vector3(1.1,1.0,0.14),"打开配电箱",func() -> void: _open(c,true))
	latch.set_meta("latch",true)
	c.root.set_meta("latch",latch)
	for k in 5:
		var x := 0.0 if k==0 else -0.36+(k-1)*0.24
		var y := 1.45 if k==0 else 0.92
		var h := Node3D.new()
		h.position = Vector3(x,y,-0.12)
		c.root.add_child(h)
		s = Shaper.quick()
		s.box(-0.09,-0.13,-0.02,0.09,0.13,0.03,Shaper.PLAIN,Color("2b2e31"))
		h.add_child(s.build("开关"))
		s = Shaper.quick()
		s.box(-0.03,-0.02,0.03,0.03,0.1,0.09,Shaper.PLAIN,RED if k==0 else Color("e9e6da"))
		var lever := s.build("闸")
		h.add_child(lever)
		c.levers.append(lever)
		var bulb := lamp(Vector3(x+(0.17 if k==0 else 0.0),y+(0.0 if k==0 else 0.2),-0.1),0.02,c.root)
		c.lamps.append(bulb)
		_word("总闸" if k==0 else FEEDS[k-1],Vector3(x-(0.2 if k==0 else 0.0),y-(0.0 if k==0 else 0.18),-0.13),0.055,DARK,0,c.root)
		var sp := Spot.make(c.root,Vector3(x,y-0.15,0.02),Vector3(0.21,0.32,0.2),"",func() -> void: flip(c,k))
		sp.words = func() -> String: return "%s%s"%["拉下" if (c.main if k==0 else c.on[k-1]) else "合上","总闸" if k==0 else "「%s」那路"%FEEDS[k-1]]
		sp.collision_layer = 0
		h.set_meta("spot",sp)
		lever.set_meta("spot",sp)
		if k:
			var hook := Spot.make(c.root,Vector3(x,0.38,0.02),Vector3(0.21,0.24,0.2),"",func() -> void: if post.piece is Work.Trip and post.piece.box==c: post.piece.hang(k-1))
			hook.words = func() -> String: return "给「%s」挂检修牌"%FEEDS[k-1]
			hook.collision_layer = 0
			lever.set_meta("hook",hook)
	s = Shaper.quick()
	s.box(-0.09,-0.07,0,0.09,0.07,0.01,Shaper.PLAIN,WARN)
	c.card = s.build("检修牌")
	c.root.add_child(c.card)
	_word("在修\n别合",Vector3(0,0,0.012),0.045,DARK,0,c.card)
	c.card.hide()
	show_cabinet(c)
	return c

func _open(c: Cabinet, v: bool) -> void:
	if v and not (post.duty or post.trying):
		hud.say("箱门锁着，钥匙在供电所的人手里",3)
		return
	c.open = v
	c.root.get_meta("latch").collision_layer = 0 if v else 2
	for l in c.levers:
		l.get_meta("spot").collision_layer = 2 if v else 0
		if l.has_meta("hook"): l.get_meta("hook").collision_layer = 2 if v else 0
	Foley.play(c.root,Foley.DOOR,-12,1.3)

func show_cabinet(c: Cabinet) -> void:
	for k in 5:
		var up: bool = c.main if k==0 else c.on[k-1]
		c.levers[k].rotation.x = 0.0 if up else PI*0.72
		var live: bool = c.main and (k==0 or c.on[k-1])
		tone(c.lamps[k],Color("35c46a") if live else RED,2.2 if live or k==0 else 0.0)
	c.card.visible = c.tag>=0
	if c.tag>=0: c.card.position = Vector3(-0.36+c.tag*0.24,0.5,-0.08)

## 拨一个闸：k 是 0 总闸，1 到 4 各路。坏的那路带着电合上就跳
func flip(c: Cabinet, k: int) -> void:
	if k==0: c.main = not c.main
	else:
		if c.tag==k-1 and not c.on[k-1]:
			hud.say("挂着检修牌呢，别合",2.5)
			return
		c.on[k-1] = not c.on[k-1]
	Foley.play(c.root,Foley.CLICK,-4,0.8)
	var bang: bool = c.main and c.bad>=0 and c.on[c.bad]
	if bang:
		c.main = false
		flash(c.root.position+Vector3(0,1.3,0.1))
	show_cabinet(c)
	if post.piece is Work.Trip and post.piece.box==c: post.piece.flipped(k,bang)

func flash(at: Vector3) -> void:
	spark.position = at
	spark.restart()
	_boom.position = at+Vector3(0,0.2,0.4)
	_flash = 0.18
	Foley.play(self,Foley.HIT,-2,1.6,at)

func _pole(i: int) -> Pole:
	var p := Pole.new()
	p.at = POLES[i]
	p.root.position = p.at
	add_child(p.root)
	var s := Shaper.quick()
	s.tube(Vector3(0,-0.12,0),Vector3(0,9.2,0),0.17,0.12,14,Shaper.CONCRETE,Color("b7b2a5"),true)
	s.col(-0.17,0,-0.17,0.17,9,0.17)
	for q in [[8.6,1.5],[7.6,1.3]]: s.box(-q[1],q[0],-0.06,q[1],q[0]+0.12,0.06,Shaper.METAL,STEEL)
	for x: float in [-1.3,-0.5,0.5,1.3]:
		for y in 3: s.lathe(Vector3(x,8.72+y*0.09,0),[[0.03,0],[0.09,0.02],[0.03,0.08]],10,Shaper.CERAMIC,Color("e8e4da"))
	# 杆上变压器挂在背面（朝墙）
	s.box(-0.5,4.6,-1.1,0.5,4.7,-0.1,Shaper.METAL,STEEL)
	s.tube(Vector3(0,4.7,-0.65),Vector3(0,5.8,-0.65),0.4,0.4,18,Shaper.INDUSTRIAL_PAINT,Color("638781"),true)
	for x: float in [-0.2,0.2]: s.tube(Vector3(x,5.8,-0.65),Vector3(x,6.1,-0.65),0.05,0.05,8,Shaper.CERAMIC,Color("8a4a34"),true)
	s.path([Vector3(0.55,7.6,0.05),Vector3(0.5,6.9,-0.2),Vector3(0.2,6.1,-0.65)],0.018,6,Shaper.PLAIN,DARK)
	# 脚钉
	for k in 10: s.tube(Vector3(-0.2,0.6+k*0.5,0.1) if k%2 else Vector3(0.2,0.6+k*0.5,0.1),Vector3(-0.2,0.6+k*0.5,0.34) if k%2 else Vector3(0.2,0.6+k*0.5,0.34),0.016,0.016,6,Shaper.METAL,STEEL,true)
	# 保险的座子，够得着的地方
	s.box(0.3,6.05,0.0,0.62,6.12,0.12,Shaper.METAL,STEEL)
	s.box(0.3,6.75,0.0,0.62,6.82,0.12,Shaper.METAL,STEEL)
	# 底下的刀闸箱
	s.solid_box(0.18,1.0,-0.12,0.5,1.5,0.14,Shaper.PAINT,Color("5e7f73"))
	p.root.add_child(s.build("电线杆"))
	s = Shaper.quick()
	s.box(-0.02,-0.02,0,0.02,0.22,0.04,Shaper.PLAIN,RED)
	p.lever = s.build("刀闸")
	p.lever.position = Vector3(0.34,1.22,0.15)
	p.root.add_child(p.lever)
	s = Shaper.quick()
	s.tube(Vector3(0,-0.32,0),Vector3(0,0.32,0),0.035,0.035,10,Shaper.GLOSS,Color("c98a4a"),true)
	for y: float in [-0.34,0.28]: s.tube(Vector3(0,y,0),Vector3(0,y+0.06,0),0.045,0.045,10,Shaper.CHROME,STEEL,true)
	p.tube = s.build("保险管")
	p.tube.position = Vector3(0.46,6.43,0.14)
	p.root.add_child(p.tube)
	s = Shaper.quick()
	for k in 26:
		var a := k*2.4
		s.tube(Vector3(cos(a)*0.2,0.02+k*0.006,sin(a)*0.2),Vector3(cos(a+1.7)*0.22,0.03+k*0.006,sin(a+1.7)*0.22),0.008,0.006,4,Shaper.WOOD,Color("7a5a38"))
	for k in 3: s.ell(Vector3(-0.05+k*0.05,0.1,0.02*k),Vector3(0.028,0.036,0.028),8,6,Shaper.PLAIN,Color("cfe0dc"))
	p.nest = s.build("鸟窝")
	p.nest.position = Vector3(0.44,6.85,0.08)
	p.nest.hide()
	p.root.add_child(p.nest)
	var sw := Spot.make(p.root,Vector3(0.34,1.0,0.12),Vector3(0.4,0.6,0.3),"",func() -> void: _switch(p))
	sw.words = func() -> String: return "合上刀闸" if p.off else "拉下刀闸，断电"
	var foot := Spot.make(p.root,Vector3(-0.1,0.9,0.12),Vector3(0.42,1.2,0.3),"",func() -> void: _up(p))
	foot.words = func() -> String: return "踩着脚钉爬上去"
	return p

func _switch(p: Pole) -> void:
	if not (post.duty or post.trying) or not post.piece is Work.Fuse or post.piece.pole!=p:
		hud.say("刀闸上着锁，这会儿用不着动",2.5)
		return
	post.piece.switch()

func show_pole(p: Pole) -> void: p.lever.rotation.x = 2.5 if p.off else 0.0

func _up(p: Pole) -> void:
	if not post.duty and not post.trying:
		hud.say("杆子上写着：禁止攀登",2.5)
		return
	if not p.off:
		post.boss_says("带着电呢你就往上爬！先把底下的刀闸拉了")
		return
	if player.spare: return
	climb.start(p.at+Vector3(0,0.02,0.52),RISE,0.0)
	climb.grab = func() -> Array: return post.piece.at_top(climb.h) if post.piece is Work.Fuse and post.piece.pole==p else []

func _help() -> void: if hud: hud._help(6)

# ───────── 停电 ─────────
## 哪儿黑、黑多大一圈
func dark(at: Vector3, r: float) -> void:
	var p := transform*at
	_dark = Vector4(p.x,p.z,r,1)
	world.city.outage = Vector4(p.x,p.z,r,world.city.outage.w)
	Foley.play(self,Foley.CLICK,-2,0.5,at)
func lit() -> void: _dark.w = 0

# ───────── 里头 ─────────
func furnish() -> void:
	var service = preload("res://脚本/公用业务.gd").new()
	service.setup(self,"D3")
	display_service=preload("res://脚本/供电公告牌.gd").new()
	display_service.setup(self)
	travel = world
	for i in BALLS:
		var at := BALL+Vector3(i*1.6,0.7,0)
		var b := hold_spot(at,Vector3(0.7,1.1,0.7),func() -> String: return post.piece.ball_words(i) if post.piece is Work.Wipe else "瓷瓶")
		var s := Shaper.quick()
		for y in 6: s.lathe(Vector3(0,0.05+y*0.16,0),[[0.07,0],[0.2,0.03],[0.18,0.06],[0.07,0.15]],18,Shaper.CERAMIC,Color("f1ece0"))
		var mi := s.build("瓷瓶")
		b.add_child(mi)
		balls.append([b,film(mi,Color("57493a"),0.15),1.0])
	var s := Shaper.quick()
	s.path([Vector3(0,1.8,0),Vector3(0.1,1.0,0.3),Vector3(0.3,0.1,0.5),Vector3(0.9,0.02,0.8)],0.02,6,Shaper.PLAIN,Color("e07b2a"))
	s.box(-0.05,1.72,-0.05,0.05,1.9,0.05,Shaper.CHROME,Color("c9b27a"))
	earth = _put(s,"接地线",Vector3(BALL.x-0.65,F,BALL.z))
	earth.hide()
	var hook := Spot.make(_inner,Vector3(BALL.x-1.5,F,BALL.z),Vector3(0.6,1.9,0.9),"",func() -> void: if post.piece is Work.Wipe: post.piece.ground())
	hook.words = func() -> String: return ("取下接地线" if earthed else "挂上接地线") if post.piece is Work.Wipe else "接地线的桩子"
	s = Shaper.quick()
	s.box(-0.05,0,-0.05,0.05,1.3,0.05,Shaper.PAINT,WARN)
	_put(s,"桩子",Vector3(BALL.x-1.5,F,BALL.z))
	_word("接地",Vector3(BALL.x-1.5,F+1.1,BALL.z+0.06),0.14,DARK,0,_inner)

func trial() -> Work.Task: return _make("跳闸") if ready_ else null

func next_piece() -> Work.Task:
	if not ready_: return null
	var pool := ["跳闸","保险","瓷瓶"].filter(func(k): return k!=_last)
	_last = pool[int(post.row().count)%pool.size()]
	return _make(_last)

func _make(kind: String) -> Work.Task:
	var p: Work.Task = {"跳闸":Work.Trip,"保险":Work.Fuse,"瓷瓶":Work.Wipe}[kind].new()
	p.unit = self
	p.kind = kind
	return p

func geared(on: bool) -> void:
	super(on)
	if not on: climb.let_go()

func _physics_process(dt: float) -> void:
	super(dt)
	if not world: return
	climb.tick(dt)
	if _flash>0:
		_flash -= dt
		_boom.visible = _flash>0
		_boom.light_energy = 14*maxf(0,_flash)/0.18
	var o: Vector4 = world.city.outage
	o.w = move_toward(o.w,_dark.w,dt*(4.0 if _dark.w>0 else 0.9))
	if o!=world.city.outage: world.city.set_outage(o)
	for c in cabinets: c.door.rotation.y = lerp_angle(c.door.rotation.y,-1.9 if c.open else 0.0,1-exp(-dt*7))

func busy(a: Node3D, _title: String, t: float) -> void:
	a.head.rotation.x = 0.15
	a.reach(1,Vector3(0.2,1.0+0.04*sin(t*1.3),-0.36))
