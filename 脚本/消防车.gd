extends "res://脚本/四轮车.gd"
## 消防站的水罐车：能自己开出去。车头朝 +X，驾驶位在 -Z 侧，后头右边是水带卷盘。模型和节点都在这里现搭。
const K := preload("res://脚本/车饰.gd")
const S := preload("res://工具/造型.gd")
const FONT := preload("res://资源/字体.tres")
const Sound := preload("res://脚本/东院生气.gd")
const NAME := "消防车"
const RED := Color("c4231c")
const WHITE := Color("eceae2")
const YELLOW := Color("f2c230")
const DARK := Color("23262b")
const STEEL := Color("b6bcbf")
const TANK := 100.0
const RACK := Transform3D(Basis.IDENTITY,Vector3(-3.75,3.23,0.62))   # 车顶放拉梯的地方
const PORT := Vector3(-4.05,1.25,0.0)   # 水带从这儿接出来

var water := TANK
var siren := false: set = set_siren
var by_hand := false   # 开车的人自己按了警笛开关，站里、所里就不再替他管，下车为止
var _bar: Array[StandardMaterial3D] = []
var _flash: Array[OmniLight3D] = []
var _howl: AudioStreamPlayer3D
var _blink := 0.0
static var _meshes := {}
static var _wail: AudioStreamWAV

static func make() -> CharacterBody3D:
	var car: CharacterBody3D = load("res://脚本/消防车.gd").new()
	car.name = NAME
	car.model = NAME
	car.trim_kind = NAME
	car.collision_layer = 3
	car.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	car.max_speed = 25.0
	car.back_speed = 4.0
	car.grip = 6.5
	car.acceleration = 3.6
	car.braking = 10.0
	car.chase = 5.0
	car.lamp_position = Vector3(4.1,0.95,0)
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var box := BoxShape3D.new()
	box.size = Vector3(8.1,2.6,2.4)
	cs.shape = box
	cs.position = Vector3(0,1.75,0)
	car.add_child(cs)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "声音"
	sound.stream = load("res://资源/声音/engine.wav")
	sound.position = Vector3(3,1,0)
	car.add_child(sound)
	var frame := Node3D.new()
	frame.name = "车架"
	car.add_child(frame)
	if _meshes.is_empty():
		_meshes.body = _draw(func(s: Shaper) -> void: _hull(s,true))
		_meshes.wheel = _draw(_wheel)
		_meshes.ladder = _draw(func(s: Shaper) -> void: _ladder(s,Vector3.ZERO,Vector3(3.6,0,0),0.44))
		for d: float in [-1,1]: _meshes[d] = _draw(func(s: Shaper) -> void: _door(s,d))
	_mesh(frame,"车身",_meshes.body,Vector3.ZERO)
	_mesh(frame,"梯子",_meshes.ladder,RACK.origin)
	for side: float in [-1.0,1.0]:
		var word := "左" if side<0 else "右"
		var turn := Node3D.new()
		turn.name = word+"转向"
		turn.position = Vector3(2.75,0.5,side*1.0)
		frame.add_child(turn)
		_mesh(turn,word+"前轮",_meshes.wheel,Vector3.ZERO)
		_mesh(frame,word+"后轮",_meshes.wheel,Vector3(-2.3,0.5,side*1.0))
	var eye := Marker3D.new()
	eye.name = "眼睛"
	eye.position = Vector3(2.86,2.24,-0.62)
	frame.add_child(eye)
	return car

