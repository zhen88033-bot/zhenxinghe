extends SceneTree
## DREAM_TEST=1，独立存档。使用真实玩家胶囊、碰撞、住宅电梯与 E 互动体。
const Hotel:=preload("res://脚本/便捷宾馆.gd")
const Card:=preload("res://脚本/宾馆房卡.gd")
const Survival:=preload("res://脚本/生存.gd")
var total:=0
var failed:=0
var p:Player
var h:Node3D
var travel:=Travel.new()
var city:City
var day:=DayNight.new()
var folk
var actual:="市区" in OS.get_cmdline_user_args()
func _initialize()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	run.call_deferred()
func check(ok:bool,title:String)->void:
	total+=1
	if not ok:failed+=1
	print("PASS " if ok else "FAIL ",title," ",h.to_local(p.global_position))
func frames(n:int)->void:
	for i in n:await physics_frame
func walk(x:float,z:float)->bool:
	for j in 170:
		await physics_frame
		var a:=h.to_local(p.global_position)
		if actual:city._details.interiors.update(city,p.global_position)
		var d:=Vector3(x-a.x,0,z-a.z)
		if d.length()<.045:
			p.velocity=Vector3.ZERO
			return true
		p.velocity=h.global_basis*d.normalized()*2.1+Vector3.DOWN*.8
		p.move_and_slide()
	return false
