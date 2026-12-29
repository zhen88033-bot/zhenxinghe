extends Node3D
## 出动的救护车：里头是真的，能坐进去跟车。车头朝 -Z，后门在 +Z。医院门口停着看的那辆在 小区.gd。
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
	_put(self,_meshes.body,Vector3.ZERO)
	for x: float in [-0.86,0.86]:
		for z: float in [-1.75,1.75]: _wheels.append(_put(self,_meshes.wheel,Vector3(x,0.36,z)))
	for k in 2:
		var hinge := Node3D.new()
		hinge.position = Vector3((k*2-1)*0.93,0,2.76)
		add_child(hinge)
		_put(hinge,_meshes[k],Vector3.ZERO)
		_leaves.append(hinge)
	for side: float in [-1,1]:
		_words("急 救",Vector3(side*1.004,1.62,0.55),0.34,side*PI/2,RED)
		_words("120",Vector3(side*1.004,1.62,1.75),0.42,side*PI/2,RED)
	_words("救 护 车",Vector3(0,1.075,-2.79),0.17,PI,RED)
	for i in 2:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("2456d8") if i==0 else Color("d92a20")
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.15
		var box := BoxMesh.new()
		box.size = Vector3(0.6,0.16,0.3)
		box.material = m
		var x := (i*2-1)*0.45
		_put(self,box,Vector3(x,2.66,-0.75))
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

