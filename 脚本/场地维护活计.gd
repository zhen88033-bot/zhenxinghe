extends "res://脚本/活计.gd"
## 每单必须亲自检查现场、按住 E 维修/养护、在实物检验牌复核验收。
## 松手仅中止维修；搁下工具、离岗、读档会撤销尚未验收的状态。
const TASKS := {
	1:[["灯具维护","灯罩与灯泡","拆旧罩、换灯泡","断电开关","试亮验收"],
	   ["门禁维护","检测工具","检查并换按钮","故障测试键","复测呼叫键"],
	   ["更新公示","巡查卡与夹子","更换巡查告示","核对日期卡","复核巡查告示"]],
	2:[["花床浇水","洒水壶","给花床浇水","查看土壤湿度","复核土壤湿度"],
	   ["绿篱修剪","园艺剪","修剪徒长枝","比对修剪标尺","复核绿篱高度"],
	   ["花苗补栽","花苗与小铲","补栽缺株","查苗位标记","清点补栽花苗"]]}
var kind := 0
var index := 0
var tool := ""
var action := ""
var inspect_name := ""
var verify_name := ""
var progress := 0.0
var inspected := false
var pending := false
var appointment := -1
const DURATION := 2.8

func setup(id: int,i: int) -> void:
	kind = id
	index = i
	var spec: Array = TASKS[kind][i]
	title = spec[0]
	tool = spec[1]
	action = spec[2]
	inspect_name = spec[3]
	verify_name = spec[4]
	minutes = 0.7
	brief = title+" · 先在工具架取"+tool
func begin() -> void: post.unit.begin_work(index)
func needs_water() -> bool: return kind==2 and index==0
func step() -> String:
	if not post.unit.held: return "先回工具架取"+tool
	if pending: return "去"+verify_name+"，核对验收"
	if not inspected: return "走到"+inspect_name+"，检查现场"
	if needs_water() and not post.unit.filled: return "到水龙头装满洒水壶"
	return title+" · "+action

func inspect(i: int) -> void:
	var u = post.unit
	if i!=index or not u.held:
		post.say(step())
		return
	if pending:
		if not u.valid_repair(index):
			pending = false
			progress = 0.0
			u.redo_work(index)
			u.board.text = step()
			post.say("复核没有通过，需返工："+step())
			return
		post.say(verify_name+" · "+u.reading(index)+" · 通过")
		u.finish_work(index)
		finish()
		return
	if inspected:
		post.say(step())
		return
	inspected = true
	u._set_status(index,"待接水" if needs_water() and not u.filled else "可维修")
	u._update_check(i)
	u.board.text = step()
	post.say(inspect_name+" · "+u.reading(index)+"。"+step())

func use(i: int) -> void:
	var u = post.unit
	if i!=index or not u.held or not inspected or pending or needs_water() and not u.filled:
		post.say(step())
		return
	u._held = u.points[i]

func tick(dt: float) -> void:
	var u = post.unit
	if pending: return
	if not u.held or not inspected or not u.holding(u.points[index]):
		if progress>0:
			progress = 0.0
			u.stop_effect()
			u._set_status(index,"可维修")
			u.board.text = step()
		return
	progress += dt
	u.effect(index,progress/DURATION)
	u.board.text = "%s  %d%%"%[action,mini(100,int(progress/DURATION*100))]
	if progress>=DURATION:
		progress = DURATION
		pending = true
		u.provisional_work(index)
		u.board.text = step()
		post.say("完成实际操作，尚未结账："+step())

func clear() -> void: post.unit.clear_work()
