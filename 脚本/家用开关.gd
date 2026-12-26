extends StaticBody3D
## 轴心跟着把手所属的门板移动。只参加互动射线，不改变家人路径。
var house
var title: String
var opened := false
var fraction := 0.0
var apply: Callable
var handle: Vector3

func setup(home, key: String, pose: Transform3D, at: Vector3, size: Vector3, update: Callable) -> void:
	house = home
	name = key
	title = key
	apply = update
	collision_layer = 2
	collision_mask = 0
	transform = pose
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	handle = at
	add_child(shape)
	house.add_child(self)
	house.controls[key] = self
	set_process(false)

func prompt() -> String:
	if house.age < 3: return "够不着" + title
	if title == "窗帘": return "拉开窗帘" if opened else "拉上窗帘"
	if title == "抽屉": return "合上抽屉" if opened else "拉开抽屉"
	return ("关" if opened else "开") + title

func use() -> void:
	if house.age < 3: return
	house.change(title, not opened)
	match title:
		"灯", "电视", "水龙头": Foley.play(self, Foley.CLICK, -12.0)
		"窗帘": Foley.play(self, Foley.CLOTH, -11.0, 1.0, handle)
		"抽屉": Foley.play(self, Foley.WOOD, -9.0, 1.45)
		_: Foley.play(self, Foley.DOOR, -12.0, 1.24)

func set_open(value: bool, instant := false) -> void:
	opened = value
	if instant:
		fraction = float(value)
		apply.call(fraction)
	set_process(not instant)

func _process(dt: float) -> void:
	fraction = move_toward(fraction, float(opened), dt * (1.25 if title == "窗帘" else 3.8))
	apply.call(smoothstep(0, 1, fraction))
	if fraction == float(opened): set_process(false)
