extends Node3D
## 出动的救护车：里头是真的，能坐进去跟车。车头朝 -Z，后门在 +Z。医院门口的静态版转向 +Z。
const Shape := preload("res://脚本/救护车造型.gd")
const Sound := preload("res://脚本/东院生气.gd")
const FONT := preload("res://资源/字体.tres")
const HALF := 2.85
const WIDE := 1.0
const FLOOR := 0.62
const RED := Color("c8322b")
const BLUE := Color("2d6ea8")
const WHITE := Color("f0f1ee")
const DARK := Color("2a2f34")
const STEEL := Color("b9c0c4")
const PALE := Color("d5dcda")
const BED := Vector3(-0.42,FLOOR,1.15)       # 担架在车里停哪儿
const SEAT := Vector3(0.62,FLOOR+0.46,0.95)  # 跟车的人坐的长凳

var siren := false: set = set_siren
var dazzle := true          # 顶灯照不照亮周围；人坐在里头就不照，不然车厢一闪一闪地红
var open := 0.0            # 后门开了几成
var _leaves: Array[Node3D] = []
var _wheels: Array[MeshInstance3D] = []
var _flash := []           # [灯条材质, 灯]
var _howl: AudioStreamPlayer3D
var _blink := 0.0
static var _meshes := {}
static var _wail: AudioStreamWAV
static var _bed: Mesh

func _ready() -> void:
	if _meshes.is_empty():
		_meshes.body = _draw(_hull)
		_meshes.wheel = _draw(_wheel)
		for k in 2: _meshes[k] = _draw(_leaf.bind(k*2-1))
	finish(_put(self,_meshes.body,Vector3.ZERO))
	for x: float in [-0.86,0.86]:
		for z: float in [-1.75,1.75]: _wheels.append(_put(self,_meshes.wheel,Vector3(x,0.36,z)))
	for k in 2:
		var hinge := Node3D.new()
		hinge.position = Vector3((k*2-1)*0.93,0,2.76)
		add_child(hinge)
		var door := _put(hinge,_meshes[k],Vector3.ZERO)
		door.set_surface_override_material(door.mesh.surface_find_by_name("玻璃"),_tint)
		_leaves.append(hinge)
	for i in 2:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("2456d8") if i==0 else Color("d92a20")
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.15
		var box := BoxMesh.new()
		box.size = Vector3(0.6,0.12,0.3)
		box.material = m
		var x := (i*2-1)*0.45
		_put(self,box,Vector3(x,2.67,-0.75))
		var l := OmniLight3D.new()
		l.light_color = m.albedo_color
		l.light_energy = 3.0
		l.omni_range = 12
		l.position = Vector3(x,3.1,-0.75)
		add_child(l)
		l.hide()
		_flash.append([m,l])
	var inside := OmniLight3D.new()
	inside.light_color = Color("f2f6ff")
	inside.light_energy = 0.7
	inside.omni_range = 2.6
	inside.position = Vector3(0,2.2,1.1)
	add_child(inside)
	_howl = AudioStreamPlayer3D.new()
	_howl.stream = _siren_sound()
	_howl.unit_size = 12
	_howl.max_distance = 240
	_howl.volume_db = -14
	_howl.position = Vector3(0,2.6,-0.8)
	add_child(_howl)
	if siren: _howl.play()