func _words(text: String, at: Vector3, h: float, yaw: float, tint: Color) -> void:
	var l := Label3D.new()
	l.font = FONT
	l.text = text
	l.font_size = 96
	l.pixel_size = h/96
	l.outline_size = 0
	l.modulate = tint
	l.shaded = true
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 90
	add_child(l)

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
static func _hull(s: Shaper) -> void:
	var b := func(x0: float,y0: float,z0: float,x1: float,y1: float,z1: float,c: Color,mat := Shaper.GLOSS) -> void:
		s.box(minf(x0,x1),y0,z0,maxf(x0,x1),y1,z1,mat,c)
	b.call(-0.9,0.4,-2.7,0.9,0.56,2.74,DARK,Shaper.PAINT)
	b.call(-0.92,0.56,-1.1,0.92,FLOOR,2.74,Color("8c9694"),Shaper.PAINT)
	b.call(-0.96,2.5,-1.05,0.96,2.58,2.78,WHITE)
	b.call(-0.9,2.46,-0.95,0.9,2.5,2.74,PALE,Shaper.PAINT)
	for k: float in [-1,1]:
		# 侧墙，前半截留一扇窗，轮子上头让出来
		for q in [[-2.7,-2.18],[-1.32,1.32],[2.18,2.76]]: b.call(k*0.92,0.42,q[0],k*0.99,0.86,q[1],WHITE)
		b.call(k*0.92,0.86,-2.3,k*0.99,1.3,2.76,WHITE)
		b.call(k*0.92,1.3,0.2,k*0.99,2.5,2.76,WHITE)
		b.call(k*0.92,1.3,-1.1,k*0.99,2.5,-0.9,WHITE)
		b.call(k*0.92,2.2,-0.9,k*0.99,2.5,0.2,WHITE)
		s.glass(Vector3(k*0.96,1.3,-0.9),Vector3(k*0.96,1.3,0.2),Vector3(k*0.96,2.2,0.2),Vector3(k*0.96,2.2,-0.9),Vector3(k,0,0))
		b.call(k*0.905,FLOOR,-0.95,k*0.918,1.3,2.72,PALE,Shaper.PAINT)
		b.call(k*0.905,1.3,0.2,k*0.918,2.46,2.72,PALE,Shaper.PAINT)
		b.call(k*0.991,0.96,-2.3,k*1.0,1.12,2.74,RED,Shaper.PLAIN)
		b.call(k*0.991,0.87,-2.3,k*1.0,0.92,2.74,BLUE,Shaper.PLAIN)
		# 驾驶室的门窗、后视镜
		s.glass(Vector3(k*0.96,1.3,-2.05),Vector3(k*0.96,1.3,-1.1),Vector3(k*0.93,2.2,-1.1),Vector3(k*0.93,2.2,-1.5),Vector3(k,0,0))
		s.tube(Vector3(k*0.94,1.28,-2.2),Vector3(k*0.88,2.42,-1.4),0.04,0.04,8,Shaper.PAINT,WHITE)
		b.call(k*0.92,2.2,-1.5,k*0.98,2.5,-1.05,WHITE)
		b.call(k*0.99,1.36,-2.02,k*1.2,1.62,-1.92,DARK,Shaper.PAINT)
		b.call(k*0.99,1.2,-1.35,k*1.015,1.24,-1.2,STEEL,Shaper.CHROME)
		# 前后灯
		b.call(k*0.55,0.72,-2.79,k*0.9,0.92,-2.74,Color("fff3d6"),Shaper.SCREEN)
		b.call(k*0.8,0.62,2.76,k*0.95,1.0,2.8,Color("d8261c"),Shaper.GLOSS)
	# 风挡包边、医疗舱窗框和轮眉。后门独立运动，不跨过铰链。
	for d: float in [-1,1]:
		var x := d*0.995
		s.path([Vector3(x,1.29,-0.91),Vector3(x,2.21,-0.91),Vector3(x,2.21,0.21),Vector3(x,1.29,0.21),Vector3(x,1.29,-0.91)],0.031,6,Shaper.PLAIN,DARK)
		s.path([Vector3(d*0.955,1.29,-2.21),Vector3(d*0.89,2.42,-1.435),Vector3(0,2.42,-1.435)],0.046,8,Shaper.PLAIN,DARK)
		s.path([Vector3(x,2.36,-1.08),Vector3(x,2.36,2.72)],0.045,6,Shaper.GLOSS,BLUE)
		for z: float in [-1.75,1.75]:
			var points := []
			for j in 17: points.append(Vector3(x,0.41+0.43*sin(j*PI/16),z+0.435*cos(j*PI/16)))
			s.path(points,0.036,6,Shaper.PLAIN,DARK)
		b.call(d*0.955,0.36,-1.28,d*1.04,0.46,1.28,DARK)
		b.call(d*0.51,0.67,-2.77,d*0.925,0.96,-2.745,DARK)
		b.call(d*0.83,0.72,-2.8,d*0.9,0.92,-2.79,Color("ff982a"))
		for i in 2:
			var lens := Vector3(d*(0.61+i*0.14),0.82,-2.795)
			s.tube(lens,lens+Vector3.FORWARD*0.018,0.068,0.055,14,Shaper.CHROME,STEEL,true,Shaper.GLOSS,Color("badbea"))
	for j in 4: s.box(-0.47,0.65+j*0.056,-2.795,0.47,0.667+j*0.056,-2.777,Shaper.CHROME,STEEL)
	s.box(-0.95,0.36,-2.87,0.95,0.43,-2.62,Shaper.PLAIN,DARK)
	s.box(-0.92,1.26,-2.224,0.92,1.325,-2.17,Shaper.PLAIN,DARK)
	# 车头
	s.hexa([Vector3(-0.96,0.42,-2.75),Vector3(0.96,0.42,-2.75),Vector3(0.96,0.42,-2.2),Vector3(-0.96,0.42,-2.2),Vector3(-0.92,1.12,-2.75),Vector3(0.92,1.12,-2.75),Vector3(0.95,1.3,-2.2),Vector3(-0.95,1.3,-2.2)],Shaper.GLOSS,WHITE)
	b.call(-0.5,0.62,-2.78,0.5,0.86,-2.74,DARK,Shaper.METAL)
	b.call(-0.98,0.4,-2.86,0.98,0.6,-2.6,Color("d9dbd8"))
	b.call(-0.24,0.44,-2.87,0.24,0.56,-2.855,BLUE,Shaper.PLAIN)
	for n: float in [-1,1]: s.glass(Vector3(-0.92,1.3,-2.2),Vector3(0.92,1.3,-2.2),Vector3(0.86,2.42,-1.4),Vector3(-0.86,2.42,-1.4),Vector3(0,0.3,n))
	s.hexa([Vector3(-0.92,2.42,-1.44),Vector3(0.92,2.42,-1.44),Vector3(0.95,2.42,-1.0),Vector3(-0.95,2.42,-1.0),Vector3(-0.9,2.5,-1.42),Vector3(0.9,2.5,-1.42),Vector3(0.95,2.58,-1.0),Vector3(-0.95,2.58,-1.0)],Shaper.GLOSS,WHITE)
	b.call(-0.9,1.0,-2.2,0.9,1.3,-1.9,DARK,Shaper.PAINT)
	b.call(-0.85,2.54,-0.95,0.85,2.6,-0.55,DARK,Shaper.PAINT)
	b.call(-0.98,0.38,2.72,0.98,0.54,2.9,DARK,Shaper.METAL)
	for x: float in [-0.45,0.45]:   # 前排座
		b.call(x-0.25,0.7,-1.7,x+0.25,0.95,-1.2,DARK,Shaper.CLOTH)
		b.call(x-0.25,0.9,-1.28,x+0.25,1.6,-1.14,DARK,Shaper.CLOTH)
	var rim := []
	for i in 21: rim.append(Vector3(-0.45+cos(TAU*i/20)*0.19,1.3+sin(TAU*i/20)*0.16,-1.86+sin(TAU*i/20)*0.08))
	s.path(rim,0.016,6,Shaper.PAINT,DARK)
	# 隔板只到半人高，坐在后头看得见前面的路
	b.call(-0.92,FLOOR,-1.04,0.92,1.25,-1.0,PALE,Shaper.PAINT)
	# 右边长凳，左边柜子、氧气瓶、监护仪，顶上扶手
	b.call(0.42,FLOOR,0.0,0.9,FLOOR+0.38,2.1,PALE,Shaper.PAINT)
	b.call(0.4,FLOOR+0.38,0.0,0.9,FLOOR+0.46,2.1,Color("35608c"),Shaper.CLOTH)
	b.call(0.84,FLOOR+0.6,0.2,0.9,FLOOR+1.0,2.1,Color("35608c"),Shaper.CLOTH)
	b.call(-0.9,1.75,0.4,-0.62,2.3,2.2,WHITE,Shaper.PAINT)
	for i in 4: b.call(-0.62,1.8,0.44+i*0.45,-0.61,2.25,0.84+i*0.45,Color("bcd3de"),Shaper.GLOSS)
	b.call(-0.9,1.42,0.45,-0.68,1.72,0.85,DARK,Shaper.PAINT)
	b.call(-0.68,1.46,0.49,-0.675,1.68,0.81,Color("2f8f5a"),Shaper.SCREEN)
	s.tube(Vector3(-0.78,FLOOR,-0.75),Vector3(-0.78,1.55,-0.75),0.1,0.1,14,Shaper.PAINT,Color("3e8fb8"),true)
	s.tube(Vector3(-0.78,1.55,-0.75),Vector3(-0.78,1.66,-0.75),0.03,0.03,8,Shaper.CHROME,STEEL,true)
	s.tube(Vector3(0.12,2.38,-0.6),Vector3(0.12,2.38,2.4),0.016,0.016,8,Shaper.CHROME,STEEL)
	b.call(-0.3,2.45,-0.2,-0.05,2.462,2.2,Color("f4f8ff"),Shaper.SCREEN)

