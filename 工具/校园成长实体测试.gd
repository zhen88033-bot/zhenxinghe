extends SceneTree
## 独立轻量实体场景复用真实成长控制器（非全城）。
const Extra:=preload("res://脚本/校园成长现场.gd")
const B:=preload("res://脚本/校园成长账.gd")
const S:=preload("res://脚本/人生档案.gd")
class FakeHud:
	func say(_t:String,_sec:float=4):pass
class FakeWorld:
	var birth_home:Node3D
	var in_city:=true
class FakeHouse extends Node3D:
	var desk:=Node3D.new()
class FakeFamily:
	func doing(_i:int)->String:return "休息"
class FakeHomeScene:
	var spoke:=false
	func gesture(_title:String,_index:int):spoke=true
class FakeLife:
	var s:Dictionary
	var world:=FakeWorld.new()
	var player:Player
	var day:=DayNight.new()
	var hud:=FakeHud.new()
	var family:Array=[]
	var household:=FakeFamily.new()
	var home_scenes:=FakeHomeScene.new()
	var home:=false
	func active()->bool:return true
	func at_home()->bool:return home
class FakeClass extends Node3D:
	var life:FakeLife
	var small:=false
	var room:=Node3D.new()
	var half:=5.2
	var mid:=-6.0
	var period:=-1
	var exam:=""
var l:FakeLife
var c:FakeClass
var e
var fail_n:=0
func _initialize():run.call_deferred()
func check(ok:bool,title:String):
	print("通过 " if ok else "失败 ",title)
	if not ok:fail_n+=1
func put(n:Node3D):
	l.player.global_position=n.global_position+Vector3(0,0,.85)
func use(name_:String):
	put(e.nodes[name_])
	e.nodes[name_].get_node("互动").use()
func choice(site:String,i:int):
	put(e._answers[site][i][0])
	e._answers[site][i][1].use()
func run():
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	var world:=Node3D.new();root.add_child(world)
	var home:=FakeHouse.new();world.add_child(home);home.add_child(home.desk);home.position=Vector3(40,0,0)
	var p:Player=preload("res://场景/玩家.tscn").instantiate()
	world.add_child(p);p.set_physics_process(false)
	var d:=DayNight.day_of(2026,10,14)
	l=FakeLife.new();l.s=S.born(739,d-8*365)
	l.world.birth_home=home;l.player=p;l.day.date=d;l.day.hour=12; l.day.running=false
	c=FakeClass.new();world.add_child(c);c.add_child(c.room);c.life=l;c.small=true
	e=Extra.new();e.setup(c)
	check(e.nodes.size()==2 and e.nodes["领取班务"].get_node("互动").collision_layer==2,"小学存在两个真实班务节点")
	use("领取班务")
	check(e.active=="小学班务" and is_instance_valid(e.held),"携带班书实际模型")
	use("归还班书");e.tick(2.0)
	check(B.count(l.s,"小学班务")==0,"只整理一半不计")
	p.global_position=Vector3(0,0,40);e.tick(.3)
	check(e.active=="" and B.count(l.s,"小学班务")==0,"离开立即取消")
	use("领取班务");use("归还班书");e.tick(4.1)
	check(B.count(l.s,"小学班务")==1,"归齐班书")
	use("领取班务");use("归还班书");e.tick(4.1)
	check(B.count(l.s,"小学班务")==1,"同日重复不刷班务")
	e.clear()
	l.s=S.born(733,d-14*365);l.s.track="初中";l.s.rebel=55
	c.small=false;e=Extra.new();e.setup(c)
	check(e.nodes.size()==10 and is_instance_valid(e.campus_root),"初中实体错题、社团、家中计划")
	l.home=true;use("谈家庭意见");l.home=false
	check(B.data(l.s).plan.date==d,"实际纸本计划保存")
	use("错题领取");use("数学订正")
	check(e._answers["数学订正"].all(func(a):return a[0].visible and a[1].collision_layer==2),"开启三张独立答案实体")
	choice("数学订正",1)
	check(B.count(l.s,"初中备考·数学")==0,"答错不计")
	choice("数学订正",0)
	check(B.count(l.s,"初中备考·数学")==1 and e.active=="" and e._answers["数学订正"].all(func(a):return a[1].collision_layer==0),"答对计训练并收起答案")
	use("社团领取");use("科学活动");choice("科学活动",2)
	check(B.count(l.s,"初中社团·科学")==0,"装错顺序不计")
	for i in 3:choice("科学活动",i)
	check(B.count(l.s,"初中社团·科学")==1 and e.instruments["科学模型"].position==Vector3(0,.31,0),"实际模型组装完成")
	use("社团领取");use("球队活动");choice("球队活动",0);e.tick(1.0)
	check(B.count(l.s,"初中社团·球类")==0,"球体未命中")
	choice("球队活动",1);e.tick(1.0)
	check(B.count(l.s,"初中社团·球类")==1,"可见球体命中目标")
	l.home=true;use("提交折中计划")
	check(B.count(l.s,"初中家庭协商")==0,"家人不在不完成协商")
	var adult:=Node3D.new();home.add_child(adult);adult.position=Vector3(0,0,1.6);l.family.append(adult)
	use("提交折中计划")
	check(B.count(l.s,"初中家庭协商")==1 and l.s.rebel==51 and l.home_scenes.spoke,"家人实际在场认可计划")
	use("提交折中计划")
	check(B.count(l.s,"初中家庭协商")==1,"不重复家庭成长")
	l.home=false
	var rng:=RandomNumberGenerator.new();rng.seed=733
	S.new_class(l.s,rng,true,17);p.life.data.story=l.s
	var peer:Dictionary=l.s.mates[0]
	var before:int=peer.f
	e.chat(peer);put(e.nodes["同学互助"])
	for i in 25:e.tick(.25)
	check(is_instance_valid(e.peer_actor) and e.peer_actor.global_position.distance_to(e.nodes["同学互助"].global_position)<2.1,"真实同班演员走到会合点")
	use("同学互助");choice("同学互助",0);choice("同学互助",1)
	check(e._sequence==1 and B.count(l.s,"初中好友互助")==0,"伙伴未回应不能跳过")
	e.tick(1.6);choice("同学互助",1);choice("同学互助",2)
	check(B.count(l.s,"初中好友互助")==1 and peer.f==mini(100,before+4),"同一真实同学回应后交换记录并增好感")
	check(B.valid(bytes_to_var(var_to_bytes(l.s.school_growth))),"持久字段合法")
	e.clear();l.day.free()
	print("校园成长实体失败数 ",fail_n);quit(1 if fail_n else 0)