static func _mesh(parent: Node3D, title: String, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = mesh
	mi.position = at
	parent.add_child(mi)
	return mi

static func _draw(paint: Callable) -> Mesh:
	var s := Shaper.new(119)
	paint.call(s)
	return s.mesh()

## 车身连着关好的门，工具/车内.gd 烘遮蔽时拿来挡光
static func shell_mesh() -> Mesh:
	return _draw(func(s: Shaper) -> void:
		_hull(s,true)
		for d: float in [-1,1]: _door(s,d))

## 停在旁边车位里的云梯车，只摆着看
static func ladder_truck() -> MeshInstance3D:
	var s := Shaper.new(120)
	_hull(s,false)
	for x: float in [2.75,-2.3]: for z: float in [-1.0,1.0]:
		s.push(Transform3D(Basis.IDENTITY,Vector3(x,0.5,z)))
		_wheel(s)
		s.pop()
	s.col(-4.05,0.4,-1.2,4.05,3.2,1.2)
	return s.build("云梯车")

func _ready() -> void:
	super()
	for d: float in doors:
		var leaf: Node3D = doors[d].leaf
		_mesh(leaf,"门皮",_meshes[d],-leaf.position)
	for side: float in [-1.0,1.0]:
		_words("枕川消防",Vector3(-0.45,2.62,side*1.226),0.44,side,_frame)
		_words("119",Vector3(1.55,1.38,side*1.216),0.36,side,_frame)
	for i in 2:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("d92a20") if i==0 else Color("2456d8")
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.15
		_bar.append(m)
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.3,0.2,0.82)
		box.material = m
		mi.mesh = box
		mi.position = Vector3(2.9,3.03,(i*2-1)*0.5)
		_frame.add_child(mi)
		var l := OmniLight3D.new()
		l.light_color = m.albedo_color
		l.omni_range = 13
		l.position = mi.position+Vector3.UP*0.5
		_frame.add_child(l)
		l.hide()
		_flash.append(l)
	_howl = AudioStreamPlayer3D.new()
	_howl.stream = _siren_sound()
	_howl.unit_size = 14
	_howl.max_distance = 260
	_howl.volume_db = -12
	_howl.position = Vector3(3.4,3,0)
	add_child(_howl)

static func _words(text: String, at: Vector3, h: float, side: float, parent: Node3D) -> void:
	var l := Label3D.new()
	l.font = FONT
	l.text = text
	l.font_size = 96
	l.pixel_size = h/96
	l.outline_size = 0
	l.modulate = WHITE
	l.shaded = true
	l.double_sided = false
	l.position = at
	l.rotation.y = 0.0 if side>0 else PI
	l.visibility_range_end = 120
	parent.add_child(l)

static func label_ladder(car: Node3D) -> void:
	for side: float in [-1.0,1.0]:
		_words("枕川消防",Vector3(-0.2,1.95,side*1.226),0.4,side,car)
		_words("119",Vector3(1.55,1.38,side*1.216),0.36,side,car)

static func _siren_sound() -> AudioStreamWAV:
	if _wail: return _wail
	var rate := 16000
	var out := PackedFloat32Array()
	var ph := 0.0
	var n := 3*rate
	for i in n:   # 一升一降的长音
		ph += TAU*(820.0-330.0*cos(TAU*i/n))/rate
		out.append(sin(ph)+0.35*sin(ph*2)+0.18*sin(ph*3))
	_wail = Sound._pack(out,rate,true)
	return _wail

func set_siren(v: bool) -> void:
	if siren==v: return
	siren = v
	if not _howl: return
	if v: _howl.play()
	else:
		_howl.stop()
		for i in 2:
			_flash[i].hide()
			_bar[i].emission_energy_multiplier = 0.15

func _process(dt: float) -> void:
	if not siren: return
	_blink = fposmod(_blink+dt*2.6,1.0)
	for i in 2:
		var on := (_blink<0.5)==(i==0) and fposmod(_blink*2,1.0)<0.78
		_bar[i].emission_energy_multiplier = 5.0 if on else 0.2
		_flash[i].visible = on
		_flash[i].light_energy = 3.0

## 站里的车不是玩家自家的，不进车队记录；回到站里加满
func _life_state() -> Dictionary: return {}

func mount(p: Player, smooth := true) -> void:
	var own: String = p.life.data.car
	super(p,smooth)
	p.life.data.car = own

func apply_paint(_blue: bool) -> void: pass

## 上下车时水带得先收好，见 消防站.gd
func port() -> Vector3: return _frame.global_transform*PORT

func _turn_wheels() -> void:
	$车架/左转向.rotation.y = steer
	$车架/右转向.rotation.y = steer

