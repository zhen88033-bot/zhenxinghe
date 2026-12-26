extends Node3D
## 羊：呼吸、慢慢转头；站着的羊隔一阵低下头。

@export var lying := false
@export var phase := 0.0  ## 每只给不同的数，动作就不会整齐划一
var _t := 0.0

@onready var _call_in := 3.0 + fposmod(phase * 5.7, 15.0)

func _process(dt: float) -> void:
	_t += dt
	_call_in -= dt
	if _call_in <= 0:
		_call_in = 22.0 + fposmod(phase * 7.3 + _t * .32, 24.0)
		if not lying: Foley.animal(self, Foley.SHEEP, 1.0 + sin(phase) * .07)
	$身.scale = Vector3(1, 1 + 0.012 * sin(_t * 1.7 + phase), 1 + 0.015 * sin(_t * 1.7 + phase))
	var turn := 0.35 * sin(_t * 0.23 + phase * 2) + 0.1 * sin(_t * 0.9 + phase)
	var nod := -0.1 if lying else -0.25 - 0.35 * smoothstep(0.1, 0.6, sin(_t * 0.17 + phase))
	$头.basis = Basis(Vector3.UP, turn) * Basis(Vector3.BACK, nod + 0.04 * sin(_t * 2.2 + phase))
