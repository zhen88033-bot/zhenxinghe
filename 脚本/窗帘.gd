class_name Curtain
extends StaticBody3D
## 能拉开的窗帘。布从原点往 +x 挂，拉开时收拢到 gather 那一头，只剩 folded 那么宽的一把。

@export var title := "窗帘"
@export var is_open := false
@export var width := 2.0
@export var folded := 0.24   ## 收拢以后还剩几成宽
@export var gather := 1.0    ## 0 收到左边，1 收到右边

var _t := 0.0
@onready var _cloth: Node3D = $布
@onready var _shape: CollisionShape3D = $形状

func _ready() -> void:
	_shape.shape = _shape.shape.duplicate()
	restore_open(is_open)

func prompt() -> String:
	return ("拉上" if is_open else "拉开") + title

func use() -> void:
	is_open = not is_open
	Foley.play(self, Foley.CLOTH, -11.0, 1.0 if is_open else .91, _shape.position)
	set_process(true)

func restore_open(v: bool) -> void:
	is_open = v
	_t = 1.0 if v else 0.0
	_apply()
	set_process(false)

func _process(dt: float) -> void:
	var to := 1.0 if is_open else 0.0
	_t = move_toward(_t, to, dt * 1.1)
	_apply()
	if _t == to: set_process(false)

func _apply() -> void:
	var k := lerpf(1.0, folded, smoothstep(0.0, 1.0, _t))
	_cloth.scale.x = k
	_cloth.position.x = (1.0 - k) * width * gather
	(_shape.shape as BoxShape3D).size.x = width * k
	_shape.position.x = _cloth.position.x + width * k / 2
