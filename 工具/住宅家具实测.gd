extends SceneTree
## 真实主世界、手机租赁与购买、准星实体操作及真实存档。
const Profile:=preload("res://脚本/市民档案.gd")
const Saves:=preload("res://脚本/存档.gd")
var ui
var phone
var world:Travel
var p:Player
var home:CityHome
var ctrl
var bad:=0
var n:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	n+=1;print("通过 " if ok else "失败 ",msg)
	if not ok:bad+=1
func frames(count:int)->void:
	for i in count:await physics_frame
func point(x:float,z:float)->Vector3:return home.get_node("家").position+Vector3(x,.008,z)
func walk_to(pt:Vector3)->void:
	p.global_position=home.to_global(pt);p.velocity=Vector3.ZERO
	await frames(5)
func aim(at:Vector3)->void:
	var d:Vector3=(at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func key(code:int)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=true
	root.push_input(e,true)
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await frames(8)
	ui=current_scene.get_node("界面");phone=ui.phone;world=ui.travel;p=ui.player;home=world.house;ctrl=home.furniture
	ui.day_night.running=false
	p.life.data.cash=1000
	phone.execute("购矮凳")
	check(phone.a.items.is_empty() and p.life.data.cash==1000,"没住房且在村外不能买家具扣款")
	phone.execute("租")
	check(phone.a.lease==72.0 and p.life.data.cash==910,"原手机真实租约和租金")
	world.arrange(true)
	await walk_to(point(4.0,2.8))
	check(world.in_city and home.at_home(p.global_position),"真实主世界13层住宅")
	phone.execute("购矮凳")
	check(phone.a.items.size()==1 and p.life.data.cash==878,"原手机购买真实合法送达、一次扣款")
	if phone.a.items.is_empty():quit(1);return
	phone.close();await frames(6)
	var node:Node3D=phone.city.decor.get_child(0);var h:StaticBody3D=node.get_node("家具交互")
	aim(h.global_position+Vector3.UP*.22);await frames(4);p.ray.force_raycast_update()
	check(p.ray.get_collider()==h and p.target==h,"真实主世界准星锁定家具")
	var compare_at:=home.to_global(point(3.62,3.12)+Vector3.UP*1.50)
	var compare_to:=home.to_global(point(4.50,2.10)+Vector3.UP*.35)
	await photo("01 摆放前",compare_at,compare_to)
	key(KEY_E);await frames(2)
	check(ctrl.active() and p.spare==ctrl,"真实按键拿起")
	var source:Array=phone.a.items[0].duplicate(true)
	key(KEY_R)
	check(ctrl.yaw==1 and phone.a.items[0]==source,"真实按键旋转未改账")
	key(KEY_Q);await frames(2)
	check(not ctrl.active() and phone.a.items[0]==source and p.life.data.cash==878,"真实按键取消恢复原状")
	aim(h.global_position+Vector3.UP*.22);await frames(4);key(KEY_E);await frames(2)
	if not ctrl.active():quit(1);return
	key(KEY_R)
	var found:=false
	var second:=Vector3.ZERO
	for x in range(32,60):
		for z in range(10,27):
			var q:=point(x*.10,z*.10)
			if q.distance_to(source[1])>.42 and ctrl.placement_reason("矮凳",q,1,0,false)=="":
				for delta in [Vector3(.75,0,0),Vector3(-.75,0,0),Vector3(0,0,.75),Vector3(0,0,-.75)]:
					await walk_to(q+delta);aim(home.to_global(q));await frames(4);ctrl._aim_floor()
					if ctrl.at_floor and ctrl.reason=="" and ctrl.candidate.distance_to(q)<.1:found=true;second=ctrl.candidate;break
				if found:break
		if found:break
	check(found,"真实准星找第二个合法摆放位置")
	if not found:quit(1);return
	await photo("02 拿起与绿色落点",p.cam.global_position,home.to_global(second))
	key(KEY_E);await frames(4)
	check(not ctrl.active() and phone.a.items[0][1].distance_to(second)<.1 and phone.a.items[0][2]==1,"实际按键移动旋转保存")
	await photo("03 摆放后",compare_at,compare_to)
	var saved:Array=phone.a.items.duplicate(true)
	phone.execute("移");phone.execute("转")
	check(phone.a.items==saved,"原手机移转不可绕过实体合法性")
	check(Saves.save_game(current_scene,ui.dream,world),"使用原真实存档")
	phone.a.lease=0.0;phone.city.sync()
	check(phone.city.decor.get_child_count()==0 and phone.a.items==saved,"租期到期寄存物件")
	phone.execute("租")
	check(phone.city.decor.get_child_count()==1 and phone.a.items==saved and p.life.data.cash==788,"续租原物件和位置")
	ui._load_game();await frames(4)
	check(phone.a.items==saved and phone.a.lease==72.0 and Profile.valid(phone.a),"真实读档恢复布置和租期")
	print("住宅家具主世界 ",n," 项，失败 ",bad)
	quit(1 if bad else 0)
func photo(_title:String,_camera:Vector3,_target:Vector3)->void:pass
