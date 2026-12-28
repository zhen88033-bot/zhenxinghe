extends Node3D
## 原东院季节性年货台。手机只置办/导航，须真实回到东院拆开、摆上食品并亲自用餐。
const Book:=preload("res://脚本/乡村春节账.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Calendar:=preload("res://脚本/社区节日历.gd")
var world:Travel
var p:Player
var stand:StaticBody3D
var box_spot:StaticBody3D
var food_spot:StaticBody3D
var package:Node3D
var bowls:Array[Node3D]=[]
var sign:Label3D
var last_day:=-1000001
var enabled:=false
func setup(owner)->void:
	world=owner.world;p=world.player
	name="东院春节年货"
	position=Vector3(3.35,.15,-5.25)
	stand=StaticBody3D.new();add_child(stand)
	_cube(stand,Vector3(0,.74,0),Vector3(1.30,.09,.82),"8f4930",true)
	for x in [-.55,.55]:
		for z in [-.32,.32]:_cube(stand,Vector3(x,.37,z),Vector3(.07,.74,.07),"78452d",true)
	_cube(stand,Vector3(0,.795,0),Vector3(1.28,.02,.80),"9c3528")
	package=Node3D.new();add_child(package)
	_cube(package,Vector3(0,.99,0),Vector3(.62,.34,.43),"b9844c")
	_cube(package,Vector3(0,1.17,0),Vector3(.62,.026,.44),"ac282f")
	_cube(package,Vector3(0,1.0,0),Vector3(.04,.35,.44),"e4b257")
	box_spot=Spot.make(self,Vector3(0,.81,0),Vector3(.72,.55,.55),"拆开年货，摆好餐桌",unpack)
	food_spot=Spot.make(self,Vector3(0,.82,0),Vector3(1.22,.4,.72),"吃一口团圆餐",eat)
	for x in [-.38,0.0,.38]:
		var bowl:=Node3D.new();add_child(bowl);bowl.position=Vector3(x,.815,.03)
		var m:=CylinderMesh.new();m.top_radius=.15;m.bottom_radius=.1;m.height=.065;m.material=DetailMat.paint("eee4ce",DetailMat.PAINT,false)
		var v:=MeshInstance3D.new();v.mesh=m;bowl.add_child(v)
		for k in 3:
			var food:=MeshInstance3D.new();var q:=SphereMesh.new();q.radius=.044;q.height=.064;q.material=DetailMat.paint("f5e6c8",DetailMat.PAINT,false);food.mesh=q
			food.position=Vector3((k-1)*.078,.054,0);bowl.add_child(food)
		bowls.append(bowl)
	sign=Label3D.new();sign.font=preload("res://资源/字体.tres");sign.text="东院 · 春节年货";sign.font_size=42;sign.pixel_size=.0028;sign.position=Vector3(0,1.34,0);sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED;add_child(sign)
	refresh()
func _cube(root:Node3D,at:Vector3,size:Vector3,color:String,solid:=false)->void:
	var q:=MeshInstance3D.new();var m:=BoxMesh.new();m.size=size;m.material=DetailMat.paint(color,DetailMat.guess(color,size),false);q.mesh=m;q.position=at;root.add_child(q)
	if solid:
		var c:=CollisionShape3D.new();var b:=BoxShape3D.new();b.size=size;c.shape=b;c.position=at;root.add_child(c)
func city()->Dictionary:return p.life.data.city
func refresh()->void:
	if not p:return
	var day:int=world.day_night.date
	last_day=day
	var r:=Book.current(city(),day)
	enabled=Book.active(city(),day)
	visible=enabled
	stand.collision_layer=1 if enabled else 0
	box_spot.collision_layer=2 if enabled and r.get("stage",0)==1 else 0
	food_spot.collision_layer=2 if enabled and r.get("stage",0)==2 else 0
	package.visible=enabled and r.get("stage",0)==1
	for i in bowls.size():bowls[i].visible=enabled and r.get("stage",0)>=2 and i>=r.get("bites",0)
	sign.text="东院 · 春节年货" if r.get("stage",0)==1 else "团圆餐 · %d/3"%r.get("bites",0) if r.get("stage",0)==2 else "新年快乐"
func _process(_dt:float)->void:
	if world and world.day_night.date!=last_day:refresh()
func near(node:Node3D)->bool:
	return enabled and world and not world.in_city and p.life.data.enabled and not p.locked and not p.riding and p.target==node and p.global_position.distance_to(node.global_position)<3.5
func unpack()->void:
	if near(box_spot) and Book.unpack(city(),world.day_night.date):
		p.notice.emit("年货拆开了，团圆餐已摆到桌上。");refresh()
func eat()->void:
	if near(food_spot) and Book.eat(city(),world.day_night.date):
		Foley.play(p,Foley.PLATE)
		p.life.change(1,20);p.life.change(2,10);p.life.change(5,7)
		if city().spring_home.stage==3:p.notice.emit("团圆餐吃完了，新年快乐！")
		else:p.notice.emit("慢慢吃，剩下的可以之后再来。")
		refresh()
