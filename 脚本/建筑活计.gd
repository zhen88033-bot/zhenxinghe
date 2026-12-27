extends "res://脚本/活计.gd"
## 每步的瞄准点在实物上；松开停止，走远按岗位的规则交接。
var steps: Array
var index := 0
var progress := 0.0
var point: StaticBody3D
var marker: MeshInstance3D
var guide: Label3D
var unit

func _init(job: String, actions: Array, time: float) -> void:
	title = job
	steps = actions
	minutes = time
	brief = step()

func step() -> String:
	return "%s　%d/%d　%s"%[title,index+1,steps.size(),steps[index][0]]

func where() -> Vector3: return unit.to_global(steps[index][1])

func begin() -> void:
	unit = post.unit
	guide = unit._word("",Vector3.ZERO,0.15,Color("ffdf78"))
	guide.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	guide.outline_size = 10
	guide.visibility_range_end = 65
	marker = unit.Art.part(unit,"定位",Vector3.ZERO,Vector3(0.24,0.055,0.24),Color("ffcb38"))
	_mark()

func _mark() -> void:
	var at: Vector3 = steps[index][1]
	guide.position = at+Vector3.UP*0.85
	guide.text = steps[index][0]
	marker.position = at
	point = unit.Spot.make(unit,at-Vector3.UP*0.36,Vector3(0.8,0.8,0.8),"按住 E　"+guide.text,_press)

func _press() -> void:
	if over or unit.stopped()!="":
		post.say(unit.stopped())
		return
	if not unit.allowed(): return
	if steps[index][2]=="开车":
		unit.mount()
	else: unit._held = point

func tick(dt: float) -> void:
	if unit.stopped()!="":
		unit.dismount()
		return
	if unit.driving:
		if unit.drive(dt): advance()
		return
	if not unit.holding(point): return
	progress += dt
	marker.rotation.y += dt*5
	marker.position.y = steps[index][1].y+0.06*sin(progress*13)
	if progress>=0.75: advance()

func advance() -> void:
	if over or not unit.perform(steps[index][2]): return
	unit._held = null
	point.queue_free()
	progress = 0
	index += 1
	if index==steps.size():
		var contract: bool = post.row().get("contract",0)>0
		unit.complete(title)
		if contract:
			post._put_down()
		else: finish()
	else:
		_mark()
		post.say(step())

func clear() -> void:
	unit._held = null
	unit.dismount()
	unit.release_load()
	if is_instance_valid(point): point.queue_free()
	guide.queue_free()
	marker.queue_free()
	unit.cleanup()
