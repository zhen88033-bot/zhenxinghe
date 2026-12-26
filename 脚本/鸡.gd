extends Node3D
## 鸡：左右看看；pecking 打开时会低头啄地。

@export var phase := 0.0
@export var pecking := false
var _t := 0.0

@onready var _call_in := 3.0 + fposmod(phase * 5.7, 15.0)

func _process(dt: float) -> void:
	_t += dt
	_call_in -= dt
	if _call_in <= 0:
		_call_in = 22.0 + fposmod(phase * 7.3 + _t * .32, 24.0)
		if pecking: Foley.animal(self, Foley.HEN, 1.0 + sin(phase) * .07)
	var tilt := 0.05 * sin(_t * 0.6 + phase)
	if pecking: tilt -= 0.2 * maxf(0, sin(_t * 0.5 + phase * 2))
	$身.basis = Basis(Vector3.UP, 0.12 * sin(_t * 0.4 + phase)) * Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3(1.15, 1.15 + 0.02 * sin(_t * 2 + phase), 1.15))
