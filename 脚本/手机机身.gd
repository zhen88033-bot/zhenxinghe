extends Node3D
## 手里那台手机的实物：金属中框、玻璃、镜头、侧键，还有托着它的左手。原点在机身正中，屏幕朝 +Z，单位是米。
## 挂在镜头下面，按镜头视角算自己该离眼睛多远，所以不管视野开多大，屏幕在画面里都一样大。
## 屏幕上的画面不贴在模型上：那样会被曝光、超分弄糊。这里只算屏幕四边落在画面哪儿，由 手机.gd 画上去。
const Figure := preload("res://脚本/人物造型.gd")
const W := 0.0724
const H := 0.1525
const D := 0.0084
const LIP := 0.0012                         # 中框倒角
const SHOW := Vector2(0.0688,0.1489)        # 亮着的那块
const CORNER := 0.0112
const LAYER := 1<<17                        # 拍照时这一层不拍，免得把手机自己拍进去
const TIP := "指尖"
## 姿势：[机身占画面高度几成, 中心横着在哪, 竖着在哪, 转角]
const POSES := {
	"收": [0.80,0.72,1.75,Vector3(-0.9,0.15,0.1)],
	"看": [0.86,0.685,0.485,Vector3(-0.02,0.025,0)],
	"中": [0.86,0.5,0.485,Vector3(-0.03,0,0)],
	"拍": [0.86,0.5,0.485,Vector3.ZERO],
	"低": [0.56,0.80,0.69,Vector3(-0.20,0.20,-0.04)],
}
static var _meshes := {}
var stance := "收"
var now := [0.80,0.72,1.75,Vector3(-0.9,0.15,0.1)]
var sway := Vector2.ZERO
var shell := MeshInstance3D.new()
var palm := MeshInstance3D.new()
var tips := MeshInstance3D.new()
var arm := MeshInstance3D.new()
var glow := OmniLight3D.new()
var torch := SpotLight3D.new()
var _dressed := []

func _init() -> void:
	name = "手里的手机"
	for part in [shell,palm,tips,arm]:
		part.layers = LAYER
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	shell.mesh = model(false)
	torch.light_cull_mask &= ~LAYER   # 手电朝前照，照不着自己的手
	glow.omni_range = 0.7
	glow.light_energy = 0.0
	glow.light_color = Color(0.86,0.92,1.0)
	glow.position = Vector3(0,0,0.09)
	add_child(glow)
	hide()

## 站得稳的那一下：不用等动画，直接摆好（测试、截图用）
func settle() -> void: now = POSES[stance].duplicate()

func gone() -> bool: return stance=="收" and now[2]>1.55

func move(dt: float) -> void:
	var k := 1-exp(-dt*(13.0 if stance!="收" else 9.0))
	var to: Array = POSES[stance]
	for i in 4: now[i] = lerp(now[i],to[i],k)

## 摆到镜头前。size 是画面大小（界面用的单位）
func place(fov: float, size: Vector2, safe := Rect2()) -> void:
	var t := tan(deg_to_rad(fov)/2)
	if not safe.has_area(): safe = Rect2(Vector2.ZERO,size)
	var d: float = H/(now[0]*2*t*safe.size.y/size.y)
	var center := (safe.position+Vector2(now[1],now[2])*safe.size)/size
	position = Vector3(((center.x-0.5)*size.x/size.y*2+sway.x)*d*t,(1-center.y*2+sway.y)*d*t,-d)
	rotation = now[3]

## 屏幕上 uv（0 到 1，左上角起）落在画面哪儿
func to_view(uv: Vector2, fov: float, size: Vector2) -> Vector2:
	var p := transform*Vector3((uv.x-0.5)*SHOW.x,(0.5-uv.y)*SHOW.y,D/2)
	var k := size.y/2/tan(deg_to_rad(fov)/2)/maxf(0.01,-p.z)
	return size/2+Vector2(p.x,-p.y)*k