func _put(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	parent.add_child(mi)
	return mi

# 停放版把轮胎、关好的门和灯罩合在一个网格里，不挂出车逻辑。
static func parked(s: Shaper) -> void:
	s.at(0,0,0,PI)
	_hull(s)
	for k: float in [-1,1]:
		s.at(k*0.93,0,2.76)
		_leaf(s,k)
		s.pop()
		for z: float in [-1.75,1.75]:
			s.at(k*0.86,0.36,z)
			_wheel(s)
			s.pop()
		s.box(k*.45-.3,2.61,-.9,k*.45+.3,2.73,-.6,Shaper.GLOSS,RED if k>0 else BLUE)
	s.pop()
	s.col(-1,0,-2.85,1,2.58,2.75)

static var _tint: StandardMaterial3D

static func finish(body: MeshInstance3D, yaw := 0.0) -> void:
	if not _tint:
		_tint = preload("res://资源/玻璃.tres").duplicate()
		_tint.albedo_color = Color("24465d",0.47)
	body.set_surface_override_material(body.mesh.surface_find_by_name("玻璃"),_tint)
	var signs := Node3D.new()
	body.add_child(signs)
	signs.rotation.y = yaw
	for side: float in [-1,1]:
		_words(signs,"120",Vector3(side*1.005,1.84,1.91),0.56,side*PI/2,RED)
		_words(signs,"医 疗 急 救",Vector3(side*1.005,1.43,1.91),0.18,side*PI/2,BLUE)
	for i in 5:
		var title: String = ["气道","敷料","输液","固定","防护"][i]
		_words(signs,title,Vector3(-.579,2.228,.574+i*.453),.032,PI/2,DARK,5)
	_words(signs,"72",Vector3(-.631,1.607,.615),.046,PI/2,Color("60ff9e"),5)
	_words(signs,"98",Vector3(-.631,1.537,.615),.046,PI/2,Color("5fdefa"),5)
	_words(signs,"急 救",Vector3(0,1.035,-2.76),0.16,PI,RED)
	_words(signs,"120",Vector3(0,0.5,-2.88),0.105,PI,WHITE)

static func _words(parent: Node3D, text: String, at: Vector3, h: float, yaw: float, tint: Color, reach := 90.0) -> void:
	var l := Label3D.new()
	l.font = FONT
	l.text = text
	l.font_size = 96
	l.pixel_size = h/96
	l.outline_size = 4
	l.outline_modulate = tint
	l.modulate = tint
	l.shaded = true
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = reach
	parent.add_child(l)

static func _draw(paint: Callable) -> Mesh:
	var s := Shaper.quick(120)
	paint.call(s)
	return s.mesh()

# 高低两声来回倒，跟警车、消防车都不一样
static func _siren_sound() -> AudioStreamWAV:
	if _wail: return _wail
	var rate := 16000
	var out := PackedFloat32Array()
	var ph := 0.0
	for i in rate*6/5:
		ph += TAU*(960.0 if i<rate*3/5 else 770.0)/rate
		out.append(sin(ph)+0.3*sin(ph*2)+0.12*sin(ph*3))
	_wail = Sound._pack(out,rate,true)
	return _wail

func set_siren(v: bool) -> void:
	if siren==v: return
	siren = v
	if not _howl: return
	if v: _howl.play()
	else:
		_howl.stop()
		for q in _flash:
			q[0].emission_energy_multiplier = 0.15
			q[1].hide()

func roll(distance: float) -> void:
	for w in _wheels: w.rotation.x = fposmod(w.rotation.x-distance/0.36,TAU)

func doors(k: float) -> void:
	open = k
	for i in 2: _leaves[i].rotation.y = (i*2-1)*1.9*smoothstep(0,1,k)

func _process(dt: float) -> void:
	if not siren: return
	_blink = fposmod(_blink+dt*2.4,1.0)
	for i in 2:
		var on := (_blink<0.5)==(i==0) and fposmod(_blink*2,1.0)<0.78
		_flash[i][0].emission_energy_multiplier = 5.0 if on else 0.2
		_flash[i][1].visible = on and dazzle

# ───────── 模型 ─────────
# 车顶灯桥、进气口和两侧的急救涂装
static func _trim(s: Shaper) -> void:
	Shape.pad(s,Vector3(0,2.6,-.75),Vector3(1.62,.028,.36),.087,DARK)
	Shape.pad(s,Vector3(0,2.742,-.75),Vector3(1.58,.025,.33),.058,STEEL,Shaper.CHROME)
	s.box(-.15,2.61,-.91,.15,2.73,-.59,Shaper.PLAIN,DARK)
	for i in 3:
		s.box(-.12,2.63+i*.03,-.915,.12,2.64+i*.03,-.91,Shaper.CHROME,STEEL)
	# 医疗舱独立空调
	for i in 8:
		s.box(-.38,2.75,1.02+i*.1,.38,2.757,1.07+i*.1,Shaper.PLAIN,DARK)
	s.box(-.52,.6,-2.784,.52,.926,-2.75,Shaper.PLAIN,DARK)
	s.box(-.847,.929,-2.794,.847,.947,-2.767,Shaper.CHROME,STEEL)
	s.box(-.59,.44,-2.866,.59,.57,-2.85,Shaper.PLAIN,DARK)
	for k: float in [-1,1]:
		var mirror := Vector3(1.17*k,1.45,-1.97)
		s.tube(Vector3(.95*k,1.33,-2),mirror,.032,.032,8,Shaper.PLAIN,DARK)
		s.box(k*1.195-.075,1.405,-1.905,k*1.195+.075,1.665,-1.902,Shaper.CHROME,STEEL)
		s.box(k*1.195-.08,1.45,-2.039,k*1.195+.08,1.477,-2.033,Shaper.GLOSS,Color("ffad31"))
		# 雨刷贴着斜风挡
		var x := k*.35
		s.path([Vector3(x+.22,1.32,-2.215),Vector3(x,1.44,-2.125),Vector3(x-.34,1.48,-2.097)],.014,6,Shaper.PLAIN,DARK)
		s.box(x-.105,.76,-2.813,x+.105,.84,-2.792,Shaper.GLOSS,BLUE if k<0 else RED)
		s.box(k*.76-.115,.445,-2.872,k*.76+.115,.56,-2.86,Shaper.PLAIN,DARK)
		s.box(k*.76-.082,.475,-2.875,k*.76+.082,.53,-2.87,Shaper.SCREEN,WHITE)
		for i in 4:
			var lx := k*(.22+i*.15)
			s.box(lx-.008,2.61,-.906,lx+.008,2.73,-.595,Shaper.CHROME,STEEL)
		# 两侧统一用局部 +Z 朝外，字徽和窗框贴在车漆上
		s.at(.99*k,0,0,k*PI/2)
		for z: float in [-1.02,.29,2.65]:
			var u := -k*z
			s.box(u-.009,.52,.001,u+.009,2.29,.004,Shaper.PLAIN,Color("768490"))
		s.box(k*1.03-.066,1.3,0,k*1.03+.066,2.25,.01,Shaper.PLAIN,DARK)
		s.box(k*1.26-.11,1.22,.002,k*1.26+.11,1.27,.022,Shaper.PLAIN,DARK)
		s.box(-.99,.47,.001,.99,.57,.013,Shaper.PLAIN,DARK)
		for i in 7:
			var u := (i-3)*.29
			s.box(u-.1,.5,.013,u+.1,.54,.016,Shaper.GLOSS,Color("ffad31"))
		for z: float in [-.68,2.42]:
			var u := -k*z
			s.box(u-.21,2.27,.004,u+.21,2.46,.051,Shaper.PLAIN,DARK)
			for i in 3:
				var v := u+(i-1)*.125
				s.box(v-.054,2.305,.051,v+.054,2.425,.059,Shaper.GLOSS,RED if z>0 else BLUE)
		# 蓝色生命之星和白色蛇杖
		s.at(-k*.82,1.76,.006)
		for i in 3:
			s.push(Transform3D(Basis(Vector3.BACK,i*PI/3),Vector3.ZERO))
			s.box(-.112,-.382,0,.112,.382,.002+i*.001,Shaper.PLAIN,Color("1255ae"))
			s.pop()
		s.box(-.012,-.285,.006,.012,.285,.01,Shaper.PLAIN,WHITE)
		var snake := []
		for i in 18:
			snake.append(Vector3(.058*sin(i*.72),-.205+i*.025,.018))
		s.path(snake,.015,5,Shaper.PLAIN,WHITE)
		s.ell(snake.back(),Vector3(.036,.022,.016),8,4,Shaper.PLAIN,WHITE)
		s.pop()
		var ecg := []
		for v in [Vector2(-.92,0),Vector2(-.41,0),Vector2(-.34,.045),Vector2(-.27,0),Vector2(-.12,0),Vector2(-.05,-.058),Vector2(.025,.095),Vector2(.1,-.08),Vector2(.17,0),Vector2(.42,0),Vector2(.5,.05),Vector2(.58,0),Vector2(.96,0)]:
			ecg.append(Vector3(v.x,1.075+v.y,.017))
		s.path(ecg,.012,5,Shaper.PLAIN,WHITE)
		s.pop()


static func _hull(s: Shaper) -> void:
	Shape.body(s)
	_trim(s)
	var b := func(x0: float,y0: float,z0: float,x1: float,y1: float,z1: float,c: Color,mat := Shaper.GLOSS) -> void:
		s.box(minf(x0,x1),y0,z0,maxf(x0,x1),y1,z1,mat,c)
	b.call(-0.9,0.4,-2.7,0.9,0.56,2.74,DARK,Shaper.PAINT)
	b.call(-0.92,0.56,-1.1,0.92,FLOOR,2.74,Color("8c9694"),Shaper.PAINT)
	b.call(-0.9,2.46,-0.95,0.9,2.48,2.74,PALE,Shaper.PAINT)
	for k: float in [-1,1]:
		# 侧墙，前半截留一扇窗，轮子上头让出来
		for q in [[-2.48,-2.18],[-1.32,1.32],[2.18,2.76]]: b.call(k*0.92,0.42,q[0],k*0.99,0.86,q[1],WHITE)
		b.call(k*0.92,0.86,-2.3,k*0.99,1.3,2.76,WHITE)
		b.call(k*0.92,1.3,0.2,k*0.99,2.48,2.76,WHITE)
		b.call(k*0.92,1.3,-1.1,k*0.99,2.48,-0.9,WHITE)
		b.call(k*0.92,2.2,-0.9,k*0.99,2.48,0.2,WHITE)
		s.glass(Vector3(k*0.96,1.3,-0.9),Vector3(k*0.96,1.3,0.2),Vector3(k*0.96,2.2,0.2),Vector3(k*0.96,2.2,-0.9),Vector3(k,0,0))
		b.call(k*0.905,FLOOR,-0.95,k*0.918,1.3,2.72,PALE,Shaper.PAINT)
		b.call(k*0.905,1.3,0.2,k*0.918,2.46,2.72,PALE,Shaper.PAINT)
		b.call(k*0.988,0.96,-2.26,k*1.0,1.19,2.74,RED,Shaper.PLAIN)
		b.call(k*0.988,0.87,-2.26,k*1.0,0.92,2.74,BLUE,Shaper.PLAIN)
		# 色带在引擎盖下方随车鼻收窄
		for band in [[.96,1.19,RED],[.87,.92,BLUE]]:
			s.quad(Vector3(k,band[0],-2.26),Vector3(k*.998,band[0],-2.557),Vector3(k*.993,minf(band[1],1.11),-2.557),Vector3(k,band[1],-2.26),Vector3(k,0,-.12),Shaper.PLAIN,band[2])
		# 驾驶室的门窗、后视镜
		s.glass(Vector3(k*0.96,1.3,-2.2),Vector3(k*0.96,1.3,-1.1),Vector3(k*0.93,2.2,-1.1),Vector3(k*0.93,2.2,-1.57),Vector3(k,0,0))
		s.tube(Vector3(k*0.94,1.28,-2.2),Vector3(k*0.88,2.42,-1.4),0.04,0.04,8,Shaper.PAINT,WHITE)
		s.quad(Vector3(k*.95,2.2,-1.58),Vector3(k*.962,2.2,-1.08),Vector3(k*.958,2.43,-1.08),Vector3(k*.92,2.43,-1.43),Vector3(k,.1,0),Shaper.GLOSS,WHITE)
		b.call(k*0.99,1.2,-1.35,k*1.015,1.24,-1.2,STEEL,Shaper.CHROME)

	# 风挡包边、医疗舱窗框和轮眉。后门独立运动，不跨过铰链。
	for d: float in [-1,1]:
		var x := d*0.995
		s.at(1.005*d,1.75,-.35,d*PI/2)
		Shape.seal(s,.552,.452,.084,.033)
		s.pop()
		s.path([Vector3(d*0.955,1.29,-2.21),Vector3(d*0.89,2.42,-1.435),Vector3(0,2.42,-1.435)],0.046,8,Shaper.PLAIN,DARK)
		s.path([Vector3(x,2.36,-1.08),Vector3(x,2.36,2.72)],0.045,6,Shaper.GLOSS,BLUE)
		b.call(d*0.955,0.36,-1.28,d*1.04,0.46,1.28,DARK)
		# 灯壳沿车头转角内收
		s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(d*.711,.814,-2.75)))
		Shape.pad(s,Vector3.ZERO,Vector3(.424,.077,.283),.065,DARK)
		Shape.pad(s,Vector3(0,-.039,0),Vector3(.375,.014,.207),.046,STEEL,Shaper.CHROME)
		s.pop()
		b.call(d*0.837,0.744,-2.803,d*0.883,0.89,-2.795,Color("ff982a"))
		for i in 2:
			var lens := Vector3(d*(0.61+i*0.14),0.82,-2.795)
			s.tube(lens,lens+Vector3.FORWARD*0.018,0.068,0.055,14,Shaper.CHROME,STEEL,true,Shaper.GLOSS,Color("badbea"))
	for j in 4: s.box(-0.47,0.65+j*0.056,-2.795,0.47,0.667+j*0.056,-2.777,Shaper.CHROME,STEEL)
	s.box(-0.92,1.26,-2.224,0.92,1.325,-2.17,Shaper.PLAIN,DARK)
	# 车头
	b.call(-0.24,0.44,-2.87,0.24,0.56,-2.855,BLUE,Shaper.PLAIN)
	s.glass(Vector3(-0.92,1.3,-2.2),Vector3(0.92,1.3,-2.2),Vector3(0.86,2.42,-1.4),Vector3(-0.86,2.42,-1.4),Vector3(0,0.7,-1))

	# 后轮罩收在担架通道外，尾踏板留出防滑棱
	b.call(-.905,FLOOR,1.44,-.725,.76,2.06,PALE,Shaper.PAINT)
	for i in 3:
		b.call(-.84,.54,2.79+i*.038,.84,.549,2.804+i*.038,STEEL,Shaper.METAL)
	Shape.cab(s)
	# 隔板上半部由医疗舱的观察窗封住
	b.call(-0.92,FLOOR,-1.04,0.92,1.25,-1.0,PALE,Shaper.PAINT)
	Shape.clinic(s)

