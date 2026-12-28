extends SceneTree
## 真实游戏运行中的机场实体流程与观光客舱实拍。窗口 1280×720，禁锁鼠标、隔离存档。
const Art:=preload("res://脚本/机场建筑.gd")
const Book:=preload("res://脚本/机场票账.gd")
const OUT:="C:/枕星河-Dot-Air实拍/新玩法/"
var ui
var p:Player
var travel:Travel
var a
func _initialize()->void: run.call_deferred()
func frames(n:int)->void:
	for i in n: await physics_frame
func aim(at:Vector3)->void:
	var d:Vector3=(at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func put(at:Vector3)->void:
	p.velocity=Vector3.ZERO;p.global_position=at;await frames(6)
func use(spot:StaticBody3D)->bool:
	aim(spot.get_child(0).global_position);await frames(5)
	if p.target!=spot: print("未命中 ",spot.prompt()," 实际 ",p.target.prompt() if p.target else "空");return false
	var k:=InputEventKey.new();k.physical_keycode=KEY_E;k.pressed=true;root.push_input(k,true);await frames(5);return true
func walk(target:Vector3,sec:=26.0,body:Node3D=null)->bool:
	if body==null:body=a
	for i in int(sec*60):
		var d:=body.to_global(target)-p.global_position
		if Vector2(d.x,d.z).length()<.38:p.touch_keys.erase(KEY_W);await frames(7);return true
		p.look_to(atan2(-d.x,-d.z),0.0);p.touch_keys[KEY_W]=1.0;await physics_frame
	p.touch_keys.erase(KEY_W);print("实际走动失败 ",target);return false
func shot(title:String,eye:Vector3,look:Vector3,body:Node3D=null)->void:
	if body==null:body=a
	for i in 20:
		p.velocity=Vector3.ZERO;p.global_position=body.to_global(eye)-Vector3.UP*p._cam_y;aim(body.to_global(look));await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_jpg(OUT+title+".jpg",.94)
	print("实拍 ",title," ",err)
func run()->void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel;ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,10,18);ui.day_night.hour=10.5;ui.day_night.climate=Vector4.ZERO
	travel.arrange(true);p.life.data.enabled=false;p.life.data.cash=100;p.cam.fov=82.0
	a=ui.transport.airport_service
	await put(a.to_global(Vector3(0,.4,4)))
	if not await walk(Vector3(0,.12,-11.5),18):quit(2);return
	ui.hide();await shot("01-真实开放航站楼大厅",Vector3(0,1.86,-12.2),Vector3(-6,1.75,-27.5));ui.show()
	for target in [Vector3(-10,.12,-13.8),Vector3(-17.8,.12,-13.93)]:
		if not await walk(target):quit(2);return
	if not await use(a.ticket_spot):quit(2);return
	await shot("02-实体售票已购观光票",Vector3(-17.8,1.75,-13.93),Vector3(-17,1.67,-15.5))
	for target in [Vector3(-10,.12,-13.8),Vector3(-10,.12,-21.8),Vector3(-17,.12,-22.35)]:
		if not await walk(target):quit(2);return
	if not await use(a.check_spot):quit(2);return
	await shot("03-实际值机登机牌",Vector3(-16.7,1.75,-22.35),Vector3(-17,1.64,-24.0))
	ui.hide();await shot("04-候机区与实体座椅",Vector3(7,1.85,-25.5),Vector3(10,1.1,-33.5));ui.show()
	for target in [Vector3(18.5,.12,-23.0),Vector3(23.8,.12,-23.8)]:
		if not await walk(target):quit(2);return
	if not await use(a.gate_spot):quit(2);return
	ui.hide();await shot("05-A01实际登机廊桥",Vector3(28,1.77,-23),Vector3(51,1.28,-23));ui.show()
	if not await walk(Vector3(72.7,.26,Art.WALK_Z),36):quit(2);return
	await frames(10)
	if not a.aboard:quit(3);return
	if not await walk(Vector3(0,0,0),8,a.cabin):quit(2);return
	if not await walk(Vector3(0,0,8.0),12,a.cabin):quit(2);return
	ui.hide();await shot("06-真实可走动客舱",Vector3(0,1.77,8.0),Vector3(0,1.28,-8.2),a.cabin);ui.show()
	var launched:=false
	for i in 60*30:
		await physics_frame
		if a.phase=="观光中":launched=true;break
	if not launched:quit(3);return
	# 航班由真实物理帧移动，耐心等待世界地景出现在窗口。
	for i in 60*8: await physics_frame
	ui.hide();await shot("07-观光中客舱看窗外",Vector3(.95,1.30,3.4),Vector3(8,1.05,3.4),a.cabin)
	# 临时观察相机仅用于实际运行验收，玩家仍站在自己的客舱里。
	var c:=Camera3D.new();a.cabin.add_child(c);c.position=Vector3(18,8,20);c.far=12000;c.current=true
	for i in 25:
		c.look_at(a.cabin.global_position+Vector3.UP*1.2)
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+"08-实际世界观光返航途经地景.jpg",.94)
	print("实拍 08-实际世界观光返航途经地景")
	p.cam.current=true;c.queue_free()
	var arrived:=false
	for i in 60*50:
		await physics_frame
		if a.phase=="同址到达":arrived=true;break
	if not arrived:quit(3);return
	await shot("09-同址到达舱门已开放",Vector3(0,1.72,0),Vector3(-4,1.20,0),a.cabin)
	ui.show()
	quit(0)