# 后门一扇，铰链在原点，side 是这扇在左还是在右
static func _leaf(s: Shaper, side: float) -> void:
	var a := minf(0,-side*0.92)
	var c := maxf(0,-side*0.92)
	s.box(a,0.56,-0.03,c,1.4,0.03,Shaper.GLOSS,WHITE)
	s.box(a,2.15,-0.03,c,2.48,0.03,Shaper.GLOSS,WHITE)
	for x: float in [a,c-0.12]: s.box(x,1.4,-0.03,x+0.12,2.15,0.03,Shaper.GLOSS,WHITE)
	for n: float in [-1,1]: s.glass(Vector3(a+0.12,1.4,0),Vector3(c-0.12,1.4,0),Vector3(c-0.12,2.15,0),Vector3(a+0.12,2.15,0),Vector3(0,0,n))
	s.box(a,0.96,0.031,c,1.12,0.036,Shaper.PLAIN,RED)
	s.box(-side*0.84-0.03,1.16,0.03,-side*0.84+0.03,1.36,0.06,Shaper.CHROME,STEEL)

static func _wheel(s: Shaper) -> void:
	s.tube(Vector3(-0.12,0,0),Vector3(0.12,0,0),0.36,0.36,26,Shaper.PLAIN,Color("1a1b1d"),true)
	for k: float in [-1,1]:
		s.tube(Vector3.ZERO,Vector3(k*0.128,0,0),0.22,0.2,18,Shaper.CHROME,STEEL,true)
		for i in 5: s.box(k*0.13-0.006,sin(i*TAU/5)*0.12-0.024,cos(i*TAU/5)*0.12-0.024,k*0.13+0.006,sin(i*TAU/5)*0.12+0.024,cos(i*TAU/5)*0.12+0.024,Shaper.PLAIN,DARK)

## 担架：原点在地上正中，头朝 -Z，垫子面高 0.62
static func bed() -> Mesh:
	if _bed: return _bed
	var s := Shaper.quick(121)
	s.box(-0.28,0.54,-0.98,0.28,0.62,0.98,Shaper.CLOTH,Color("e9ecea"))
	s.box(-0.22,0.62,-0.94,0.22,0.69,-0.66,Shaper.CLOTH,Color("ffffff"))
	for x: float in [-0.3,0.3]:
		s.tube(Vector3(x,0.52,-1.05),Vector3(x,0.52,1.05),0.02,0.02,8,Shaper.CHROME,STEEL,true)
		s.tube(Vector3(x,0.7,-0.45),Vector3(x,0.7,0.35),0.014,0.014,8,Shaper.PAINT,Color("e0802a"),true)
		for z: float in [-0.45,0.35]: s.tube(Vector3(x,0.52,z),Vector3(x,0.7,z),0.012,0.012,6,Shaper.PAINT,Color("e0802a"))
		for d: float in [-1,1]:
			s.tube(Vector3(x,0.52,d*0.75),Vector3(x*0.9,0.1,-d*0.72),0.016,0.016,8,Shaper.CHROME,STEEL)
			s.tube(Vector3(x*0.9-0.02,0.07,d*0.72),Vector3(x*0.9+0.02,0.07,d*0.72),0.07,0.07,14,Shaper.PLAIN,DARK,true)
	for z: float in [-0.25,0.45]: s.box(-0.285,0.615,z-0.03,0.285,0.63,z+0.03,Shaper.CLOTH,Color("c8322b"))
	_bed = s.mesh()
	return _bed
