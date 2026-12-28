extends RefCounted
## 手机只预约；共同经历来自固定开放世界中的见面、餐食或步行。
const Book := preload("res://脚本/手机账.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
const PRICE := 28
var city
var dinner: Node3D
var camp: Node3D
var plates: Node3D
var portions: Array[Array]=[]
var order_spot: StaticBody3D
var eat_spot: StaticBody3D
var trail_spot: StaticBody3D
var rest_spot: StaticBody3D
var stride := 0.0
var polling := 0.0
var a: Dictionary:
	get: return city.a
var data: Dictionary:
	get: return city.world.player.life.data
func now() -> int:
	return city.world.day_night.date*1440+int(city.world.day_night.hour*60)
func state() -> Dictionary:
	return Book.of(data).get("meetup",{})
func active() -> bool:
	return a.guest>=0 and not state().is_empty()
func _id(i: int) -> String:
	return "城市熟人:%d"%i
func invite(i: int, place: String) -> bool:
	if i<0 or i>=city.friends.size() or a.guest>=0 or place not in ["望山路","河畔营地"]:return false
	if a.contacts[i]<(3 if place=="望山路" else 5):return false
	var p: Dictionary=city.friend_profile(i)
	if p.is_empty() or not p.alive:return false
	a.guest=i
	a.date=place
	_adopt()
	city.sync()
	return true
func _adopt() -> void:
	# 兼容旧档中原有的 guest/date。已付餐费只能由实体柜台操作写入。
	var day: int=city.world.day_night.date
	var start := day*1440+(18*60 if a.date=="望山路" else 9*60)
	var length := 5*60 if a.date=="望山路" else 9*60
	if now()>=start+length:start+=1440
	Book.of(data).meetup={"with":_id(a.guest),"owner":Npc.player_id(city.world.player.life),"place":a.date,"start":start,"end":start+length,"stage":0,"bites":0}
func waiting_words() -> String:
	var m:=state()
	if m.is_empty():return "在约定地点见面"
	if now()<m.start:return "等到约定时间："+("18点" if m.place=="望山路" else "9点")
	if m.place=="望山路":return ["找朋友本人见面","一起到聚餐小摊下单 ¥28","到餐桌亲自吃饭"][m.stage]
	return ["到营地与朋友见面","一起走到河边观景标","沿步道到野餐桌"][m.stage]
func _open(m: Dictionary) -> bool:
	return not m.is_empty() and now()>=m.start and now()<m.end
func _say(text: String) -> void:
	city.world.notice.emit(text)
func _clear() -> void:
	a.guest=-1
	a.date=""
	Book.of(data).erase("meetup")
	city.sync()
func cancel() -> void:
	if a.guest<0:return
	# 取消并不声称实际见过、吃过，不制造共同回忆。
	Book.post(data,city.PEOPLE[a.guest],"这次先不约了，下次再见。",now())
	_clear()
func _close_to(at: Vector3,radius := 3.0) -> bool:
	var p=city.world.player
	return city.world.in_city and not p.riding and not p.flying and p.global_position.distance_to(at)<radius
func _both(at: Vector3,radius := 3.1) -> bool:
	return active() and _close_to(at,radius) and city.friends[a.guest].global_position.distance_to(at)<radius and city.friend_near(a.guest)
func _ready(place: String,stage:int) -> bool:
	if not active():return false
	var m:=state()
	if m.place!=place or m.stage!=stage or not _open(m):return false
	var p: Dictionary=city.friend_profile(a.guest)
	return not p.is_empty() and p.alive and _id(a.guest)==m.with and m.owner==Npc.player_id(city.world.player.life)
func meet(i:int) -> bool:
	if not active() or i!=a.guest:return false
	if not _ready(a.date,0) or not city.friend_near(i) or not _close_to(entry(),5):
		_say(waiting_words())
		return true
	state().stage=1
	_say(city.PEOPLE[i]+"：终于见面啦！"+waiting_words())
	return true
func order() -> void:
	if not _ready("望山路",1) or not _both(order_spot.global_position):
		_say("先等朋友一起到柜台，再点两份餐。");return
	if data.cash<PRICE:_say("余额不足，还差 ¥%d"%(PRICE-data.cash));return
	data.cash-=PRICE
	a.ledger.push_front("朋友聚餐    -¥28")
	if a.ledger.size()>5:a.ledger.pop_back()
	state().stage=2
	plates.show()
	_say("付清两份餐，和朋友到桌边吃吧。")
func eat() -> void:
	if not _ready("望山路",2) or not _both(eat_spot.global_position):
		_say("两份餐先在柜台付清，等朋友到桌边。");return
	var n:int=int(state().get("bites",0))+1
	city.world.player.life.change(1,22 if n<3 else 21)
	city.world.player.life.change(2,17 if n<3 else 16)
	Foley.play(city.world.player,Foley.PLATE,-15)
	if n<3:
		state().bites=n
		_say("和朋友吃了一口 · 还剩 %d 口"%(3-n))
		return
	_finish("一起在望山路夜市吃饭")
func trail() -> void:
	if not _ready("河畔营地",1) or not _both(trail_spot.global_position):
		_say("先与朋友见面，再一起走到这里。");return
	state().stage=2
	_say("沿河走到野餐桌边，朋友会一起过来。")
func rest() -> void:
	if not _ready("河畔营地",2) or not _both(rest_spot.global_position):
		_say("先和朋友走过河边观景标。");return
	_finish("结伴河边散步与野餐")
func _finish(action:String) -> void:
	var i: int=a.guest
	var place: String=a.date
	# 记忆的去重仍由稳定身份 NPC 账负责，奖励仅在真实完成时一次结算。
	if city.friend_event(i,place,action,"合作"):
		preload("res://脚本/社交账.gd").memory(city.world.player.life,_id(i),action,now())
	a.contacts[i]=mini(100,a.contacts[i]+10)
	city.world.player.life.change(5,40)
	Book.post(data,city.PEOPLE[i],"今天一起"+("吃饭" if place=="望山路" else "散步")+"很开心！",now())
	_say("完成共同活动：好感 +10")
	_clear()
func entry() -> Vector3:
	return dinner.to_global(Vector3(-2.8,0,-1.7)) if a.date=="望山路" else camp.to_global(Vector3(0,0,0))
func _target() -> Vector3:
	var m:=state()
	if m.stage==0:return entry()
	if m.place=="望山路":
		return order_spot.global_position+Vector3(0,0,-1.0) if m.stage==1 else eat_spot.global_position+Vector3(0,0,1.1)
	return trail_spot.global_position+Vector3(1.0,0,0) if m.stage==1 else rest_spot.global_position+Vector3(1.0,0,0)
func update(dt:float) -> void:
	if a.guest<0:
		if not state().is_empty():Book.of(data).erase("meetup")
		plates.hide()
	else:
		if state().is_empty():_adopt()
		var m:=state()
		if m.with!=_id(a.guest) or m.place!=a.date or m.owner!=Npc.player_id(city.world.player.life):
			_clear();return
		if now()>=m.end:
			_say("聚会时间已过，下次有空再约。")
			cancel();return
		plates.visible=m.place=="望山路" and m.stage==2 and _open(m)
		for group in portions:
			for i in group.size():
				group[i].visible=i>=int(m.get("bites",0))
		var actor:Node3D=city.friends[a.guest]
		actor.visible=_open(m)
		for ch in actor.get_children():
			if ch is StaticBody3D:ch.collision_layer=2 if actor.visible else 0
		var target:=_target()
		if actor.visible:
			var diff:=target-actor.global_position
			diff.y=0
			# 同行只在玩家附近步行，玩家离开时朋友停下，不自动替玩家跑完节点。
			if diff.length()>.05 and city.world.in_city and not city.world.player.riding and actor.global_position.distance_to(city.world.player.global_position)<9.0:
				var step:=minf(diff.length(),dt*2.4)
				actor.global_position+=diff.normalized()*step
				stride+=step*4
				actor.pose(atan2(-diff.x,-diff.z),0,stride,false,false)
			else:actor.pose(actor.rotation.y,0,0,false,false)
	for s in [order_spot,eat_spot,trail_spot,rest_spot]:
		var kind: String="望山路" if s in [order_spot,eat_spot] else "河畔营地"
		s.collision_layer=2 if active() and a.date==kind and _open(state()) else 0
func _box(p:Node3D,at:Vector3,size:Vector3,color:String,solid:=false) -> void:
	city._box(p,at,size,color)
	if solid:
		var b:=StaticBody3D.new()
		var c:=CollisionShape3D.new()
		var box:=BoxShape3D.new();box.size=size;c.shape=box
		p.add_child(b);b.add_child(c);b.position=at
func _table(p:Node3D,at:Vector3) -> void:
	_box(p,at+Vector3(0,.77,0),Vector3(1.5,.10,.94),"ad8662",true)
	for x:float in [-.6,.6]:
		for z:float in [-.35,.35]:_box(p,at+Vector3(x,.38,z),Vector3(.07,.76,.07),"464b50")
	for z:float in [-1,1]:
		_box(p,at+Vector3(0,.44,z),Vector3(.75,.10,.43),"907458",true)
		for x:float in [-.3,.3]:_box(p,at+Vector3(x,.22,z),Vector3(.065,.44,.35),"414850")
func setup(c) -> void:
	city=c
	dinner=Node3D.new();dinner.name="夜市朋友聚餐"
	city.market.add_child(dinner)
	dinner.position=Vector3(0,0,11.5)
	# 独立双份餐小摊，接原夜市，不与既有三个摊位重叠。
	_box(dinner,Vector3(0,.53,0),Vector3(1.15,1.06,2.5),"635043",true)
	_box(dinner,Vector3(0,1.09,0),Vector3(1.29,.11,2.6),"e3d5bb")
	for z:float in [-1.2,1.2]:
		_box(dinner,Vector3(0,1.76,z),Vector3(.09,1.4,.09),"464c51")
	_box(dinner,Vector3(0,2.45,0),Vector3(1.85,.14,2.75),"b55b3e")
	city._sign(dinner,"朋友聚餐 · 双人份 ¥28",Vector3(-.8,2.2,0))
	order_spot=Spot.make(dinner,Vector3(-.8,.45,0),Vector3(.45,.85,1.3),"柜台 · 点两份餐 ¥28",order)
	_table(dinner,Vector3(-4.1,0,0))
	eat_spot=Spot.make(dinner,Vector3(-4.1,.81,0),Vector3(1.5,.26,.9),"实际吃饭 · 与朋友共享餐桌",eat)
	plates=Node3D.new();dinner.add_child(plates);plates.position=Vector3(-4.1,.84,0)
	for z:float in [-.24,.24]:
		var mesh:=CylinderMesh.new();mesh.top_radius=.17;mesh.bottom_radius=.13;mesh.height=.035
		var dish:=MeshInstance3D.new();dish.mesh=mesh;dish.material_override=DetailMat.paint("f3eddf",DetailMat.PAINT,false)
		plates.add_child(dish);dish.position=Vector3(0,0,z)
		var group: Array=[]
		for i in 3:
			group.append(city._box(plates,Vector3(-.10+i*.1,.055,z),Vector3(.068,.08,.09),"cba874"))
		portions.append(group)
	plates.hide()
	camp=Node3D.new();camp.name="河边朋友步道"
	city.world.city.add_child(camp);camp.position=Vector3(-1245,.12,-11)
	city._sign(camp,"相约河畔 · 步道起点",Vector3(0,1.6,0))
	var sign:=Node3D.new();camp.add_child(sign);sign.position=Vector3(0,0,8)
	_box(sign,Vector3(0,.65,0),Vector3(.1,1.3,.10),"71624d")
	_box(sign,Vector3(0,1.22,0),Vector3(1.0,.30,.1),"447069")
	city._sign(sign,"河边观景标",Vector3(0,1.22,.07))
	trail_spot=Spot.make(sign,Vector3(0,.82,0),Vector3(1.0,.6,.3),"与朋友步行到观景标",trail)
	_table(camp,Vector3(4,0,12))
	rest_spot=Spot.make(camp,Vector3(4,.81,12),Vector3(1.5,.26,.9),"一起在野餐桌边休息",rest)
	city._sign(camp,"野餐桌",Vector3(4,1.4,12))
