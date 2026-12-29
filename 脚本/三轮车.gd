class_name Trike
extends DriveVehicle

@export var cargo: Mesh  ## 车斗里装的东西，可以空着

# 轮子的位置，造模型时也用这几个数
const FRONT := 1.2
const REAR := -0.8
const TRACK := 0.5
const WHEEL := 0.29
# 骑的人坐在哪、右脚踝落在哪、右手握在哪，都照模型量的，车架里的坐标；左边对称
const SEAT := Vector3(0.34, 0.875, 0)
const FOOT := Vector3(0.60, 0.54, 0.22)
const GRIP := Vector3(0.785, 1.13, 0.38)
var _bar_rest: Basis
@onready var _bar: MeshInstance3D = $车架/车把

func _ready() -> void:
	_bar_rest = _bar.basis
	$车架/货.mesh = cargo
	super()
	preload("res://脚本/车辆外饰.gd").fit(_frame,model)

## 骑手怎么坐：[坐垫顶面, [左右脚踝], [左右把套]]，都是车架里的坐标。把套跟着车把转。第三人称照着摆人
func saddle() -> Array:
	var turned := _bar.transform * Transform3D(_bar_rest, _bar.position).affine_inverse()
	var mirror := Vector3(1, 1, -1)
	return [SEAT, [FOOT * mirror, FOOT], [turned * (GRIP * mirror), turned * GRIP]]

func _turn_wheels() -> void:
	_bar.basis = _bar_rest * Basis(Vector3.UP, steer)

func set_lamp(v: bool) -> void:
	super(v)
	if _light and _light.get_parent() != _bar: _light.reparent(_bar)
	_bar.set_instance_shader_parameter("glow", 7.0 if v else 0.0)
