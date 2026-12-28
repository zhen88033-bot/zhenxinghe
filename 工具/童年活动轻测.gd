extends SceneTree
## 无整城资源：真实角色场景、实体儿童道具、手部抓放、NPC移动串和持久账。
const Book:=preload("res://脚本/童年活动账.gd")
const Story:=preload("res://脚本/人生档案.gd")
const Kid:=preload("res://脚本/人生幼儿园.gd")
const Puzzle:=preload("res://脚本/幼儿拼图.gd")
const Explore:=preload("res://脚本/爬行探索.gd")
const Hands:=preload("res://脚本/小手.gd")
const Toy:=preload("res://脚本/小物件.gd")
const Actor:=preload("res://脚本/旅人.gd")
class MiniLight:
	func indoors(_m): pass
class Home extends Node3D:
	var light:=MiniLight.new()
	func floor_near(at:Vector3)->Vector3:return at
class MiniHud:
	var messages=[]
	func say(w,_t:=3): messages.append(w)
	func _help(_n): pass
class MiniLife extends Control:
	var player:Player
	var age:=.8
	var s:=Story.born(13,20600)
	var day:=DayNight.new()
	var hud:=MiniHud.new()
	var world={"in_city":true}
	func active()->bool:return true
	func years()->float:return age
	func at_home()->bool:return true
class MiniPerson:
	var who:=1
	var at:=Vector3.ZERO
class MiniHouse:
	var attended:=0
	func attend(_i,_d):attended+=1
class MiniFirst:
	func picked(_t):pass
class MiniNurse:
	const NAMES:=["爸爸","妈妈","爷爷","奶奶"]
	var life
	var home
	var player:Player
	var hands
	var who=null
	var house:=MiniHouse.new()
	var adult:=MiniPerson.new()
	var first:=MiniFirst.new()
	var warmth:=0.0
	func _awake()->Array:return [adult]
	func _warm(_i,value):warmth+=value
class MiniGarden extends Node3D:
	func way(_from:Vector3,to:Vector3)->Array:return [to]
class MiniWorkshop:
	var role:=-1
	func reset_role():role=-1
class MiniRoom:
	var workshop:=MiniWorkshop.new()
var p:Player
var l:MiniLife
var n:=0
var bad:=0
func _initialize()->void:run.call_deferred()
func check(v:bool,words:String)->void:
	print("通过 " if v else "失败 ",words);n+=1
	if not v:bad+=1
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1":quit(2);return
	var scene:=Node3D.new()
	root.add_child(scene);current_scene=scene
	p=preload("res://场景/玩家.tscn").instantiate()
	scene.add_child(p);p.set_physics_process(false)
	l=MiniLife.new();l.player=p;l.day.date=20630
	scene.add_child(l)
	p.life.data.story=l.s
	p.life.data.enabled=true
	p.set_baby(.7,true);p._cam_y=.32;p.cam.position.y=.32
	var h:=Home.new();scene.add_child(h)
	var nurse:=MiniNurse.new();nurse.life=l;nurse.home=h;nurse.player=p
	nurse.hands=Hands.new();h.add_child(nurse.hands);nurse.hands.setup(nurse)
	var e:=Explore.new();h.add_child(e);e.setup(nurse);e.lay()
	check(e.flaps.size()==3 and e.basket_spot.get_child_count()>0,"实际三块布页与篮子互动碰撞")
	for i in 3:
		p.global_position=e.flaps[i].global_position+Vector3(0,0,.45)
		nurse.adult.at=p.global_position+Vector3(.5,0,0)
		e.touch(i)
	check(e.opened.size()==3 and e.flap_marks.all(func(q):return q.visible),"翻开三片实体图形")
	check(Book.read(l.s).counts.get("感官",0)==1,"实体感官一次成长")
	e.touch(0);check(Book.read(l.s).counts.get("感官",0)==1,"重复触摸不重复")
	p.global_position=e.basket_spot.global_position+Vector3(0,0,.55)
	nurse.adult.at=p.global_position+Vector3(.6,0,0)
	e.basket_hint()
	var t:=Toy.make(e.GOODS[e.requested]);h.add_child(t)
	t.hand=nurse.hands
	nurse.hands.toys.append(t)
	t.put(p.global_position+Vector3(0,.1,-.3))
	nurse.hands.take(t)
	var d:Vector3=e.basket_spot.global_position+Vector3.UP*.15-p.eye()
	p.look_to(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
	check(e.put(t) and nurse.hands.grasp==null and t.global_position.distance_to(e.basket_spot.global_position)<.4,"真实原玩具归篮，无复制")
	e.taught("不是提示词")
	check(Book.read(l.s).words.is_empty(),"错误教学词不记")
	e.taught(e.CALLS[e.requested])
	check(Book.read(l.s).words.size()==1 and nurse.warmth>0 and nurse.house.attended>0,"成年回应下正确语言词和亲密")
	l.day.date+=1;e.tick(.1)
	check(e.opened.is_empty() and e.flaps.all(func(q):return q.rotation.z==0),"跨日布页复位")
	l.age=4.2;p.set_baby(0,false);p._cam_y=1.02;p.cam.position.y=1.02
	e.tick(.1);check(not e.root.visible,"长大后旧活动勿挡路")
	var g:=MiniGarden.new();scene.add_child(g)
	var kg=Kid.new();g.add_child(kg);kg.life=l;kg.enabled=true;kg.room_x=8.0;kg.set_process(false);kg.room=MiniRoom.new()
	var q:=Puzzle.new();kg.add_child(q);q.setup(kg);q.enable(true)
	l.s.born=l.day.date-int(l.age*365.25)
	var k:=Actor.new();kg.add_child(k);k.position=Vector3(8,.1,-5.5)
	var info:={"n":"小宁","k":19,"s":"女","f":5}
	l.s.mates=[info]
	kg.kids=[[k,info,Vector3.ZERO,0,null,0]]
	var near:=func(at:Vector3):p.global_position=q.to_global(at+Vector3(-.8,-.7,0))
	near.call(q.sources[0]);q.pick(0);q.insert(1)
	check(q.held==0 and q.placed.is_empty(),"实体错误凹槽拒绝")
	near.call(q.slots[0]);q.insert(0)
	check(q.placed==[0] and q.held<0,"实体正确槽位")
	near.call(Vector3(-.4,.75,.64));q.request_friend()
	p.global_position=k.global_position+Vector3(.5,0,0)
	check(q.interact(0),"实际同学接收合作邀请")
	near.call(q.sources[1]);q.pick(1);near.call(q.slots[1]);q.insert(1)
	for i in 360:
		kg._animate(.075);q.tick(.075)
		if q.finished:break
	check(q.finished and q.npc_placed and q.placed.size()==3,"真实NPC移动、取件和放入最后一块")
	check(Book.read(l.s).counts.get("拼图",0)==1 and Book.read(l.s).counts.get("合作",0)==1 and info.f==10,"完整合作才计成长和同伴关系")
	check(p.life.data.get("npc_lives",{}).get("people",{}).size()>0,"现有NPC人生关系接入")
	q.reset_game();near.call(q.sources[0]);q.pick(0)
	p.global_position=Vector3.ZERO;q.tick(.1)
	check(q.held<0 and q.placed.is_empty(),"离开可取消和释放实体件")
	check(Book.valid(l.s.early_play),"持久账合法")
	l.day.free()
	print("童年活动轻测 %d项，失败 %d"%[n,bad]);quit(bad)
