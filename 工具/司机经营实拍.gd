extends SceneTree
## DREAM_TEST=1 且隔离测试存档，godot --windowed --script 本脚本。实际游戏新增实体，无需伪改前图。
const P:=preload("res://脚本/代表职业账.gd")
const B:=preload("res://脚本/供货链账.gd")
var hud
var w:Travel
var p:Player
var camera:Camera3D
var out:="user://司机经营实拍/"
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await physics_frame
func shot(title:String,origin:Node3D,from:Vector3,look:Vector3)->void:
	p.global_position=origin.to_global(from);p.velocity=Vector3.ZERO;w._surround(true)
	await frames(8)
	hud.hide();camera.current=true
	camera.look_at_from_position(origin.to_global(from),origin.to_global(look))
	for i in 8:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out+title+".jpg",.94)
func run()->void:
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(10)
	hud=current_scene.get_node("界面");w=hud.travel;p=w.player
	var f=hud.freight;f.auto=false;f.supply.auto=false
	w.arrange(true);w.day_night.running=false;w.day_night.hour=11.0;w.day_night.date=10
	w.day_night.set_season(1);w.day_night.climate=Vector4.ZERO
	p.can_drive=true;p.life.data.enabled=true;p.life.data.cash=10000
	camera=Camera3D.new();camera.far=5000;camera.fov=67;current_scene.add_child(camera)
	var m=f.driver_business
	await shot("01真实待售车辆和原公车",f.depot,Vector3(24,2.6,-12.2),Vector3(14,1,-21))
	p.global_position=m.desk.to_global(Vector3(0,.15,2));m.confirm()
	await shot("02实体负责人办理购车",m.desk,Vector3(0,1.7,3.5),Vector3(0,1.3,-.15))
	await shot("03已购实体自营货车",m.truck,Vector3(1.6,2.3,5.2),Vector3(0,1.2,0))
	# 实拍专用历史职级夹具：截图仍为游戏真实模型/操作，不是生图。
	for i in 3:
		P.mark(p.life,"司机","装车",11+i,"shot-load%d"%i)
		P.mark(p.life,"司机","真实送达",11+i,"shot-deliver%d"%i)
	w.day_night.date=13;p.global_position=m.desk.to_global(Vector3(0,.15,2));m.confirm()
	B.deposit(p.life,"hub","milk_box",4,"实拍已有仓库货",f.supply.now())
	await shot("04四类实体合同及成本",m.desk,Vector3(0,1.6,2.5),Vector3(0,1.2,.1))
	p.global_position=m.desk.to_global(Vector3(0,.15,2));m.delegate("milk_shop")
	if not f.supply.active.is_empty():
		var j:Dictionary=f.supply.active.values()[0]
		for i in 900:
			if j.phase=="在途":break
			await physics_frame
		if j.phase=="在途":await shot("05实际供货车载承运面单",j.truck.ride,Vector3(5.6,3.0,5.4),Vector3(0,1.2,0))
	quit()
