extends AnimatableBody3D
## 拉石子的自卸车：按给定的点一路开，停在哪儿、装多少由 石料场.gd 说了算。车头朝 -Z，原点在车身当中的地面上。
const FONT := preload("res://资源/字体.tres")
const Rock := preload("res://脚本/矿坑地形.gd")
const BED := Rect2(-1.15,-1.5,2.3,5.4)     # 货厢内框，x 和 z
const RIM := 2.55                          # 货厢沿多高
const HALF := Vector2(1.27,4.15)
const WHEEL := 0.5
const HINGE := Vector3(0,1.0,3.7)          # 货厢绕着这儿翻
const AXLES := [-2.9,1.55,2.85]
const COATS := [Color("c8452f"),Color("2f6fa8"),Color("d9a02c"),Color("3f7d55")]

var load_t := 0.0: set = set_load          # 装了几吨
var limit := 30.0                          # 门上写的限载
var driver := ""
var speed := 0.0
var goal := 0.0                            # 往前开到路线的第几米就停
var road := Curve3D.new()
var along := 0.0
var held := false                          # 前头有人有车，等着
var back := false                          # 倒着开
var tilt := 0.0: set = set_tilt            # 货厢翻起来多少，0 到 1
var _bed := Node3D.new()                   # 货厢，绕车尾的轴翻
var _wheels: Array[Node3D] = []
var _mound := MeshInstance3D.new()
var _sound: AudioStreamPlayer3D
var _dust: CPUParticles3D
static var _models := {}

static func make(coat: int, cap: float, who: String) -> AnimatableBody3D:
	var t: AnimatableBody3D = load("res://脚本/自卸车.gd").new()
	t.limit = cap
	t.driver = who
	t._build(COATS[coat%COATS.size()],coat)
	return t

