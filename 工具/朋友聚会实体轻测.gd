extends SceneTree
## DREAM_TEST=1 godot --headless --script res://工具/朋友聚会实体轻测.gd
const Meetup:=preload("res://脚本/朋友聚会.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Profile:=preload("res://脚本/市民档案.gd")
class FakeLife:
	var data:Dictionary={"cash":100,"city":Profile.START.duplicate(true),"needs":[100.,50.,50.,50.,50.,50.]}
	func change(i:int,a:float)->void:data.needs[i]+=a
class FakePlayer extends Node3D:
	var life:=FakeLife.new()
	var riding=false
	var flying=false
class FakeWorld:
	signal notice(text:String)
	var player:=FakePlayer.new()
	var city:=Node3D.new()
	var in_city:=true
	var day_night:Dictionary={"date":20000,"hour":18.0}
class FakeActor extends Node3D:
	func pose(_a,_b,_c,_d,_e):pass
class Fixture extends Node:
	const PEOPLE:=["小满","阿青","林溪"]
	var world:=FakeWorld.new()
	var market:=Node3D.new()
	var friends:Array=[]
	var a:Dictionary:
		get:return world.player.life.data.city
	func sync():
		for f in friends:f.visible=true
	func friend_near(i):return world.player.global_position.distance_to(friends[i].global_position)<3.2
	func friend_profile(i):return Npc.ensure(world.player.life,"城市熟人:%d"%i,{"name":PEOPLE[i],"age":24+i},world.day_night.date)
	func friend_event(i,place,action,event):return Npc.encounter(world.player.life,friend_profile(i),world.day_night.date,place,action,"朋友",event)
	func _box(parent:Node3D,at:Vector3,size:Vector3,_color:String)->MeshInstance3D:
		var mesh:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=size
		mesh.mesh=box;parent.add_child(mesh);mesh.position=at;return mesh
	func _sign(_parent,_text,_at):pass
var fails:=0
func check(ok:bool,words:String)->void:
	print("通过 " if ok else "失败 ",words)
	if not ok:fails+=1
func _initialize()->void:
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	run.call_deferred()
func run()->void:
	var city:=Fixture.new()
	root.add_child(city);root.add_child(city.world.city);root.add_child(city.world.player)
	city.world.city.add_child(city.market)
	for i in 3:
		var actor:=FakeActor.new();city.world.city.add_child(actor);city.friends.append(actor)
	var m:=Meetup.new();m.setup(city)
	var p:=city.world.player
	city.a.contacts[0]=5
	check(m.invite(0,"望山路") and p.life.data.cash==100,"预约无扣款")
	p.global_position=m.entry();city.friends[0].global_position=m.entry()
	m.update(.1)
	check(m.meet(0) and m.state().stage==1,"实际地点见面")
	p.global_position+=Vector3(8,0,0)
	m.order_spot.use()
	check(p.life.data.cash==100,"远离柜台拒绝扣款")
	p.global_position=m.order_spot.global_position
	city.friends[0].global_position=p.global_position
	m.order_spot.use()
	check(p.life.data.cash==72 and m.state().stage==2,"真实柜台付款")
	m.order_spot.use();check(p.life.data.cash==72,"再次操作不重复收费")
	p.global_position=m.eat_spot.global_position
	city.friends[0].global_position=p.global_position
	m.eat_spot.use();m.update(.1)
	check(m.state().bites==1 and not m.portions[0][0].visible and m.portions[0][1].visible,"第一口后实体餐食减少")
	p.global_position+=Vector3(20,0,0)
	m.eat_spot.use()
	check(m.state().bites==1 and city.a.contacts[0]==5,"半餐离开保留进度")
	p.global_position=m.eat_spot.global_position
	m.eat_spot.use();m.eat_spot.use()
	check(not m.active() and city.a.contacts[0]==15 and p.life.data.cash==72,"三口完成一次，真实共同记忆")
	var r:=Npc.Book.impression(city.friend_profile(0),Npc.player_id(p.life))
	check(r.memory.size()==1 and r.memory[0].event=="合作","稳定身份实际完成记忆")
	city.world.day_night.hour=10;city.a.contacts[1]=5
	check(m.invite(1,"河畔营地"),"安排营地")
	p.global_position=m.entry();city.friends[1].global_position=m.entry();m.update(.1);m.meet(1)
	var start:Vector3=city.friends[1].global_position
	p.global_position+=Vector3(30,0,0);m.update(1)
	check(city.friends[1].global_position.is_equal_approx(start),"离开时朋友不会自行跑完")
	p.global_position=start;m.update(1)
	check(city.friends[1].global_position.distance_to(start)>1.0,"同行实际移动")
	p.global_position=m.trail_spot.global_position;city.friends[1].global_position=p.global_position;m.trail_spot.use()
	p.global_position=m.rest_spot.global_position;city.friends[1].global_position=p.global_position;m.rest_spot.use()
	check(not m.active() and p.life.data.cash==72 and city.a.contacts[1]==15,"营地两节点完成")
	print("朋友聚会实体轻测失败数 ",fails);quit(fails)