# 后门一扇，铰链在原点，side 是这扇在左还是在右
static func _leaf(s: Shaper, side: float) -> void:
	var a := minf(0,-side*0.92)
	var c := maxf(0,-side*0.92)
	s.box(a,0.56,-0.03,c,1.4,0.03,Shaper.GLOSS,WHITE)
	s.box(a,2.15,-0.03,c,2.48,0.03,Shaper.GLOSS,WHITE)
	for x: float in [a,c-0.12]: s.box(x,1.4,-0.03,x+0.12,2.15,0.03,Shaper.GLOSS,WHITE)
	s.glass(Vector3(a+0.12,1.4,0),Vector3(c-0.12,1.4,0),Vector3(c-0.12,2.15,0),Vector3(a+0.12,2.15,0),Vector3.BACK)
	s.box(a,0.96,0.031,c,1.19,0.036,Shaper.PLAIN,RED)
	s.box(-side*0.84-0.03,1.21,0.03,-side*0.84+0.03,1.36,0.06,Shaper.CHROME,STEEL)

	# 反光斜纹、窗封和组合灯都跟着各自的门扇走
	s.at(-side*.46,0,-.035)
	s.box(-.395,.655,-.012,.395,1.325,0,Shaper.PAINT,PALE)
	s.box(-.38,.71,-.021,.38,.91,-.012,Shaper.METAL,STEEL)
	s.at(0,1.775,-.012,PI)
	Shape.seal(s,.342,.377,.08,.029)
	s.pop()
	s.path([Vector3(-.22,1.18,0),Vector3(-.22,1.18,-.074),Vector3(.22,1.18,-.074),Vector3(.22,1.18,0)],.021,8,Shaper.PAINT,Color("ed8e21"))
	s.pop()
	s.at(-side*.46,0,.031)
	s.at(0,1.775,.012)
	Shape.seal(s,.342,.377,.08,.034)
	s.pop()
	s.box(-.46,.87,0,.46,.92,.007,Shaper.PLAIN,BLUE)
	for i in 4:
		var x := side*(-.45+i*.18)
		s.quad(Vector3(x,.59,.01),Vector3(x+side*.092,.59,.01),Vector3(x+side*.27,.845,.01),Vector3(x+side*.178,.845,.01),Vector3.BACK,Shaper.PLAIN,RED)
	var lamp := side*.36
	s.box(lamp-.082,.59,0,lamp+.082,1.28,.034,Shaper.PLAIN,DARK)
	for i in 4:
		s.box(lamp-.064,.615+i*.164,.034,lamp+.064,.755+i*.164,.047,Shaper.GLOSS,[RED,WHITE,Color("ffac25"),RED][i])
	s.box(-.36,2.26,0,.36,2.41,.019,Shaper.PLAIN,DARK)
	for i in 5:
		var x := (i-2)*.135
		s.box(x-.06,2.285,.019,x+.06,2.385,.025,Shaper.GLOSS,RED if side>0 else BLUE)
	s.pop()

