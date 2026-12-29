extends Node3D
## 手里抱着的一箱东西：快递、店里的货、要派的件都走这里，一回抱一件。抱着照样能走、能跑、能上车（上了车就搁在副驾）。
## 眼前没有别的可按时，按 E 归手里这件：info.down 给了就叫它，提示写 info.down_words。
const FONT := preload("res://资源/标牌字体.tres")
const CARD := Color("bd9160")
const SIZE := Vector3(0.44,0.32,0.34)

## 准星对准能按 E 的地方。words 返回空的就当它不在
class Handle extends StaticBody3D:
	var words := Callable()
	var call_ := Callable()
	func prompt() -> String: return words.call()
	func use() -> void: call_.call()
	func can_use() -> bool: return words.call()!=""

class Down extends Node3D:
	var owner_
	func prompt() -> String: return owner_.held.get("down_words","") if owner_.held else ""
	func use() -> void:
		if owner_.held and owner_.held.has("down"): owner_.held.down.call()

var player: Player
var held := {}          ## {kind, title, tag, down, down_words, …}，空的就是两手空空
var _node: Node3D
var _down := Down.new()
static var _box: Mesh

static func handle(parent: Node3D, at: Vector3, extent: Vector3, words: Callable, act: Callable) -> Handle:
	var h := Handle.new()
	h.words = words
	h.call_ = act
	h.collision_layer = 2
	h.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = extent
	cs.shape = box
	cs.position.y = extent.y/2
	h.add_child(cs)
	h.set_meta("mid",Vector3.UP*extent.y/2)
	parent.add_child(h)
	h.position = at
	return h

static func text(parent: Node3D, words: String, at: Vector3, h: float, tint: Color, yaw := 0.0, far := 40.0) -> Label3D:
	var l := Label3D.new()
	l.font = FONT
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.text = words
	l.font_size = 72
	l.pixel_size = h/72
	l.outline_size = 0
	l.modulate = tint
	l.shaded = true
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = far
	parent.add_child(l)
	return l

## 纸箱：封箱胶带、面单。原点在箱底正中
static func carton_mesh() -> Mesh:
	if _box: return _box
	var s := Shaper.quick(77)
	var a := SIZE/2
	s.box(-a.x,0,-a.z,a.x,SIZE.y,a.z,Shaper.PLASTER,CARD)
	s.box(-0.03,SIZE.y,-a.z-0.001,0.03,SIZE.y+0.002,a.z+0.001,Shaper.GLOSS,Color("dcc68e"))
	for z: float in [-1,1]: s.box(-0.03,SIZE.y*0.62,z*a.z-0.0015,0.03,SIZE.y,z*a.z+0.0015,Shaper.GLOSS,Color("dcc68e"))
	s.box(0.05,SIZE.y,-0.11,0.19,SIZE.y+0.002,0.09,Shaper.PLAIN,Color("f6f3ea"))
	for i in 9: s.box(0.062+i*0.013,SIZE.y+0.002,0.03,0.066+i*0.013+0.004*(i%2),SIZE.y+0.003,0.075,Shaper.PLAIN,Color("22252b"))
	_box = s.mesh()
	return _box

## 一只箱子，前后两面贴着大字
static func carton(tag := "", tint := Color("2b2f36")) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = carton_mesh()
	m.visibility_range_end = 60
	if tag:
		for side: float in [-1,1]: text(m,tag,Vector3(0,0.13,side*(SIZE.z/2+0.004)),0.12 if tag.length()<4 else 0.075,tint,0.0 if side>0 else PI,14)
	return m

func setup(p: Player) -> void:
	player = p
	name = "手里的货"
	_down.owner_ = self
	add_child(_down)
	process_physics_priority = 25   # 等玩家走完、第三人称摆好姿势

func why_not() -> String:
	if held: return "手里还抱着%s" % held.title
	if player.baby or player.held: return "腾不出手"
	if is_instance_valid(player.spare): return "手里拿着别的东西"
	return ""

## 抱起来。返回空的就是抱上了
func take(info: Dictionary) -> String:
	var why := why_not()
	if why: return why
	held = info
	Foley.play(player,Foley.PAPER,-15.0,0.78)
	_node = carton(info.get("tag",""),info.get("tint",Color("2b2f36")))
	add_child(_node)
	if info.has("down"): player.spare = _down
	_pose()
	return ""

func clear() -> Dictionary:
	var was := held
	held = {}
	if is_instance_valid(_node): _node.queue_free()
	_node = null
	if player.spare==_down: player.spare = null
	return was

func _pose() -> void:
	if not is_instance_valid(_node): return
	_node.visible = not player.riding and not player.locked
	var away := player.third_person
	var at := player.cam.global_transform*Vector3(0,-0.52,-0.62)
	if away: at = player.global_position+Basis(Vector3.UP,player.facing())*Vector3(0,0.86,-0.42)
	_node.global_transform = Transform3D(Basis(Vector3.UP,player.facing()),at)
	if away and player._avatar.visible:
		var a: Node3D = player._avatar
		for i in 2: a.reach(i,a.to_local(_node.global_transform*Vector3((i*2-1)*0.23,0.1,0.04)))

func _physics_process(_dt: float) -> void:
	if held: _pose()
