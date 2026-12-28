extends SceneTree
## 同一实景视点：在改前提交 a7b27ee 复制本脚本后执行，改后原路径执行。
## DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --rendering-method gl_compatibility --script res://工具/番茄来源实拍.gd
func _initialize():run.call_deferred()
func frames(n:int):
	for i in n:await physics_frame
func run():
	if DisplayServer.get_name()=="headless":
		push_error("需要实际图形显示；无显示不生成伪造截图")
		quit(1);return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud=current_scene.get_node("界面")
	var p:Player=hud.player
	var w:Travel=hud.travel
	hud.day_night.running=false;hud.day_night.date=DayNight.day_of(2026,10,14);hud.day_night.hour=8
	w.arrange(true)
	await frames(30)
	var candidates: Array=w.city.estates.markets.values()
	if candidates.is_empty():
		quit(1);return
	var place:Dictionary=candidates.reduce(func(a,b):return a if Vector2(a.gx,a.gz).distance_to(Vector2(7613,-2910))<Vector2(b.gx,b.gz).distance_to(Vector2(7613,-2910)) else b)
	var face:=Transform3D(Basis(Vector3.UP,place.gyaw),Vector3(place.gx,0,place.gz))
	p.global_position=w.city.to_global(face*Vector3(0,.25,3.5));p.velocity=Vector3.ZERO
	w._surround(true)
	w.city.follow(p.global_position)
	await frames(60)
	var interiors=w.city._details.interiors
	var seller=interiors.sellers
	if not interiors.bazaar.is_empty() and interiors.bazaar.place!=place:interiors.close_market()
	var real_face:=face
	for cell in w.city._details.live.values():
		if not cell or not cell.has_meta("markets"):continue
		for candidate in cell.get_meta("markets"):
			if candidate.place==place:real_face=candidate.face
	p.global_position=w.city.to_global(real_face*Vector3(0,.25,2.5));p.velocity=Vector3.ZERO
	interiors.fast=false
	interiors.select_market(w.city,w.city.to_local(p.global_position))
	await frames(60)
	if not seller.b.is_empty():
		p.global_position=w.city.to_global(seller.b.face*Vector3(0,.22,-2.5));p.velocity=Vector3.ZERO
		await frames(60)
	if seller.stalls.is_empty():
		quit(1);return
	var stall:Dictionary=seller.stalls[0]
	var after:bool=stall.bins[0].get("local_tomato",false)
	if after:
		var s=load("res://脚本/供货链账.gd")
		var tick:int=hud.day_night.date*24+8
		s.deposit_tomatoes(p.life,[3,5,3,5],"棚","photo-greenhouse",tick)
		s.deposit_tomatoes(p.life,[16,16],"私田","photo-private",tick)
		for leg:String in ["veg_farm","veg_market"]:
			var id:int=s.reserve(p.life,leg,6,"photo-"+leg,tick)
			s.loaded(p.life,id);s.depart(p.life,id,tick,tick);s.arrive(p.life,id,s.LEGS[leg][1],tick,true);s.accept(p.life,id,s.LEGS[leg][1],tick)
		seller.refill()
	p.global_position=stall.node.to_global(Vector3(-1.05,.05,1.25));p.velocity=Vector3.ZERO
	await frames(15)
	var vec:Vector3=(stall.node.to_global(Vector3(-1.38,1.08,-.52))-p.eye()).normalized()
	p.look_to(atan2(-vec.x,-vec.z),asin(vec.y))
	await frames(6)
	for i in 3:await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img.get_width()!=1280 or img.get_height()!=720:
		push_error("截图分辨率不符")
		quit(1);return
	img.save_png("res://.godot/番茄-%s.png"%("改后" if after else "改前"))
	quit()
