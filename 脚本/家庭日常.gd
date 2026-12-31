extends Node
const BITE_SECONDS:=.75
const Book:=preload("res://脚本/家庭日常账.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Carry:=preload("res://脚本/手上动作/搬.gd")
const APARTMENT_POINTS:Dictionary={"领菜":Vector3(10.70,.85,.36),"备菜":Vector3(11.03,.85,.35),"灶":Vector3(11.275,.86,1.515),"餐":Vector3(10.36,.76,2.16),"淋浴":Vector3(6.4,1.45,.40),"洗":Vector3(7.94,.79,1.46),"床":Vector3(1.35,.48,.24),"扫帚":Vector3(10.92,.2,2.26),"污":Vector3(9.75,.025,1.55)}
const VILLAGE_POINTS:Dictionary={"领菜":Vector3(6.12,1.02,-13.57),"备菜":Vector3(5.56,1.02,-13.57),"灶":Vector3(7.91,1.01,-12.84),"餐":Vector3(7.95,1.07,-9.7),"洗":Vector3(5.46,.80,-11.44),"床":Vector3(2.51,.85,-9.1),"扫帚":Vector3(5.46,.25,-10.1),"污":Vector3(6.5,.205,-10.7)}
var acts:Node
var p:Player
var body
var world:Travel
var homes:Dictionary={}
var living_home:Node3D
var wardrobe:StaticBody3D
var carry:=Carry.new()
var held:Node3D
var held_key:=""
var held_type:=""
var active:StaticBody3D
var task:=""
var key:=""
var elapsed:=0.0
var meal_time:=0.0
var origin:=Vector3.ZERO
var refresh_clock:=0.0

func setup(a:Node)->void:
	acts=a
	world=a.world
	p=world.player
	body=p.life
	add_child(carry)
	carry.player=p
	carry.build()
	var flat:Node3D=world.house.get_node("家")
	add_home("公寓",flat,APARTMENT_POINTS)
	add_toilet(homes["公寓"].root,Vector3(7.35,0,.42),false,PI)
	var yard:Node3D=world.get_parent().get_node("东院")
	add_home("老家",yard,VILLAGE_POINTS)
	# 现有灶台仍用于无食材的旧生活演出；有真实菜或进行中批次走实体链。
	body.restored.connect(reset)

func reset()->void:
	stop()
	drop()
	refresh_all()

func home_key(home:Node3D)->String:
	var info:Dictionary=home.info
	return "人生/%s/%s"%[str(info.get("seed",0)),str(home.position)]

func attach_life()->void:
	if is_instance_valid(living_home) and living_home==world.birth_home:return
	if not is_instance_valid(living_home) and not is_instance_valid(world.birth_home):
		for k in homes.keys():
			if k.begins_with("人生/"):homes.erase(k)
		return
	for k in homes.keys():
		if not k.begins_with("人生/"):continue
		if held_key==k:drop()
		if is_instance_valid(homes[k].root):homes[k].root.queue_free()
		homes.erase(k)
	living_home=world.birth_home
	if not is_instance_valid(living_home):return
	var h:=living_home
	var points:Dictionary={}
	var spots:Dictionary=h.spots
	if spots.has("灶台"):
		var stove:Vector3=spots["灶台"].look
		points["灶"]=stove
		var sink:Vector3=spots.get("水池",spots["灶台"]).look
		var along:Vector3=(sink-stove).normalized()
		if absf(along.y)>.1 or along.length()<.1:along=Vector3.RIGHT
		points["领菜"]=sink+along*.13+Vector3.UP*.08
		points["备菜"]=stove+along*.28+Vector3.UP*.04
	if spots.has("饭桌0"):points["餐"]=spots["饭桌0"].look
	if not points.has("灶") and points.has("餐"):
		# 无独立厨房的小户型只提供已有饭桌上的准备/简易料理托盘。
		var table:Vector3=points["餐"]
		points["领菜"]=table+Vector3(-.22,0,.12)
		points["备菜"]=table+Vector3(.22,0,.12)
		points["灶"]=table+Vector3(.18,0,-.18)
	var bath:Dictionary=h.decor.inventory.get("卫生间",{})
	if bath.has("淋浴花洒"):points["淋浴"]=bath["淋浴花洒"]+Vector3(-.08,-.45,0)
	if spots.has("洗手"):points["洗"]=spots["洗手"].look
	points["床"]=h.bed.position
	var walkway:Vector3=spots.get("饭桌0",spots.get("洗手",{"at":h.rug.position})).at
	points["污"]=walkway+Vector3.UP*.025
	points["扫帚"]=walkway+Vector3(.35,.12,.2)
	add_home(home_key(h),h,points)
	if spots.has("叠衣") and h.controls.has("衣柜门"):
		var door = h.controls["衣柜门"]
		var clothes := Spot.make(homes[home_key(h)].root,spots["叠衣"].at,Vector3(.32,.31,.064),"",func():
			if door.opened: acts.change_clothes())
		clothes.name = "叠衣"
		clothes.words = func():return "换成贴身衣物" if acts.world.player.undress_more() else "穿回日常服" if not body.data.outerwear else "脱下外套"
		wardrobe = clothes
		clothes.collision_layer = 0
	if spots.has("如厕"):
		var seat: Vector3 = spots["如厕"].at
		var squat: bool = not (h.plan.level or h.block.flats())
		add_toilet(homes[home_key(h)].root,seat,squat)

func add_toilet(root:Node3D,seat:Vector3,squat:bool,yaw:=0.0)->void:
	var toilet := Spot.make(root,seat,Vector3(.46,.58,.52),"上厕所",func():
		p.restroom.emit(root.global_transform*Transform3D(Basis(Vector3.UP,yaw),seat),squat))
	toilet.name = "如厕"

func box(parent:Node3D,at:Vector3,size:Vector3,color:Color)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	var shape:=BoxMesh.new()
	shape.size=size
	m.mesh=shape
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=.65
	m.material_override=mat
	parent.add_child(m)
	m.position=at
	return m

func plate(parent:Node3D,at:Vector3,color:Color)->Node3D:
	var n:=Node3D.new()
	parent.add_child(n)
	n.position=at
	var m:=MeshInstance3D.new()
	var c:=CylinderMesh.new()
	c.top_radius=.16
	c.bottom_radius=.12
	c.height=.035
	c.radial_segments=24
	m.mesh=c
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("e6e7dd")
	mat.roughness=.3
	m.material_override=mat
	n.add_child(m)
	for i in 7:
		var a:float=i*TAU/7
		var bit:=box(n,Vector3(cos(a)*.085,.035,sin(a)*.085),Vector3(.065,.045,.05),color if i%2==0 else Color("dba65d"))
		bit.rotation.y=a
	return n

func add_home(k:String,host:Node3D,points:Dictionary)->void:
	var root:=Node3D.new()
	root.name="家庭日常实体"
	host.add_child(root)
	var record:Dictionary={"root":root,"host":host,"spots":{},"models":{}}
	homes[k]=record
	for t:String in points:
		var at:Vector3=points[t]
		if at==Vector3.ZERO:continue
		var e:=Vector3(.21,.22,.21)
		if t=="淋浴":e=Vector3(.24,.85,.35)
		if t=="床":e=Vector3(.65,.25,.55)
		if t=="污":e=Vector3(.5,.08,.45)
		if t=="扫帚":e=Vector3(.15,.75,.15)
		var s:StaticBody3D=Spot.make(root,at-Vector3.UP*e.y*.35,e,"",func():use(k,t))
		s.words=func():return prompt(k,t)
		record.spots[t]=s
		match t:
			"领菜","备菜","灶","餐":
				var m:=plate(root,at+Vector3.UP*.055,Color("7ea24b") if t in ["领菜","备菜"] else Color("9a5436"))
				record.models[t]=m
				if t=="灶":
					var steam:=Node3D.new()
					m.add_child(steam)
					steam.name="热汽"
					for i in 5:
						var puff:=MeshInstance3D.new()
						var ball:=SphereMesh.new()
						ball.radius=.035
						ball.height=.065
						puff.mesh=ball
						var vapor:=StandardMaterial3D.new()
						vapor.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
						vapor.albedo_color=Color(0.88,.91,.94,.19)
						puff.material_override=vapor
						steam.add_child(puff)
				if t=="备菜":box(root,at-Vector3.UP*.012,Vector3(.35,.025,.25),Color("bd8c51"))
			"洗":
				var m:=box(root,at+Vector3(0,.11,0),Vector3(.025,.19,.025),Color("72bfd5"))
				record.models[t]=m
			"扫帚":
				var broom:=Node3D.new()
				root.add_child(broom)
				broom.position=at
				box(broom,Vector3(0,.4,0),Vector3(.025,.9,.025),Color("936240"))
				box(broom,Vector3(0,-.04,0),Vector3(.20,.14,.065),Color("ad934e"))
				record.models[t]=broom
			"污":
				var n:=Node3D.new()
				root.add_child(n)
				n.position=at
				for i in 3:
					var mark:=box(n,Vector3((i-1)*.14,0,sin(i*2.1)*.12),Vector3(.10,.007,.07),Color("80735c"))
					mark.rotation.y=i*1.4
				record.models[t]=n
	if acts and points.has("餐"):
		var tray := preload("res://脚本/生活道具.gd").new()
		root.add_child(tray)
		tray.position = points["餐"]
		tray.put("便当",Vector3(0,.045,0))
		tray.put("水瓶",Vector3(0,.105,-.21))
		record.tray = tray
		var bottle := Spot.make(root,tray.position+Vector3(0,0,-.21),Vector3(.14,.27,.14),"喝随身的水",func():use(k,"水"))
		record.spots["水"] = bottle
	record["rest"]={}
	for t in record.models:record.rest[t]=record.models[t].transform
	refresh(k)

func prompt(k:String,t:String)->String:
	var r:=Book.row(body,k)
	if active==homes[k].spots.get(t):
		var label:String={"床":"休息","餐":"吃"+r.dish,"灶":"烹饪","污":"清扫"}.get(t,t)
		return "%s · %d%%（走开或再次互动停止）"%[label,roundi(elapsed/duration(t)*100)]
	match t:
		"领菜":
			if r.stage==1:return "继续备菜 · "+r.dish
			if r.stage!=0:return "请先做完这一餐"
			var dish:Array=body.dish()
			return "取菜做%s · 背包选食材"%dish[0] if dish else "菜篮 · 去菜市场买食材"
		"备菜":return "备菜 · "+(r.dish if r.stage==1 else "先取食材")
		"灶":return "开火 · "+(r.dish if r.stage==2 else "先备菜")
		"淋浴":return "洗澡 · 约十分钟，可随时停水"
		"餐":return ("继续吃 " if r.get("eaten",0) else "吃 ")+r.dish if r.stage==3 else "吃随身便当" if body.data.food>0 else "餐盘 · 尚无成菜"
		"洗":return "洗漱 · 恢复卫生"
		"床":return "休息 · 随时起身"
		"扫帚":return "拿扫帚" if held_type!="扫帚" else "放回扫帚"
		"污":return "扫去污迹 · 剩%d处"%r.dirt if r.dirt else "地面干净"
	return ""

func duration(t:String)->float:
	if t=="餐":return meal_time
	return {"淋浴":5.0,"备菜":1.7,"灶":3.5,"洗":2.2,"床":8.0,"污":1.4}.get(t,1.0)

func near(s:StaticBody3D)->bool:
	if not is_instance_valid(s) or not s.is_inside_tree() or s.is_queued_for_deletion():return false
	if p.locked or p.riding or p.flying or not body.data.enabled:return false
	if world.dream and world.dream.state!=Dream.AWAKE:return false
	return p.eye().distance_to(s.global_position)<2.5

func age_ok(k:String,t:String)->bool:
	if not k.begins_with("人生/"):return true
	var story=acts.panel.get_parent().get("life_story")
	if story==null or not story.active():return true
	return story.years()>=10 if t in ["领菜","备菜","灶"] else story.years()>=3

func basket_target() -> String:
	if not is_instance_valid(p.target): return ""
	for k in homes:
		if p.target == homes[k].spots.get("领菜") and near(p.target): return k
	return ""

func take_selected(title: String) -> void:
	var k := basket_target()
	if k.is_empty():
		p.notice.emit("请对准厨房的菜篮，再打开背包取菜")
	elif not age_ok(k,"领菜"):
		p.notice.emit("还够不到灶台，请家人帮忙")
	elif Book.row(body,k).stage != 0:
		p.notice.emit("先做完这一餐再取新菜")
	elif held_type!="" or p.spare!=null or p.held:
		p.notice.emit("请先腾出双手")
	else:
		use(k,"领菜",title)
		if held_key==k: p.notice.emit("已取出%s的食材，拿到菜板上备菜" % Book.row(body,k).dish)

func use(k:String,t:String,preferred := "")->void:
	if not homes.has(k):return
	var s:StaticBody3D=homes[k].spots[t]
	if not near(s) or not age_ok(k,t):return
	if t=="淋浴" and p.eye().distance_to(s.global_position)>1.35:
		p.notice.emit("请靠近花洒")
		return
	if active==s:
		stop()
		return
	stop()
	var r:=Book.row(body,k)
	if t=="领菜":
		if held_type!="" or p.spare!=null or p.held:return
		if r.stage==0 and not Book.withdraw(body,k,preferred):
			p.notice.emit("没有能做菜的食材，先去菜市场")
			return
		if r.stage!=1:return
		pick(k,t)
	elif t=="扫帚":
		if held_type=="扫帚" and held_key==k:drop()
		elif held_type=="" and p.spare==null and not p.held:pick(k,t)
	elif t=="备菜" and (r.stage!=1 or held_key!=k or held_type!="领菜"):p.notice.emit("先取菜篮")
	elif t=="灶" and r.stage!=2:p.notice.emit("先把食材备好")
	elif t=="水" or (t=="餐" and r.stage!=3):
		if p.held or held_type!="":p.notice.emit("请先腾出双手")
		else:acts.quick(2 if t=="水" else 1)
	elif t in ["床","淋浴","餐","灶"] and (p.held or p.spare!=null):p.notice.emit("请先腾出双手")
	elif t=="污" and (r.dirt==0 or held_key!=k or held_type!="扫帚"):p.notice.emit("先拿扫帚，或地面已经干净")
	else:
		if t=="餐":meal_time=(Book.BITES-r.get("eaten",0))*BITE_SECONDS
		active=s
		task=t
		key=k
		origin=p.global_position
	refresh(k)

func pick(k:String,t:String)->void:
	held=homes[k].models[t]
	held_key=k
	held_type=t
	held.show()
	carry.take(held,func():return "放下"+held_type,drop,drop)

func drop()->void:
	if not is_instance_valid(held):
		carry.free_hands()
		held=null
		held_type=""
		held_key=""
		return
	carry.free_hands()
	var k:=held_key
	var t:=held_type
	if homes.has(k) and is_instance_valid(homes[k].root):held.transform=homes[k].rest[t]
	held=null
	held_key=""
	held_type=""
	if homes.has(k):refresh(k)

func stop()->void:
	var k:=key
	active=null
	task=""
	key=""
	elapsed=0.0
	if homes.has(k):refresh(k)

func finish()->void:
	var t:=task
	var k:=key
	stop()
	match t:
		"备菜":
			if Book.prepare(body,k):drop()
		"灶":
			if Book.cook(body,k):world.day_night.advance_time(.25)
		"洗":
			body.change(4,65)
			body.change(5,5)
		"污":Book.clean(body,k)
	refresh(k)

func refresh_all()->void:
	for k in homes:refresh(k)

func refresh(k:String)->void:
	if not homes.has(k):return
	var r:=Book.row(body,k)
	var record:Dictionary=homes[k]
	if not is_instance_valid(record.root):return
	if k.begins_with("人生/"):
		for t in record.spots:
			record.spots[t].collision_layer=2 if age_ok(k,t) else 0
	if record.has("tray"):
		var water:bool=body.data.enabled and body.data.water>0 and age_ok(k,"水")
		record.tray.items["水瓶"].visible=water and acts.showtime.action!="喝水"
		record.spots["水"].collision_layer=2 if record.tray.items["水瓶"].visible else 0
		record.tray.items["便当"].visible=body.data.enabled and body.data.food>0 and r.stage!=3 and acts.showtime.action!="吃饭"
	if r.day!=world.day_night.date:
		if r.day>=0:r.dirt=mini(3,r.dirt+maxi(0,world.day_night.date-r.day))
		r.day=world.day_night.date
	for t in record.models:
		var m:Node3D=record.models[t]
		if m==held:continue
		match t:
			"领菜":m.visible=r.stage==1 or (r.stage==0 and not body.dish().is_empty())
			"备菜":m.visible=r.stage==2
			"灶":m.visible=active==record.spots.get("灶")
			"餐":m.visible=r.stage==3
			"洗":m.visible=active==record.spots.get("洗")
			"污":
				for i in m.get_child_count():m.get_child(i).visible=i<r.dirt

func _physics_process(dt:float)->void:
	attach_life()
	if is_instance_valid(wardrobe) and is_instance_valid(living_home):
		var layer:=2 if living_home.controls["衣柜门"].fraction>.8 and not p.baby else 0
		if wardrobe.collision_layer!=layer:wardrobe.collision_layer=layer
	refresh_clock+=dt
	if refresh_clock>.4:
		refresh_clock=0.0
		refresh_all()
		for k in ["老家","公寓"]:
			var r:=Book.row(body,k)
			var legacy:StaticBody3D=acts.stoves[0 if k=="老家" else 1]
			var on:bool=r.stage!=0 or not body.dish().is_empty()
			legacy.collision_layer=0 if on else 1
			homes[k].spots["灶"].collision_layer=2 if on else 0
	if held_key!="":
		if not is_instance_valid(held) or not held.is_inside_tree() or not homes.has(held_key):
			drop()
		elif p.global_position.distance_to(homes[held_key].root.global_position)>40:
			drop()
	tick_active(dt)

func tick_active(dt:float)->void:
	if not is_instance_valid(active):
		if task!="":stop()
		return
	if task=="淋浴" and (not active.is_inside_tree() or p.eye().distance_to(active.global_position)>1.35):
		stop()
		return
	if task in ["备菜","污"] and (held_key!=key or p.spare!=carry):
		stop()
		return
	if not homes.has(key) or not near(active) or p.target!=active or origin.distance_to(p.global_position)>.65:
		stop()
		return
	var before:=elapsed
	elapsed=minf(elapsed+dt,duration(task))
	if task=="餐":
		var bites:=floori(elapsed/BITE_SECONDS)-floori(before/BITE_SECONDS)
		if bites>0:
			Book.eat(body,key,bites)
			if Book.row(body,key).stage!=3:stop()
		return
	if task=="淋浴":
		var steps:=floori(elapsed)-floori(before)
		if steps>0:
			world.day_night.advance_time(steps*2.0/60)
			body.change(4,steps*16)
			Foley.play(p,Foley.WATER,-12.0)
	if task=="灶":
		var steam:Node3D=homes[key].models["灶"].get_node("热汽")
		for i in steam.get_child_count():
			var u:=fposmod(elapsed*.7+i*.2,1.0)
			var puff:Node3D=steam.get_child(i)
			puff.position=Vector3(sin(i+u*3)*.06,.08+u*.45,cos(i*2+u)*.06)
			puff.scale=Vector3.ONE*(.65+u*1.4)
	if task=="床" and floori(elapsed)>floori(before):
		acts.panel.sleeping=true
		world.day_night.advance_time(floori(elapsed)-floori(before))
		acts.panel.sleeping=false
	if elapsed>=duration(task):finish()
