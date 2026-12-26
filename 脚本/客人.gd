extends RefCounted
## 顾客、观众：六副模样，城里几处轮着用。做一身要两百来毫秒，先在别的线程裁好，见 街头急事.gd 的做法。
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const LOOKS := [[0,"程序员",1,27,734],[1,"会计",0,31,415],[2,"",1,69,88],[1,"大学老师",3,44,207],[0,"出租车司机",0,41,512],[3,"",0,66,133]]
static var _made := []
static var _task := -1

static func warm() -> void:
	if _task>=0 or not _made.is_empty(): return
	for q in LOOKS: _made.append({look=Looks.look(q[0],q[1],1,q[2],q[3],q[4])})
	_task = WorkerThreadPool.add_task(func() -> void: for o in _made: o.data = Actor.tailor_data(o.look),true,"客人衣裳")

static func ready() -> bool:
	if _made.is_empty(): warm()
	if _task<0: return true
	if not WorkerThreadPool.is_task_completed(_task): return false
	finish()
	return true

static func finish() -> void:
	if _task<0: return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1

static func make(i: int, parent: Node3D) -> Node3D:
	if not ready(): finish()
	var o: Dictionary = _made[posmod(i,LOOKS.size())]
	var a := Actor.new()
	a.gear = false
	a.look = o.look
	if o.has("mesh"): Actor._wardrobe[o.look.hash()] = o.mesh
	else:
		a.prepared = o.data
		o.mesh = a._tailor()
	parent.add_child(a)
	a.scale = Vector3.ONE*o.look.height
	return a
