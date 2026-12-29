extends Node
## 常驻状态只存物权和上次成功日期。放线、高度和位置随离场清除。
const Spot := preload("res://脚本/人生互动.gd")
const Story := preload("res://脚本/人生档案.gd")
const PRICE := 18
var phone
var city
var p: Player
var truck: DriveVehicle
var booth: Node3D
var counter: StaticBody3D
var tailgate: StaticBody3D
var reel: StaticBody3D
var cargo: Node3D
var wing: Node3D
var line: MeshInstance3D
var last := Vector3.ZERO
var lift := 0.0
var check_friend := 0.0
var a: Dictionary:
	get: return city.a

# 正反两面都能看到的拼色纸鸢，陈列版沿用同一副骨架。
static func paper(parent: Node3D, at: Vector3, scale_factor: float, accent: String) -> void:
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	var corners := [Vector3(0,.64,0),Vector3(.73,.17,0),Vector3(0,-.77,0),Vector3(-.73,.17,0)]
	for i in 4:
		var start: Vector3 = corners[i]
		var end: Vector3 = corners[(i+1)%4]
		for band in 4:
			var tint := Color([accent,"ffefbf","173e54","eea834"][band])
			if band==0 and i in [1,3]: tint=Color("128c94")
			var u := [.0,.61,.71,.93,1.0]
			var l:Vector3=start*u[band]
			var r:Vector3=end*u[band]
			var x:Vector3=start*u[band+1]
			var y:Vector3=end*u[band+1]
			for v in [l,x,y,l,y,r]:
				mesh.surface_set_color(tint)
				mesh.surface_add_vertex(v)
	var prev:=Vector3(0,-.75,0)
	for i in 5:
		var knot := Vector3(.09*sin(i*1.3),-.82-i*.145,0)
		var w:=Vector3(.012,0,0)
		for v in [prev-w,knot-w,knot+w,prev-w,knot+w,prev+w]:
			mesh.surface_set_color(Color("173e54"))
			mesh.surface_add_vertex(v)
		prev=knot
		for side in [-1,1]:
			for v in [knot,knot+Vector3(side*.115,.064,0),knot+Vector3(side*.115,-.064,0)]:
				mesh.surface_set_color(Color(accent if i%2 else "eea834"))
				mesh.surface_add_vertex(v)
	mesh.surface_end()
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	parent.add_child(part)
	part.position=at
	part.scale=Vector3.ONE*scale_factor

func setup(owner_phone) -> void:
	phone=owner_phone
	city=phone.city
	p=city.world.player
	truck=city.world.city.get_node("广场皮卡")
	booth=Node3D.new()
	city.world.city.add_child(booth)
	booth.transform=truck.transform.translated_local(Vector3(-4.6,0,1.3))
	booth.rotate_object_local(Vector3.UP,-.65)
	for side in [-1,1]:
		city._box(booth,Vector3(side*1.05,1.21,0),Vector3(.07,2.42,.07),"845536")
	city._box(booth,Vector3(0,.42,0),Vector3(2.1,.84,.65),"176268")
	city._box(booth,Vector3(0,.88,0),Vector3(2.28,.08,.77),"e6b879")
	for i in 11:
		var color: String="fff1c9" if i%2 else "d94932"
		city._box(booth,Vector3((i-5)*.22,2.45,0),Vector3(.22,.06,1.14),color)
		city._box(booth,Vector3((i-5)*.22,2.34,.55),Vector3(.22,.2,.04),color)
	paper(booth,Vector3(-.42,1.75,0),.78,"ea4934")
	paper(booth,Vector3(.54,1.56,.09),.56,"ffc142")
	var sign:=Label3D.new()
	sign.font=preload("res://资源/字体.tres")
	sign.font_size=64
	sign.pixel_size=.0034
	sign.text="河风纸鸢 · ¥%d"%PRICE
	sign.modulate=Color("fff1c9")
	sign.position=Vector3(0,.46,.34)
	booth.add_child(sign)
	counter=Spot.make(booth,Vector3(0,0,0),Vector3(2.12,2.25,.68),"",buy)
	counter.words=shop_words
	counter.collision_layer=3
	tailgate=Spot.make(truck,Vector3(-2.32,.64,0),Vector3(.18,.65,1.48),"",transfer)
	tailgate.words=load_words
	cargo=Node3D.new()
	truck.get_node("车架").add_child(cargo)
	cargo.position=Vector3(-1.53,1.05,-.25)
	cargo.rotation.x=-PI*.5
	paper(cargo,Vector3.ZERO,.65,"ea4934")
	var camp:Node3D=city.meetups.camp
	build_deck(camp)
	var stand:=Node3D.new()
	camp.add_child(stand)
	stand.position=Vector3(2,0,1)
	city._box(stand,Vector3(0,.56,0),Vector3(.09,1.12,.09),"845536")
	for x in [-.18,.18]:
		city._box(stand,Vector3(x,1.1,0),Vector3(.06,.38,.38),"e35132")
	city._box(stand,Vector3(0,1.1,0),Vector3(.33,.24,.24),"fff3cf")
	city._sign(stand,"纸鸢放线处",Vector3(0,1.66,0))
	reel=Spot.make(stand,Vector3.ZERO,Vector3(.55,1.36,.5),"",toggle)
	reel.words=reel_words
	wing=Node3D.new()
	camp.add_child(wing)
	paper(wing,Vector3.ZERO,1.26,"ea4934")
	line=city._box(camp,Vector3.ZERO,Vector3(.012,.012,1),"fff3cf")
	p.life.restored.connect(refresh)
	refresh()

