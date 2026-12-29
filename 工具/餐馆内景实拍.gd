extends "res://工具/餐馆堂食测试.gd"
## 单独加载同一内景，避免整城显存开销。--windowed --resolution 960x540 -- 改后
class Venue extends Node3D:
	var kind:=7
	var venue_title:="草原涮羊肉"
	var player:Player
	var room:Node3D
	var world:Dictionary={day_night={date=20000,hour=12}}
	var post:Dictionary={duty=false,trying=false}
	var positions:Dictionary={door=Vector3(0,0,.7)}
	var service

func run() -> void:
	seed(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var art:=preload("res://脚本/沿街陈设.gd").new()
	var room:=Node3D.new()
	root.add_child(room)
	var b:={layout=7,variant=0,w=4.2,door=0.0,title="草原涮羊肉"}
	art.room(room,b,true)
	room.add_child(cam)
	cam.fov=73
	cam.current=true
	await snap(room,Vector3(0,1.72,-.55),Vector3(0,1.05,-5.9),"门内改后")
	await snap(room,Vector3(-.04,1.77,-5.32),Vector3(0,1,-7.47),"后厨")
	p=preload("res://场景/玩家.tscn").instantiate()
	room.add_child(p)
	p.set_physics_process(false)
	folk=preload("res://脚本/沿街店面.gd").new()
	room.add_child(folk)
	folk.set_physics_process(false)
	folk.player=p
	var u:=Venue.new()
	room.add_child(u)
	u.player=p
	u.room=room
	art.Bistro.stations(b,u.positions)
	u.service=preload("res://脚本/餐馆出餐.gd").new()
	room.add_child(u.service)
	u.service.setup(u)
	var clerk:=preload("res://脚本/旅人.gd").new()
	clerk.grown("餐饮工服",true,22)
	room.add_child(clerk)
	folk._lit(clerk)
	var shop:={b=b,root=room,seats=art.Bistro.SEATS,taken={3:true},hospitality=u,orders={},todo=[],people=[],drum={},
		clerk={node=clerk,name="店员",path=[],yaw=PI,phase=0.0,job={},dish=null}}
	var lamp:=OmniLight3D.new()
	lamp.position=Vector3(0,2.7,-4)
	lamp.light_cull_mask=1<<11
	lamp.omni_range=7
	lamp.light_energy=.6
	lamp.omni_attenuation=.6
	room.add_child(lamp)
	u.service.connect_shop(shop,folk)
	folk._seats(shop)
	await physics_frame
	await physics_frame
	await snap(room,Vector3(0,1.52,-3.54),Vector3(0,1.4,-5.12),"接待")
	await exercise(shop)
	await all_dishes(shop)
	folk._voice.free()
	print("餐馆内景 ",checks," failures ",failures)
	quit(1 if failures else 0)

func snap(_n:Node3D,at:Vector3,to:Vector3,title:String) -> void:
	if DisplayServer.get_name()=="headless":return
	cam.current=true
	cam.look_at_from_position(at,to)
	for i in 3:
		await process_frame
		RenderingServer.force_draw()
	print(title,root.get_texture().get_image().save_png(OUT+title+".png"))

func all_dishes(shop:Dictionary) -> void:
	var service=shop.hospitality.service
	var ledger:Dictionary=service.ledger
	var spot=shop.seat_spots[1]
	p.life.data.cash=300
	p.third_person=false
	for i in [1,2,3,4]:
		service.selected=i
		var row:Array=service.Food.MENU[i]
		var cash:int=p.life.data.cash
		var used:int=ledger.used
		var sales:int=ledger.sales
		spot.use()
		spot.use()
		if not shop.orders.has(1):
			check(false,"无法下单 "+row[0])
			return
		var o:Dictionary=shop.orders[1]
		for step in 600:
			service.tick(.08)
			folk._tick(shop,.08)
			if o.step=="吃":break
		check(o.step=="吃" and o.dish.name==row[0] and o.dish.get_child_count()==4,"端上 "+row[0])
		if o.step!="吃":return
		check(used+row[8]==ledger.used and ledger.sales==sales+row[1] and p.life.data.cash==cash-row[1],"食材与价格 "+row[0])
		var plate:Vector3=o.dish.position
		await snap(shop.root,plate+Vector3(.24,.39,-.26),plate,row[0])
		for bite in 4:
			spot.use()
			folk._sitting(1.66)
		folk.stand()
		check(shop.orders.is_empty(),"吃完 "+row[0])
		p.global_position=Vector3(1.2,.12,-4.15)
		for step in 600:
			service.tick(.08)
			folk._tick(shop,.08)
			if ledger.stock>=2 and not service.restocking:break
	check(ledger.purchased==6 and ledger.supply==42 and service.Book.valid(service.Book.data(p.life,false)),"到店搬箱补货与守恒")
