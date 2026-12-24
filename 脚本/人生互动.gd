extends StaticBody3D
## 准星对准能按 E 的东西：座位、同学、爸妈。只在互动层，不挡人走路。
var label := ""
var action := Callable()
var words := Callable()   # 要跟着情形变的提示，给了就不看 label

static func make(parent: Node3D, at: Vector3, extent: Vector3, words: String, call: Callable) -> StaticBody3D:
	var body: StaticBody3D = load("res://脚本/人生互动.gd").new()
	body.label = words
	body.action = call
	body.collision_layer = 2
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = extent
	shape.shape = box
	shape.position.y = extent.y / 2
	body.add_child(shape)
	parent.add_child(body)
	body.position = at
	return body

func prompt() -> String:
	return words.call() if words.is_valid() else label

func use() -> void:
	if action.is_valid(): action.call()
