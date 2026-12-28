extends SceneTree
## 轻量实际玩家、家庭物件、真实角色与 Carry/Spot，不加载整个城市。
const Story:=preload("res://脚本/人生档案.gd")
const F:=preload("res://脚本/人生家庭账.gd")
const N:=preload("res://脚本/NPC人生接入.gd")
const Adult:=preload("res://脚本/人生成年家庭活动.gd")
const Actor:=preload("res://脚本/旅人.gd")
class Home extends Node3D:
	var rug:=Marker3D.new()
	func _ready():add_child(rug)
	func floor_near(p:Vector3)->Vector3:return Vector3(p.x,0,p.z)
class House extends Node:
	func doing(_i:int)->String:return "看书"
	func attend(_i:int,_t:float)->void:pass
class Hud extends RefCounted:
	func say(_s:String,_n:float=4.0)->void:pass
class Life extends RefCounted:
	var world:Dictionary={}
	var player:Player
	var s:Dictionary={}
	var day:Dictionary={}
	var family:Array=[]
	var household:Node
	var hud:=Hud.new()
	func active()->bool:return true
	func years()->float:return float(day.date-s.born)/365.25
class Harness extends Node3D:
	var life:=Life.new()
	var members:Dictionary={}
	func plaza()->Vector3:return Vector3(35,0,0)
	func grand_profile(i:int,d:int)->Dictionary:
		var g:Dictionary=F.adult(life.s,d).grandchildren[i]
		return N.ensure(life.player.life,N.person_id(g.seed,g.born),{"name":g.name,"born":g.born,"sex":g.sex},d)
var total:=0;var failures:=0
func check(ok:bool,label:String):
	total+=1;print(label," ",ok)
	if not ok:failures+=1
func _initialize():run.call_deferred()
func run():
	var u:=Harness.new();root.add_child(u)
	var home:=Home.new();u.add_child(home)
	var p:Player=preload("res://场景/玩家.tscn").instantiate();u.add_child(p);p.set_physics_process(false)
	var s:=Story.born(445,18000);s.kin_alive=[true,true];s.track="退休";s.kids=1
	var d:=18000+65*365
	var f:=F.ensure(s,d);f.children[0].born=d-32*365
	var q:=F.companion(s,0,d-730)
	F.companion_seen(s,0,d-730);F.companion_seen(s,0,d-723)
	F.record_union(s,0,q.decision);var g:=F.grand_arrival(s,0,maxi(d,q.due),true);d=maxi(d,q.due)+1
	var father:=Actor.new();father.gear=false;father.grown("退休居民",false,11,94,false);home.add_child(father);father.position=Vector3(.4,0,0)
	var mother:=Actor.new();mother.gear=false;mother.grown("退休居民",true,12,90,false);home.add_child(mother);mother.position=Vector3(2.2,0,0)
	var grand:=Actor.new();grand.gear=false;grand.classmate({"n":g.name,"s":g.sex,"k":g.seed},"");home.add_child(grand);grand.scale=Vector3.ONE*.55;grand.position=Vector3(1,0,2)
	u.members.g0={actor=grand,zone="home"}
	u.life.s=s;u.life.player=p;u.life.day={date=d,hour=19};u.life.world={birth_home=home,in_city=true};u.life.family=[father,mother]
	var h:=House.new();u.add_child(h);u.life.household=h
	p.life.data.story=s;p.life.data.cash=150;p.life.data.food=2
	var ad:=Adult.new();u.add_child(ad);ad.setup(u);ad.tick(.3)
	check(is_instance_valid(ad.station) and ad.supplies.has("food"),"真实边几及食物模型")
	p.position=ad.station.global_position+Vector3(0,0,.5);ad.tick(.3)
	var original=ad.supplies.food.node
	ad.supplies.food.spot.use()
	check(ad.held==original and p.spare==ad.tray and p.life.data.food==2,"实物原件抱在手里，未先扣餐份")
	p.position=father.global_position+Vector3(.5,0,.7);ad.tick(.3)
	check(ad.available("p0") and ad.receivers.p0.spot.collision_layer==2,"现有父亲角色真实交物点")
	ad.receivers.p0.spot.use()
	check(p.life.data.food==1 and F.adult(s,d).care_count[0]==1 and ad.held==null and p.spare==null,"父母实体交物扣一次，双手归还")
	p.position=ad.station.global_position+Vector3(0,0,.5);ad.fund(50)
	check(p.life.data.cash==100 and F.estate(s)==50,"实际场景备用金转账")
	ad.fund(-50)
	check(p.life.data.cash==150 and F.estate(s)==0,"实体取款守恒")
	ad.tick(.3);ad.supplies.book.spot.use();var book=ad.held
	p.position=grand.global_position+Vector3(.5,0,.7);ad.tick(.3);ad.receivers.g0.spot.use()
	check(ad.reading_key=="g0" and book.get_parent()==grand and g.days==0,"同一本绘本实际交到孙辈手上，未计陪伴")
	ad.read_tick(2.0)
	p.position=Vector3(25,0,0);ad.read_tick(.1)
	check(g.days==0 and ad.held==null and ad.reading_key=="","中途离开无假账")
	p.position=ad.station.global_position+Vector3(0,0,.5);ad.tick(.3);ad.supplies.book.spot.use()
	p.position=grand.global_position+Vector3(.5,0,.7);ad.tick(.3);ad.receivers.g0.spot.use()
	for i in 55:ad.read_tick(.1)
	check(g.days==1 and ad.held==null and p.spare==null,"共读连续五秒才计一次真实祖孙陪伴")
	check(Story.valid(s) and preload("res://脚本/生存.gd").valid(p.life.data),"全家庭及实际生存数据存档合法")
	# 实体同行状态的受控轻测，另有整座城市实际按键步行专项检查真实地面和阻碍。
	var partner:=Actor.new();partner.gear=false;partner.grown("退休居民",true,21,65,false);u.add_child(partner)
	partner.position=u.plaza()+Vector3(4,.1,-4.7)
	u.members.partner={actor=partner,zone="plaza",goal=Vector3.ZERO,route=PackedVector3Array()}
	s.partner="林清禾";p.position=u.plaza()+Vector3(4,.1,-3.4);ad.tick(.3)
	ad.begin_walk()
	check(ad.walk_key=="partner","实际家人路线实体开始")
	p.position=u.plaza()+Vector3(24,0,24)
	for i in 60:ad.walk_tick(.1)
	check(ad.walk_key.is_empty() and F.adult(s,d).outing_count==0,"走开不计同行")
	p.position=u.plaza()+Vector3(4,.1,-3.4);ad.begin_walk()
	for i in 800:
		if ad.walk_key.is_empty():break
		var r:Dictionary=u.members.partner
		if not r.route.is_empty():
			partner.position=partner.position.move_toward(r.route[0],.11)
			if partner.position.distance_to(r.route[0])<.08:r.route=PackedVector3Array()
		p.position=p.position.move_toward(partner.position+Vector3(0,0,1.8),.21)
		ad.walk_tick(.1)
	check(ad.walk_key.is_empty() and F.adult(s,d).outing_count==1,"实际两角色受控推进满足路线、距离与时长约束才记一次")
	print("ADULT ENTITY ",total," assertions failures ",failures)
	u.queue_free();await process_frame
	quit(0 if failures==0 else 1)
