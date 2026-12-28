extends "res://脚本/活计.gd"
## 实体备课、检查、核对卡片、订正与登记。松开 E、转头或离开工作点即清理动作。
const Course := preload("res://脚本/小学课程.gd")
var care := false
var special:=false
var lecture_response:=false
var variant := 0
var index := 0
var elapsed := 0.0
var code := -1
var lesson := []
var answers := []
var wrong := 0
var correct_card := 0
var options: Array[String] = []
var temperature := 36.5
var pressure := Vector2i(115,75)

func configure(nursing: bool,v: int) -> void:
	care=nursing
	variant=v
	title="体检协助" if care else "课堂协助"
	minutes=.75
	correct_card=(v*2+1)%3
	options.resize(3)
	if care:
		temperature=[36.4,36.8,36.5,37.1,36.7,36.9][v]
		pressure=[Vector2i(116,74),Vector2i(122,80),Vector2i(108,72),Vector2i(135,85),Vector2i(119,78),Vector2i(127,82)][v]
		# 只比对虚构读数抄录是否一致，不评价身体状况，也不提供诊疗建议。
		options[correct_card]=_readings(temperature,pressure)
		options[(correct_card+1)%3]=_readings(temperature+.2,pressure)
		options[(correct_card+2)%3]=_readings(temperature,pressure+Vector2i(0,2))
	else:
		lesson=Course.lesson("数学",1,13+v*11)
		wrong=v%3
		for i in 3: answers.append(lesson[3] if i==wrong else lesson[2])
		for i in 3: options[(correct_card+i)%3]=str(lesson[2+i])
	brief=title+" · "+step()

func _readings(temp: float,p: Vector2i) -> String:
	return "%.1f °C\n%d / %d"%[temp,p.x,p.y]

func step_count() -> int: return 6

func card_base() -> int: return 4 if care else 5

func choosing_card() -> bool: return index==(4 if care else 3)

func step() -> String:
	if care:
		return ["去水盆清洁双手","读取电子体温计","读取血压计","到记录板核对抄录数据","找右墙与读数完全一致的记录卡","回记录夹完成登记"][mini(index,5)]
	return ["在讲台备课","到黑板写题","找学生桌前答案不对的作业本","在讲台选择正确答案卡","回学生桌订正错题","回讲台登记批改结果"][mini(index,5)]

func expected() -> int:
	if care: return [0,1,2,3,card_base()+correct_card,3][mini(index,5)]
	return [0,1,2+wrong,card_base()+correct_card,2+wrong,0][mini(index,5)]

func begin() -> void: post.unit.start_piece(self)

func use(which: int) -> void:
	if over: return
	if which!=expected():
		if choosing_card() and which>=card_base() and which<card_base()+3:
			post.say("和仪表读数不一致，再对照记录夹" if care else "这张不是正确答案，再核对黑板题目")
		else: post.say("这一步先"+step())
		return
	if choosing_card() and post.unit.hands_full(): return
	if index>(4 if care else 3) and not post.unit.has_card():
		post.unit._return_card(true)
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
		var words: String="%s  %d%%"%[step(),int(elapsed/duration*100)]
		if u.sheet.text!=words: u.sheet.text=words
		return
	u.stop_feedback(self,code,false)
	u.show_result(self,code)
	u._held=null
	code=-1
	elapsed=0
	if index==step_count()-1:
		if not care:u.count_teacher_lesson(self)
		finish()
		return
	index+=1
	u.sheet.text=step()
	post.say(step())

func clear() -> void: post.unit.restore_piece()
