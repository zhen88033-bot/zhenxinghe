extends Trike
## 环卫班的三轮车：物件/三轮车.tscn 那辆改成橘红色，加高车斗，后头挂着扫帚和铁锹。车头朝 +X，车斗在 x -1.5 到 0.06。
const Tool := preload("res://脚本/手上动作/扫铲.gd")
const FONT := preload("res://资源/字体.tres")
const FULL := 130          # 装多少样算满
const TAIL := Vector3(-1.75,0,0)   # 车尾，挂桶、倒锹都在这儿

var allowed := Callable()  # 不许骑时返回为什么，许骑返回空串
var cargo_count := 0       # 车斗里装了多少样
var snowy := false
var hung := {}             # 挂在车上的扫帚、铁锹
var _mound := MeshInstance3D.new()
var _shown := -1.0
static var _coat := {}

static func make() -> CharacterBody3D:
	var t: CharacterBody3D = load("res://物件/三轮车.tscn").instantiate()
	t.set_script(load("res://脚本/环卫三轮.gd"))
	t.name = "环卫三轮车"
	t.model = "环卫三轮车"
	return t

## 蓝漆换成橘红
static func _repaint(mesh: ArrayMesh) -> ArrayMesh:
	if _coat.has(mesh): return _coat[mesh]
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i)
		var tones = a[Mesh.ARRAY_COLOR]
		if tones:
			for k in tones.size():
				var c: Color = tones[k]
				if c.h>0.5 and c.h<0.72 and c.s>0.4: tones[k] = Color.from_hsv(0.055,minf(1,c.s*1.05),minf(1,c.v*1.7),c.a)
			a[Mesh.ARRAY_COLOR] = tones
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},mesh.surface_get_format(i) & 0x1ffe000)   # 只留自定义通道的格式
		out.surface_set_material(i,mesh.surface_get_material(i))
	_coat[mesh] = out
	return out

func _ready() -> void:
	super()
	$车架/车身.mesh = _repaint($车架/车身.mesh)
	$车架/车把.mesh = _repaint($车架/车把.mesh)
	var s := Shaper.quick()
	for z: float in [-0.6,0.57]: s.box(-1.5,0.98,z,0.06,1.34,z+0.03,Shaper.METAL,Tool.ORANGE)
	s.box(0.03,0.98,-0.57,0.06,1.34,0.57,Shaper.METAL,Tool.ORANGE)
	for z: float in [-0.6,0.57]:
		s.box(-1.52,1.33,z-0.01,0.08,1.37,z+0.04,Shaper.METAL,Color("f2f0ea"))
		s.box(-1.5,1.08,z-0.004,0.06,1.13,z+0.034,Shaper.PLAIN,Color("f4e24a"))   # 反光条
	for z: float in [-0.62,0.62]: s.box(-1.36,0.95,z-0.03,-1.3,1.02,z+0.03,Shaper.METAL,Color("55595c"))
	$车架.add_child(s.build("高斗"))
	for side: float in [-1,1]:
		var l := Label3D.new()
		l.font = FONT
		l.text = "望山路环卫"
		l.font_size = 64
		l.outline_size = 0
		l.pixel_size = 0.17/64
		l.modulate = Color("f6f4ee")
		l.double_sided = false
		l.visibility_range_end = 40
		l.position = Vector3(-0.72,1.235,side*0.612)
		l.rotation.y = 0.0 if side>0 else PI
		$车架.add_child(l)
	for q in [["扫帚",0.52],["铁锹",-0.52]]:   # 斜插在车斗后角
		var mi := MeshInstance3D.new()
		mi.mesh = Tool.model(q[0])
		mi.transform = Transform3D(Basis.from_euler(Vector3(0,PI/2,-0.22)),Vector3(-1.32,0.72,q[1]*0.9))
		mi.rotate_object_local(Vector3.RIGHT,PI)
		mi.position.y += 1.25
		$车架.add_child(mi)
		hung[q[0]] = mi
	_mound.position = Vector3(-0.72,0.66,0)
	$车架.add_child(_mound)
	show_cargo()

## 车斗里的一堆跟着装的多少长高
func show_cargo() -> void:
	var k := clampf(cargo_count/float(FULL),0,1.15)
	if is_equal_approx(k,_shown): return
	_shown = k
	_mound.visible = k>0.01
	_mound.scale = Vector3(lerpf(0.7,1.5,minf(1,k*1.6)),0.12+k*1.1,lerpf(0.5,1.14,minf(1,k*1.6)))
	_mound.mesh = Tool.heap_mesh(snowy,0.05)

func fill(n: int, snow := false) -> void:
	cargo_count = maxi(0,cargo_count+n)
	if n>0: snowy = snow
	show_cargo()

func tail() -> Vector3: return to_global(TAIL)

func prompt() -> String: return "骑环卫三轮车"

func use() -> void:
	var why: String = allowed.call() if allowed.is_valid() else ""
	if why=="": super()
	else: (get_tree().get_first_node_in_group("玩家") as Player).notice.emit(why)
