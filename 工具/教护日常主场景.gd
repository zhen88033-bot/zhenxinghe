extends "res://工具/物流测试.gd"
## 在实际主场景的两所原有实体教护岗位验证日常交接。
func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2);return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	ui=current_scene.get_node("界面")
	travel=ui.travel
	p=travel.player
	travel.day_night.running=false
	travel.day_night.hour=10.2
	travel.arrange(true)
	ui.freight.auto=false
	p.life.data.enabled=true
	await frames(10)
	var units=travel.city.units.filter(func(n): return n.name in ["星河小学教学助理","附属医院护理助理"])
	check(units.size()==2,"主场景两个真实教护岗位")
	for u in units:
		await put(u,Vector3(0,.2,3.5))
		travel._surround(true)
		await frames(25)
		check(u._active_room,"主场景实际激活教护岗位 "+String(u.name))
		var a=u.daily_handoff
		check(a!=null and a.packet.mesh!=null,"原场景实际日常材料实体")
		u.set_physics_process(false)
		a.reset()
		var id:int=a.packet.get_instance_id()
		var row:int=u.post.row().count
		var paid:int=p.life.data.cash
		for i in 1200:
			if a.phase=="完成": break
			a.update(.12,true)
			if i%6==0: await physics_frame
		print("阶段：",a.phase," 路径失败 ",a.route_stops," 人员位置 ",a.worker.position)
		check(a.phase=="完成" and a.total==1,"真实主场景同一NPC合作闭环")
		check(a.packet.get_instance_id()==id and u.post.row().count==row and p.life.data.cash==paid,"实体及工资账不重复")
		if u.care: check(a.visitor.position.distance_to(a.visitor_door)<.8,"到场访客实际走回门口")
		else: check(a.exercise_checked and "✓" in u.facts[a.active_pupil].text,"学生得到实际更正")
		u.set_physics_process(true)
	print("教护日常主场景失败数 ",failed)
	quit(1 if failed else 0)
