extends SceneTree
## 采用真实G1领单、箱子、车辆物理和商铺收货函数，最小平面道路夹具；不加载全城。
const Depot:=preload("res://脚本/物流园.gd")
const F:=preload("res://脚本/物流.gd")
const P:=preload("res://脚本/代表职业账.gd")
const E:=preload("res://脚本/店铺经营.gd")
class TinyCity extends City:
	func _ready()->void:pass
class Yard extends Node3D:
	var van:DriveVehicle
class Atlas extends Node3D:
	var destination:=""
	func navigate(_v:Vector2,t:String)->void:destination=t
	func clear()->void:destination=""
class Hud extends Node3D:
	var atlas:=Atlas.new()
	var life_story=null
	func say(_w:String,_s:=4.5)->void:pass
class Store extends Node3D:
	var sites={"entries":{"便利店":Vector3(50,.14,-20.5),"便民药房":Vector3(57,.14,-20.5),"超市":Vector3(60,.14,-20.5),"饭店":Vector3(63,.14,-20.5),"商场":Vector3(66,.14,-20.5)}}
	var shopping={"staff":{}}
	func sync()->void:pass
	func update_stock(_i:String)->void:pass
class Crew:
	func far(a:Vector3,b:Vector3)->float:return a.distance_to(b)
var fails:=0
func ck(ok:bool,title:String)->void:
	print("通过 " if ok else "失败 ",title)
	if not ok:fails+=1
func _initialize()->void:run.call_deferred()
func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	var w:=Travel.new();w.city=TinyCity.new();root.add_child(w.city);w.in_city=true
	w.day_night=DayNight.new();w.day_night.date=10;w.day_night.hour=10.2
	var p:Player=preload("res://场景/玩家.tscn").instantiate();w.city.add_child(p);w.player=p;p.set_physics_process(false)
	p.life.data.enabled=true;p.can_drive=true;p.life.data.cash=1000;p.life.data.shops=E.create(250)
	# 只有便利店有订单；其他原商铺填满，验证不会产生额外货单。
	for id in F.STREET+F.PLAZA:
		var q:Dictionary=p.life.data.shops.stores[id];q.erase("way");q.erase("mine")
		for sku in q.stock:q.stock[sku]=0 if id=="x01" else E.SHOPS[id].goods[sku][1]
	var ground:=StaticBody3D.new();ground.collision_layer=1|DriveVehicle.ROAD_MASK;w.city.add_child(ground)
	var col:=CollisionShape3D.new();var b:=BoxShape3D.new();b.size=Vector3(130,1,40);col.shape=b;ground.add_child(col);ground.position=Vector3(30,-.5,-20.5)
	var f:=F.new();f.world=w;f.player=p;w.city.add_child(f);f.set_physics_process(false)
	var y:=Yard.new();w.city.add_child(y);f.depot=y
	y.van=preload("res://脚本/街车驾驶.gd").of("货车",Color("326e71"));y.van.position=Depot.VAN;y.add_child(y.van)
	f.street=Store.new();w.city.add_child(f.street);f.crew=Crew.new();f.hud=Hud.new();w.city.add_child(f.hud);f.hud.add_child(f.hud.atlas)
	f.carry.setup(p);f.add_child(f.carry)
	await physics_frame
	p.global_position=Depot.PALLET
	f.ask_dispatcher();ck(f.job.get("pallet",[]).size()==2,"实际店铺缺货领两箱任务")
	if f.job.is_empty():quit(1);return
	for i in 2:
		f._from_pallet();p.global_position=y.van.to_global(Vector3(-3.2,0,2));f._van(y.van)
	ck(f.job.aboard.size()==2 and P.row(p.life,"司机").counts.get("装车",0)==1,"实际同一货车两箱装齐仅计一单")
	f._van(y.van);f._van(y.van);ck(P.row(p.life,"司机").counts.get("装车",0)==1,"同箱重复装卸不刷进度")
	var source:Vector3=y.van.position
	y.van.mount(p,false)
	for i in 900:
		y.van.drive(.55 if y.van.position.x<43 else 0,0,y.van.position.x>=43,1.0/60)
		f._track_delivery(1.0/60)
		if i%4==0:await physics_frame
		if y.van.position.x>=43 and absf(y.van.speed)<.25:break
	ck(y.van.position.x>42 and f.job.journey>32 and y.van.position.distance_to(source)>30,"车辆物理真实驶过三十余米，非瞬移")
	y.van.speed=0;y.van.release()
	var paid:int=p.life.data.cash
	for i in 2:
		p.global_position=y.van.to_global(Vector3(-3.5,0,2));f._van(y.van)
		ck(f.carry.held.get("id","")=="x01","原业务实体车尾卸货")
		p.global_position=f.street.to_global(f.door("x01"));f._unload("x01")
	ck(f.job.is_empty() and P.row(p.life,"司机").counts.get("真实送达",0)==1,"实际驱动+正确门口交件产生真实送达证据")
	ck(p.life.data.cash==paid+F.HAUL and f.shop("x01").stock["零食"]>0,"原工资与实际商店货只结算一次")
	ck(P.valid(p.life.data.career_development),"真实驾驶证据可以保存")
	# 未加入树的两个旧物流车以及原型场景资源在夹具结束时释放。
	f.truck.free();f.scooter.free();w.day_night.free()
	for n in [w.city.estates,w.city.juniors,w.city.seniors,w.city.tenants]:n.free()
	w.free();w=null
	print("司机真实驾驶夹具失败 ",fails)
	quit(1 if fails else 0)