## 画面上的点按在屏幕的哪儿
func to_screen(at: Vector2, fov: float, size: Vector2) -> Vector2:
	var t := tan(deg_to_rad(fov)/2)
	var ray := Vector3((at.x-size.x/2)/(size.y/2)*t,-(at.y-size.y/2)/(size.y/2)*t,-1)
	var back := transform.affine_inverse()
	var from := back.origin
	var dir := back.basis*ray
	if absf(dir.z)<1e-6: return Vector2(-9,-9)
	var hit := from+dir*((D/2-from.z)/dir.z)
	return Vector2(hit.x/SHOW.x+0.5,0.5-hit.y/SHOW.y)

## 取景时机身中间是空的，从屏幕里直接看见前头
func open_back(on: bool) -> void:
	shell.mesh = model(on)
	palm.visible = not on
	tips.scale.x = 1.18 if on else 1.0   # 指头往外挪一点，别伸进取景框

func dress(skin: Color, coat: Color) -> void:
	if _dressed==[skin,coat]: return
	_dressed = [skin,coat]
	skin = Color(skin.r*0.90,skin.g*0.82,skin.b*0.78)   # 离眼睛近，照原色会晒得发白
	var f := Figure.new()   # 手机背后的手掌和手指根，取景时藏起来
	f.ell(Vector3(-0.006,-0.044,-0.021),Vector3(0.036,0.040,0.013),18,10,Figure.SKIN,skin)
	for i in 4:
		var y := -0.006-i*0.0185
		_finger(f,[Vector3(0.012,y-0.006,-0.018),Vector3(0.030,y-0.002,-0.015),Vector3(0.0400,y,-0.0095)],0.0076,0.0070,skin)
	palm.mesh = f.mesh()
	f = Figure.new()        # 扣在两边的指尖和拇指
	for i in 4:
		var y := -0.006-i*0.0185
		_finger(f,[Vector3(0.0400,y,-0.0095),Vector3(0.0424,y+0.0005,-0.003),Vector3(0.0410,y+0.001,0.0030)],0.0068,0.0056,skin)
	_finger(f,[Vector3(-0.034,-0.080,-0.020),Vector3(-0.0435,-0.052,-0.010),Vector3(-0.0452,-0.024,-0.002),Vector3(-0.0425,0.002,0.0035)],0.0108,0.0068,skin)
	tips.mesh = f.mesh()
	f = Figure.new()        # 手腕、袖口
	f.tube(Vector3(-0.010,-0.078,-0.024),Vector3(-0.040,-0.175,-0.044),0.0275,0.0265,16,Figure.SKIN,skin)
	f.tube(Vector3(-0.034,-0.150,-0.040),Vector3(-0.039,-0.165,-0.043),0.0345,0.0350,18,Figure.CLOTH,coat.darkened(0.28),true)
	f.tube(Vector3(-0.038,-0.162,-0.042),Vector3(-0.115,-0.400,-0.095),0.0365,0.0500,18,Figure.CLOTH,coat)
	arm.mesh = f.mesh()

## 一节一节的手指，关节和指尖都是圆的
static func _finger(f: Figure, points: Array, r0: float, r1: float, skin: Color) -> void:
	var n := points.size()-1
	for i in n+1:
		var r := lerpf(r0,r1,float(i)/n)
		f.ell(points[i],Vector3.ONE*r,16,10,Figure.SKIN,skin)
		if i<n: f.tube(points[i],points[i+1],r,lerpf(r0,r1,float(i+1)/n),16,Figure.SKIN,skin)