static func _wheel(s: Shaper) -> void:
	s.tube(Vector3(-0.12,0,0),Vector3(0.12,0,0),0.36,0.36,26,Shaper.PLAIN,Color("1a1b1d"),true)
	for k: float in [-1,1]:
		s.tube(Vector3.ZERO,Vector3(k*0.128,0,0),0.22,0.2,18,Shaper.CHROME,STEEL,true)
		s.tube(Vector3(k*.127,0,0),Vector3(k*.148,0,0),.09,.074,16,Shaper.CHROME,STEEL,true)
		for i in 8:
			var v := Vector3(k*.127,sin(i*TAU/8)*.148,cos(i*TAU/8)*.148)
			s.tube(v,v+Vector3.RIGHT*k*.005,.032,.032,8,Shaper.PLAIN,DARK,true)

## 担架：原点在地上正中，头朝 -Z，垫子面高 0.62
static func bed() -> Mesh:
	if _bed: return _bed
	var s := Shaper.quick(121)
	Shape.pad(s,Vector3(0,.58,0),Vector3(.56,.08,1.96),.079,Color("d6e7eb"),Shaper.CLOTH)
	Shape.pad(s,Vector3(0,.655,-.8),Vector3(.44,.07,.28),.072,WHITE,Shaper.CLOTH)
	s.box(-.26,.505,-.95,.26,.54,.95,Shaper.PLAIN,DARK)
	for x: float in [-0.3,0.3]:
		s.tube(Vector3(x,0.52,-1.05),Vector3(x,0.52,1.05),0.02,0.02,8,Shaper.CHROME,STEEL,true)
		s.tube(Vector3(x,0.7,-0.45),Vector3(x,0.7,0.35),0.014,0.014,8,Shaper.PAINT,Color("e0802a"),true)
		for z: float in [-0.45,0.35]: s.tube(Vector3(x,0.52,z),Vector3(x,0.7,z),0.012,0.012,6,Shaper.PAINT,Color("e0802a"))
		for d: float in [-1,1]:
			s.tube(Vector3(x,0.52,d*0.75),Vector3(x*0.9,0.1,-d*0.72),0.016,0.016,8,Shaper.CHROME,STEEL)
			s.tube(Vector3(x*0.9-0.02,0.07,d*0.72),Vector3(x*0.9+0.02,0.07,d*0.72),0.07,0.07,14,Shaper.PLAIN,DARK,true)
	for z: float in [-0.25,0.45]:
		s.box(-.277,.616,z-.028,.277,.627,z+.028,Shaper.CLOTH,Color("a42c22"))
		s.box(.114,.627,z-.036,.19,.64,z+.036,Shaper.PLAIN,DARK)
		s.box(.132,.64,z-.024,.166,.645,z+.024,Shaper.GLOSS,RED)
		for k: float in [-1,1]:
			s.box(k*.278-.006,.52,z-.028,k*.278+.006,.626,z+.028,Shaper.CLOTH,RED)
	_bed = s.mesh()
	return _bed
