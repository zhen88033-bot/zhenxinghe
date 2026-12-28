extends SceneTree
## 新自主场景实际入口和原场景夹具；DREAM_TEST=1，不开发现实政务/执法权限。
const RU:=preload("res://脚本/文体公服补位.gd")
const SU:=preload("res://脚本/政务与监管.gd")
class Ground extends Node3D:
	func clear_site(_at:Transform3D,_extent:Vector2):pass
class UI:
	func say(_s:String,_sec:float=3):pass
var p:Player
var travel:Travel
var clock:DayNight
var ui
var n:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(v:bool,label:String)->void:
	n+=1
	print("通过 " if v else "失败 ",label)
	if not v:failed+=1
func frames(k:int)->void:
	for i in k:await physics_frame
func verify(u,manual:bool)->void:
	var a=u.public_flow
	check(is_instance_valid(a) and a.rack.size()==3,"实际服务节点 "+String(u.name))
	p.velocity=Vector3.ZERO;p.global_position=u.to_global(Vector3(0,.2,6.8))
	if not manual:await frames(28)
	if manual:a.tick(.1,true,false)
	var moved:=false
	var hand:=false
	var visitor_hand:=false
	var duplicate:=false
	var busy_test:=false
	var run_seen:=false
	var before:int=u.post.row().owed if not manual else 0
	var prev:Vector3=a.staff.at
	var start_count:int=a.handled
	for i in (1600 if manual else 60*45):
		if manual:a.tick(.075,true,false)
		else:await physics_frame
		if a.staff.at.distance_to(prev)>1.0:moved=true
		if a.hand.visible:hand=true
		if a.visitor_boxes[a.active_index].visible:visitor_hand=true
		if a.hand.visible and a.visitor_boxes[a.active_index].visible:duplicate=true
		if a.mode=="训练":run_seen=true
		if a.mode=="搬运" or a.mode=="办理" and not busy_test:
			# 玩家接下原有工作时，不抢原业务，也不会产生假回执。
			if manual:
				var state:String=a.mode;var prev_count:int=a.handled
				for j in 20:a.tick(.1,true,true)
				busy_test=a.mode==state and a.handled==prev_count
		if a.handled>start_count:break
	check(moved and hand and visitor_hand,"NPC自主排队、移交实体、员工实际步行")
	check(not duplicate,"同一件实体不在两人手中")
	check(a.handled==start_count+1 and a.rack[0].visible,"一次实际服务结果留痕")
	if manual:check(busy_test,"玩家作业时NPC暂停，结果不重复")
	if a.kind==2:check(run_seen and a.race_leg==1,"学员跑过开放终点后才计服务")
	if a.kind in [8,9]:check(a.checked_samples==1 and u.filed[0].visible,"实际样本进入正确回执格")
	if not manual:check(u.post.row().owed==before,"自主NPC不增加玩家工资")
	if manual:
		a.player_finished()
		check(a.player_handled==1 and a.rack[1].visible,"玩家实际完成业务有独立现场成果")
		a.tick(.1,false,false)
		check(not a.staff.actor.visible and not a.opened,"关闭营业/离开暂停服务")
func run()->void:
	var fixture:bool="fixture" in OS.get_cmdline_user_args()
	var units:Array=[]
	if fixture:
		var holder:=Ground.new();root.add_child(holder)
		p=preload("res://场景/玩家.tscn").instantiate();holder.add_child(p);p.set_physics_process(false)
		travel=Travel.new();clock=DayNight.new();clock.hour=11;travel.player=p;travel.day_night=clock;travel.in_city=true
		ui=UI.new()
		for id in [0,1,2,3,4,6]:
			var u:=RU.new();u.configure(id);holder.add_child(u);u.position=Vector3(id*20,0,0)
			u.world=travel;u.player=p;u.hud=ui;u.set_physics_process(false);u.post.set_physics_process(false);u.build();units.append(u)
		for i in 2:
			var u:=SU.new();u.inspect=i==1;u.name="模拟政务窗口" if i==0 else "模拟市场巡查";u.boss="测试";holder.add_child(u);u.position=Vector3(160+i*25,0,0)
			u.world=travel;u.player=p;u.hud=ui;u.set_physics_process(false);u.post.set_physics_process(false);u.build();units.append(u)
	else:
		change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await physics_frame
		ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel;clock=ui.day_night;clock.running=false;clock.hour=11;travel.arrange(true)
		await frames(30)
		units=travel.city.units.filter(func(u):return (u is RU and u.id in [1,2,6]) or (u is SU and not u.inspect))
		var court=travel.city.get_node_or_null(RU.NAMES[7]);check(court!=null and court.post==null,"法院继续只可旁听")
	check(units.size()==(8 if fixture else 4),"目标实体岗位数量")
	for u in units:await verify(u,fixture)
	print("R/S自主专项 ",n," 项；失败 ",failed)
	quit(1 if failed else 0)
