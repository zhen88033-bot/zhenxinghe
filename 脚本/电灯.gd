class_name LampSwitch
extends StaticBody3D
## 墙上的开关：按 E 开灯、关灯。lamps 里放灯具（网格），灯具下面的 Light3D 跟着亮灭。
## 这些灯在“自管灯”分组里，昼夜.gd 不会替它们开关。

@export var title := "灯"
@export var is_open := true  ## 亮着
@export var lamps: Array[Node3D]

func _ready() -> void:
	_apply()

func prompt() -> String:
	return ("关" if is_open else "开") + title

func use() -> void:
	is_open = not is_open
	_apply()
	$声音.play()

func restore_open(v: bool) -> void:
	is_open = v
	_apply()

func _apply() -> void:
	for n in lamps:
		if n is GeometryInstance3D: n.set_instance_shader_parameter("glow", 1.0 if is_open else 0.0)
		for l in n.find_children("*", "Light3D", true, false): l.visible = is_open
