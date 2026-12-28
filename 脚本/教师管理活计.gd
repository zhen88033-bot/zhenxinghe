extends "res://脚本/活计.gd"
## 管理岗位正式派单，完成后仍由原岗位系统一次工资结算。
var special:=true
var kind:=""
var index:=0
var wrong:=-1
var options:Array=[]
var proof:=false
func configure(which:String)->void:
	kind=which
	title=which
	minutes=1.0 if kind=="班级管理" else 1.15
	brief="到教务柜领取"+which+"的实际材料，完成现场记录后交主管"
func step_count()->int:return 1
func card_base()->int:return -100
func begin()->void:post.unit.teacher_desk.begin(self)
func use(_n:int)->void:post.say("这份管理工单在教师教务柜和对应实体站点")
func step()->String:return post.unit.teacher_desk.step_words()
func tick(dt:float)->void:post.unit.teacher_desk.tick(self,dt)
func clear()->void:post.unit.teacher_desk.cancel()