# ───────── 模型 ─────────
static func _hull(s: Shaper, pumper: bool) -> void:
	var b := func(x0: float,y0: float,z0: float,x1: float,y1: float,z1: float,c: Color,mat := S.GLOSS) -> void: s.box(x0,y0,z0,x1,y1,z1,mat,c)
	# 大梁
	b.call(-4.0,0.55,-0.5,3.9,0.85,0.5,DARK,S.METAL)
	# 驾驶室：地板、前脸、后墙、顶
	b.call(0.95,1.0,-1.18,3.95,1.08,1.18,Color("2f3133"),S.PAINT)
	b.call(3.82,0.62,-1.18,3.98,1.72,1.18,RED)
	b.call(3.98,0.9,-0.72,4.02,1.5,0.72,DARK)
	for i in 5: b.call(4.02,0.96+i*0.11,-0.66,4.035,1.0+i*0.11,0.66,STEEL,S.CHROME)
	b.call(3.9,0.42,-1.22,4.12,0.72,1.22,WHITE)
	b.call(4.12,0.53,-1.0,4.125,0.6,1.0,RED)
	b.call(0.9,1.0,-1.18,1.0,2.88,1.18,RED)
	b.call(0.9,2.76,-1.2,3.78,2.92,1.2,RED)
	b.call(3.5,2.7,-1.2,3.86,2.9,1.2,WHITE)
	for z: float in [-0.84,0.84]:
		K.disc(s,Vector3(4.025,1.08,z*1.12),Vector3.RIGHT,0.13,Color("fff3d6"),S.GLOW,0.8)
		K.ring(s,Vector3(4.03,1.08,z*1.12),Vector3.RIGHT,0.135,0.014,STEEL)
		K.panel(s,Vector3(4.03,1.3,z*1.12),Vector3.RIGHT,0.24,0.06,Color("ffa21c"),S.GLOW,0.5)
	s.glass(Vector3(3.96,1.72,-1.1),Vector3(3.96,1.72,1.1),Vector3(3.8,2.72,1.08),Vector3(3.8,2.72,-1.08),Vector3.RIGHT)
	# 遮阳檐、灯座和保险杠下的拖车环
	b.call(3.78,2.66,-1.19,4.055,2.73,1.19,DARK)
	b.call(4.04,2.685,-1.18,4.07,2.725,1.18,STEEL,S.CHROME)
	for d: float in [-1,1]:
		var z := d*0.94
		b.call(3.975,0.85,z-0.187,4.012,1.39,z+0.187,DARK)
		b.call(3.99,1.41,z-0.19,4.016,1.435,z+0.19,WHITE)
		K.ring(s,Vector3(4.11,0.436,d*0.66),Vector3.RIGHT,0.075,0.021,RED,S.METAL)
		for i in 3:
			b.call(3.8,2.9,d*0.76+i*0.105-0.14,3.86,2.965,d*0.76+i*0.105-0.07,Color("ffac38"))
	K.plate(s,Vector3(4.13,0.57,0),1)
	for d: float in [-1,1]:
		var out := Vector3(0,0,d)
		var side := func(x0: float,y0: float,x1: float,y1: float,c: Color,mat := S.GLOSS) -> void:
			s.box(x0,y0,minf(d*1.14,d*1.2),x1,y1,maxf(d*1.14,d*1.2),mat,c)
		# 门板，前轮上头让出轮拱
		side.call(0.95,0.62,2.1,1.75,RED)
		side.call(2.1,1.1,2.30 if pumper else 3.4,1.75,RED)
		if pumper:   # 前门另做，见 _door
			side.call(2.30,1.0,3.4,1.125,RED)
			side.call(3.4,0.62,3.72,1.125,RED)
			side.call(3.72,0.62,3.95,1.75,RED)
			side.call(0.95,1.13,2.30,1.2,YELLOW)
			side.call(3.72,1.13,3.95,1.2,YELLOW)
			side.call(2.30,2.735,3.72,2.78,RED)
			b.call(2.30,1.08,d*1.09-0.06,3.72,1.128,d*1.09+0.06,STEEL,S.METAL)
		else:
			side.call(3.4,0.62,3.95,1.75,RED)
			side.call(0.95,1.12,3.95,1.2,YELLOW)
		for x: float in [0.95,2.22,3.72]: side.call(x,1.75,x+(0.08 if pumper and x==2.22 else 0.12),2.78,RED)
		s.glass(Vector3(1.07,1.75,d*1.17),Vector3(2.22,1.75,d*1.17),Vector3(2.22,2.76,d*1.17),Vector3(1.07,2.76,d*1.17),out)
		if not pumper: s.glass(Vector3(2.34,1.75,d*1.17),Vector3(3.8,1.75,d*1.17),Vector3(3.8,2.76,d*1.17),Vector3(2.34,2.76,d*1.17),out)
		for x: float in [1.0,2.28,3.7]: K.seam(s,Vector3(x,0.7,d*1.202),Vector3(x,1.74,d*1.202),out)
		for x: float in ([2.02] if pumper else [2.02,3.42]): b.call(x,1.5,d*1.215-0.015,x+0.2,1.54,d*1.215+0.015,STEEL,S.CHROME)
		# 上车的踏步、后视镜
		b.call(1.1,0.42,d*1.1-0.1,2.05,0.47,d*1.1+0.1,STEEL,S.METAL)
		s.path([Vector3(3.85,2.55,d*1.18),Vector3(4.05,2.5,d*1.42),Vector3(4.05,1.9,d*1.42)],0.018,6,S.PAINT,DARK)
		b.call(3.98,1.92,d*1.42-0.11,4.06,2.4,d*1.42+0.11,DARK,S.PAINT)
		if pumper: b.call(3.976,1.95,d*1.42-0.09,3.981,2.37,d*1.42+0.09,Color("a9bac4"),S.CHROME)
		# 车厢下沿，后轮让出来
		side.call(-1.62,0.62,0.85,1.1,RED)
		side.call(-4.0,0.62,-2.98,1.1,RED)
		side.call(-4.0,1.02,0.85,1.12,YELLOW)
		side.call(-4.0,1.12,0.85,1.17,WHITE)
		# 轮眉
		for x: float in [2.75,-2.3]:
			var arc := []
			for i in 13: arc.append(Vector3(x+cos(PI*i/12)*0.63,0.5+sin(PI*i/12)*0.6,d*1.19))
			s.path(arc,0.035,6,S.PAINT,DARK)
		# 器材厢：银色卷帘
		if pumper:
			for q in [[-3.85,-3.0],[-2.9,-1.7],[-1.6,-0.5],[-0.4,0.7]]:
				b.call(q[0],1.24,d*1.2-0.02,q[1],2.3,d*1.2+0.02,STEEL,S.METAL)
				for k in 13: b.call(q[0]+0.02,1.28+k*0.078,d*1.222-0.004,q[1]-0.02,1.285+k*0.078,d*1.222+0.004,Color("7b8386"),S.PLAIN)
				b.call((q[0]+q[1])/2-0.12,1.3,d*1.23-0.012,(q[0]+q[1])/2+0.12,1.34,d*1.23+0.012,DARK,S.PAINT)
		else:
			for q in [[-3.85,-3.0],[-2.9,-1.7],[-1.6,0.7]]: b.call(q[0],1.24,d*1.2-0.02,q[1],1.66,d*1.2+0.02,STEEL,S.METAL)
	# 车厢
	var top := 2.95 if pumper else 2.2
	b.call(-4.0,1.1,-1.18,0.85,top,1.18,RED)
	b.call(-4.02,top,-1.2,0.87,top+0.06,1.2,STEEL,S.METAL)
	# 车尾：泵、表、接口；警示条
	b.call(-4.04,0.62,-1.2,-3.98,1.1,1.2,WHITE)
	for i in 8:
		var z := -1.2+i*0.3
		s.quad(Vector3(-4.045,0.62,z),Vector3(-4.045,0.62,z+0.15),Vector3(-4.045,1.1,z+0.3),Vector3(-4.045,1.1,z+0.15),Vector3.LEFT,S.GLOSS,RED)
	b.call(-4.03,1.15,-0.95,-3.99,2.1,0.95,Color("8d9496"),S.METAL)
	for z: float in [-0.6,-0.3,0.3,0.6]: K.gauge(s,Vector3(-4.035,1.85,z),Vector3.LEFT,0.11,0.4,Color("f4f4ee"))
	for z: float in [-0.7,0.7]:
		s.tube(Vector3(-4.0,1.35,z),Vector3(-4.18,1.35,z),0.075,0.075,12,S.CHROME,STEEL,true)
		s.tube(Vector3(-4.18,1.35,z),Vector3(-4.23,1.35,z),0.095,0.095,12,S.METAL,Color("c9a03a"),true)
		K.panel(s,Vector3(-4.05,1.0,z*1.5),Vector3.LEFT,0.18,0.12,Color("ff2a1c"),S.GLOW,0.6)
	K.plate(s,Vector3(-4.05,0.75,0),-1)
	if pumper:
		# 水带卷盘
		s.tube(PORT+Vector3(0.0,0,-0.24),PORT+Vector3(0.0,0,0.24),0.26,0.26,20,S.CLOTH,Color("b8412c"),true)
		for z: float in [-0.26,0.26]: s.tube(PORT+Vector3(0,0,z-0.015),PORT+Vector3(0,0,z+0.015),0.33,0.33,20,S.PAINT,YELLOW,true)
		# 车顶：水炮、梯子、护栏
		s.lathe(Vector3(0.1,top+0.06,0),[[0.22,0],[0.18,0.25],[0.1,0.3],[0.1,0.5]],14,S.PAINT,RED)
		s.tube(Vector3(-0.1,top+0.55,0),Vector3(0.75,top+0.8,0),0.1,0.055,12,S.CHROME,STEEL,true)
		for z: float in [-1.1,1.1]:
			s.tube(Vector3(-3.9,top+0.34,z),Vector3(0.6,top+0.34,z),0.022,0.022,6,S.CHROME,STEEL)
			for i in 6: s.tube(Vector3(-3.9+i*0.9,top+0.05,z),Vector3(-3.9+i*0.9,top+0.34,z),0.018,0.018,6,S.CHROME,STEEL)
	else:
		# 转台、收着的云梯和前头的平台
		s.tube(Vector3(-2.6,top+0.05,0),Vector3(-2.6,top+0.4,0),0.85,0.8,24,S.PAINT,WHITE,true)
		for k in 3: _ladder(s,Vector3(-3.6+k*0.2,top+0.62+k*0.16,0),Vector3(3.6-k*0.3,top+0.95+k*0.16,0),1.1-k*0.2)
		b.call(3.7,3.0,-0.8,4.5,3.06,0.8,STEEL,S.METAL)
		for z: float in [-0.8,0.8]: for y: float in [3.45,3.9]: s.tube(Vector3(3.7,y,z),Vector3(4.5,y,z),0.022,0.022,6,S.PAINT,YELLOW)
		for y: float in [3.45,3.9]: s.tube(Vector3(4.5,y,-0.8),Vector3(4.5,y,0.8),0.022,0.022,6,S.PAINT,YELLOW)
		for z: float in [-0.8,0.8]: for x: float in [3.7,4.5]: s.tube(Vector3(x,3.03,z),Vector3(x,3.92,z),0.025,0.025,6,S.PAINT,YELLOW)
		b.call(2.75,2.94,-0.95,3.05,3.1,-0.05,Color("d92a20"))
		b.call(2.75,2.94,0.05,3.05,3.1,0.95,Color("2456d8"))
	# 驾驶室里头：灰内饰把车漆盖住
	b.call(1.0,2.735,-1.13,3.75,2.755,1.13,Color("8f8c84"),S.PAINT)
	if not pumper: b.call(3.78,1.5,-1.13,3.83,1.735,1.13,DARK,S.PAINT)
	b.call(3.78,1.722,-1.13,3.97,1.738,1.13,DARK,S.PAINT)
	b.call(1.0,1.08,-1.13,1.02,2.74,1.13,Color("77756f"),S.PAINT)
	for d: float in [-1,1]:
		if not pumper: b.call(1.0,1.08,d*1.13-0.008,3.82,1.75,d*1.13+0.008,Color("55555a"),S.PAINT)
		for x: float in [0.95,2.22,3.72]:
			if pumper: b.call(x-0.002,1.75,d*1.145-0.021,x+(0.082 if x==2.22 else 0.122),2.74,d*1.145+0.021,Color("55555a"),S.PAINT)
			else: b.call(x,1.75,d*1.13-0.008,x+0.12,2.74,d*1.13+0.008,Color("55555a"),S.PAINT)
	if pumper: return   # 能开的那辆，里头是 物件/车内_消防车.scn
	b.call(3.4,1.08,-1.1,3.8,1.56,1.1,Color("2b2d31"),S.PAINT)
	b.call(3.36,1.56,-1.1,3.8,1.6,1.1,DARK,S.PAINT)
	for z: float in [-0.72,-0.52]: K.gauge(s,Vector3(3.355,1.48,z),Vector3.LEFT,0.07,0.2)
	K.screen(s,Vector3(3.35,1.44,0),0.3,0.18,Color("8fd0ff"))
	K.column(s,Vector3(3.36,1.66,-0.62))
	K.shifter(s,Vector3(3.0,1.2,-0.1))
	for z: float in [-0.62,0.62]:
		K.seat(s,Vector3(2.75,1.5,z),0.56,Color("33363c"),Color("c23a2c"))
		K.seat(s,Vector3(1.45,1.5,z),0.6,Color("33363c"),Color("c23a2c"))
	K.mirror(s,Vector3(3.72,2.6,0))

