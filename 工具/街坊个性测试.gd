extends SceneTree
const Plan := preload("res://脚本/街坊日程.gd")
const Book := preload("res://脚本/NPC人生账.gd")
var failed := 0
var passed := 0

func check(ok: bool, title: String) -> void:
	print(title," ",ok)
	if ok: passed += 1
	else: failed += 1

func _initialize() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	var r := Plan.new()
	r.setup(null,"测试居民","上班族",1050,Color.WHITE,1.0)
	var day := 20500
	r.npc_profile = Book.create("居民:"+r.npc_id,{"name":r.name,"age":32,"job":r.job},day)
	r.plan(8,12,"星华广场","办公",Vector2.ZERO)
	r.plan(12,13,"星华广场","自由活动",Vector2.ZERO)
	r.plan(10,11,"星华广场","散步",Vector2.ZERO,Vector2.RIGHT)
	r.schedule.back().holiday = true
	var p := r.npc_profile
	r.select_task(day,10,false,false,false)
	check(r.action=="办公","工作日")
	r.select_task(day,10,true,false,false)
	check(r.action=="散步","休息日")
	p.traits["外向"]=90
	r.select_task(day,12,false,false,false)
	check(r.action=="活动肩膀","交界点切到个人活动")
	p.traits["外向"]=20
	r.select_task(day,12,false,false,false)
	check(r.action=="远眺","同一人不同性格夹具")
	p.born=day-13*366
	p.interests=["篮球","绘画"]
	r.select_task(day,12,false,false,false)
	check(r.action=="原地小跳","少年兴趣")
	p.born=day-65*366
	p.interests=["运动","摄影"]
	r.select_task(day,12,false,false,false)
	check(r.action=="舒展筋骨","老年兴趣")
	p.health=43
	r.select_task(day,12,false,false,false)
	check(r.action=="歇脚","身体不适")
	p.job="退休"
	r.select_task(day,10,false,false,false)
	check(r.action!="办公","退休后停止原岗位")
	p.alive=false
	r.select_task(day,10,false,true,false)
	check(r.event.is_empty() and r.action.is_empty(),"已离世不主持节庆")
	print("PERSONAL ",passed," passed / ",failed," failed")
	quit(int(failed>0))
