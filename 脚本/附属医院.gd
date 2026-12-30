extends Node3D
const Care := preload("res://脚本/诊疗.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const ROOMS := ["产房","儿科","内科","体检室","骨科","急诊外科","手术室","复苏室"]
const WHITE := Color("f3f2e9")
const GREEN := Color("12777a")
const BLUE := Color("324e62")
const RED := Color("bb3946")
const ALU := Color("c9ced0")
const Parts := preload("res://脚本/楼房细部.gd")
const MINT := Color("a7d7ce")
const Art := preload("res://脚本/医院陈设.gd")
const Yard := preload("res://脚本/医院院子.gd")
const FACE := Color("b9b0a1")   ## 外墙石材；院内的墙另有颜色
const TRIM := Color("cbc6bb")
const CLAY := Color("a4664a")   ## 陶板竖条
const TINTS: Array[Color] = [Color("c47180"),Color("d79545"),GREEN,BLUE,Color("4f7d4a"),RED,Color("3a6f96"),Color("6f5f9a")]
const INSIDE := AABB(Vector3(-23.95,.0,-9.95),Vector3(47.9,7.7,19.9))
const LAYER := 1<<13   ## 院内单独一层：窗都是磨砂的，太阳月亮不照这一层，免得穿墙漏进来
const NEAR := 62.0   ## 多近才摆出院内的东西，米
const Floor := preload("res://脚本/医院楼层.gd")
const Core := preload("res://脚本/医院楼芯.gd")
const Plan := preload("res://脚本/医院分科.gd")
const HIGH := 9            ## 几层：裙楼两层，塔楼七层
const PITCH := 3.43        ## 塔楼一层多高
const GATE := -23.9        ## 楼梯电梯朝大厅的那面墙在哪儿（x），往西是新接出来的交通楼
const DECKS := [AABB(Vector3(-24,-.1,-10),Vector3(48,8,20)),AABB(Vector3(-20,7.9,-10),Vector3(40,24,16)),AABB(Vector3(-30,-.1,-3.7),Vector3(10.2,32.6,10.1))]
var s := Shaper.quick()
var light := preload("res://脚本/室内光.gd").new()
var hall := Node3D.new()       ## 院内：离得远整个藏起来
var rooms: Array[Node3D] = []  ## 八间诊室的家什，从门口看不见的不画
var people := []               ## {node, yaw, seat}：医护和候诊的人，seat 是 [椅排, 座]，站着的是空的
var places := {}               ## 每一步在哪儿，「请到这里」挂在那儿
var calls: Array[Label3D] = []
var pointer: Label3D
var near := true
var seat := []                 ## 玩家坐着的 [椅排, 座]
var _sat := 0.0
var _set := false
var _look := 0.0
var _turn := 0.0
var _told := ""
var _number := 0
var _todo := []
var _bench_body: StaticBody3D
var life: Control
var motion := preload("res://脚本/医院动静.gd").new()   ## 门、扶梯、走动的人
var _dark := Shaper.quick()    # 夜里才亮的窗
var core := Core.new()         ## 楼梯和电梯，每层都到
var floors := {}               ## 摆好的楼层：几层 -> 医院楼层.gd。二层挨着中庭，走近了就一直在
var storey := 0                ## 人在几层，0 是在外头
var _bands := {}               ## 第几排窗 -> {shut, open, glow}：没人那层是画的窗，有人那层是透亮的
var birth := Marker3D.new()
var entry := Marker3D.new()

func setup(controller: Control) -> void:
	life = controller
	name = "附属医院"
	life.world.hospital = self
	position = Vector3(-1090,0,248)
	rotation.y = .25
	life.world.city.clear_site(transform,Vector2(50,28))  # 临街的门脸留着
	add_child(birth)
	add_child(entry)
	birth.name = "产房婴儿床"
	birth.position = Vector3(-21,.91,-5)
	entry.name = "门诊入口"
	entry.position = Vector3(0,.2,15)
	life.hud.atlas.places[name] = life.hud.atlas.flat(entry.global_position)
	hall.name = "院内"
	add_child(hall)
	hall.add_child(light)
	light.room(INSIDE,Vector3(0,1.7,5.6),.42,.42,.35)
	motion.setup(self)
	_building()
	add_child(s.build("门诊住院楼"))
	_windows()
	_core()
	_yard()
	_sheet = hall
	s = Shaper.quick()
	_inside()
	_lobby()
	_fit("大厅",hall)
	_seats()
	motion.inside()
	for i in ROOMS.size():
		var room := Node3D.new()
		room.name = ROOMS[i]
		hall.add_child(room)
		rooms.append(room)
		_sheet = room
		s = Shaper.quick()
		_clinic(i)
		_fit("家什",room)
		_screen(room,i*6-21-2.55,i)
	s = null
	_inner(hall)
	for sun: Light3D in [life.world.day_night.sunlight,life.world.day_night.starlight]: sun.light_cull_mask &= ~LAYER
	motion.nurse()
	_sheet = hall
	pointer = _sign(0,2,0,"请到这里\n▼",.17,Color("ff9d2e"))
	pointer.outline_size = 10
	pointer.outline_modulate = Color("2a1c10")
	pointer.hide()

var _sheet: Node3D   # 牌子挂在谁下面
func _fit(title: String,to: Node3D) -> void:
	var mi := s.build(title)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	_ground(s.solids,to)

func _ground(solids: Array,to: Node3D) -> void: Floor.soft(solids,to,[[-9.0,.13,.0865],[Art.DECK-.02,Art.DECK+.02,Art.DECK+.004]])

## 监护仪亮着的屏，每间心率不一样
func _screen(room: Node3D,x: float,i: int) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(.45,.32)
	q.material = Floor.pulse
	var mi := MeshInstance3D.new()
	mi.name = "监护仪屏"
	mi.mesh = q
	mi.position = Vector3(x,1.51,-8.5+.076)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(mi)
	mi.set_instance_shader_parameter("beat",1.13+.07*(i*3%5))
	mi.set_instance_shader_parameter("shift",i*1.7)

## 院子：路、环岛、花园、树、灯、救护车
func _yard() -> void:
	for q in [["院里的路",Yard.roads],["环岛",Yard.island],["康复花园",Yard.garden],["门前",Yard.front],["庭院灯",Yard.lamp]]:
		var y := Shaper.quick()
		q[1].call(y)
		var mi := y.build(q[0])
		if q[0]=="院里的路": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 420
		add_child(mi)
	for q in Yard.TREES: Yard.Trees.plant(self,Transform3D(Basis(Vector3.UP,q[0]*1.7).scaled(Vector3.ONE*q[2]),Vector3(q[0],.08,q[1])),320)
	for q: Vector2 in Yard.LAMPS: _night_lamp(Vector3(q.x,3.3,q.y),7.5,14,Color("ffdcae"))
	for x: float in [-6,0,6]: _night_lamp(Vector3(x,3.05,12.4),4.5,9,Color("fff1dc"))
	_night_lamp(Vector3(18.65,3.0,12.4),5,9,Color("ffd9d0"))
	_night_lamp(Vector3(0,1.9,32.4),4,6.5,Color("fff1dc"))   # 照着院名石
	var a := Shaper.quick()
	life.world.city.estates._ambulance(a)
	var car := a.build("救护车")
	car.position = Vector3(18.65,.1,18.9)
	add_child(car)
	preload("res://脚本/救护车.gd").finish(car,PI)
	motion.outside(car)
	_sheet = self
	var stone := Parts.letters("云岫医科大学附属医院",.5,Color("3b3a37"),160)
	stone.position = Vector3(.25,.98,28.49)
	add_child(stone)
	for q in [[18.65,3.61,13.39,"急 诊  EMERGENCY",.4],[10.5,2.5,17.16,"院 区 指 引",.2]]: _sign(q[0],q[1],q[2],q[3],q[4]).visibility_range_end = 120
	for i in 4:
		var l := _sign(10.72,1.99-i*.4,17.14,["门诊  ↑","急诊  →","康复花园  →","停车场  ←"][i],.17)
		l.visibility_range_end = 40

## 天黑了才亮的灯，归 昼夜.gd 管
func _night_lamp(at: Vector3,energy: float,reach: float,c: Color) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_energy = energy
	l.omni_range = reach
	l.light_color = c
	l.light_specular = .3
	l.light_cull_mask = 1
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70
	l.distance_fade_length = 12
	add_child(l)

func _sign(x: float,y: float,z: float,words: String,h: float,ink := WHITE) -> Label3D:
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = words
	l.font_size = 64
	l.outline_size = 2
	l.pixel_size = h/64
	l.position = Vector3(x,y,z)
	l.modulate = ink
	l.visibility_range_end = maxf(36,h*280)
	_sheet.add_child(l)
	return l

## 临街那面墙上的洞：大门、急诊门、十三扇落地窗。[从, 到, 底, 顶]
static func openings() -> Array:
	var r := [[-2.6,2.6,0,3.1]]
	for side in [-1,1]:
		for i in 7:
			var x: float = side*(4.4+i*2.85)
			r.append([x-1.3,x+1.3,.0 if side==1 and i==5 else .5,3.1 if side==1 and i==5 else 2.78])
	r.sort_custom(func(p,q): return p[0]<q[0])
	return r

func _building() -> void:
	s.solid_box(-25,-.12,-11,25,.08,-10,Shaper.FLOOR_TILE,Color("9d9b94"))
	s.solid_box(-25,-.12,10.1,25,.08,15,Shaper.SLAB,Color("aaa396"))   # 门前的石材平台
	s.wall_x(-24,24,-10,.24,0,3.8,[],Shaper.PAINT,FACE)
	s.wall_x(-24,24,10,.24,0,3.8,openings(),Shaper.QUARTZ,TRIM)
	s.wall_z(-10,10,24.06,.24,0,3.8,[],Shaper.PAINT,FACE)
	for q in [[-10.0,-1.2],[6.2,10.0]]: s.wall_z(q[0],q[1],-24.06,.24,0,3.8,[],Shaper.PAINT,FACE)   # 当中通楼梯电梯
	# 裙楼屋面：中间让出两层通高的中庭，顶上开天窗
	var v := Art.VOID+.05
	for q in [[-24.3,-10.3,-v,10.3],[v,-10.3,24.3,10.3],[-v,-10.3,v,6.58],[-v,6.58,-5.04,9.42],[5.04,6.58,v,9.42],[-v,9.42,v,10.3]]:
		s.solid_box(q[0],7.64,q[1],q[2],8,q[3],Shaper.CONCRETE,Color("a39d90"))
	s.solid_box(-20,31.7,-10,20,32,6,Shaper.CONCRETE,Color("aa9d8a"))
	_annex()
	s.glass(Vector3(-5,8.05,6.6),Vector3(5,8.05,6.6),Vector3(5,8.05,9.4),Vector3(-5,8.05,9.4),Vector3.UP)
	s.col(-5,8.0,6.6,5,8.08,9.4)
	for q in [[-5.15,6.45,5.15,6.6],[-5.15,9.4,5.15,9.55],[-5.15,6.45,-5,9.55],[5,6.45,5.15,9.55]]: s.box(q[0],8,q[1],q[2],8.22,q[3],Shaper.GLOSS,DARK)
	_curtain()
	_walls()
	for x: float in [-6.0,6.0]:  # 楼梯间的竖条
		for k in 4: s.box(x-.42+k*.24,8,6,x-.3+k*.24,30.9,6.62,Shaper.PAINT,CLAY if k%2 else CLAY.lightened(.1))
	s.box(-14,31,6,14,34,6.35,Shaper.METAL,BLUE)
	for y: float in [30.94,33.96]: s.box(-14.1,y,5.95,14.1,y+.08,6.45,Shaper.CHROME,ALU)
	var word := Parts.letters("云岫医科大学附属医院",1.75,WHITE)
	word.position = Vector3(0,32.5,6.45)
	add_child(word)
	# 落客雨棚：铝板檐、木纹底、筒灯
	s.box(-10,3.27,10.12,10,3.42,14,Shaper.GLOSS,TRIM)
	s.box(-9.95,3.24,10.13,9.95,3.27,13.9,Shaper.VENEER,Color("d2ad7f"))
	Parts.lit(s,-10.1,3.2,13.9,10.1,4.05,14.1,GREEN.darkened(.12),.55,Shaper.SCREEN)
	for x: float in [-10.1,9.96]: s.box(x,3.2,10.12,x+.14,4.05,14,Shaper.GLOSS,GREEN.darkened(.12))
	for y: float in [3.16,4.03]: s.box(-10.14,y,13.88,10.14,y+.05,14.16,Shaper.CHROME,ALU)
	for i in 6:
		for z: float in [11.2,12.9]:
			s.tube(Vector3(-7.5+i*3,3.245,z),Vector3(-7.5+i*3,3.22,z),.17,.17,18,Shaper.CHROME,ALU,true)
			Parts.lit(s,-7.6+i*3,3.214,z-.1,-7.4+i*3,3.219,z+.1,Color("fff3dc"),2.4)
	for i in ROOMS.size(): Art.window(s,i*6-21.35,i*6-19.6,1.5,2.45,-10.12,-1)   # 诊室后窗，跟里头对着
	word = Parts.letters("门 诊 大 厅",.62,WHITE,240)
	word.position = Vector3(0,3.64,14.14)
	add_child(word)
	_roof()
	for side in [-1,1]:
		s.tube(Vector3(side*9,.08,13.2),Vector3(side*9,3.24,13.2),.2,.2,24,Shaper.GLOSS,TRIM)
		s.tube(Vector3(side*9,.08,13.2),Vector3(side*9,.42,13.2),.26,.26,24,Shaper.QUARTZ,Color("5a5f62"),true)
		s.col(side*9-.2,0,13,side*9+.2,3.3,13.4)
	for q in openings():
		var a: float = q[0]
		var b: float = q[1]
		if b-a>3 or q[2]<.1:   # 两个门：门框，大门两边各有一片不动的玻璃
			for x: float in [a,b]: s.box(x-.05,.08,9.86,x+.05,3.1,10.16,Shaper.GLOSS,DARK)
			s.box(a,3.0,9.86,b,3.1,10.16,Shaper.GLOSS,DARK)
			if b-a>3:
				for k: float in [-1.0,1.0]:
					s.glass(Vector3(k*1.32,.12,10.06),Vector3(k*2.56,.12,10.06),Vector3(k*2.56,3,10.06),Vector3(k*1.32,3,10.06),Vector3.BACK)
					s.box(k*1.32-.03,.08,10.03,k*1.32+.03,3,10.09,Shaper.CHROME,ALU)
					s.col(minf(k*1.35,k*2.6),.08,10.0,maxf(k*1.35,k*2.6),3,10.1)
			else:
				for k: float in [a+.65-.03,b-.65-.03]: s.box(k,.08,10.03,k+.06,3,10.09,Shaper.CHROME,ALU)
				for k in [[a,a+.65],[b-.65,b]]:
					s.glass(Vector3(k[0],.12,10.06),Vector3(k[1],.12,10.06),Vector3(k[1],3,10.06),Vector3(k[0],3,10.06),Vector3.BACK)
					s.col(k[0],.08,10.0,k[1]-.03 if k[0]==a else k[1],3,10.1)
			s.box((a+b)/2-1.2,.08,8.4,(a+b)/2+1.2,.09,9.8,Shaper.CORRUGATED,Color("3f4749"))   # 刮泥垫
			s.box((a+b)/2-.25,2.86,9.8,(a+b)/2+.25,2.98,9.9,Shaper.GLOSS,DARK)
			continue
		s.glass(Vector3(a,.5,10),Vector3(b,.5,10),Vector3(b,2.78,10),Vector3(a,2.78,10),Vector3.BACK)
		s.col(a,.5,9.95,b,2.78,10.05)
		for x: float in [a,(a+b)/2,b]: s.box(x-.03,.5,9.94,x+.03,2.78,10.08,Shaper.GLOSS,DARK)
		for y: float in [.5,2.2,2.72]: s.box(a,y,9.94,b,y+.06,10.08,Shaper.GLOSS,DARK)
		s.box(a,1.02,10.0,b,1.12,10.008,Shaper.PLAIN,MINT)  # 防撞条
		s.box(a-.08,.42,9.8,b+.08,.5,10.24,Shaper.QUARTZ,WHITE)
		s.box(a-.12,.08,10.12,b+.12,.42,10.2,Shaper.QUARTZ,Color("7d8487"))

const DARK := Color("3a4145")
## 中庭临街的大玻璃：竖梃细、横档少，夜里整个大厅透出来
func _curtain() -> void:
	var v := Art.VOID
	s.glass(Vector3(-v,3.72,10.18),Vector3(v,3.72,10.18),Vector3(v,7.64,10.18),Vector3(-v,7.64,10.18),Vector3.BACK)
	s.col(-v,3.7,10.12,v,7.7,10.24)
	for i in 11:
		var x := lerpf(-v,v,i/10.0)
		s.box(x-.035,3.7,10.05,x+.035,7.66,10.36,Shaper.GLOSS,DARK)
	for y: float in [3.72,5.05,6.35,7.58]: s.box(-v,y,10.08,v,y+.07,10.28,Shaper.GLOSS,DARK)
	s.box(-v-.2,7.66,10.2,v+.2,8.1,10.44,Shaper.CONCRETE,TRIM)
	for k: float in [-1.0,1.0]: s.box(k*(v+.12)-.14,3.7,10.2,k*(v+.12)+.14,8.1,10.46,Shaper.PAINT,CLAY)

# 四面外墙：[朝哪, 墙离中心, 墙中点, 半宽, 从第几排窗, 到第几排, 让开的一段（墙自己的坐标，接交通楼）]
const SIDES := [[0.0,10.3,-16.25,8.05,0,1,[]],[0.0,10.3,16.25,8.05,0,1,[]],[PI,10.3,0.0,24.3,0,1,[]],[PI/2,24.3,0.0,10.3,0,1,[]],[-PI/2,24.3,0.0,10.3,0,1,[-1.4,6.4]],
	[0.0,6.0,0.0,20.0,1,8,[]],[PI,10.0,0.0,20.0,1,8,[]],[PI/2,20.0,2.0,8.0,1,8,[]],[-PI/2,20.0,-2.0,8.0,1,8,[-1.7,8.4]]]
## 第 f 排窗的窗台多高：0 是二楼，1 到 7 是塔楼
static func sill(f: int) -> float: return 4.5 if f==0 else 8.55+PITCH*(f-1)

# 裙楼和住院塔楼的外墙：实墙、檐口、转角石；一排排的窗在 _band
func _walls() -> void:
	for q in SIDES:
		s.push(Transform3D(Basis(Vector3.UP,q[0]),Vector3.ZERO))
		s.at(q[2],0,q[1])
		var w: float = q[3]
		var low: float = 3.7 if q[4]==0 else 8.0
		var top: float = 8.0 if q[4]==0 else 32.0
		var runs := [[-w,w]]
		if q[6]: runs = [[-w,q[6][0]],[minf(w,q[6][1]),w]]
		for u in runs:
			if u[1]-u[0]<.1: continue
			var y := low
			for f in range(q[4],q[5]):   # 窗洞上下的实墙
				s.box(u[0],y,-.24,u[1],sill(f)-.05,0,Shaper.CONCRETE,Color("aa9d8a"))
				y = sill(f)+2.15
			s.box(u[0],y,-.24,u[1],top,0,Shaper.CONCRETE,Color("aa9d8a"))
			for x in [[-w,-w+.8],[w-.8,w]]: if x[0]>=u[0] and x[1]<=u[1]: s.box(x[0],low,-.24,x[1],top,-.002,Shaper.CONCRETE,Color("aa9d8a"))
			s.col(u[0],low,-.24,u[1],top,0)
		for x: float in [-w,w-.5]: if runs.any(func(u): return x>=u[0] and x+.5<=u[1]): s.box(x,low,0,x+.5,top,.16,Shaper.QUARTZ,TRIM,{nz=null})
		for u in runs:   # 檐口和女儿墙，交通楼那段断开，别横在三层的电梯门前
			if u[1]-u[0]<.1: continue
			var l: float = u[0]-(.1 if u[0]==-w else 0.0)
			var r: float = u[1]+(.1 if u[1]==w else 0.0)
			for k in [[-.5,-.2,.14],[-.2,.1,.34],[.7,.82,.12]]: s.box(l,top+k[0],-.3,r,top+k[1],k[2],Shaper.CONCRETE,TRIM)
			s.box(u[0],top+.1,-.3,u[1],top+.7,.02,Shaper.CONCRETE,Color("b5a895"))
		s.pop()
		s.pop()

## 第 f 排窗：窗格、铝框、遮阳板、陶板、空调机位。real 是有人的那层，玻璃透亮，不画窗里的深色和百叶
func _band(f: int,real: bool) -> void:
	for q in SIDES:
		if f<q[4] or f>=q[5]: continue
		s.push(Transform3D(Basis(Vector3.UP,q[0]),Vector3.ZERO))
		s.at(q[2],0,q[1])
		var w: float = q[3]
		var n := maxi(2,floori((w*2-1.6)/2.0))
		var u0 := int(q[2])
		var step := (w*2-1.6)/n
		var y := sill(f)
		var low: bool = q[0]==0.0 and f==1   # 这一层底下就是中庭，别伸下去
		for i in n:
			var x := -w+.8+(i+.5)*step
			var a := x-step/2-(.3 if i==0 else 0.0)
			var b := x+step/2+(.3 if i==n-1 else 0.0)
			if q[6] and b>q[6][0] and a<q[6][1]: continue
			if not real: s.box(a,y-.1,0,b,y+2.2,.04,Shaper.GLOSS,Color("4b5a60"),{nz=null})
			s.box(a,y+2.2,0,b,y+2.3,.5,Shaper.GLOSS,TRIM,{nz=null})   # 遮阳板
			if not low:
				s.box(a,y-.2,0,b,y-.1,.2,Shaper.GLOSS,TRIM,{nz=null})     # 窗台
				s.box(a,y-.62,0,b,y-.58,.03,Shaper.METAL,Color("7d8487"),{nz=null})
			var lit := (i*7+f*3+int(q[0]*2))%5
			if real:
				s.glass(Vector3(x-step*.42,y,.05),Vector3(x+step*.42,y,.05),Vector3(x+step*.42,y+2.1,.05),Vector3(x-step*.42,y+2.1,.05),Vector3.BACK)
				for e in [[a,x-step*.42],[x+step*.42,b]]: s.box(e[0],y-.1,-.24,e[1],y+2.2,.04,Shaper.GLOSS,Color("4b5a60"))
				for e: float in [y-.1,y+2.1]: s.box(a,e,-.24,b,e+.1,.04,Shaper.GLOSS,Color("4b5a60"))
			else:
				s.box(x-step*.42,y,.04,x+step*.42,y+2.1,.07,Shaper.GLOSS,[Color("34505d"),Color("2c4350"),Color("3a5866"),Color("2c4350"),Color("6d828a")][lit],{nz=null})
				if (i*5+f*7+int(q[0]))%3: _glow(x-step*.4,y+.04,x+step*.4,y+2.06,Color("ffe6bd") if (i+f)%4 else Color("e4eef8"),.25+.12*((i*3+f)%4))
				if lit==4: s.box(x-step*.42,y+.7+(i%3)*.3,.07,x+step*.42,y+2.1,.075,Shaper.CORRUGATED,Color("cfd3cc"),{nz=null})  # 放下来的百叶
				if lit==1: s.box(x-step*.42,y,.07,x-step*.22,y+2.1,.078,Shaper.CLOTH,MINT,{nz=null})
			if (i+f*2+u0)%3==0: s.box(x+step*.5-.09,y-.1,.04,x+step*.5+.09,y+2.2,.3,Shaper.PAINT,CLAY.lightened(.07*((i+f)%3)),{nz=null})  # 陶板
			for k: float in [-.44,0.0,.44]: s.box(x+step*k-.025,y-.1,.04,x+step*k+.025,y+2.2,.13,Shaper.GLOSS,ALU,{nz=null})
			s.box(x-step*.42,y+1.5,.04,x+step*.42,y+1.55,.11,Shaper.GLOSS,ALU,{nz=null})
			if (i+f)%6==2 and not low: s.box(x-.38,y-.95,.02,x+.38,y-.3,.34,Shaper.GLOSS,Color("d9d9d2"))
		s.pop()
		s.pop()

## 每排窗单独一块，人上到哪层就换成透亮的那种
func _windows() -> void:
	var night := Node3D.new()
	night.name = "夜窗"
	motion.night = night
	add_child(night)
	for f in 8:
		s = Shaper.quick()
		_dark = Shaper.quick()
		_band(f,false)
		var shut := s.build("第%d层的窗" % (f+2))
		add_child(shut)
		var glow := _dark.build("第%d层的灯" % (f+2))
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		night.add_child(glow)
		_bands[f] = {shut=shut,glow=glow,open=null}
	_dark = null

func _see_through(f: int,on: bool) -> void:
	var b: Dictionary = _bands[f]
	if on and b.open==null:
		var was := s
		s = Shaper.quick()
		_band(f,true)
		b.open = s.build("第%d层的真窗" % (f+2))
		add_child(b.open)
		s = was
	if b.open: b.open.visible = on
	b.shut.visible = not on
	b.glow.visible = not on

# ───────── 西头接出来的交通楼：楼梯、电梯，三层往上是一截玻璃连廊 ─────────
func _annex() -> void:
	var a := GATE-Core.D-.2     # 最西边
	var z0 := -1.4
	var z1 := 6.4
	var top := 32.6
	for z: float in [z0,z1-.18]: s.solid_box(a,-.12,z,GATE-.3,top,z+.18,Shaper.PAINT,FACE)
	var y := -.12
	for i in HIGH-1:   # 西墙，每个半层平台一扇窗，跟楼梯间里的对着
		var h := (_level(i+1)+_level(i+2))/2
		s.solid_box(a,y,z0,a+.18,h+.55,z1,Shaper.PAINT,FACE)
		for q in [[z0,3.7],[5.7,z1]]: s.solid_box(a,h+.55,q[0],a+.18,h+2.2,q[1],Shaper.PAINT,FACE)
		s.box(a-.12,h+.45,3.55,a+.2,h+.55,5.85,Shaper.QUARTZ,TRIM)
		s.box(a-.3,h+2.2,3.55,a+.1,h+2.28,5.85,Shaper.GLOSS,TRIM)
		y = h+2.2
	s.solid_box(a,y,z0,a+.18,top,z1,Shaper.PAINT,FACE)
	s.solid_box(a-.15,top,z0-.15,GATE+.1,top+.25,z1+.15,Shaper.CONCRETE,TRIM)
	s.box(a-.06,8.0,z0-.06,GATE-.2,8.12,z1+.06,Shaper.QUARTZ,TRIM)
	for k in 5: s.box(a-.1,.5,-.9+k*.75,a,top-.6,-.62+k*.75,Shaper.PAINT,CLAY if k%2 else CLAY.lightened(.1))   # 陶土竖条
	s.box(a+.6,top-3.2,z1,GATE-.9,top-1.0,z1+.12,Shaper.GLOSS,GREEN)
	for q in [[.13,.75],[.75,.13]]: Parts.lit(s,(a+GATE)/2-q[0],top-2.1-q[1],z1+.1,(a+GATE)/2+q[0],top-2.1+q[1],z1+.16,WHITE,.9,Shaper.SCREEN)
	# 连廊：朝街、朝后都是落地玻璃
	for f in range(3,HIGH+1):
		var o := _level(f)-.08
		s.solid_box(GATE,o-.2,-3.6,-19.6,o+.08,6.2,Shaper.TERRAZZO,Color("cfc8b9"))
		for z: float in [-3.6,6.2]:
			var n := -1.0 if z<0 else 1.0
			s.glass(Vector3(GATE,o+.1,z),Vector3(-20,o+.1,z),Vector3(-20,o+3.05,z),Vector3(GATE,o+3.05,z),Vector3(0,0,n))
			s.col(GATE,o,z-.05,-20,o+3.4,z+.05)
			for i in 4: s.box(GATE+i*1.3-.03,o,z-.05,GATE+i*1.3+.03,o+3.1,z+.09,Shaper.GLOSS,DARK)
			for k: float in [.08,1.02,3.02]: s.box(GATE,o+k,z-.04,-20,o+k+.06,z+.08,Shaper.GLOSS,DARK)
			s.box(GATE-.1,o-.3,z-.04,-19.98,o+.06,z+n*.12,Shaper.GLOSS,TRIM)
		Parts.lit(s,GATE,o+3.02,-3.55,-20.0,o+3.05,6.15,Color("f1f0ea"),.46)
		for z: float in [-2.4,1.2,4.6]: Parts.lit(s,-22.6,o+3.0,z-.15,-21.3,o+3.02,z+.15,Art.LAMP,1.7)
		s.wall_z(-3.6,6.0,-19.88,.24,o,o+3.43,[[-3.45,-.55,o,o+2.75]],Shaper.PAINT,Color("eeeadf"))
		s.wall_z(-3.6,-1.2,GATE-.1,.2,o,o+3.43,[],Shaper.PAINT,Color("eeeadf"))
		s.box(-20.02,o+2.72,-3.5,-19.7,o+2.8,-.5,Shaper.VENEER,Art.OAK)
	s.solid_box(GATE-.1,31.68,-3.7,-19.9,32.0,6.3,Shaper.CONCRETE,Color("aa9d8a"))

## 夜里才亮的一扇窗，画到 _dark 里，跟着 s 当前的位置
func _glow(x0: float,y0: float,x1: float,y1: float,c: Color,k: float) -> void:
	_dark.push(s.xf)
	var u := Vector2(k,0)
	_dark.quad(Vector3(x0,y0,.079),Vector3(x1,y0,.079),Vector3(x1,y1,.079),Vector3(x0,y1,.079),Vector3.BACK,Shaper.GLOW,c,PackedVector2Array([u,u,u,u]))
	_dark.pop()

# 楼顶：电梯机房、水箱、风机，正中一块停直升机的坪
func _roof() -> void:
	s.box(-17,32,-8,-10,35.4,-2,Shaper.CONCRETE,Color("b5a895"))
	s.box(-17.2,35.4,-8.2,-9.8,35.7,-1.8,Shaper.CONCRETE,TRIM)
	for i in 10: s.box(-15.6,33+i*.2,-2,-11.4,33.1+i*.2,-1.94,Shaper.METAL,BLUE)
	s.tube(Vector3(-13.5,35.7,-5),Vector3(-13.5,42,-5),.1,.04,8,Shaper.METAL,ALU)
	for k: float in [-1,1]:
		s.tube(Vector3(15,32.3,-4+k*2.2),Vector3(15,34.2,-4+k*2.2),.95,.95,20,Shaper.CHROME,ALU,true)
		s.tube(Vector3(15,34.2,-4+k*2.2),Vector3(15,34.5,-4+k*2.2),.95,.12,20,Shaper.CHROME,ALU)
	s.tube(Vector3(2,32.0,-2),Vector3(2,32.9,-2),6.2,6.2,40,Shaper.CONCRETE,Color("6d7274"),true)
	s.tube(Vector3(2,32.9,-2),Vector3(2,32.93,-2),5.4,5.4,40,Shaper.PLAIN,Color("e4e6e0"),true)
	s.tube(Vector3(2,32.93,-2),Vector3(2,32.95,-2),5.0,5.0,40,Shaper.CONCRETE,Color("4e5a5e"),true)
	for x: float in [.6,3.0]: s.box(x,32.95,-4.2,x+.45,32.97,.2,Shaper.PLAIN,WHITE)
	s.box(1.0,32.95,-2.22,3.1,32.97,-1.78,Shaper.PLAIN,WHITE)
	for i in [0,1,3,4]:  # 裙楼顶上的风冷机组
		s.at(-19+i*9.5,8,8.2)
		s.box(-1.5,.2,-.8,1.5,1.7,.8,Shaper.GLOSS,Color("d9d9d2"))
		for x: float in [-.75,.75]: s.tube(Vector3(x,1.7,0),Vector3(x,1.82,0),.55,.6,20,Shaper.METAL,BLUE,true)
		for k in 8: s.box(-1.4,.35+k*.16,.8,1.4,.42+k*.16,.83,Shaper.METAL,Color("8d9396"))
		s.pop()

func _inner(node: Node) -> void:
	for g: GeometryInstance3D in node.find_children("*","GeometryInstance3D",true,false): g.layers = LAYER

## 屋里照不到太阳，人不用再往阴影图里画一遍
func _shade(person: Node3D) -> void:
	_inner(person)
	for mi: GeometryInstance3D in person.find_children("*","GeometryInstance3D",true,false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## 医护：近处才动，看不见就藏起来。站在台子后头，有人走近了转过来看着
func _staff(x: float,z: float,coat: Color) -> void:
	var person := Actor.new()
	person.gear = false
	person.long_hair = int(absf(x))%2==0
	person.hair = BLUE if coat == MINT else Color("432f2b")
	person.coat = coat
	person.grown("护士" if coat == MINT and person.long_hair else "医生", person.long_hair, hash([x,z]), 35)
	person.position = Vector3(x,.08,z)
	add_child(person)
	person.rotation.y = PI
	person.ready.connect(func():
		person.pose(PI,0,0,false,false)
		_shade(person),CONNECT_ONE_SHOT)
	people.append({node=person,yaw=PI,seat=[]})

func _station(x: float,z: float,title: String,action: String,color: Color) -> void:
	var clinic := ROOMS.find(action)
	if clinic>=0: Art.desk(s,x,z,color)
	elif action=="服药": Art.water(s,x,z)
	else: Art.counter(s,x,z,color)
	_sign(x,.5 if clinic>=0 else .65,z+(.35 if clinic>=0 else .43),title,.17 if clinic>=0 else .18,color.darkened(.35) if clinic>=0 else WHITE)
	Spot.make(self,Vector3(x,.08,z),Vector3(2.35,1.95,1.1),title,_use.bind(action))
	places[action] = Vector3(x,2.02,z+.3) if clinic<0 else Vector3(clinic*6-21,2.3,-.78)
	if action!="服药": _staff(x+.32,z-.88,WHITE if clinic>=0 else MINT)

## 往下照的筒灯：不照吊顶，吊顶上就没有一团团的反光
func _light(x: float,z: float,energy: float,reach: float,high := 3.5,c := Color("fff2dc"),angle := 72.0) -> void:
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(x,high,z)
	lamp.rotation.x = -PI/2
	lamp.spot_range = reach
	lamp.spot_angle = angle
	lamp.spot_angle_attenuation = .55 if angle<80 else .35
	lamp.spot_attenuation = .7
	lamp.light_energy = energy
	lamp.light_specular = .35
	lamp.light_color = c
	lamp.light_cull_mask = LAYER
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 40
	lamp.distance_fade_length = 6
	lamp.add_to_group("自管灯")   # 院里的灯白天也开着，不归路灯那一套管
	hall.add_child(lamp)
	light.lamp(lamp,.7)

## 隔墙、吊顶、墙裙和门：不管站在哪间都可能看见，整个一块
func _inside() -> void:
	s.solid_box(GATE,-.12,-1,25,.08,10.1,Shaper.TERRAZZO,Color("bfb6a5"))
	s.solid_box(-25,-.12,6.2,GATE,.08,10.1,Shaper.TERRAZZO,Color("bfb6a5"))
	s.solid_box(-25,-.12,-10,25,.08,-1,Shaper.QUARTZ,Color("c4beb0"))
	for k: float in [-1.0,1.0]:   # 候诊区地面换个颜色，圈出一块
		s.box(k*15.8-4.6,.08,2.6,k*15.8+4.6,.0825,8.6,Shaper.TERRAZZO,Color("8aa7a0"))
		s.box(minf(k*23.88,k*23.95),.08,-.92 if k>0 else 6.2,maxf(k*23.88,k*23.95),3.7,9.9,Shaper.PAINT,Color("efe9dc"))
		var lamps := []
		for x: float in [11.4,15.8,20.2]: lamps.append(Vector2(k*x,1.0))
		for z: float in [3.4,7.6]: lamps.append(Vector2(k*10.0,z))
		for z: float in [3.4,7.6]: lamps.append(Vector2(k*21.9,z))
		Art.ceiling(s,-23.88 if k<0 else Art.VOID,-.92,-Art.VOID if k<0 else 23.88,9.88,lamps)
		Art.raft(s,k*15.8,5.6)
		_light(k*13.6,5.6,2.6,7,3.25)
		_light(k*18.4,5.6,2.6,7,3.25)
		_light(k*10.0,5.4,2.2,7)
		_light(k*22.2,5.4,2.0,7)
		_light(k*17.5,.4,2.0,7)
		_light(k*11.5,.4,2.0,7)
		_light(k*4.2,.5,2.2,7,3.5)
		if k>0: for i in 3: Art.poster(s,k*23.86,1.6+i*3.2,-k,i+2,1.5,1.3,1.75)
	Art.ceiling(s,-Art.VOID,-.92,Art.VOID,Art.EDGE,[Vector2(-5.4,.5),Vector2(-1.8,.5),Vector2(1.8,.5),Vector2(5.4,.5)])
	Art.atrium(s)
	s.wall_x(-23.9,23.9,9.872,.02,.08,3.68,openings(),Shaper.PAINT,Color("efe9dc"))
	for x: float in [-7.4,7.4]: Art.escalator(s,x)
	_light(0,7.8,3.6,12,7.5,Color("f4f3ee"),52)      # 天窗底下
	_light(-3.6,4.4,2.7,11,6.1,Color("ffedcf"),58)
	_light(3.6,4.4,2.7,11,6.1,Color("ffedcf"),58)
	_light(-4,.6,2.6,5,7.3)
	_light(4,.6,2.6,5,7.3)
	light.window(Vector3(0,7.4,8.4),Vector3(0,-1,-.45),13,2.0)
	for x: float in [-19.5,-12.5,0,12.5,19.5]: light.window(Vector3(x,2.3,9.6),Vector3(0,-.55,-1),8,1.5)
	Art.guides(s,TINTS)
	for q in [[-23.88,-22.85],[22.85,23.88]]: Art.skirt(s,true,9.88,q[0],q[1],-1,GREEN,false)
	for k: float in [-1.0,1.0]: Art.skirt(s,false,k*23.88,-.92 if k>0 else 6.25,9.88,-k,GREEN)
	for i in ROOMS.size():
		var x := i*6-21.0
		var tint: Color = TINTS[i]
		var wall := Color("f1efe7")
		if i in [0,7]: s.box(minf(signf(x)*23.922,signf(x)*23.95),.08,-9.9,maxf(signf(x)*23.922,signf(x)*23.95),3.7,-1.08,Shaper.PAINT,wall)
		if i: s.wall_z(-10,-1,x-3,.16,0,3.7,[],Shaper.PAINT,wall)
		s.wall_x(x-3,x+3,-1,.16,0,3.7,[[x-1,x+1,0,2.55]],Shaper.PAINT,Color("f1efe7"))
		s.box(x-2.92,.08,-9.9,x+2.92,3.7,-9.87,Shaper.PAINT,wall)
		Art.door(s,x,tint)
		Art.ceiling(s,x-2.92,-9.88,x+2.92,-1.08,[Vector2(x+.9,-7.3),Vector2(x-.9,-7.3),Vector2(x,-3.2)] if i!=6 else [Vector2(x-1.4,-7.3),Vector2(x+1.4,-7.3)])
		_light(x-.9,-6.8,2.0,8,3.55,Color("fff2dc"),86)
		_light(x+.9,-3.2,2.0,8,3.55,Color("fff2dc"),86)
		Art.skirt(s,true,-9.87,x-2.92,x+2.92,1,tint,false)
		for k: float in [-1.0,1.0]:
			Art.skirt(s,false,x+k*2.92,-9.87,-1.08,-k,tint)
			Art.skirt(s,true,-1.08,x+(1.06 if k>0 else -2.92),x+(2.92 if k>0 else -1.06),-1,tint,false)
			Art.skirt(s,true,-.92,x+(1.06 if k>0 else -3.0),x+(3.0 if k>0 else -1.06),1,GREEN)
		Art.window(s,x-.35,x+1.4,1.5,2.45,-9.87,1)
		_sign(x,3.0,-.8,"0%d   %s" % [i+1,ROOMS[i]],.3)
		_sign(x+.5,2.84,-9.84,ROOMS[i],.26,tint)

const TOP_SIGN := 3.62
func _lobby() -> void:
	_station(-4,5,"挂号分诊  ¥5","挂号",GREEN)
	_station(4,5,"处方取药  ¥8","药房",GREEN)
	_station(10.3,5,"饮水服药","服药",BLUE)
	Art.backdrop(s)
	_sign(-4.55,1.98,2.83,"挂号分诊",.3,GREEN)
	Art.pharmacy(s)
	# 总导向牌，嵌在二楼回廊的檐口上
	Parts.lit(s,-6.1,TOP_SIGN,Art.EDGE+.04,6.1,TOP_SIGN+.46,Art.EDGE+.1,GREEN,.62,Shaper.SCREEN)
	_sign(0,TOP_SIGN+.23,Art.EDGE+.12,"← 01 产房  02 儿科  03 内科  04 体检    |    05 骨科  06 急诊  07 手术  08 复苏 →",.21)
	Parts.lit(s,-23.8,2.86,1.6,-23.76,3.3,4.6,GREEN,.62,Shaper.SCREEN)
	_sign(-23.74,3.08,3.1,"电梯 · 楼梯　2 — 9 层",.2).rotation.y = PI/2
	_sign(0,7.08,-.74,"仁 心 仁 术   ·   守 护 健 康",.4,Color("fff4dc"))
	for x: float in [-5.7,5.7]: Art.planter(s,x,7.9)
	for i in 2: Art.vending(s,-23.4,7.0+i*1.15,1,[Color("2f6f8f"),Color("b5533c")][i])
	Spot.make(self,Vector3(-23.3,.08,7.6),Vector3(1.0,1.95,2.2),"买瓶水  ¥3",_drink)
	for side: float in [-1.0,1.0]:
		# 叫号屏，坐着正好看得见
		var x := side*15.8
		s.box(x-1.7,2.84,9.74,x+1.7,3.5,9.88,Shaper.GLOSS,Color("2a3136"))
		Parts.lit(s,x-1.64,2.92,9.735,x+1.64,3.44,9.74,Color("071410"),.5,Shaper.SCREEN)
		var l := _sign(x,3.18,9.72,"",.17,Color("ff9a5c"))
		l.rotation.y = PI
		calls.append(l)
		Art.plant(s,side*23.3,9.35)
		Art.plant(s,side*23.3,-.3,1.1)
	for i in 2: Art.kiosk(s,-3.7-i*.95,GREEN)
	_sign(-4.17,2.26,9.36,"自助挂号 · 打印报告",.13,GREEN).rotation.y = PI
	for i in 2: Art.wheelchair(s,3.6+i*.85,9.2,PI)

func _seats() -> void:
	var made := Shaper.quick()
	Art.benches(made)
	var mi := made.build("候诊椅")
	hall.add_child(mi)
	_ground(made.solids,hall)
	_bench_body = mi.get_node("碰撞")
	for b in Art.BENCHES.size():
		var at := Vector3(Art.BENCHES[b][0],Art.floor_of(b),Art.BENCHES[b][1])
		Spot.make(self,at,Vector3(3.3,.92,.62),"坐下候诊" if b<8 else "坐下歇歇",_sit.bind(b))

func _clinic(i: int) -> void:
	var x := i*6-21
	var title: String = ROOMS[i]
	var tint: Color = TINTS[i]
	if i!=6:
		Art.bed(s,x-1.88,-6.9,tint)
		Art.bedhead(s,x-1.88)
		Art.curtain(s,x-1.03,-9.3,-4.7,tint.lerp(Color("eef4f1"),.62))
	Art.vitals(s,x-2.55,-8.5)
	if i!=3: Art.drip(s,x-1.0 if i!=6 else x-.95,-8.2 if i!=6 else -5.4)
	if not i in [0,6]: Art.stool(s,x-.2,-6.2,tint)
	var label: String = ["办理出院","儿科就诊 ¥12","内科就诊 ¥12","综合体检 ¥80","骨科就诊 ¥12","急诊就诊 ¥12","确认手术 ¥30","术后观察"][i]
	_station(x+.62,-7.12,label,title,tint)
	if i==0: Art.bed(s,x,-5,Color("f1bdb6"),false,true)
	if i==6: Art.bed(s,x,-4.2,GREEN)
	Art.room(s,i,x,tint)
	Art.dress(s,i,x,tint)

# ───────── 远近、走动、候诊 ─────────
func _process(dt: float) -> void:
	if life==null: return
	_look -= dt
	if _look<=0:
		_look = .25
		_choose()
	_climb()
	if seat: _sitting(dt)
	if not near or storey>2: return
	var cam := get_viewport().get_camera_3d()
	if cam==null: return
	var eye := to_local(cam.global_position)
	var mine := _room_of(eye)
	for i in rooms.size(): rooms[i].visible = mine==i or mine<0 and motion.open[i]>.01 and _sees(eye,Vector3(i*6-21,1,-1.0),2.6)
	var you := to_local(life.player.global_position)
	for q in people:
		var a: Node3D = q.node
		var its := _room_of(a.position)
		var seen: bool = _sees(eye,a.position,.6) and (its<0 or its==mine or motion.open[its]>.01)
		if a.visible!=seen:
			a.visible = seen
			a.process_mode = PROCESS_MODE_INHERIT if seen else PROCESS_MODE_DISABLED
		if not seen: continue
		var gap := you-a.position
		if gap.length()>12 or q.seat or q in motion.walkers: continue
		var want := PI
		if Vector2(gap.x,gap.z).length()<4.5: want = PI+clampf(angle_difference(PI,atan2(-gap.x,-gap.z)),-.75,.75)
		q.yaw = lerp_angle(q.yaw,want,1-exp(-dt*4))
		a.pose(q.yaw,0,0,false,false)

## 人在院里：影子只画近处的，街上的反射也停下
func indoors(p: Vector3) -> bool:
	var o := to_local(p)
	return DECKS.any(func(b: AABB) -> bool: return b.has_point(o))

# ───────── 楼上 ─────────
## 第 n 层的地面多高
static func _level(n: int) -> float: return .08 if n==1 else Art.DECK if n==2 else 8.08+PITCH*(n-3)

func _core() -> void:
	var levels: Array[float] = []
	var names: Array[String] = []
	for n in range(1,HIGH+1):
		levels.append(_level(n))
		names.append("挂号 · 急诊 · 药房" if n==1 else Plan.title("附属",n,HIGH,0))
	core.position = Vector3(GATE,0,6.2)
	core.rotation.y = PI/2
	core.setup(levels,names,GREEN,life.world,true)
	add_child(core)
	for n in range(3,HIGH+1): for z: float in [-2.2,3.2]:
		var l := OmniLight3D.new()
		l.position = Vector3(-21.8,_level(n)+2.6,z)
		l.light_color = Color("fff2dc")
		l.light_energy = .9
		l.omni_range = 5.5
		l.light_specular = .15
		l.light_cull_mask = LAYER|1
		l.distance_fade_enabled = true
		l.distance_fade_begin = 26
		l.distance_fade_length = 8
		l.add_to_group("自管灯")
		add_child(l)

## 二层绕着中庭：北边一溜屋子，东西两翼各有朝街的一排；西头是电梯厅
func _second() -> Dictionary:
	var north := []
	var wn := []
	for i in 24:
		north.append(-23.5+i*47.0/23)
		if i<23: wn.append([-23.5+(i+.08)*47.0/23,-23.5+(i+.92)*47.0/23,.58,2.68])
	north[0] = GATE
	north[23] = 23.94
	var south := [-19.36,-17.29,-15.21,-13.14,-11.07,-8.3,8.3,11.07,13.14,15.21,17.29,19.36,21.43,23.94]
	var ws := []
	for k: float in [-1.0,1.0]: for i in 7: ws.append([k*16.25-7.25+(i+.08)*14.5/7,k*16.25-7.25+(i+.92)*14.5/7,.58,2.68])
	return {kind="附属",storey=2,total=HIGH,seed=31,x0=GATE,x1=23.94,z0=-9.94,z1=9.94,h=3.2,zc=.5,c=1.5,edges=[north,south],wins=[wn,ws],core=0.0,skip=[-8.25,8.25],ends=["通","墙"],
		segs=[{side=0,i0=0,i1=11,dir=-1},{side=0,i0=12,i1=23,dir=1},{side=1,i0=0,i1=5,dir=1},{side=1,i0=6,i1=13,dir=1}],
		gaps=[[0,north[11],north[12]],[1,GATE,-19.36],[1,-8.25,8.25]],more=_landing,where=_where,guide=_guide}

func _landing(q: Shaper) -> void:   # 二层的电梯厅，和挂钟背后那一截墙
	q.wall_x(-23.5+11*47.0/23,-23.5+12*47.0/23,-1.0,.12,.08,2.8,[],Shaper.PAINT,Color("eeeadf"))
	q.solid_box(GATE,-.2,2.0,-19.3,.08,9.94,Shaper.TERRAZZO,Color("cfc8b9"))
	Parts.lit(q,GATE,3.28,2.0,-19.36,3.31,9.94,Color("f1f0ea"),.46)
	for z: float in [3.6,6.0,8.4]: Parts.lit(q,-22.4,3.25,z-.15,-21.1,3.28,z+.15,Art.LAMP,1.7)
	q.wall_x(GATE,-19.36,10.0,.12,.08,3.28,[[-23.33,-21.6,.58,2.68],[-21.26,-19.53,.58,2.68]],Shaper.PAINT,Color("eeeadf"))
	q.wall_z(6.2,9.94,GATE-.06,.12,.08,3.28,[],Shaper.PAINT,Color("eeeadf"))
	Art.skirt(q,false,GATE,6.25,9.94,1,Plan.TINTS["体检"])
	Art.plant(q,-23.4,9.4,1.5)
	Art.plant(q,-19.8,9.4,1.2)
	Art.poster(q,GATE+.02,8.0,1,2,1.5,1.2,1.6)

func _upper(n: int) -> Dictionary:
	var edges := []
	var wins := []
	for i in 20:
		edges.append(-19.2+i*38.4/19)
		if i<19: wins.append([-19.2+(i+.08)*38.4/19,-19.2+(i+.92)*38.4/19,.55,2.65])
	edges[0] = -19.62
	edges[19] = 19.62
	return {kind="附属",storey=n,total=HIGH,seed=31,x0=-19.62,x1=19.62,z0=-9.62,z1=5.62,h=2.9,zc=-2.0,c=1.45,edges=[edges,edges],wins=[wins,wins],core=-19.6,board=2.2,led=0.0,ends=["通","窗"],
		segs=[{side=0,i0=0,i1=19,dir=1},{side=1,i0=0,i1=7,dir=-1},{side=1,i0=12,i1=19,dir=1}],mid={side=1,i0=7,i1=12,kind="护士站",name="护士站"},gaps=[],where=_where,guide=_guide}

func _where(action: String) -> String:
	var i := ROOMS.find(action)
	return "在一楼 %02d %s" % [i+1,action] if i>=0 else {"药房":"在一楼大厅右侧取药","服药":"接杯温水就能服药","挂号":"在一楼大厅左侧"}.get(action,"看墙上的牌子")

func _guide() -> String: return "导诊：2 层检查，3 层影像检验，4 层手术重症，5 层产科，6、7 层病房，8 层康复中医，9 层食堂"

func _need(n: int) -> void:
	if floors.has(n): return
	var f := Floor.new()
	f.setup(_second() if n==2 else _upper(n),life.world)
	f.position.y = _level(n)-.08
	add_child(f)
	floors[n] = f

## 人到哪层，哪层摆出来、窗换成透亮的；坐电梯时先备好要去的那层
func _climb() -> void:
	var p: Vector3 = life.player.global_position
	if not near and indoors(p): _choose()   # 读档一下子落在楼上，别等下一轮看远近
	var y := to_local(p).y
	var was := storey
	storey = core.storey_at(y)+1 if near and indoors(p) else 0
	var keep := {}
	if near: keep[2] = true
	if storey>1: keep[storey] = true
	if storey and core.lift.moving and core.lift.inside() and core.lift.want>0: keep[core.lift.want+1] = true
	for n in keep: _need(n)
	for n in floors.keys():
		var f: Node3D = floors[n]
		f.visible = n==storey or n==2 and storey<3
		if not keep.has(n):
			floors.erase(n)
			remove_child(f)
			f.queue_free()
	if storey>1 and absf(y-_level(storey))<1.0: floors[storey].finish()
	core.visible = near
	for f in 8:
		var on: bool = floors.has(f+2) and floors[f+2].visible and floors[f+2].ready_
		if on==_bands[f].shut.visible: _see_through(f,on)
	if was==storey or (was>2)==(storey>2): return
	hall.visible = near and storey<3
	for q in people:   # 上了三层，底下大厅就看不见了
		q.node.visible = storey<3
		q.node.process_mode = PROCESS_MODE_INHERIT if storey<3 else PROCESS_MODE_DISABLED

## 站在哪间诊室里，-1 是大厅或者外头
func _room_of(p: Vector3) -> int:
	return clampi(floori((p.x+24)/6),0,7) if p.z<-1.1 and p.z>-10 and absf(p.x)<24 and p.y<3.7 else -1

## 从 eye 看不看得见 at：只看隔墙挡不挡，两点连线过诊室的墙时得正好从门洞里穿过去。slack 是放宽多少米，人和门都有宽度
func _sees(eye: Vector3,at: Vector3,slack: float) -> bool:
	if eye.z<=10 and (absf(eye.x)>24.2 or eye.z< -10): return false
	var own := _room_of(eye)
	var its := _room_of(at)
	if own>=0 and its==own: return true
	if own>=0 and its>=0: return false
	if own>=0 or its>=0:
		var door := (own if own>=0 else its)*6-21
		var u := (-1-eye.z)/(at.z-eye.z)
		if absf(lerpf(eye.x,at.x,u)-door)>1+slack: return false
	if eye.z>10:
		var u := (10-eye.z)/(at.z-eye.z)
		if absf(lerpf(eye.x,at.x,u))>22.8+slack: return false   # 临街整面都是玻璃
	return true

## 一秒四次：离得远整个院内都收起来；近了摆上候诊的人；叫号屏和「请到这里」跟着就诊单走
func _choose() -> void:
	var gap: float = to_local(life.player.global_position).length() if life.world.in_city else INF
	var on: bool = gap<(NEAR+8 if near else NEAR)
	if on!=near or not _set:
		_set = true
		near = on
		hall.visible = on
		light.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
		for q in people:
			q.node.visible = on
			q.node.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
		if on: _todo = _waiting()
		else: _empty()
	if not on: return
	if _todo: _patient(_todo.pop_front())   # 一次只来一个，进门不卡
	var visit: Dictionary = life.player.life.data.get("visit",{})
	var to := Care.next(visit)
	pointer.visible = not visit.is_empty() and places.has(to)
	if pointer.visible: pointer.position = places[to]+Vector3.UP*.05*sin(Time.get_ticks_msec()*.004)
	_turn -= .25
	if _turn>0 and to==_told: return
	_told = to
	_turn = 7.0
	_number += 1
	_next_guest()
	var dept := 1+_number*3%5   # 儿科到急诊轮着叫
	motion.called(dept)
	var words := "请 A%03d 号到 %02d %s" % [20+_number%900,dept+1,ROOMS[dept]]
	if not visit.is_empty():
		var spot := ROOMS.find(to)
		words += "\n请 %s 到 %s" % [life.s.name if life.active() else "您",("%02d %s" % [spot+1,to]) if spot>=0 else {"药房":"大厅药房取药","服药":"饮水处服药"}.get(to,to)]
	for l in calls: l.text = words

## 这会儿谁在候诊：[衣裳, 椅排, 座]。白天人多，夜里就一两个
func _waiting() -> Array:
	var rng := RandomNumberGenerator.new()
	var hour: float = life.day.hour
	rng.seed = hash([life.day.date,floori(hour/2)])
	var out := []
	var used := {}
	for k in (5 if hour>8 and hour<17.5 else 1):
		var q := [GUESTS[k],rng.randi_range(0,Art.BENCHES.size()-1),rng.randi_range(0,4)]
		if used.has([q[1],q[2]]): continue
		used[[q[1],q[2]]] = true
		out.append(q)
	return out

func _patient(q: Array) -> void:
	var folk = life.world.city._details.interiors.folk   # 衣裳借沿街店里做好的，不另做
	if folk==null or folk.kept.is_empty() or seat==[q[1],q[2]]: return
	var who := {node=guest(q[0]),yaw=PI,seat=[],phase=0.0,path=[],then=Callable(),wait=0.0,dept=-1,guest=q[0]}
	people.append(who)
	sit_down(who,[q[1],q[2]])

func guest(i: int) -> Node3D:
	var a: Node3D = life.world.city._details.interiors.folk.person(i)
	hall.add_child(a)
	_shade(a)
	return a

func sit_down(q: Dictionary,at: Array) -> void:
	q.seat = at
	q.yaw = PI
	q.node.position = Art.chair(at[0],at[1])+Vector3(0,-.35,.02)
	q.node.sit(PI,-.3)
	q.node.head.rotation = Vector3(-.12 if at[1]%2 else .05,(at[1]-2)*.12,0)

## 白天有人看完病走了，就再来一位。衣裳轮着换，同时在院里的不撞衫
var _next_guest_off := false   ## 测试里先别来新人
func _next_guest() -> void:
	if _next_guest_off: return
	var folk = life.world.city._details.interiors.folk
	if folk==null or folk.kept.is_empty() or life.day.hour<8 or life.day.hour>17: return
	var on: Array = people.filter(func(q): return q.has("guest")).map(func(q): return q.guest)
	if on.size()>=6: return
	var spare: Array = GUESTS.filter(func(i): return not i in on)
	var b := randi_range(0,7)
	var i := randi_range(0,4)
	if spare.is_empty() or _taken(b,i) or seat==[b,i] or people.any(func(q): return q.get("booked",[])==[b,i]): return
	motion.arrive(spare.pick_random(),[b,i])

## 你这会儿该去哪间，那间就不叫别人进去
func pointer_dept() -> int: return ROOMS.find(_told)
const GUESTS := [8,10,11,6,7]

func _empty() -> void:
	_todo = []
	motion.clear()
	for q in people.duplicate():
		if q.seat:
			people.erase(q)
			q.node.queue_free()

func _taken(b: int,i: int) -> bool: return people.any(func(q): return q.seat==[b,i])

## 坐到准星指着的那一座上；有人就挑旁边最近的空座。迈一步就起身
func _sit(b: int) -> void:
	var p: Player = life.player
	if p.baby or p.held or p.riding or p.flying or p.locked: return
	var at := to_local(p.ray.get_collision_point() if p.ray.is_colliding() else p.global_position)
	var order := range(5).filter(func(i): return not _taken(b,i))
	if order.is_empty(): return life.hud.say("这一排坐满了")
	order.sort_custom(func(i,j): return absf(Art.chair(b,i).x-at.x)<absf(Art.chair(b,j).x-at.x))
	stand()
	seat = [b,order[0]]
	_sat = 0.0
	p.add_collision_exception_with(_bench_body)
	p.global_position = to_global(Art.chair(b,seat[1])+Vector3.UP*.02)
	p.velocity = Vector3.ZERO
	p.shop_seated = true
	var board := Vector3(signf(Art.chair(b,seat[1]).x)*15.8,0,9.7)-Art.chair(b,seat[1])   # 抬头就是叫号屏
	if b<8: p.look_to(global_rotation.y+atan2(-board.x,-board.z),.3)
	else: p.look_to(global_rotation.y+PI,-.22)   # 楼上的朝着大厅
	p.reset_physics_interpolation()
	life.hud.say("坐着等叫号 · 迈一步就起身" if b<8 else "歇一会儿 · 迈一步就起身")

func stand() -> void:
	if not seat: return
	var p: Player = life.player
	var at := Art.chair(seat[0],seat[1])
	seat = []
	p.shop_seated = false
	p.remove_collision_exception_with(_bench_body)
	if p.global_position.distance_to(to_global(at))<1.5 and not p.riding:
		p.global_position = to_global(at+Vector3(0,.02,.72))
		p.reset_physics_interpolation()

func _sitting(dt: float) -> void:
	_sat += dt
	if _sat<.15: return
	var p: Player = life.player
	if p.locked or p.flying or p.riding or p.held or Vector2(p.velocity.x,p.velocity.z).length()>.4 or p.global_position.distance_to(to_global(Art.chair(seat[0],seat[1])))>.5: return stand()
	if p.life.data.enabled: p.life.change(3,dt*.35)

## 自动售货机
func _drink() -> void:
	var d: Dictionary = life.player.life.data
	if not d.enabled and not life.active(): return life.hud.say("按 I 开启生存玩法后可以买水")
	if d.cash<3: return life.hud.say("现金不足，一瓶水 ¥3")
	d.cash -= 3
	Foley.play(life.player, Foley.SIP)
	life.player.life.change(2,18)
	life.hud.say("咕咚咕咚，凉丝丝的")

func _use(action: String) -> void:
	var d: Dictionary = life.player.life.data
	if action=="产房":
		if life.active() and life.household and life.household.nurse.trip.stage != "": return life.household.nurse.trip.discharge()
		if life.active(): life.go_home_with("家人陪你出院，回到了家")
		else: life.hud.say("产房 · 新生儿出院处")
		return
	if action=="体检室":
		if not life.active(): life.hud.say("人生模式可查看体检报告")
		elif d.cash<80: life.hud.say("体检需要 ¥80")
		else:
			life.open()
			life.check_up()
		return
	if not d.enabled and not life.active():
		life.hud.say("按 I 开启生存玩法后使用服务")
		return
	var before := Care.next(d.get("visit",{}))
	var words := Care.visit(d,life.years() if life.active() else 18.0,action,life.day.date)
	if before == action and before != Care.next(d.get("visit",{})):
		match action:
			"挂号": Foley.play(life.player, Foley.PRINTER)
			"药房": Foley.play(life.player, Foley.BAG)
			"服药": Foley.play(life.player, Foley.SIP)
			_: Foley.play(life.player, Foley.PAPER)
		life.day.advance_time({"手术室":2.0,"复苏室":1.0}.get(action,.15))
		if life.active(): life._apply_age()
	life.hud.say(words,6)
