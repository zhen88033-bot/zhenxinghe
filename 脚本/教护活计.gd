extends "res://脚本/活计.gd"
## 每件活的目标都在三维实体上。松开 E、转头或走开即中断本步，不锁住玩家。
const Course := preload("res://脚本/小学课程.gd")
var care := false
var variant := 0
var index := 0
var elapsed := 0.0
var code := -1
var lesson := []
var answers := []
var wrong := 0
var temperature := 36.5
var pressure := Vector2i(115,75)

func configure(nursing: bool,v: int) -> void:
	care=nursing
	variant=v
	title="体检协助" if care else "课堂协助"
	minutes=.75
	if care:
		temperature=[36.4,36.8,36.5,37.1,36.7,36.9][v]
		pressure=[Vector2i(116,74),Vector2i(122,80),Vector2i(108,72),Vector2i(135,85),Vector2i(119,78),Vector2i(127,82)][v]
	else:
		lesson=Course.lesson("数学",1,13+v*11)
		wrong=v%3
		for i in 3: answers.append(lesson[3] if i==wrong else lesson[2])
	brief=title+" · "+step()

func step() -> String:
	if care:
		return ["去水盆清洁双手","读取电子体温计","读取血压计","核对数值，登记体检记录"][index]
	return ["在讲台备课","到黑板写题和答案","去学生桌前，找答案不对的作业本","回讲台登记批改结果"][index]

func expected() -> int:
	return index if care else [0,1,2+wrong,0][index]

func begin() -> void: post.unit.start_piece(self)

func use(which: int) -> void:
	if over: return
	if which!=expected():
		post.say("这一步先"+step())
		return
	code=which
	post.unit._held=post.unit.pieces[code]

func tick(dt: float) -> void:
	if code<0: return
	var u=post.unit
	if not u.holding(u.pieces[code]):
		u.stop_feedback(self,code,true)
		elapsed=0
		code=-1
		u.sheet.text=step()
		return
	elapsed+=dt
	var duration:=2.2 if index==2 else 1.7
	if elapsed<duration:
		u.progress_feedback(self,code,elapsed/duration)
		u.sheet.text="%s  %d%%"%[step(),int(elapsed/duration*100)]
		return
	u.stop_feedback(self,code,false)
	u.show_result(self,code)
	u._held=null
	code=-1
	elapsed=0
	if index==3:
		finish()
		return
	index+=1
	u.sheet.text=step()
	post.say(step())

func clear() -> void: post.unit.restore_piece()
