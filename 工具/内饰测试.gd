extends "res://工具/住宅测试.gd"
## DREAM_TEST=1，APPDATA 隔离后用 --headless --fixed-fps 60 运行。
const MINIMUM := {"客厅":45,"大屋":35,"小屋":35,"厨房":45,"卫生间":25,"过道":20,"书房":20,"餐厅":20,"楼上厅":20,"楼上卧室":20}
var samples := {}
var all_families := {}
var all_levels := {}
var housing := {}
var stock := {}

func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await frames(30)
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.hour = 11.0
	await world.go(true, world.city.get_node("进城的地方"))
	var ids := [4,8,9,10,15,1]
	var second := -1
	for i in 500:
		var st := born(i)
		var family := Story.family_of(st)
		if not all_families.has(family) or not all_levels.has(st.wealth) or not housing.has(st.home.kind):
			if not ids.has(i): ids.append(i)
		all_families[family] = true
		all_levels[st.wealth] = true
		housing[st.home.kind] = true
		if i>4 and family=="工薪双职工" and st.home.kind=="板楼" and st.home.bays==3: second = i
		if second>0 and all_families.size()==9 and all_levels.size()==3 and housing.size()==4: break
	check(second>0 and all_families.size()==9 and all_levels.size()==3 and housing.size()==4,"四种住房、九类家庭、三档家境")
	if second>0: ids.append(second)
	for i in 2000:
		var candidate := Story.born(i,world.day_night.date)
		if Story.family_of(candidate)!="老板" or 2 in Place.traits_of(candidate): continue
		if born(i).home.bays==5:
			ids.append(i)
			break
	ids.append(4)
	for i in ids:
		await move_in(born(i))
		var r := world.birth_home
		for frame in 50:
			if r.decor.finished: break
			await process_frame
		check(r.decor.finished, "分帧陈设完成")
		var key := "%s·%s·%d" % [r.plan.home.kind,r.plan.kind,i]
		var counts := {}
		for name in r.decor.inventory:
			var items: Dictionary = r.decor.inventory[name]
			counts[name] = items.size()
			var minimum := ceili(MINIMUM[name]*(.7 if r.plan.home.bays==2 else 1.0))
			if items.size()<minimum: check(false,key+name+" 数量不足 "+str(items.size()))
			for what in items:
				var pos: Vector3 = items[what]
				if pos.x<r.plan.x0-.01 or pos.x>r.plan.x1+.01 or pos.z<0 or pos.z>r.plan.d or pos.y<0 or pos.y>(5.5 if r.villa() else 2.62):
					check(false,key+name+what+" 出界 "+str(pos))
		stock[key]=r.decor.inventory.duplicate(true)
		print("清点 ",key," ",counts)
		var boxes: Dictionary = r.decor.bounds
		for n in boxes:
			var box: AABB = boxes[n][1]
			if absf(box.position.y-boxes[n][2])>.001: check(false,n+" 悬空")
			if box.position.x<r.plan.x0 or box.end.x>r.plan.x1 or box.position.z<0 or box.end.z>r.plan.d: check(false,key+n+" 越墙 "+str(box))
			for m in boxes:
				if m<n and box.intersects(boxes[m][1]): check(false,key+n+" 与 "+m+" 重叠")
		for k in r.spots:
			var spot: Vector3 = r.spots[k].at
			if r.grid.is_point_solid(r._cell(spot)) or r.grid.get_id_path(r._cell(r.floor_near(r.entry.position)),r._cell(spot)).is_empty(): check(false,key+k+" 不能到达")
		var signature := [r.styles.duplicate(),r.decor.inventory.duplicate(true)]
		if samples.has(i): check(samples[i]==signature,"同一种子复现")
		samples[i]=signature
		for years in [0,2,5,10,15]:
			r.grow(years)
			if r._baby_things.visible!=(years<3) or r.decor.stage!=[0,1,1,2,3][[0,2,5,10,15].find(years)]: check(false,key+" 年龄 "+str(years))
		for cold in [true,false]:
			r.decor.season(cold)
			if r.decor.winter.visible!=cold or r.decor.summer.visible==cold: check(false,"冬夏切换")
		if i==4 and ids[0]==4 and samples.size()==1: await switches(r)
	if second>0: check(samples[4][0]!=samples[second][0],"同类不同种子款式变化")
	check(stock.values().any(func(row): return row.has("餐厅")), "抽到带独立餐厅的住户")
	var output := FileAccess.open("res://.godot/内饰清单.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(stock,"  "))
	output.close()
	unload_current_scene()
	await frames(5)
	print("内饰测试完成，失败 %d 项"%fails)
	quit(1 if fails else 0)

func switches(r):
	var keys := ["灯","窗帘","冰箱门","衣柜门","电视","抽屉","水龙头"]
	r.grow(2)
	for k in keys:
		r.controls[k].use()
		check(r.controls[k].opened==(k=="灯"),"两岁够不到"+k)
	r.grow(10)
	var expected := {}
	for k in keys:
		var item = r.controls[k]
		var shape: CollisionShape3D = item.get_child(0) if item.get_child(0) is CollisionShape3D else item.get_child(1)
		var hit := shape.global_position
		var approach: Vector3 = {"灯":Vector3.LEFT,"电视":Vector3.RIGHT,"抽屉":Vector3.RIGHT,"窗帘":Vector3.BACK,"水龙头":Vector3.FORWARD,"冰箱门":Vector3.BACK,"衣柜门":Vector3.FORWARD}[k]
		var origin: Vector3 = hit+r.global_basis*approach*.76
		origin.y = r.global_position.y+1.29
		var ray := PhysicsRayQueryParameters3D.create(origin,hit,p.ray.collision_mask,[p.get_rid()])
		var target = p.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")
		check(target==item,k+" 准星射线命中")
		item.use()
		expected[k] = k!="灯"
		item._process(2)
		check(item.opened==expected[k] and item.fraction==float(expected[k]),k+" 动作完成")
	var bad := p.life.data.duplicate(true)
	bad.story.interior["电视"]=5
	check(not load("res://脚本/生存.gd").valid(bad),"拒绝损坏的开关")
	check(Saves.save_game(current_scene,ui.dream,world),"写入七类开关")
	p.life.data.erase("story")
	life._restored()
	Saves.restore(current_scene,ui.dream,world)
	await frames(10)
	r=world.birth_home
	r.grow(10)
	for k in keys:
		check(r.controls[k].opened==expected[k],"恢复"+k)
		r.controls[k].use()
		r.controls[k]._process(2)
		check(r.controls[k].opened!=expected[k],"复位"+k)
	r.household(true,true,true,true)
	r.controls["灯"]._process(2)
	check(r.flame.visible and r.meal.visible and r.tv_glow.visible and not r.lamps[0].visible,"家人动作影响陈设")
	r.household(false,false,false,false)
	r.controls["灯"]._process(2)
	check(not r.flame.visible and not r.meal.visible and not r.tv_glow.visible and r.lamps[0].visible,"家人离开复位")
