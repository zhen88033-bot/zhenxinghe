extends Node3D
## 一处着火的地方：烧着的东西和上面的一团团火。火自己会旺、会往旁边窜，水浇到哪团哪团小下去；没浇透的过一会儿又着起来。
## 原点在地面。消防站.gd 摆它、每步叫 tick，水枪.gd 的水珠叫 splash。
const Models := preload("res://脚本/街景造型.gd")
const Sound := preload("res://脚本/东院生气.gd")
const Bikes := preload("res://脚本/两轮车.gd")
const Office := preload("res://脚本/写字楼陈设.gd")
const FLAME := preload("res://着色器/火焰.gdshader")
const DARK := Color("33393d")
const REACH := 1.7       # 火能窜多远
const WET := 3.5         # 浇过的地方多久不会再着
## 烧的东西 -> 火头在哪、多大
const KINDS := {
	"垃圾桶": [[-0.95,0.95,0,1.1],[-0.3,0.95,0,1.2],[0.35,0.95,0,1.1],[1.0,0.95,0,1.0],[1.7,0.3,0.4,0.9],[-1.7,0.25,0.3,0.9]],
	"纸箱": [[-1.1,0.9,0,1.3],[0,1.4,-0.1,1.5],[1.1,0.8,0.1,1.3],[-0.6,0.5,0.8,1.0],[0.6,0.5,0.8,1.0],[1.9,0.25,0.5,0.9],[-1.9,0.25,0.4,0.9]],
	"轿车": [[0,0.95,-1.7,1.6],[0.5,0.95,-1.1,1.3],[-0.5,0.95,-1.1,1.3],[0,1.4,-0.2,1.4],[0,1.4,0.7,1.3],[0.8,0.3,-1.5,1.0],[-0.8,0.3,-1.5,1.0],[0,1.0,1.8,1.2]],
	"小吃摊": [[-1.0,1.0,0.5,1.2],[0,1.0,0.5,1.4],[1.0,1.0,0.5,1.2],[-0.8,2.45,0,1.4],[0.8,2.45,0,1.4],[0,2.45,0,1.5],[1.4,0.3,1.0,0.9]],
	# 下面三样在屋里烧，火苗矮些，不顶到天花板
	"货堆": [[-0.32,0.45,0.05,0.9],[0.3,0.5,0.05,1.0],[0,0.85,-0.05,1.05],[0.12,0.25,0.4,0.8],[-0.2,0.25,-0.35,0.8]],
	"电动车": [[0,0.5,0.15,1.0],[0,0.55,-0.35,0.9],[0,0.35,0.55,0.9],[0.05,0.15,-0.05,0.9],[0,0.8,0.1,0.9]],
	"沙发": [[-0.55,0.45,0,1.1],[0,0.45,0,1.2],[0.55,0.45,0,1.1],[-0.3,0.7,-0.25,1.1],[0.35,0.7,-0.25,1.1],[0,0.15,0.45,0.8]],
	"油盆": [[-0.7,0.35,0,1.3],[0.7,0.35,0,1.3],[0,0.35,-0.6,1.3],[0,0.35,0.6,1.3],[0,0.35,0,1.6]]}

class Cell:
	var at: Vector3
	var size := 1.0
	var heat := 0.0
	var wet := 0.0
	var node: MeshInstance3D

var kind := "垃圾桶"
var cells: Array[Cell] = []
var out := false         # 全灭了
var burnt := 0.0         # 烧黑了几成
var age := 0.0
var _smoke: CPUParticles3D
var _steam: CPUParticles3D
var _vent: CPUParticles3D   # 屋里着火时从门口冒出去的烟
var _light: OmniLight3D
var _crackle: AudioStreamPlayer3D
var _shown: Array[MeshInstance3D] = []
var _char: StandardMaterial3D
var _hiss := 0.0
var _bright := 5.0

static var _quad: QuadMesh
static var _dot: Texture2D
static var _fire_sound: AudioStreamWAV

