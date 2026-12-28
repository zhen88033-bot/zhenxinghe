extends SceneTree
## 真实小学教学楼、初中校园、原住宅。DREAM_TEST=1，隔离XDG。--实拍 只在真实渲染窗口写图。
const S:=preload("res://脚本/人生档案.gd")
const B:=preload("res://脚本/校园成长账.gd")
var p:Player
var ui
var life
var travel:Travel
var fail_n:=0
var c
var e
func _initialize():run.call_deferred()
func check(ok:bool,title:String):
	print("通过 " if ok else "失败 ",title)
	if not ok:fail_n+=1
func frames(n:int):
	for i in n:await physics_frame
	for i in 3:await process_frame
func put(at:Vector3):
	p.global_position=at;p.velocity=Vector3.ZERO;travel._surround(true);await frames(8)
func aim(at:Vector3):
	var v:Vector3=(at-p.eye()).normalized();p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(4)
func use(name_:String):
	var node:Node3D=e.nodes[name_]
	var spot:StaticBody3D=node.get_node("互动")
	await put(node.to_global(Vector3(0,.12,1.0)))
	await aim(spot.global_position+Vector3.UP*.16)
	# 实际游戏的碰撞回调，准星同样需要可瞄准。
	check(p.target==spot or (p.target!=null and p.target==spot.get_parent()),"实体可瞄准 "+name_)
	spot.use()
	await frames(5)
func card(name_:String,i:int):
	var part:Node3D=e._answers[name_][i][0]
	var spot:StaticBody3D=e._answers[name_][i][1]
	await put(part.global_position+Vector3(.0,-.77,.62))
	await aim(spot.global_position+Vector3.UP*.05)
	check(p.target==spot,"实体答案/器件可瞄准 "+name_+" "+str(i))
	spot.use()
	await frames(3)
func shot(t:String):
	if "实拍" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":return
	for i in 8:await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/test/校园成长实拍")
	root.get_texture().get_image().save_png("res://.godot/test/校园成长实拍/"+t+".png")
func select_age(y:int,day:int):
	var story:=S.born(739,day-y*365-30)
	story.track="" if y<12 else "初中"
	story.last=day
	p.life.data.story=story
	p.life.data.enabled=true
	ui.day_night.date=day;ui.day_night.hour=12.1
	life._restored()
	await frames(20)
	c=life.classroom;e=c.growth_extra
	check(is_instance_valid(e.classroom_root),"真实课堂成长道具存在 "+life.stage())
func run():
	if not OS.has_environment("DREAM_TEST") or not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(8)
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel;life=ui.life_story
	travel.arrange(true);ui.day_night.running=false
	var day:=DayNight.day_of(2026,10,14)
	await select_age(8,day)
	var s:Dictionary=life.s
	await use("领取班务")
	check(e.active=="小学班务" and is_instance_valid(e.held),"实体班书领取、尚未计数")
	await use("归还班书");await frames(250)
	check(B.count(s,"小学班务")==1 and e.active=="","实际归还、整理才计班务")
	await shot("小学班书归齐")
	await use("领取班务");await put(c.room.to_global(Vector3(0,0,24)))
	await frames(30)
	check(e.active=="" and B.count(s,"小学班务")==1,"离开教室自由取消")
	var money:int=s.pupil.money
	life.schoolday.family("妈妈");life.schoolday.family("妈妈")
	check(s.pupil.money==money+5+s.wealth*3,"本周零花钱一次")
	s.pupil.savings=15
	check(B.saves(s)==2,"存钱目标可持久")
	await select_age(14,day)
	s=life.s;s.rebel=55.0;s.away=[false,false];s.kin_alive=[true,true];life._restored();await frames(12)
	await use("谈家庭意见")
	check(B.data(s).plan.date==day,"实际住宅计划纸建立当天协商")
	await use("提交折中计划")
	check(B.count(s,"初中家庭协商")==0,"单点家庭纸不虚报协商")
	await use("错题领取");await use("数学订正")
	check(e.phase==2 and B.count(s,"初中备考·数学")==0,"拿实际错题夹、尚未订正")
	await card("数学订正",1)
	check(B.count(s,"初中备考·数学")==0,"实体错误答案不计学习")
	await card("数学订正",0)
	check(B.count(s,"初中备考·数学")==1,"数学正确订正真实记录")
	await shot("初中数学错题")
	await use("社团领取");await use("科学活动")
	await card("科学活动",2)
	check(B.count(s,"初中社团·科学")==0,"错误组装顺序不计")
	for i in 3:await card("科学活动",i)
	check(B.count(s,"初中社团·科学")==1,"三实物顺序完成科学社")
	await shot("初中科学社")
	await use("社团领取");await use("球队活动");await card("球队活动",0);await frames(70)
	check(B.count(s,"初中社团·球类")==0,"可见传球偏离目标不计")
	await card("球队活动",1);await frames(70)
	check(B.count(s,"初中社团·球类")==1,"传球抵达真实目标才记录")
	await put(c.room.to_global(c.seats[c.my_seat]+Vector3(0,.1,.75)))
	for i in 500:
		if not c.mates.is_empty():break
		await physics_frame
	check(not c.mates.is_empty(),"原初中真实同学存在")
	if not c.mates.is_empty():
		var m:Array=c.mates[0]
		await put(m[0].global_position+Vector3(0,.12,1))
		m[3].use()
		await put(e.nodes["同学互助"].global_position+Vector3(0,.12,1.0))
		await frames(240)
		check(is_instance_valid(e.peer_actor),"课间相识后同一真实同学走来社团角")
		await use("同学互助")
		await card("同学互助",0);await frames(110);await card("同学互助",1);await card("同学互助",2)
		check(B.count(s,"初中好友互助")==1,"同学实际回应后交换练习本")
		await shot("初中同学合作")
	ui.day_night.hour=19.2
	await put(life.landing().global_position)
	await frames(90)
	await use("提交折中计划")
	check(B.count(s,"初中家庭协商")==1 and s.rebel<=51,"本人实际订正与社团后家人同意折中计划")
	await use("提交折中计划")
	check(B.count(s,"初中家庭协商")==1,"协商结算不重复")
	await shot("初中家庭协商")
	var saved:Dictionary=bytes_to_var(var_to_bytes(s))
	check(B.valid(saved.school_growth) and S.valid(saved),"成长记录与原人生存档兼容")
	print("校园成长实地失败数 ",fail_n)
	quit(1 if fail_n else 0)
