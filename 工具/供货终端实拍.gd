extends SceneTree
const S:=preload("res://脚本/供货链账.gd")
const C:=preload("res://脚本/供货零售.gd")
const E:=preload("res://脚本/店铺经营.gd")
var ui
var p: Player
func _initialize():
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()
func frames(n: int):
	for i in n:await physics_frame
func shot(file: String,where: Vector3,at: Vector3):
	var abs_at:Vector3=at+ui.travel.origin()
	p.velocity=Vector3.ZERO;p.global_position=where
	ui.travel._surround(true)
	await frames(25)
	p.velocity=Vector3.ZERO
	var delta:Vector3=abs_at-ui.travel.origin()-p.eye()
	print("VIEW ",file," target range ",delta.length()," village ",p.global_position+ui.travel.origin())
	if delta.length()>14:push_error("相机离目标太远，不输出此图");return
	var v:=delta.normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(8)
	for j in 3:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://.godot/"+file+".jpg",.95)
	print("SHOT ",file)
func receipt(leg: String,n: int):
	var r:Array=S.LEGS[leg];var tick:=C.now(ui.day_night)
	assert(S.deposit(p.life,r[0],r[2],n,"供货实拍生产"+leg,tick))
	var id:=S.reserve(p.life,leg,n,"供货实拍运输"+leg,tick)
	assert(S.loaded(p.life,id) and S.depart(p.life,id,tick,tick+1) and S.arrive(p.life,id,r[1],tick,true) and S.accept(p.life,id,r[1],tick))
func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui=current_scene.get_node("界面");p=ui.player
	ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,10,14);ui.day_night.hour=12
	ui.travel.arrange(true);p.life.data.enabled=true;p.life.sync_shops(ui.day_night)
	await frames(25)
	var school=ui.travel.city.schools.get_node("桃李图书分发台")
	school.wait=9999.0
	var pos:Vector3=school.to_global(school.PICK+Vector3(0,.3,1.5))
	var at:Vector3=school.to_global(school.PICK+Vector3(0,1.05,0))
	await shot("01-学校到货前",pos,at)
	receipt("books_school",4)
	await shot("01-学校到货后",school.to_global(school.PICK+Vector3(0,.3,1.5)),school.to_global(school.PICK+Vector3(0,1.05,0)))
	p.global_position=school.to_global(school.PICK+Vector3(0,.3,1.5))
	await frames(15);school.take()
	p.global_position=school.to_global(school.CLASS+Vector3(0,.3,1.5))
	await frames(20);school.give()
	await shot("02-班级实收",school.to_global(school.CLASS+Vector3(0,.3,3.5)),school.to_global(school.CLASS+Vector3(0,1.05,0)))
	var street=ui.travel.city.get_node("星华商业街")
	var shop=street.shopping
	var r:Dictionary=p.life.data.shops.stores.x01
	r.stock["饮料"]=15;r.stock["零食"]=15
	var room:Node3D=street.rooms["便利店"]
	var rack:Node3D=shop.slots["饮料"][0].get_parent()
	pos=room.to_global(rack.position+Vector3(.15,-.95,1.5))
	at=shop.slots["饮料"][3].global_position+Vector3.UP*.3
	await shot("03-便利店普通货架",pos,at)
	receipt("milk_shop",12);receipt("food_shop",12)
	C.bridge(p.life,p.life.data.shops,"x01",E.SHOPS.x01.goods,C.now(ui.day_night))
	shop.stock("饮料","x01");shop.stock("零食","x01")
	await shot("03-便利店实际到货",room.to_global(rack.position+Vector3(.15,-.95,1.5)),shop.slots["饮料"][3].global_position+Vector3.UP*.3)
	ui.day_night.hour=8
	var u=ui.travel.city.units.filter(func(a):return a.trade=="批零" and a.id==1)[0]
	pos=u.to_global(Vector3(-4,.32,11));at=u.to_global(Vector3(-3.5,2,0))
	await shot("04-批发等农场货",pos,at)
	receipt("veg_farm",24)
	u.dispatch()
	await shot("04-批发真实装菜",u.to_global(Vector3(-4,.32,11)),u.to_global(Vector3(-3.5,2,0)))
	u.clear_order()
	print("SUPPLY SHOTS END")
	quit()