extends Node3D
## 要看准了停的机器：缝纫机、锯、车床、压花机，老街作坊的錾子也是它。
## 对准按住 E，刀头顺着料往前走；走到红线松手。不够可以接着按，过了线这件就废。
## 坐标：料顺着 x 从 -0.6 走到 0.6，台面在 y 0.9，人站在 +Z 那边。
signal made(good: bool)
const Spot := preload("res://脚本/人生互动.gd")
const OVER := 0.05         # 过线多少算废
const NEAR := 0.07         # 差多少以内算到位
var unit                   # 要有 holding(spot)、_held
var spot: StaticBody3D
var live := false          # 有活的时候才能动
var mark := 0.8            # 红线在哪儿，0 到 1
var pace := 0.3            # 一秒走多少
var at := 0.0
var words := ["机器","料","到线","过了"]
var head := Node3D.new()   # 走的那一截：刀头、机针
var _line := MeshInstance3D.new()
var _trace := MeshInstance3D.new()
var _was := false
var _rest := 0.0

func setup(owner_unit, names: Array, tool_mesh: Mesh, trace := Color("2c2a28")) -> void:
	unit = owner_unit
	words = names
	var mi := MeshInstance3D.new()
	mi.mesh = tool_mesh
	head.add_child(mi)
	add_child(head)
	for q in [[_line,Color("e02a20"),Vector3(0.012,0.006,0.34)],[_trace,trace,Vector3(1,0.005,0.02)]]:
		var b := BoxMesh.new()
		b.size = q[2]
		var m := StandardMaterial3D.new()
		m.albedo_color = q[1]
		if q[0]==_line:
			m.emission_enabled = true
			m.emission = q[1]
			m.emission_energy_multiplier = 0.8
		b.material = m
		q[0].mesh = b
		add_child(q[0])
	spot = Spot.make(self,Vector3(0,0.75,0),Vector3(1.5,0.8,0.7),"",func() -> void: if live and _rest<=0: unit._held = spot)
	spot.words = func() -> String:
		if not live: return words[0]
		return "按住，%s；到红线松手"%words[2] if at<=0 else "接着按，还差一点"
	_show()

func load_piece(line: float, speed: float) -> void:
	live = true
	at = 0
	mark = line
	pace = speed
	_was = false
	_show()

func stop() -> void:
	live = false
	at = 0
	_show()

func _show() -> void:
	head.position = Vector3(-0.6+1.2*at,0.93,0)
	_line.position = Vector3(-0.6+1.2*mark,0.985,0)
	_line.visible = live
	_trace.visible = live and at>0.01
	_trace.scale.x = maxf(0.01,1.2*at)
	_trace.position = Vector3(-0.6+0.6*at,0.984,0)

## 单位每个物理帧叫一次。返回这会儿机器在不在走
func run(dt: float) -> bool:
	if not live: return false
	_rest -= dt
	var on: bool = _rest<=0 and unit.holding(spot)
	if on:
		at += pace*dt
		if at>mark+OVER:
			_finish(false)
			return true
		_show()
	elif _was and at>=mark-NEAR: _finish(true)
	_was = on
	return on

func _finish(good: bool) -> void:
	live = false
	_was = false
	_rest = 0.5
	unit._held = null
	_show()
	made.emit(good)
