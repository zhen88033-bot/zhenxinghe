extends "res://脚本/活计.gd"
const Data := preload("res://脚本/远郊行业表.gd")
const Mine := preload("res://脚本/矿区陈设.gd")
var spec: Array
var index := 0
var stage := 0 # 0 取实物，1 到现场操作，2 真正交接
var progress := 0.0
var check_name := ""
var check_reading := ""
var checked := false
const DURATION := 2.6

func setup(code: String,i: int) -> void:
	index = i
	spec = Data.TASKS[code][i]
	if Mine.CHECKS.has(code):
		check_name = Mine.CHECKS[code][i]
		check_reading = Mine.READINGS[code][i]
	title = spec[0]
	brief = title+" · 到工具台取"+spec[1]
	minutes = 0.8

func step() -> String:
	match stage:
		0: return "到工具台拿"+str(spec[1])
		1:
			if not check_name.is_empty() and not checked: return "先去"+check_name+"核对现场记录"
			return "去"+str(spec[3])+"，"+str(spec[2])
		_: return "带"+str(spec[4])+"到验收交接架"

func begin() -> void: post.unit.begin_site(index)
func take() -> void:
	if stage!=0: return post.say(step())
	var u = post.unit
	if u.take_item(index):
		stage = 1
		u.update_instruction()

func read_check(i: int) -> void:
	if stage!=1 or i!=index or check_name.is_empty() or not post.unit.carry.held or checked:
		return post.say(step())
	checked = true
	post.unit.update_instruction()
	post.say("已记录 "+check_reading+" · "+step())

func can_operate() -> bool:
	return stage==1 and (check_name.is_empty() or checked)

func use(i: int) -> void:
	if not can_operate() or i!=index or not post.unit.carry.held: return post.say(step())
	post.unit._held = post.unit.points[i]
func tick(dt: float) -> void:
	if not can_operate(): return
	var u = post.unit
	if not u.carry.held or not u.holding(u.points[index]):
		if progress>0:
			progress = 0.0
			u.reset_feedback(index)
			u.update_instruction()
		return
	progress += dt
	u.feedback(index,clampf(progress/DURATION,0,1))
	if progress>=DURATION:
		stage = 2
		u.provisional(index)
		u.update_instruction()
		post.say(step())
func deliver() -> void:
	var u = post.unit
	if stage!=2 or not u.carry.held or not u.ready_for_delivery(index):
		return post.say("还不能验收 · "+step())
	u.accept(index)
	finish()
func clear() -> void: post.unit.clear_order()
