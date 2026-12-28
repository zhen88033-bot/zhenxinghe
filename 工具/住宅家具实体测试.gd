extends SceneTree
const Profile:=preload("res://脚本/市民档案.gd")
class MiniWorld extends Travel:
	func _ready()->void:pass
	func _process(_dt:float)->void:pass
	func _physics_process(_dt:float)->void:pass
class ApartmentLife extends "res://脚本/城市生活.gd":
	func _process(_dt:float)->void:pass
	func sync()->void:
		world.house.furniture.cancel()
		for ch in decor.get_children():ch.free()
		if housed():
			for item in a.items:_furniture(item)
		world.house.furniture.refresh()
var room:CityHome
var p:Player
var c:ApartmentLife
var ctrl
var n:=0
var bad:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,words:String)->void:
	n+=1;print("通过 " if ok else "失败 ",words)
	if not ok:bad+=1
func frames(k:int)->void:
	for i in k:await physics_frame
func place(x:float,z:float)->Vector3:
	return room.get_node("家").position+Vector3(x,.008,z)
func aim(to:Vector3)->void:
	var v:Vector3=(to-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
func key(k:int)->void:
	var e:=InputEventKey.new();e.physical_keycode=k;e.pressed=true
	ctrl._input(e)
func near(at:Vector3)->void:
	p.global_position=room.to_global(at);p.velocity=Vector3.ZERO
	await frames(3)
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	var scene:=Node3D.new();root.add_child(scene);current_scene=scene
	room=preload("res://场景/城市的家.tscn").instantiate();room.transform=Transform3D.IDENTITY;scene.add_child(room)
	p=preload("res://场景/玩家.tscn").instantiate();scene.add_child(p)
	p.set_physics_process(false)
	var w:=MiniWorld.new();w.player=p;w.house=room;w.in_city=true;scene.add_child(w)
	c=ApartmentLife.new();c.world=w;scene.add_child(c);room.add_child(c.decor)
	room.setup_furniture(c);ctrl=room.furniture
	p.life.data.city=Profile.START.duplicate(true);p.life.data.city.lease=72.0
	p.life.data.cash=1000
	await near(place(4.0,2.8))
	var wallet:int=p.life.data.cash
	var original:Array=p.life.data.city.items.duplicate(true)
	check(ctrl.available() and c.housed(),"实际13层租住公寓内可操作")
	check(ctrl.placement_reason("矮凳",place(1,1),0)!="","实体床禁止摆放")
	check(ctrl.placement_reason("矮凳",place(2.96,1),0)!="","隔墙禁止摆放")
	check(ctrl.placement_reason("矮凳",place(7.5,3.0),0)!="","必要出入门路径禁止摆放")
	check(ctrl.placement_reason("矮凳",place(-1,2),0)!="","外墙之外拒绝")
	check(ctrl.placement_reason("矮凳",place(8.2,2.4),0)!="","门厅及厨房通道拒绝")
	var at:Vector3=ctrl.purchase_point("矮凳")
	print("找到空地 ",at-room.get_node("家").position," 原玩家 ",p.global_position)
	check(at.is_finite() and ctrl.placement_reason("矮凳",at,0)=="","购买只找真实可放置地面")
	if not at.is_finite():quit(1);return
	# 旧手机账的实际四元组；测试不为玩家虚构产权。
	c.a.items.append(["矮凳",at,0,0]);c.sync();await frames(4)
	var unit:Node3D=c.decor.get_child(0);var h:StaticBody3D=unit.get_node("家具交互")
	check(h.collision_layer==3,"有效摆放实体可碰撞且可交互")
	aim(h.global_position+Vector3.UP*.22);await frames(3)
	p.ray.force_raycast_update()
	check(p.ray.get_collider()==h,"准星实际命中可搬家具")
	h.use();await frames(2)
	check(ctrl.active() and p.spare==ctrl and is_instance_valid(ctrl.ghost),"实体家具拿起进入预览，不改原账")
	var source:Array=c.a.items[0].duplicate(true)
	key(KEY_R);check(ctrl.yaw==1 and c.a.items[0]==source,"旋转90度仅预览")
	key(KEY_Q);await frames(2)
	check(c.a.items[0]==source and p.spare==null and unit.visible and h.collision_layer==3 and p.life.data.cash==wallet,"取消恢复原物件及账，无现金变化")
	h.use();await frames(2)
	ctrl.at_floor=true;ctrl._set_preview(place(1.0,1.0))
	check(not ctrl.commit_preview() and c.a.items[0]==source,"预览放到床上拒绝提交")
	ctrl.cancel();await frames(2)
	var second:Vector3=Vector3.INF
	for x in range(1,94):
		for z in range(1,33):
			var q:=place(x*.1,z*.1)
			if q.distance_to(at)>.55 and ctrl.placement_reason("矮凳",q,1,0)=="":
				second=q;break
		if second.is_finite():break
	check(second.is_finite(),"找到第二个安全空地")
	if not second.is_finite():quit(1);return
	h.use();await frames(2);key(KEY_R)
	var found:=false
	for delta in [Vector3(.75,0,0),Vector3(-.75,0,0),Vector3(0,0,.75),Vector3(0,0,-.75)]:
		await near(second+delta);aim(room.to_global(second));await frames(8)
		ctrl._aim_floor()
		if ctrl.at_floor and ctrl.reason=="" and ctrl.candidate.distance_to(second)<.10:found=true;break
	check(found,"真实准星瞄地面、视线可达，预览安全落点")
	if not found:print("预览失败 ",ctrl.reason," ",ctrl.candidate," / ",second);quit(1);return
	second=ctrl.candidate
	ctrl.use()
	check(not ctrl.active() and c.a.items[0][1].is_equal_approx(second) and c.a.items[0][2]==1,"实际按下放置，原四元组实体移动并保存旋转")
	await frames(3)
	check(c.decor.get_child(0).position.is_equal_approx(second) and c.decor.get_child(0).get_node("家具交互").collision_layer==3,"刷新模型后仍实际有碰撞")
	check(ctrl.geometry_reason("矮凳",second,0)!="","另一件不能重叠")
	var saved:Dictionary=c.a.duplicate(true)
	c.a.lease=0.0;c.sync();await frames(2)
	check(c.decor.get_child_count()==0 and c.a.items.size()==1,"租期到期只寄存，保留家具所有权")
	p.life.data.city=saved;c.sync();await frames(3)
	check(c.decor.get_child_count()==1 and c.a.items[0][1]==second and c.a.lease==72.0 and Profile.valid(c.a),"续租读档恢复原布置与时间")
	check(p.life.data.cash==wallet and original.is_empty(),"移动摆放不发放、不扣款")
	c.a.items.append(["矮凳",place(7.5,3.0),0,0]);c.sync();await frames(3)
	check(c.decor.get_child(1).get_node("家具交互").collision_layer==2 and c.a.items.size()==2,"旧档不安全位置不堵通道，仍保留所有权可搬走")
	c.a.lease=0.0;c.sync();await frames(2)
	check(not ctrl.purchase_point("矮凳").is_finite(),"无产权时无合法购买位置，不动现金")
	print("住宅实体家具 ",n," 项失败 ",bad)
	quit(1 if bad else 0)
