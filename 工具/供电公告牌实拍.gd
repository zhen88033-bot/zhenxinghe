extends "res://工具/供电公告牌测试.gd"
## 纯新增内容，实际场景窗口五张实拍；所有动作在真实主场景。
const OUT:="C:/枕星河-Dot-Supply-D实拍/"
func shot(title:String,eye:Vector3,look:Vector3,hide_ui:=true)->void:
	if hide_ui:ui.hide()
	else:ui.show()
	for i in 24:
		p.velocity=Vector3.ZERO
		p.global_position=svc.to_global(eye)-Vector3.UP*p._cam_y
		aim(svc.to_global(look))
		await RenderingServer.frame_post_draw
	print("实拍 ",title," ",root.get_texture().get_image().save_jpg(OUT+title+".jpg",.93))
	ui.show()
func run()->void:
	DirAccess.make_dir_recursive_absolute(OUT)
	await prepare()
	p.cam.fov=75
	ui.day_night.climate=Vector4.ZERO
	await shot("01-缺货与公开待更换公告牌",Vector3(-4,2.2,5),Vector3(-4,1.1,-.42))
	var now:int=svc.now()
	if not Supply.deposit(p.life,"c9","display",2,"d3-photo-origin",now):quit(2);return
	var a:=Supply.reserve(p.life,"display_out",2,"d3-photo-c9-hub",now)
	if not (Supply.loaded(p.life,a) and Supply.depart(p.life,a,now,now) and Supply.arrive(p.life,a,"hub",now,true) and Supply.accept(p.life,a,"hub",now)):quit(2);return
	var b:=Supply.reserve(p.life,"display_notice",2,"d3-photo-hub-d3",now)
	if not (Supply.loaded(p.life,b) and Supply.depart(p.life,b,now,now) and Supply.arrive(p.life,b,"d3",now,true) and Supply.accept(p.life,b,"d3",now)):quit(2);return
	await frames(24)
	await shot("02-已签收丁香电子模块实体库存",Vector3(0,1.75,2.5),Vector3(0,.97,-.42))
	if not await walk(Vector3(0,0,1.05)) or not await press(svc.take_spot):quit(2);return
	await shot("03-真实领取成品箱",Vector3(0,1.68,1.05),Vector3(-7.5,1.2,.05),false)
	if not await walk(Vector3(-7.5,0,1.05)) or not await press(svc.install_spot) or not svc.done():quit(2);return
	await shot("04-实际恢复的客户服务公告牌",Vector3(-7.5,1.8,2.35),Vector3(-7.5,1.39,-.42))
	ui.day_night.date+=1
	await frames(25)
	if not await walk(Vector3(-4,0,4.0)):quit(2);return
	for i in 60*30:
		await physics_frame
		if svc.npc_held and svc.actor.position.x<-2:
			await shot("05-NPC步行搬运成品",Vector3(-3.5,1.8,3.8),Vector3(-3.5,1.15,.8))
			quit(0);return
	quit(3)