static func soft() -> Texture2D:
	if not _dot:
		var g := Gradient.new()
		g.set_color(0,Color.WHITE)
		g.set_color(1,Color(1,1,1,0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5,0.5)
		t.fill_to = Vector2(0.5,0.0)
		t.width = 64
		t.height = 64
		_dot = t
	return _dot

## 一缕烟或者水汽
static func puff(tint: Color, amount: int, life: float, size: float, rise: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE*size
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft()
	q.material = m
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 14
	p.initial_velocity_min = rise*0.7
	p.initial_velocity_max = rise*1.2
	p.gravity = Vector3(0.25,0.3,0.1)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.8
	var grow := Curve.new()
	grow.max_value = 4.0
	grow.add_point(Vector2(0,0.6))
	grow.add_point(Vector2(1,3.4))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0,Color(tint,0))
	fade.set_color(1,Color(tint.lightened(0.25),0))
	fade.add_point(0.18,tint)
	p.color_ramp = fade
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func build(what: String) -> void:
	kind = what
	name = "火场"
	call("_"+what)
	if not _quad:
		_quad = QuadMesh.new()
		_quad.size = Vector2(1.5,1.9)
		_quad.center_offset = Vector3(0,0.85,0)
		var m := ShaderMaterial.new()
		m.shader = FLAME
		_quad.material = m
	for q in KINDS[what]:
		var c := Cell.new()
		c.at = Vector3(q[0],q[1],q[2])
		c.size = q[3]
		c.node = MeshInstance3D.new()
		c.node.mesh = _quad
		c.node.position = c.at
		c.node.custom_aabb = AABB(Vector3(-1.5,-0.5,-1.5),Vector3(3,3.5,3))
		c.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.node.set_instance_shader_parameter("seed",cells.size()*0.618)
		add_child(c.node)
		c.node.hide()
		cells.append(c)
	_smoke = puff(Color(0.12,0.12,0.13,0.42),50,5.5,1.0,2.4)
	_smoke.position.y = 2.1
	_smoke.preprocess = 3.0
	add_child(_smoke)
	_steam = puff(Color(0.92,0.94,0.96,0.3),22,1.5,0.55,1.6)
	_steam.position.y = 0.8
	add_child(_steam)
	_light = OmniLight3D.new()
	_light.light_color = Color("ff8a3c")
	_light.omni_range = 15
	_light.position.y = 2.2
	_light.light_energy = 0
	add_child(_light)
	_crackle = AudioStreamPlayer3D.new()
	_crackle.stream = _burning()
	_crackle.unit_size = 7
	_crackle.max_distance = 90
	_crackle.position.y = 1
	add_child(_crackle)
	_char = StandardMaterial3D.new()
	_char.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_char.albedo_color = Color(0.03,0.028,0.026,0)
	_char.roughness = 1
	for g in _shown: g.material_overlay = _char

static func _burning() -> AudioStreamWAV:
	if _fire_sound: return _fire_sound
	var rng := RandomNumberGenerator.new()
	rng.seed = 119
	var rate := 16000
	var out_ := PackedFloat32Array()
	var low := 0.0
	var pop := 0.0
	for i in 3*rate:
		low = lerpf(low,rng.randf_range(-1,1),0.05)
		if rng.randf()<0.0011: pop = rng.randf_range(0.3,1.0)
		pop *= 0.988
		out_.append(low*2.0+rng.randf_range(-1,1)*pop*0.8)
	_fire_sound = Sound._pack(out_,rate,true)
	return _fire_sound

## 在屋里烧：烟升到天花板就散，再从门头上滚出去。door 是门口上沿，out 是往外的方向，都是火场自己的坐标
func enclose(door: Vector3, out_: Vector3) -> void:
	_smoke.lifetime = 1.3
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 1.0
	_smoke.gravity = Vector3.ZERO
	_smoke.emission_sphere_radius = 0.35
	_smoke.scale_amount_max = 0.6
	_smoke.scale_amount_min = 0.4
	_smoke.position.y = 1.2
	_smoke.color_ramp.set_color(1,Color(0.05,0.048,0.046,0.7))
	_light.omni_range = 7
	_light.position.y = 1.5
	_bright = 3.0
	_vent = puff(Color(0.035,0.033,0.032,0.85),110,4.5,1.0,1.6)      # 白天亮，烟要浓才看得见
	_vent.color_ramp.add_point(0.55,Color(0.06,0.058,0.056,0.6))
	_vent.position = door
	_vent.direction = (out_+Vector3.UP*1.3).normalized()
	_vent.emission_sphere_radius = 0.3
	_vent.preprocess = 3.0
	add_child(_vent)

## 点着：先从头几个火头烧起来
func ignite(n := 3) -> void:
	out = false
	for i in cells.size():
		cells[i].wet = 0
		cells[i].heat = 0.7 if i<n else 0.0
	_show()
	_crackle.play()

func left() -> float:
	var sum := 0.0
	for c in cells: sum += c.heat
	return sum/cells.size()

## 火苗离 p（世界坐标）最近有多远，全灭了是 INF
func nearest(p: Vector3) -> float:
	var q := to_local(p)
	var best := INF
	for c in cells: if c.heat>0.12: best = minf(best,Vector2(q.x-c.at.x,q.z-c.at.z).length())
	return best

func tick(dt: float) -> void:
	_hiss = maxf(0,_hiss-dt)
	_steam.emitting = _hiss>0
	if out: return
	age += dt
	var next := PackedFloat32Array()
	for c in cells:
		var gain := 0.0
		if c.wet<=0:
			if c.heat>0.03: gain = 0.05
			for o in cells:
				if o!=c and o.heat>0.45 and o.at.distance_to(c.at)<REACH: gain += 0.02
		next.append(minf(1,c.heat+gain*dt))
	for i in cells.size():
		cells[i].heat = next[i]
		cells[i].wet = maxf(0,cells[i].wet-dt)
	burnt = minf(1,burnt+left()*dt*0.06)
	_show()

func _show() -> void:
	var sum := left()
	for c in cells:
		c.node.visible = c.heat>0.02
		if c.node.visible: c.node.set_instance_shader_parameter("heat",c.heat*c.size)
	_smoke.emitting = sum>0.02
	_smoke.color = Color(1,1,1,clampf(sum*1.8,0.2,1))
	if _vent:
		_vent.emitting = _smoke.emitting
		_vent.color = _smoke.color
	_light.light_energy = sum*_bright*(0.85+0.15*sin(age*17)*sin(age*7.3))
	_crackle.volume_db = lerpf(-26,-4,minf(1,sum*1.5))
	_char.albedo_color.a = burnt*0.78

## 一颗水珠从 a 飞到 b（世界坐标），碰着火头就浇下去一点。返回浇没浇着
func splash(a: Vector3, b: Vector3, power: float) -> bool:
	if out: return false
	var p := to_local(a)
	var q := to_local(b)
	for c in cells:
		if c.heat<=0: continue
		var mid := c.at+Vector3.UP*0.35*c.size
		if Geometry3D.get_closest_point_to_segment(mid,p,q).distance_to(mid)>0.62*c.size: continue
		c.heat = maxf(0,c.heat-power)
		if c.heat<0.06: c.heat = 0
		c.wet = WET
		_hiss = 0.8
		_steam.position = c.at
		if cells.all(func(o: Cell) -> bool: return o.heat<=0): _finish()
		return true
	return false

func _finish() -> void:
	out = true
	_show()
	_light.light_energy = 0
	_crackle.stop()

## 自己灭（别的队来扑了、盖上盖子）
func quench() -> void:
	for c in cells: c.heat = 0
	_finish()

# ───────── 烧着的东西 ─────────
func _put(s: Shaper) -> void:
	var mi := s.build(kind)
	add_child(mi)
	_shown.append(mi)

func _垃圾桶() -> void:
	var s := Shaper.quick(3)
	for i in 4:
		var x := -0.95+i*0.65
		s.solid_box(x-0.27,0,-0.3,x+0.27,0.92,0.3,Shaper.PAINT,[Color("2b6cb0"),Color("3d8b4f"),Color("a83232"),Color("5d6268")][i])
		s.push(Transform3D(Basis(Vector3.RIGHT,-0.9),Vector3(x,0.92,-0.3)))
		s.box(-0.29,0,0,0.29,0.05,0.62,Shaper.PAINT,DARK)
		s.pop()
	for i in 9: s.ell(Vector3(s.rnd(-2,2),0.12,s.rnd(0.35,0.75)),Vector3(0.2,0.14,0.17),8,5,Shaper.CLOTH,s.vary(Color("4c4a46"),0.3),0.2)
	_put(s)

func _货堆() -> void:
	var s := Shaper.quick(6)
	for q in [[-0.3,0,0,0.27],[0.29,0,0.03,0.28],[0,0.47,-0.03,0.25],[0.1,0,0.42,0.17]]:
		var r: float = q[3]
		s.at(q[0],q[1],q[2],s.rnd(-0.12,0.12))
		s.solid_box(-r,0,-r*0.8,r,r*1.7,r*0.8,Shaper.PAINT,s.vary(Color("b98f5c"),0.12))
		s.box(-r-0.002,r*1.2,-0.03,r+0.002,r*1.705,0.03,Shaper.PAINT,Color("d9c08a"))
		s.pop()
	_put(s)

# 楼道窄，不加碰撞，免得把人堵在里头出不来
func _电动车() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Bikes.machine("踏板")
	mi.set_instance_shader_parameter("coat",Color("b23a34"))
	add_child(mi)
	_shown.append(mi)

# 套在大堂原来那张沙发外头，略大一圈，烧黑了看得见
func _沙发() -> void:
	var s := Shaper.new(8)
	s.push(Transform3D(Basis.from_scale(Vector3.ONE*1.02),Vector3.ZERO))
	Office.sofa(s,1.7,Color("5b6a70"))
	s.pop()
	var mi := Office.build(s,"沙发")
	add_child(mi)
	for g in [mi]+mi.find_children("*","MeshInstance3D",true,false): if g is MeshInstance3D: _shown.append(g)

func _纸箱() -> void:
	var s := Shaper.quick(5)
	for q in [[-1.1,0,0,0.5],[0,0,-0.1,0.55],[1.1,0,0.1,0.5],[-0.5,0.95,-0.1,0.42],[0.5,0.95,0,0.4],[-0.6,0,0.85,0.32],[0.6,0,0.85,0.3]]:
		var r: float = q[3]
		s.at(q[0],q[1],q[2],s.rnd(-0.15,0.15))
		s.solid_box(-r,0,-r*0.9,r,r*1.7,r*0.9,Shaper.PAINT,s.vary(Color("b98f5c"),0.12))
		s.box(-r-0.002,r*1.2,-0.04,r+0.002,r*1.705,0.04,Shaper.PAINT,Color("d9c08a"))
		s.pop()
	_put(s)

func _轿车() -> void:
	var mi := MeshInstance3D.new()
	var model := Models.Vehicle.model("轿车")
	mi.mesh = model.mesh
	mi.set_instance_shader_parameter("coat",Color("8d949b"))
	add_child(mi)
	_shown.append(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	# 照车形分两块：车身到引擎盖那么高，中间一截车厢。整个做成一个高盒子，引擎盖上的火就埋在里头，水浇不着
	for q in [[0.05,0.88,-model.half,model.half],[0.88,1.42,-0.7,1.4]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(model.wide*2,q[1]-q[0],q[3]-q[2])
		cs.shape = box
		cs.position = Vector3(0,(q[0]+q[1])/2,(q[2]+q[3])/2)
		body.add_child(cs)
	add_child(body)

func _小吃摊() -> void:
	var stall := Models.stall("烤冷面",Color("b8582c"))
	add_child(stall)
	if stall is MeshInstance3D: _shown.append(stall)

func _油盆() -> void:
	var s := Shaper.quick(7)
	s.box(-1.35,0,-1.0,1.35,0.06,1.0,Shaper.METAL,Color("4b4540"))
	for z: float in [-1.0,0.94]: s.solid_box(-1.35,0,z,1.35,0.3,z+0.06,Shaper.METAL,Color("6a5a4c"))
	for x: float in [-1.35,1.29]: s.solid_box(x,0,-1.0,x+0.06,0.3,1.0,Shaper.METAL,Color("6a5a4c"))
	s.box(-1.29,0.06,-0.94,1.29,0.14,0.94,Shaper.GLOSS,Color("1c1a18"))
	_put(s)