func _build(coat: Color, key: int) -> void:
	name = "自卸车"
	sync_to_physics = false
	collision_layer = DriveVehicle.CROWD_MASK
	collision_mask = 0
	add_to_group(DriveVehicle.MOVING)
	for q in [[Vector3(HALF.x*2,2.6,1.9),Vector3(0,1.7,-3.15)],[Vector3(HALF.x*2,2.0,5.9),Vector3(0,1.5,1.2)]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = q[0]
		cs.shape = box
		cs.position = q[1]
		add_child(cs)
	if not _models.has(key): _models[key] = _body(coat)
	var mi := MeshInstance3D.new()
	mi.mesh = _models[key]
	mi.visibility_range_end = 700
	add_child(mi)
	_bed.position = HINGE
	add_child(_bed)
	var box_key := "厢%d"%key
	if not _models.has(box_key): _models[box_key] = _box(coat)
	mi = MeshInstance3D.new()
	mi.mesh = _models[box_key]
	mi.position = -HINGE
	mi.visibility_range_end = 700
	_bed.add_child(mi)
	if not _models.has("轮"): _models["轮"] = _wheel()
	for z: float in AXLES:
		for x: float in [-1.02,1.02]:
			var w := MeshInstance3D.new()
			w.mesh = _models["轮"]
			w.position = Vector3(x,WHEEL,z)
			w.visibility_range_end = 250
			add_child(w)
			_wheels.append(w)
	if not _models.has("堆"): _models["堆"] = mound(Vector2(BED.size.x,BED.size.y)/2,1.0,[Color("a9a398"),Color("8f897e"),Color("bdb6a8")],5)
	_mound.mesh = _models["堆"]
	_mound.position = Vector3(0,1.15,BED.get_center().y)-HINGE
	_bed.add_child(_mound)
	for side: float in [-1,1]:
		_word("限载 %d 吨"%roundi(limit),Vector3(side*1.285,1.62,-3.15),side*PI/2,0.26,self)
		_word("枕川石料",Vector3(side*1.285,1.95,1.2)-HINGE,side*PI/2,0.5,_bed)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = load("res://资源/声音/engine.wav")
	_sound.unit_size = 7
	_sound.max_distance = 110
	_sound.volume_db = -8
	add_child(_sound)
	_dust = preload("res://脚本/火场.gd").puff(Color(0.72,0.66,0.55,0.42),26,1.7,0.8,0.5)
	_dust.position = Vector3(0,0.3,3.6)
	_dust.emitting = false
	add_child(_dust)
	set_load(0)

func _word(words: String, at: Vector3, yaw: float, h: float, parent: Node3D) -> void:
	var l := Label3D.new()
	l.font = FONT
	l.text = words
	l.font_size = 64
	l.outline_size = 0
	l.pixel_size = h/64
	l.modulate = Color("f4f0e4")
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 70
	parent.add_child(l)

static func _body(coat: Color) -> Mesh:
	var s := Shaper.quick()
	var dark := Color("2b2e31")
	s.box(-0.5,0.62,-3.9,0.5,0.95,3.95,Shaper.METAL,dark)
	# 驾驶室
	s.box(-1.24,0.7,-4.1,1.24,1.9,-2.25,Shaper.CAR_PAINT,coat)
	s.box(-1.2,2.86,-3.9,1.2,3.0,-2.25,Shaper.CAR_PAINT,coat)
	s.box(-1.2,1.9,-2.35,1.2,2.9,-2.25,Shaper.CAR_PAINT,coat)
	for x: float in [-1.22,1.12]: s.box(x,1.9,-2.75,x+0.1,2.9,-2.3,Shaper.CAR_PAINT,coat)
	for x: float in [-1.2,1.1]: s.box(x,1.9,-4.0,x+0.1,2.9,-3.9,Shaper.CAR_PAINT,coat)
	s.glass(Vector3(1.1,1.9,-4.02),Vector3(-1.1,1.9,-4.02),Vector3(-1.1,2.86,-3.9),Vector3(1.1,2.86,-3.9),Vector3.FORWARD)
	s.glass(Vector3(-1.22,1.9,-3.95),Vector3(-1.22,1.9,-2.75),Vector3(-1.22,2.86,-2.75),Vector3(-1.22,2.86,-3.9),Vector3.LEFT)
	s.glass(Vector3(1.22,1.9,-2.75),Vector3(1.22,1.9,-3.95),Vector3(1.22,2.86,-3.9),Vector3(1.22,2.86,-2.75),Vector3.RIGHT)
	s.box(-1.26,0.5,-4.2,1.26,0.85,-4.05,Shaper.PAINT,dark)
	s.box(-0.8,1.05,-4.13,0.8,1.6,-4.09,Shaper.PAINT,dark)
	for x: float in [-1.1,0.75]: s.box(x,0.95,-4.14,x+0.35,1.2,-4.09,Shaper.GLOSS,Color("f3efdc"))
	# 防晒檐、双臂外后视镜、分层进气格栅和护灯框
	s.box(-1.24,2.79,-4.16,1.24,2.91,-3.88,Shaper.PLAIN,dark)
	s.box(-1.19,2.91,-4.13,1.19,2.98,-3.86,Shaper.CAR_PAINT,coat)
	s.box(-1.17,1.8,-4.118,1.17,1.91,-4.08,Shaper.PLAIN,dark)
	for j in 5:
		var y := 1.09+j*0.108
		s.box(-0.72,y,-4.152,0.72,y+0.032,-4.12,Shaper.CHROME,Color("a8b3bb"))
	s.box(-0.24,0.58,-4.218,0.24,0.74,-4.198,Shaper.GLOSS,Color("f2b72d"))
	for d: float in [-1,1]:
		var x := d*1.405
		s.path([Vector3(d*1.15,2.74,-3.94),Vector3(x,2.68,-3.94),Vector3(x,1.91,-3.94),Vector3(d*1.19,1.84,-3.94)],0.026,8,Shaper.METAL,dark)
		s.box(x-0.105,2.06,-4.02,x+0.105,2.53,-3.885,Shaper.PLAIN,dark)
		s.box(x-0.085,2.09,-3.884,x+0.085,2.5,-3.875,Shaper.CHROME,Color("94acbe"))
		var lamp := d*0.945
		s.box(lamp-0.22,0.88,-4.128,lamp+0.22,1.32,-4.09,Shaper.PLAIN,dark)
		s.box(lamp-0.18,1.225,-4.14,lamp+0.18,1.283,-4.116,Shaper.GLOSS,Color("ff9828"))
		for i in 2:
			var lens := Vector3(lamp-0.088+0.176*i,1.074,-4.142)
			s.tube(lens,lens+Vector3.FORWARD*0.025,0.087,0.07,12,Shaper.CHROME,Color.WHITE,true,Shaper.GLOSS,Color("afc9d8"))
		for j in 2:
			var y := 0.42+j*0.22
			s.box(d*1.12-0.16,y,-2.37,d*1.12+0.16,y+0.05,-1.81,Shaper.METAL,dark)
	# 坐着的司机
	s.box(-0.72,1.5,-3.1,-0.22,2.2,-2.8,Shaper.CLOTH,Color("46553f"))
	s.ell(Vector3(-0.47,2.42,-2.98),Vector3(0.13,0.17,0.15),12,8,Shaper.PLAIN,Color("c99a77"))
	s.ell(Vector3(-0.47,2.5,-2.96),Vector3(0.145,0.13,0.165),12,6,Shaper.PLAIN,Color("1d1a18"))
	for z: float in [1.55,2.85]:
		for x: float in [-1.22,0.8]: s.box(x,0.96,z-0.6,x+0.42,1.0,z+0.6,Shaper.PLAIN,dark)
	for x: float in [-1.15,0.95]: s.box(x,0.8,3.98,x+0.2,0.94,4.02,Shaper.GLOSS,Color("c4231c"))
	s.tube(Vector3(0,0.95,-1.2),Vector3(0,1.0,-1.2),0.16,0.16,12,Shaper.METAL,dark,true)
	return s.mesh()

static func _box(coat: Color) -> Mesh:
	var s := Shaper.quick()
	# 货厢：前板、两边带加强筋、后挡板
	var steel := coat.darkened(0.12)
	s.box(-1.25,1.0,-1.7,1.25,1.12,3.95,Shaper.METAL,steel)
	s.box(-1.25,1.0,-1.75,1.25,2.85,-1.55,Shaper.METAL,steel)
	s.box(-1.25,1.0,3.88,1.25,2.4,4.0,Shaper.METAL,steel)
	for x: float in [-1.25,1.17]:
		s.box(x,1.0,-1.7,x+0.08,RIM,3.95,Shaper.METAL,steel)
		for k in 7:
			var z := -1.5+k*0.86
			if z>0.0 and z<2.4: continue   # 当中空着写字
			s.box(x-0.03 if x<0 else x+0.08,1.05,z,x if x<0 else x+0.11,RIM,z+0.1,Shaper.METAL,steel.darkened(0.15))
	return s.mesh()

static func _wheel() -> Mesh:
	var s := Shaper.quick()
	s.tube(Vector3(-0.16,0,0),Vector3(0.16,0,0),WHEEL,WHEEL,20,Shaper.PLAIN,Color("222224"),true)
	s.tube(Vector3(-0.17,0,0),Vector3(0.17,0,0),0.27,0.27,12,Shaper.METAL,Color("a9adaf"),true)
	for k in 5: s.box(-0.18,cos(k*TAU/5)*0.17-0.03,sin(k*TAU/5)*0.17-0.03,0.18,cos(k*TAU/5)*0.17+0.03,sin(k*TAU/5)*0.17+0.03,Shaper.METAL,Color("55595c"))
	return s.mesh()

## 一堆碎料：half 是半宽半深，h 多高，带棱角。煤堆、石堆、车厢里的都用它
static func mound(half: Vector2, h: float, tones: Array, seed_ := 1, n := 18) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var g := PackedVector3Array()
	for j in n+1:
		for i in n+1:
			var u := Vector2(i,j)/n*2-Vector2.ONE
			var r := maxf(u.length(),maxf(absf(u.x),absf(u.y))*0.93)
			var y := h*clampf((1.0-r)*1.25,0,1)*(1.0-0.12*r)
			if i>0 and j>0 and i<n and j<n:
				y += rng.randf_range(-0.05,0.07)*minf(h,2.5)*smoothstep(1.0,0.7,r)
				u += Vector2(rng.randf_range(-0.3,0.3),rng.randf_range(-0.3,0.3))/n
			g.append(Vector3(u.x*half.x,maxf(0,y),u.y*half.y))
	var p := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	for j in n:
		for i in n:
			var a := j*(n+1)+i
			for t: Array in [[a,a+1,a+n+2],[a,a+n+2,a+n+1]]:
				var normal: Vector3 = (g[t[2]]-g[t[0]]).cross(g[t[1]]-g[t[0]])
				if normal.length()<0.00001 or maxf(g[t[0]].y,maxf(g[t[1]].y,g[t[2]].y))<=0.0: continue
				var tone: Color = tones[rng.randi()%tones.size()]
				for k: int in t:
					p.append(g[k])
					ns.append(normal.normalized())
					cs.append(tone.srgb_to_linear()*0.66)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = p
	out[Mesh.ARRAY_NORMAL] = ns
	out[Mesh.ARRAY_COLOR] = cs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
	m.surface_set_material(0,Rock.skin())
	return m

func set_load(v: float) -> void:
	load_t = maxf(0,v)
	_mound.visible = load_t>0.2
	_mound.scale = Vector3(1,clampf(load_t/18.0,0.05,2.1),1)

func set_tilt(v: float) -> void:
	tilt = clampf(v,0,1)
	_bed.rotation.x = tilt*0.82

## 货厢后沿在哪，世界坐标，料从这儿滑下去
func tail() -> Vector3: return _bed.to_global(Vector3(0,0.15,0.35))

## 照这些点开，点是父节点的坐标。从头开始，开到 to 米停下
func route(points: Array, to := INF) -> void:
	road = Curve3D.new()
	road.bake_interval = 0.5
	for i in points.size():
		var before: Vector3 = points[maxi(0,i-1)]
		var after: Vector3 = points[mini(points.size()-1,i+1)]
		var pull := (after-before)/6.0
		road.add_point(points[i],-pull,pull)
	along = 0
	goal = minf(to,road.get_baked_length())
	_place()

func length() -> float: return road.get_baked_length()
func offset(at: Vector3) -> float: return road.get_closest_offset(at)
func there() -> bool: return along>=goal-0.12

func _place() -> void:
	var here := road.sample_baked(along,true)
	var a := road.sample_baked(maxf(0,along-2.2),true)
	var b := road.sample_baked(minf(length(),along+2.2),true)
	var d := b-a
	position = here
	if d.length()>0.1: rotation.y = atan2(-d.x,-d.z)+(PI if back else 0.0)

## 往前开一步。pace 是最快多少米每秒
func roll(dt: float, pace: float) -> void:
	var left := goal-along
	var want := 0.0 if held else minf(pace,maxf(0.25,sqrt(maxf(0,left)*2.4)))
	speed = move_toward(speed,want,(4.5 if want<speed else 1.6)*dt)
	if left<0.1: speed = 0
	along = minf(goal,along+speed*dt)
	if speed>0:
		_place()
		for w in _wheels: w.rotate_x((speed if back else -speed)*dt/WHEEL)

func hum(on: bool, dry := 0.0) -> void:
	if on!=_sound.playing: _sound.playing = on
	_sound.pitch_scale = 0.62+speed*0.035
	_dust.emitting = on and dry>0.25 and speed>1.5

## 在车厢里没有，p 是世界坐标
func over_bed(p: Vector3) -> bool:
	var q := to_local(p)
	return BED.grow(0.25).has_point(Vector2(q.x,q.z)) and q.y>RIM-0.7
