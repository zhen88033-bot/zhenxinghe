extends Node3D
## 对准按住 E 就转的东西：阀门、闸把、手轮。开到头再按就往回关。
## 单位要有 holding(spot)、_held，见 单位.gd。原点在手轮当中，轴朝 +Z。
const Spot := preload("res://脚本/人生互动.gd")
var unit
var title := "阀门"
var open := 0.0            # 0 关死，1 开足
var way := 1.0             # 正往哪边转
var rate := 0.4            # 一秒转多少
var stuck := Callable()    # 返回为什么转不动，空的就是能转
var spot: StaticBody3D
var wheel := MeshInstance3D.new()
static var _shapes := {}

static func make(owner_unit, words: String, at: Vector3, parent: Node3D, r := 0.2, tint := Color("d2261c"), face := 0.0) -> Node3D:
	var v: Node3D = load("res://脚本/手上动作/阀门.gd").new()
	v.unit = owner_unit
	v.title = words
	v.position = at
	v.rotation.y = face
	parent.add_child(v)
	var key := "%s%.2f"%[tint.to_html(),r]
	if not _shapes.has(key): _shapes[key] = _wheel(r,tint)
	v.wheel.mesh = _shapes[key]
	v.add_child(v.wheel)
	var width := clampf(r*3,0.2,0.6)
	v.spot = Spot.make(v,Vector3(0,-width/2,0),Vector3(width,width,minf(width,0.4)),"",v._grab)
	v.spot.words = v._words
	return v

static func _wheel(r: float, tint: Color) -> Mesh:
	var s := Shaper.quick()
	for k in 20:
		var a := Vector2.from_angle(k*TAU/20)*r
		var b := Vector2.from_angle((k+1)*TAU/20)*r
		s.tube(Vector3(a.x,a.y,0.03),Vector3(b.x,b.y,0.03),r*0.11,r*0.11,7,Shaper.PAINT,tint,true)
	for k in 4:
		var a := Vector2.from_angle(k*TAU/4)*r
		s.tube(Vector3(0,0,0),Vector3(a.x,a.y,0.03),r*0.07,r*0.07,6,Shaper.PAINT,tint)
	s.tube(Vector3(0,0,-0.16),Vector3(0,0,0.05),r*0.16,r*0.16,10,Shaper.CHROME,Color("b9bec1"),true)
	return s.mesh()

func _grab() -> void:
	var why: String = stuck.call() if stuck.is_valid() else ""
	if why!="":
		unit.hud.say(why,3)
		return
	if open>=1: way = -1.0
	elif open<=0: way = 1.0
	unit._held = spot

func _words() -> String:
	if open>=1: return "按住，关%s"%title
	if open<=0: return "按住，开%s"%title
	return "按住，接着%s%s（开了 %d%%）"%["开" if way>0 else "关",title,roundi(open*100)]

func put(v: float) -> void:
	open = v
	wheel.rotation.z = -open*TAU*1.5

## 每个物理帧叫一次，返回这会儿在不在转
func run(dt: float) -> bool:
	if not unit.holding(spot): return false
	var old := open
	put(clampf(open+way*rate*dt,0,1))
	if floori(old*8)!=floori(open*8): Foley.play(self,Foley.WRENCH,-14,0.9)
	if open<=0 or open>=1: unit._held = null
	return true