func build_deck(camp:Node3D) -> void:
	# 沿用步道的标高。一整片平碰撞，木板缝不会绊脚或卡车轮。
	var deck:=StaticBody3D.new()
	camp.add_child(deck)
	deck.position=Vector3(2.5,-.06,6)
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(8,.12,16)
	shape.shape=box
	deck.add_child(shape)
	for i in 48:
		var tint:String=["a66f43","b88554","ae7947","b67f48"][i%4]
		city._box(deck,Vector3(0,0,(i-23.5)/3.0),Vector3(8,.12,.326),tint)
	for side in [-1,1]:
		city._box(deck,Vector3(side*3.86,.061,0),Vector3(.12,.012,16),"754932")
	for i in 7:
		var z:float=-6+i*2
		city._box(deck,Vector3(-3.85,.45,z),Vector3(.12,.81,.12),"73452c")
		city._box(deck,Vector3(-3.85,.86,z),Vector3(.16,.06,.16),"b79158")
	for y in [.38,.75]:
		city._box(deck,Vector3(-3.85,y,0),Vector3(.07,.065,12),"8b603f")
	var rail:=CollisionShape3D.new()
	var fence:=BoxShape3D.new()
	fence.size=Vector3(.12,.8,12)
	rail.shape=fence
	rail.position=Vector3(-3.85,.46,0)
	deck.add_child(rail)

func refresh() -> void:
	stop()
	var state:String=a.get("kite","")
	cargo.visible=state=="truck"
	tailgate.set_deferred("collision_layer",0 if state=="" else 2)

func free_to_play() -> bool:
	return city.world.in_city and not (p.riding or p.flying or p.locked or p.baby or p.held or is_instance_valid(p.spare) or phone.visible)

func near(spot:Node3D) -> bool:
	return free_to_play() and p.global_position.distance_to(spot.global_position)<3.0

func say(words:String) -> void:
	city.world.notice.emit(words)

func shop_words() -> String:
	if not a.has("kite"):return "买一只纸鸢 · ¥18"
	return "纸鸢在广场皮卡车斗" if cargo.visible else "已带上纸鸢 · 去河畔营地放线"

func buy() -> void:
	if not near(counter):return
	if a.has("kite"):
		say(shop_words())
		return
	if not phone.money(-PRICE,"河风纸鸢"):
		say(phone.note)
		return
	a.kite="bag"
	refresh()
	say("已带上纸鸢 · 可在广场皮卡尾门装车，到河畔营地放线")

func load_words() -> String:
	return "从车斗取回纸鸢" if cargo.visible else "把纸鸢放入车斗"

func transfer() -> void:
	if not near(tailgate) or not a.has("kite") or truck.rider or absf(truck.speed)>.2:return
	a.kite="bag" if cargo.visible else "truck"
	refresh()
	say("纸鸢已装车 · 停车后从尾门取回" if cargo.visible else "已取回纸鸢 · 去河畔营地找红色线轴")

func reel_words() -> String:
	match a.get("kite",""):
		"truck":return "先去广场皮卡尾门取纸鸢"
		"bag":return "收回纸鸢" if wing.visible else "放纸鸢 · 朝河边观景标跑起来"
	return "星华广场皮卡旁可以买纸鸢"

func toggle() -> void:
	if not near(reel):return
	if a.get("kite")!="bag":
		say(reel_words())
		return
	if wing.visible:
		stop()
		return
	wing.show()
	line.show()
	last=wing.get_parent().to_local(p.global_position)
	say("沿步道跑动升空，停下回落 · 再按线轴或离开营地收线")

func stop() -> void:
	wing.hide()
	line.hide()
	lift=0

func _physics_process(dt:float) -> void:
	if not wing.visible:return
	var camp:Node3D=wing.get_parent()
	var at:=camp.to_local(p.global_position)
	var step:=Vector2(at.x-last.x,at.z-last.z).length()
	last=at
	if not free_to_play() or at.length()>24 or step>12*dt+.12 or a.get("kite")!="bag":
		stop()
		return
	lift=clampf(lift+step*.94-dt*1.1,0,8)
	var t:=Time.get_ticks_msec()*.002
	var hand:=at+Basis(Vector3.UP,p.facing())*Vector3(.28,1.02,-.14)
	wing.position=at+Vector3(1.6+lift*.44,2.07+lift,sin(t)*.48-1.2)
	wing.rotation=Vector3(.18,-.9,sin(t)*.22)
	line.position=hand.lerp(wing.position,.5)
	line.look_at(wing.global_position)
	line.scale.z=hand.distance_to(wing.position)
	if lift<4:return
	var day:int=city.world.day_night.date
	if day>a.get("kite_day",-1):
		a.kite_day=day
		if p.life.data.enabled:
			p.life.change(5,8)
			p.life.change(3,-2)
		var story:Dictionary=p.life.data.get("story",{})
		if story.get("alive",false):Story.remember(story,day,"在揽月河畔放飞了纸鸢")
		say("纸鸢飞起来了 · 家具店可购纸鸢摆件")
	# 朋友可能稍晚才走到观景标。共同经历与当天第一次升空分开判断。
	check_friend-=dt
	if check_friend>0 or day<=a.get("kite_friend_day",-1):return
	check_friend=.25
	var m=city.meetups
	if m._ready("河畔营地",1) and m._both(m.trail_spot.global_position,4.5):
		var i:int=a.guest
		if city.friend_event(i,"河畔营地","一起放纸鸢","放纸鸢"):
			a.kite_friend_day=day
			a.contacts[i]=mini(100,a.contacts[i]+2)
			a.chat[i]="下次再一起追风吧！"
			say(city.PEOPLE[i]+"：下次再一起追风吧！ · 好感 +2")
