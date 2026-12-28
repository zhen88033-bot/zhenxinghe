extends SceneTree
const P:=preload("res://脚本/代表职业账.gd")
var pass_n:=0
var fail_n:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	print("通过 " if ok else "失败 ",msg)
	if ok:pass_n+=1
	else:fail_n+=1
func frames(n:int)->void:
	for i in n:await physics_frame
	for i in 3:await process_frame
func shot(title:String)->void:
	if DisplayServer.get_name()=="headless":return
	for i in 8:await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/test/career-shots")
	root.get_texture().get_image().save_jpg("res://.godot/test/career-shots/"+title+".jpg",.94)
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	seed(576);change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(10)
	var ui=current_scene.get_node("界面")
	var p:Player=ui.player
	var phone=ui.phone
	phone.open();await frames(6)
	phone.go("求职");check(phone.codes.has("页职业生涯"),"真实手机求职页显示五职业生涯入口")
	await shot("求职改后")
	var before:Dictionary=p.life.data.get("career_development",{}).duplicate(true)
	var cash:int=p.life.data.cash
	phone.go("职业生涯")
	for role in P.TRACKS:
		check(phone.rows.any(func(row):return String(row.get("text","")).begins_with(role+" ·")),"真实职业页 "+role)
	var destinations:Array=phone.rows.filter(func(row):return String(row.get("text","")).begins_with("前往 "))
	check(destinations.size()==5,"五种职业找到真实可导航工作地点")
	check(p.life.data.get("career_development",{})==before and p.life.data.cash==cash,"查看时不会虚构工作记录或现金")
	await shot("真实职业生涯页面")
	phone.close()
	print("CAREER PHONE ",pass_n," passed / ",fail_n," failed")
	quit(fail_n)