# ───────── 机身网格 ─────────
static func _ring(inset: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var r := CORNER-inset
	for q in 4:
		var c := Vector2([1,-1,-1,1][q]*(W/2-CORNER),[1,1,-1,-1][q]*(H/2-CORNER))
		for i in 9: out.append(c+Vector2.from_angle((q+i/8.0)*PI/2)*r)
	return out

static func _paint(color: Color, metal: float, rough: float, shine := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if shine>0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = shine
	return m

static func _fan(ring: PackedVector2Array, z: float, front: bool) -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		s.set_normal(Vector3(0,0,1 if front else -1))
		for p in [Vector2.ZERO,b,a] if front else [Vector2.ZERO,a,b]:
			s.set_uv(Vector2(p.x/W+0.5,0.5-p.y/H))
			s.add_vertex(Vector3(p.x,p.y,z))
	return s

static func _band(s: SurfaceTool, a: PackedVector2Array, za: float, b: PackedVector2Array, zb: float, na: Callable, nb: Callable) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		for q in [[a,za,i,na],[b,zb,j,nb],[b,zb,i,nb],[a,za,i,na],[a,za,j,na],[b,zb,j,nb]]:
			s.set_normal(q[3].call(q[2]))
			s.add_vertex(Vector3(q[0][q[2]].x,q[0][q[2]].y,q[1]))

static func _slab(m: ArrayMesh, at: Vector3, size: Vector3, mat: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	var s := SurfaceTool.new()
	s.append_from(box,0,Transform3D(Basis.IDENTITY,at))
	s.set_material(mat)
	s.commit(m)

## hollow：前后都空着，只剩一圈框，取景用
static func model(hollow: bool) -> ArrayMesh:
	if _meshes.has(hollow): return _meshes[hollow]
	var m := ArrayMesh.new()
	var metal := _paint(Color("39434f"),0.85,0.34)
	var glass := _paint(Color("050608"),0.0,0.12)
	var back := _paint(Color("27405a"),0.25,0.30)
	var outer := _ring(0)
	var inner := _ring(LIP)
	var lit := _ring((W-SHOW.x)/2)
	var side := func(i: int) -> Vector3:
		var v := Vector2.from_angle((i/9+(i%9)/8.0)*PI/2)
		return Vector3(v.x,v.y,0)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	_band(s,inner,D/2,outer,D/2-LIP,func(i): return (side.call(i)+Vector3.BACK).normalized(),side)
	_band(s,outer,D/2-LIP,outer,LIP-D/2,side,side)
	_band(s,outer,LIP-D/2,inner,-D/2,side,func(i): return (side.call(i)+Vector3.FORWARD).normalized())
	s.set_material(metal)
	s.commit(m)
	s = SurfaceTool.new()   # 屏幕四周那圈黑边
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ahead := func(_i): return Vector3.BACK
	_band(s,lit,D/2,inner,D/2,ahead,ahead)
	s.set_material(glass)
	s.commit(m)
	_slab(m,Vector3(W/2+0.0003,0.022,0),Vector3(0.0010,0.013,0.0030),metal)
	for y: float in [0.034,0.020]: _slab(m,Vector3(-W/2-0.0003,y,0),Vector3(0.0010,0.010,0.0030),metal)
	if not hollow:
		s = _fan(lit,D/2-0.0001,true)
		s.set_material(glass)
		s.commit(m)
		s = _fan(inner,-D/2,false)
		s.set_material(back)
		s.commit(m)
		_slab(m,Vector3(0.016,0.053,-D/2-0.0009),Vector3(0.031,0.034,0.0018),metal)
		for q in [Vector2(0.0085,0.0605),Vector2(0.0085,0.0455),Vector2(0.0235,0.0530)]:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.0055
			tube.bottom_radius = 0.0055
			tube.height = 0.0012
			tube.radial_segments = 20
			tube.rings = 0
			s = SurfaceTool.new()
			s.append_from(tube,0,Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(q.x,q.y,-D/2-0.0022)))
			s.set_material(glass)
			s.commit(m)
	_meshes[hollow] = m
	return m

## 别人手里的手机：同一副机身，屏幕上亮着一页字
static func other() -> Node3D:
	var n := MeshInstance3D.new()
	n.mesh = model(false)
	if not _meshes.has("屏"):
		var img := Image.create(48,104,false,Image.FORMAT_RGB8)
		img.fill(Color("eef1f6"))
		img.fill_rect(Rect2i(0,0,48,12),Color("2f7de0"))
		for i in 6:
			var mine := i%3==1
			img.fill_rect(Rect2i(18 if mine else 4,18+i*13,26 if mine else 22+i%2*8,9),Color("8fdc7a") if mine else Color.WHITE)
		var quad := QuadMesh.new()
		quad.size = SHOW-Vector2.ONE*0.002
		var mat := _paint(Color.WHITE,0.0,0.2)
		mat.albedo_texture = ImageTexture.create_from_image(img)
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission = Color.BLACK
		mat.emission_energy_multiplier = 0.55
		quad.material = mat
		_meshes["屏"] = quad
	var face := MeshInstance3D.new()
	face.mesh = _meshes["屏"]
	face.position.z = D/2+0.0002
	n.add_child(face)
	return n
