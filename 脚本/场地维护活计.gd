extends "res://脚本/活计.gd"
## 工具架取件、走到对应实物、按住 E 直到维护完成；离开、松手均会中止进度。
const TASKS := {
	1:[["灯具维护","灯罩与灯泡","拆旧罩、换灯泡"],["门禁维护","检测工具","检查并换按钮"],["更新公示","巡查卡与夹子","更换巡查告示"]],
	2:[["花床浇水","洒水壶","给花床浇水"],["绿篱修剪","园艺剪","修剪徒长枝"],["花苗补栽","花苗与小铲","补栽缺株"]]}
var kind := 0
var index := 0
var tool := ""
var action := ""
var progress := 0.0
const DURATION := 2.8

func setup(id: int,i: int) -> void:
	kind = id
	index = i
	var spec: Array = TASKS[kind][i]
	title = spec[0]
	tool = spec[1]
	action = spec[2]
	minutes = 0.7
	brief = title+" · 先在工具架取"+tool
func begin() -> void: post.unit.begin_work(index)
func needs_water() -> bool: return kind==2 and index==0
func step() -> String:
	if post.unit.held and needs_water() and not post.unit.filled: return "到水龙头装满洒水壶"
	return title+" · "+action if post.unit.held else "先回工具架取"+tool
func use(i: int) -> void:
	var u = post.unit
	if i!=index or not u.held or needs_water() and not u.filled:
		post.say(step())
		return
	u._held = u.points[i]
func tick(dt: float) -> void:
	var u = post.unit
	if not u.held or not u.holding(u.points[index]):
		if progress>0:
			progress = 0.0
			u.stop_effect()
			u.board.text = step()
		return
	progress += dt
	u.effect(index,progress/DURATION)
	u.board.text = "%s  %d%%"%[action,mini(100,int(progress/DURATION*100))]
	if progress>=DURATION:
		u.finish_work(index)
		finish()
func clear() -> void: post.unit.clear_work()
