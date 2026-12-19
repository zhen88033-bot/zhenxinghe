class_name Trike
extends DriveVehicle

@export var cargo: Mesh  ## 车斗里装的东西，可以空着

# 轮子的位置，造模型时也用这几个数
const FRONT := 1.2
const REAR := -0.8
const TRACK := 0.5
const WHEEL := 0.29
var _bar_rest: Basis
@onready var _bar: MeshInstance3D = $车架/车把

func _ready() -> void:
	_bar_rest = _bar.basis
	$车架/货.mesh = cargo
	super()

func _turn_wheels() -> void:
	_bar.basis = _bar_rest * Basis(Vector3.UP, steer)

func set_lamp(v: bool) -> void:
	super(v)
	if _light and _light.get_parent() != _bar: _light.reparent(_bar)
	_bar.set_instance_shader_parameter("glow", 7.0 if v else 0.0)
