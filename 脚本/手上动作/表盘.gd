extends Node3D
## 墙上、管子上的圆表：针 0 到 1，绿格从 low 到 high。面朝 +Z。
const FONT := preload("res://资源/字体.tres")
var value := 0.5
var low := 0.38
var high := 0.64
var title := ""
var shake := 0.012
var _needle := MeshInstance3D.new()
var _seed := 0.0
static var _hand: Mesh

static func make(words: String, at: Vector3, parent: Node3D, face := 0.0, r := 0.17, green := Vector2(0.38,0.64)) -> Node3D:
	var d: Node3D = load("res://脚本/手上动作/表盘.gd").new()
	d.title = words
	d.low = green.x
	d.high = green.y
	d.position = at
	d.rotation.y = face
	d.scale = Vector3.ONE*(r/0.17)
	d._build()
	parent.add_child(d)
	return d

func _build() -> void:
	_seed = position.x*3.1+position.z
	var s := Shaper.quick()
	s.tube(Vector3(0,0,-0.05),Vector3(0,0,0.0),0.17,0.17,24,Shaper.CHROME,Color("aeb4b7"),true)
	s.tube(Vector3(0,0,0),Vector3(0,0,0.006),0.15,0.15,24,Shaper.PLAIN,Color("f7f7f2"),true)
	for k in 21:
		var u := k/20.0
		s.push(Transform3D(Basis(Vector3.BACK,-lerpf(-2.2,2.2,u)),Vector3.ZERO))
		s.box(-0.012,0.108,0.006,0.012,0.14,0.009,Shaper.PLAIN,Color("2e9a55") if u>=low and u<=high else Color("d23a2c"))
		s.pop()
	add_child(s.build("表盘"))
	if _hand==null:
		s = Shaper.quick()
		s.box(-0.006,-0.03,0.011,0.006,0.118,0.015,Shaper.PLAIN,Color("1c1d1f"))
		s.tube(Vector3(0,0,0.008),Vector3(0,0,0.018),0.016,0.016,10,Shaper.PLAIN,Color("1c1d1f"),true)
		_hand = s.mesh()
	_needle.mesh = _hand
	add_child(_needle)
	var l := Label3D.new()
	l.font = FONT
	l.text = title
	l.font_size = 48
	l.pixel_size = 0.075/48
	l.outline_size = 0
	l.modulate = Color("33393d")
	l.double_sided = false
	l.position = Vector3(0,-0.21,0.004)
	l.visibility_range_end = 14
	add_child(l)

func good() -> bool: return value>=low and value<=high

func _process(_dt: float) -> void:
	_needle.rotation.z = -lerpf(-2.2,2.2,clampf(value+shake*sin(Time.get_ticks_msec()*0.005+_seed),0,1))