static func _ladder(s: Shaper, a: Vector3, b: Vector3, w: float) -> void:
	var n := roundi(a.distance_to(b)/0.32)
	for z: float in [-w/2,w/2]: s.tube(a+Vector3(0,0,z),b+Vector3(0,0,z),0.032,0.032,6,S.CHROME,STEEL)
	for i in range(1,n):
		var p := a.lerp(b,float(i)/n)
		s.tube(p+Vector3(0,0,-w/2),p+Vector3(0,0,w/2),0.018,0.018,6,S.CHROME,STEEL)

static func _wheel(s: Shaper) -> void:
	s.tube(Vector3(0,0,-0.15),Vector3(0,0,0.15),0.5,0.5,30,S.PLAIN,Color("19191b"),true)
	for d: float in [-1,1]:
		var n := Vector3(0,0,d)
		K.ring(s,n*0.15,n,0.43,0.012,Color("2c2c2e"),S.PLAIN,30)
		s.tube(Vector3.ZERO,n*0.158,0.3,0.3,24,S.METAL,STEEL,true)
		K.ring(s,n*0.16,n,0.3,0.02,WHITE,S.CHROME,24)
		s.tube(n*0.1,n*0.2,0.11,0.09,16,S.PAINT,RED,true)
		K.hub_bolts(s,d,0.19,0.165,8)

