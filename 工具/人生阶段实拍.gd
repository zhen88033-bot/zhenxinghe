extends SceneTree
## 真实主场景同机位改前（自由探索原有高中房间）/改后（人生高中班级），及新学习和家庭实体实拍。
const S:=preload("res://脚本/人生档案.gd")
const F:=preload("res://脚本/人生家庭账.gd")
var hud
var world:Travel
var p:Player
var life
var cam:Camera3D
var rng:=RandomNumberGenerator.new()
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await physics_frame
func date(y:int,m:int,d:int)->int:return int(Time.get_unix_time_from_datetime_dict({"year":y,"month":m,"day":d,"hour":12,"minute":0,"second":0})/86400)
func image(name_:String,owner:Node3D,eye:Vector3,target:Vector3)->void:
	p.velocity=Vector3.ZERO;p.global_position=owner.to_global(Vector3(eye.x,eye.y-1.5,eye.z))
	world._surround(true)
	await frames(12)
	hud.hide();cam.current=true;cam.look_at_from_position(owner.to_global(eye),owner.to_global(target))
	for i in 8:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://.godot/test/life-shots/"+name_+".jpg",.94)
	print("实拍 "+name_)
	hud.show();p.cam.current=true
func actual(name_:String)->void:
	hud.show();p.cam.current=true
	for i in 8:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://.godot/test/life-shots/"+name_+".jpg",.94);print("实拍 "+name_)
func run()->void:
	if DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute("res://.godot/test/life-shots")
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(10)
	hud=current_scene.get_node("界面");world=hud.travel;p=world.player;life=hud.life_story
	world.arrange(true);world.day_night.running=false;world.day_night.climate=Vector4.ZERO;world.day_night.set_season(1)
	world.day_night.date=date(2026,5,18);world.day_night.hour=8.2
	cam=Camera3D.new();cam.fov=75;cam.far=2500;current_scene.add_child(cam)
	var high=life.classrooms.filter(func(c):return c.high)[0]
	# 原有校园自由模式与人生模式使用同一真实房间、视角，不造假校舍。
	await image("高中改前",high.room,Vector3(4.75,1.62,-10.5),Vector3(-2.3,1.25,-6.0))
	rng.seed=420;var s:=S.born(420,date(2008,6,1))
	s.track="高中";s.edu="初中";s.track_start=date(2023,9,1);s.last=world.day_night.date-1
	S.new_class(s,rng,true,31);p.life.data.story=s;p.life.data.enabled=true
	life._restored()
	await frames(15)
	p.global_position=high.room.to_global(Vector3(4.75,.1,-10.5));world._surround(true)
	for i in 360:
		if high.mates.size()==31 and high.teacher:break
		await physics_frame
	await image("高中改后",high.room,Vector3(4.75,1.62,-10.5),Vector3(-2.3,1.25,-6.0))
	var e:=-1
	for d in range(date(2026,6,1),date(2026,6,15)):
		if S.exam_kind(s,d)=="高考":e=d;break
	if e<0:quit(3);return
	s.last=e-1;world.day_night.date=e;world.day_night.hour=8.05;high.period=-1;high._exam_date=-1
	p.global_position=high.room.to_global(high.seats[high.my_seat]+Vector3(0,.1,.8))
	world._surround(true);await frames(10)
	high.seat_spot.use()
	for i in 200:
		if not high.question.is_empty():break
		await physics_frame
	await actual("真实高中高考")
	high.stand_up()
	# 校园学习角同样是真实场景，不额外盖一栋楼。
	var d2:=date(2026,10,14)
	s.born=date(2005,5,1);s.track="大学";s.track_start=date(2024,9,1);s.edu="高中";s.last=d2-1
	world.day_night.date=d2;world.day_night.hour=10
	life._restored();await frames(8)
	var hub=life.study_hub
	await image("大学与职业学习实训角",hub,Vector3(0,1.8,4.4),Vector3(0,1.1,-.3))
	p.global_position=hub.to_global(Vector3(-2.1,.1,1.2));world._surround(true);await frames(8)
	p.look_to(atan2(-hub.global_basis.z.x,-hub.global_basis.z.z),-.2)
	hub.pick_spot.use();await frames(5);await actual("大学实际抱教材");hub._reset()
	# 成家后真实家庭成员，按既有家中格点摆放，使用测试档案不碰用户存档。
	s.born=d2-25*365;s.track="待业";s.track_start=d2
	F.candidate(s,d2,"林安安")
	for i in 4:F.talk(s,d2+i)
	F.marry(s,d2+3);F.plan_child(s,d2+3)
	var due:int=s.family_play.due
	F.arrival(s,due);s.last=due-1;world.day_night.date=due;world.day_night.hour=19.2
	life._restored();await frames(10)
	var home:Node3D=world.birth_home
	p.global_position=home.rug.global_position;world._surround(true)
	for i in 360:
		if life.family_world.members.has("c0") and life.family_world.members.c0.actor.visible and life.family_world.members.partner.actor.visible:break
		await physics_frame
	await image("成年实际伴侣与孩子",home,home.rug.position+Vector3(0,1.62,2.1),home.rug.position+Vector3(0,.8,0))
	# 死亡回顾中真实子女记录带来传承选项。只展示明确选择，不自动替玩家继承。
	s.family_play.children[0].born=due-21*365-10
	var adult_day:=due
	s.born=adult_day-82*365;s.last=adult_day-1;s.track="退休";s.alive=false;s.cause="自然离世";world.day_night.date=adult_day
	life._show_review()
	await actual("晚年子女传承选择")
	quit(0)