func run()->void:
	p=load("res://场景/玩家.tscn").instantiate()
	root.add_child(p);p.set_physics_process(false)
	p.add_to_group("玩家")
	if actual:
		RenderingServer.render_loop_enabled=false
		city=load("res://场景/市区.scn").instantiate()
		city.get_node("地标/星华广场").free()
	else:city=City.new()
	root.add_child(city)
	travel.day_night=day;day.hour=12;day.date=20000
	travel.city=city;travel.player=p;city.travel=travel
	var site:=Vector3(359.8903,0,-1584.082)
	if actual:
		city._details.update(city,site)
		var stream=city._details.interiors
		stream.staff(city)
		folk=stream.folk
		folk.player=p
		var found:Dictionary={}
		for cell in city._details.live.values():
			if not cell or not cell.has_meta("bays"):continue
			for b in cell.get_meta("bays"):
				if b.layout==14 and b.key.distance_to(site)<1:found=b
		if found.is_empty():quit(2);return
		var cell_id:=Vector2i(floori(found.center.x/60),floori(found.center.z/60))
		city._live[cell_id]=city._build(cell_id)
		p.global_position=found.face*Vector3(0,.15,-.45)
		for i in 12:stream.update(city,p.global_position)
		folk.choose(p.global_position)
		await frames(8)
		h=found.root.get_node("便捷宾馆")
		print("原楼体 ",found.item[1]," ",found.door)
	else:
		folk=preload("res://脚本/沿街店面.gd").new()
		folk.setup(city,city._details.interiors);city.add_child(folk);folk.player=p
		var b:={root=city,key=site,w=4.271795,door=0.0,hotel_floors=3}
		folk.shops[site]={clerk={name="店员"}}
		h=Hotel.new()
		h.setup(b,folk)
	p.global_position=h.to_global(Vector3(0,-.065,.65) if actual else Vector3(0,.02,-.45))
	p.life.data.enabled=true
	p.life.data.cash=30
	await frames(3)
	if actual:check(await walk(0,-.45),"街道沿门坡步入原店")
	h.desk.use()
	check(Card.current(p.life).is_empty(),"在入口不能远程入住")
	check(await walk(-1.28,-1.69),"入口到前台")
	h.desk.use()
	check(p.life.data.cash==30 and Card.current(p.life).is_empty(),"余额不足不发卡")
	p.life.data.cash=100
	h.desk.use()
	check(p.life.data.cash==54 and Card.current(p.life).room==201,"实扣一次领201")
	check(not Card.checkout(p.life,Vector3.ZERO),"异店拒收房卡")
	check(await walk(0,-1.69) and await walk(0,-4.36) and await walk(-1.02,-5.14),"沿走廊到电梯")
	var lift:Lift=h.lift
	lift.get_node("层门1/叫梯").use()
	await frames(85)
	check(lift._door>.9 and await walk(-1.02,-6.69) and lift.inside(),"叫梯并步入轿厢")
	lift.get_node("轿厢/按钮2").use()
	for frame in 480:
		if lift.stop==1 and lift._door>.98:break
		await physics_frame
	check(lift.stop==1 and absf(p.position.y-3.06)<.15 and lift._door>.9,"轿厢带玩家到二楼开门")
	check(await walk(-1.02,-4.5) and await walk(.54,-4.36),"步出到202")
	h.rooms[202].door.use()
	await frames(24)
	check(h.rooms[202].doorPanel.position==h.rooms[202].doorHome,"错卡不开门")
	check(not await walk(.54,-3.15),"错误房卡实体门阻挡")
	check(await walk(.54,-4.37) and await walk(-.54,-4.37),"到201")
	var r:Dictionary=h.rooms[201]
	r.door.use()
	await frames(25)
	check(await walk(-.54,-2.47),"刷卡步入")
	r.lamp.use()
	check(not r.light.visible,"关灯")
	r.lamp.use()
	check(r.light.visible,"开灯")
	check(await walk(-.54,-.75),"走到窗边")
	r.curtain.use()
	check(r.drape.visible,"拉帘")
	p.life.data.needs[3]=10
	r.bed.use()
	check(day.hour==20 and p.life.data.needs[3]>70,"床休息八小时")
	check(await walk(-.54,-3.11),"回到卫生间")
	r.bath.use()
	await frames(24)
	check(await walk(-1.55,-3.17),"推开独卫进入")
	p.life.data.needs[4]=50
	r.toilet.use()
	check(p.life.data.needs[4]>50 and day.hour>20,"如厕洗手")
	var saved:Dictionary=bytes_to_var(var_to_bytes(p.life.data))
	check(Survival.valid(saved),"完整存档校验")
	p.life.restore({"life":saved})
	check(Card.current(p.life).room==201 and r.drape.visible and r.light.visible,"还原同一房卡与室内状态")
	saved.hotel_card.room=999
	check(not Survival.valid(saved),"拒绝伪造房号")
	r.bath.use()
	await frames(24)
	day.date+=1
	r.toilet.use()
	check(not Card.matches(Card.current(p.life),site,201,h.now()),"跨日房卡过期")
	r.bath.use()
	await frames(24)
	check(await walk(-.54,-3.12) and await walk(-.54,-4.41),"过期仍能离开独卫与客房")
	check(await walk(.54,-4.41) and await walk(.54,-7.38) and await walk(1.53,-7.38) and await walk(1.53,-4.44) and absf(p.position.y-6.01)<.2,"折返楼梯上三层")
	for i in 2:
		check(await walk(1.53,-4.44) and await walk(1.53,-7.38) and await walk(.54,-7.38) and await walk(.54,-4.42) and absf(p.position.y-(3.06-2.95*i))<.2,"下楼至%d层"%[2-i])
	check(await walk(0,-4.42) and await walk(0,-1.71) and await walk(-1.36,-1.71),"步行回前台")
	h.desk.use()
	check(Card.current(p.life).is_empty() and p.life.data.cash==54,"退房还卡")
	day.hour=13
	h.desk.use()
	check(Card.current(p.life).room==301 and p.life.data.cash==8,"再次入住分配三楼")
	check(not Card.issue(p.life,site,302,h.now(),folk.pay) and p.life.data.cash==8,"同一人不能重复领卡")
	var row:Dictionary={face=Transform3D.IDENTITY,layout=14,w=4.27,fh=4.5,item=[null,Transform3D(Basis.from_scale(Vector3(25,22.5,37)),Vector3.ZERO)]}
	check(city._details.interiors.inside(row,Vector3(-.5,6.01,-2)),"三楼读档在首次流送前识别门店")
	check(await walk(0,-1.71) and await walk(0,-4.38) and await walk(-1.02,-5.12),"回到梯厅")
	lift.get_node("层门1/叫梯").use()
	for frame in 480:
		if lift.stop==0 and lift._door>.98:break
		await physics_frame
	check(await walk(-1.02,-6.7) and lift.inside(),"从异层调梯并进入")
	lift.get_node("轿厢/按钮3").use()
	for frame in 480:
		if lift.car.position.y>2.0:break
		await physics_frame
	var riding:Dictionary=bytes_to_var(var_to_bytes(p.life.data))
	p.life.restore({"life":riding})
	for frame in 480:
		if lift.stop==1 and lift._door>.98:break
		await physics_frame
	check(lift.stop==1 and lift.inside() and lift._door>.9,"途中恢复轿厢到最近站")
	lift.get_node("轿厢/按钮3").use()
	for frame in 600:
		if lift.stop==2 and lift._door>.98:break
		await physics_frame
	check(lift.stop==2 and lift.inside() and await walk(-1.02,-4.49),"可再次选层到三楼")
	check(await walk(-.54,-4.4),"到301")
	h.rooms[301].door.use()
	await frames(25)
	check(await walk(-.54,-2.48),"三楼独立房门")
	if actual:folk.drop_all()
	else:folk.shops.clear()
	city.travel=null;travel.free();day.free()
	print("HOTEL ",total," checks, ",failed," failed")
	quit(int(failed>0))