## 能开的那辆的前门：下半截铁皮，上半截窗框和玻璃
static func _door(s: Shaper, d: float) -> void:
	var b := func(x0: float,y0: float,x1: float,y1: float,c: Color,mat := S.GLOSS,a := 1.14,e := 1.2) -> void:
		s.box(x0,y0,minf(d*a,d*e),x1,y1,maxf(d*a,d*e),mat,c)
	b.call(2.306,1.132,3.714,1.75,RED)
	b.call(2.306,1.134,3.714,1.2,YELLOW,S.GLOSS,1.19,1.2025)
	for x: float in [2.306,3.654]:
		b.call(x,1.75,x+0.06,2.73,RED)
		b.call(x-0.002,1.75,x+0.062,2.73,Color("55555a"),S.PAINT,1.125,1.166)
	b.call(2.306,2.67,3.714,2.73,RED)
	b.call(2.306,1.75,3.714,1.775,DARK,S.PLAIN,1.13,1.195)
	for y: float in [1.775,2.665]: b.call(2.366,y,3.654,y+0.012,DARK,S.PLAIN,1.155,1.185)
	s.glass(Vector3(2.36,1.77,d*1.17),Vector3(3.66,1.77,d*1.17),Vector3(3.66,2.675,d*1.17),Vector3(2.36,2.675,d*1.17),Vector3(0,0,d))
	s.path([Vector3(2.42,1.52,d*1.20),Vector3(2.43,1.52,d*1.235),Vector3(2.60,1.52,d*1.235),Vector3(2.61,1.52,d*1.20)],0.012,8,S.CHROME,STEEL)

func release() -> void:
	super()
	by_hand = false
