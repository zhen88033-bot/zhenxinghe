extends "res://脚本/幼儿道具.gd"
## 积木在底板上逐格搭建，画纸使用准星的实际落点。
var base := Node3D.new()
var stacks := {}
var brick := 0
var pattern := 0
var sample := Node3D.new()
var task: Label3D
var won := []
var tools := []
var step := 0
var supplies := []
var stations := []
var work_label: Label3D
var chalk_lines := []
const PLANS := [[[0,1],[2,3,1],[0,1]],[[4,3],[2,0,1],[4,3]],[[3,3,0,1],[2,0],[3,3,0,1]]]
const TITLES := ["彩虹屋","小火车","双子堡"]
const STEPS := [["拿番茄","放进汤锅","用勺搅汤","盛到碗里"],["拿棉球","给伙伴消毒","取创可贴","给伙伴包扎"],["拿苹果","放上秤","拿纸袋","装袋收钱"],["拿粉笔","画横线","画竖线","请伙伴读十"]]
# 0、1 是台面上方的两件工具，2 是工作台，3 是搭档。
const ORDERS := [[0,2,1,2],[0,3,1,3],[0,2,1,3],[0,2,1,3]]
var paper := Image.create(240,160,false,Image.FORMAT_RGBA8)
var texture: ImageTexture
var sheet
var pen := 0
var previous := Vector2i(-1,-1)
var album_index := -1
var book: MeshInstance3D
var caption: Label3D
var role := -1
var partner := -1
var waiting_at := Vector3.ZERO
var served := false
var parcels := []
var partner_name: Label3D
const JOBS := ["厨师","医生","店员","老师"]
const WANT := ["想吃番茄汤","手指擦破了","想买个苹果","想学写字"]
const TOOLS := ["汤锅","药箱","货架","粉笔"]

func setup(g) -> void:
	kg = g
	life = kg.life
	position.x = kg.room_x
	partner_name = tag(self,Vector3.ZERO,"",.12)
	partner_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	partner_name.hide()
	add_child(base)
	base.position = Vector3(-4.48,.48,-7.8)
	base.rotation.y = PI/2
	box(base,Vector3(0,-.19,0),Vector3(1.72,.36,.8),"c38751")
	for x in 9:
		for z in 4:
			var at := Vector3((x-4)*.18,0,(z-1.5)*.18)
			box(base,at,Vector3(.178,.025,.178),"92cabe" if (x+z)%2 else "faf0cb")
			var cell = item(base,at,Vector3(.18,.04,.18),"搭一块积木",build.bind(x+9*z))
			stacks[x+9*z] = [cell,[]]
	box(base,Vector3(0,.91,-.414),Vector3(1.78,.42,.055),"276660")
	task = tag(base,Vector3(0,1.045,-.37),"",.073)
	base.add_child(sample)
	sample.position = Vector3(0,1.17,-.3)
	sample.scale = Vector3.ONE*.59
	item(base,Vector3(0,1.38,-.3),Vector3(.48,.46,.17),"换一个积木样板",next_plan)
	show_plan()
	for i in 6:
		var at := Vector3((i-2.5)*.25,.88,-.31)
		piece(base,at,i)
		item(base,at,Vector3(.22,.19,.2),["红砖","屋顶","绿砖","蓝砖","车轮","拆一块"][i],select.bind(i))
	var easel := Node3D.new()
	add_child(easel)
	easel.position = Vector3(4.72,1.08,-7.8)
	easel.rotation.y = -PI/2
	box(easel,Vector3.ZERO,Vector3(1.55,1.32,.09),"ab6746")
	paper.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(paper)
	var canvas := box(easel,Vector3(0,.08,.06),Vector3(1.32,.88,.02),"ffffff")
	canvas.material_override.albedo_texture = texture
	sheet = item(easel,Vector3(0,.08,.08),Vector3(1.32,.88,.02),"按住 E 画画，移动视线落笔",draw_point)
	for i in 6:
		var at := Vector3((i-2.5)*.21,-.5,.09)
		box(easel,at,Vector3(.17,.14,.09),PALETTE[i],true)
		item(easel,at,Vector3(.19,.17,.14),"橡皮" if i==5 else "拿蜡笔",color.bind(i))
	var album := Node3D.new()
	add_child(album)
	album.position = Vector3(4.72,1,-9.44)
	album.rotation.y = -PI/2
	box(album,Vector3.ZERO,Vector3(1.32,1.25,.1),"276975")
	book = box(album,Vector3(0,.09,.06),Vector3(1.14,.76,.02),"ffffff")
	caption = tag(album,Vector3(0,.54,.08),"我的收藏册",.09)
	for i in 2:
		var at := Vector3(-.3+i*.6,-.46,.08)
		tag(album,at,["收画","翻页"][i],.105)
		item(album,at,Vector3(.55,.21,.1),"把画收入收藏册" if i==0 else "翻看收藏册",save_art if i==0 else flip)
	flip()
	work_label = tag(self,Vector3(-4.48,1.58,-5.7),"娃娃街   ·   选一个角色，邀请伙伴",.083)
	work_label.rotation.y = PI/2
	box(self,Vector3(-4.73,1.23,-5.695),Vector3(.065,.96,1.75),"336569")
	for i in 4:
		var at := Vector3(-4.54,.6,-5.05-i*.43)
		box(self,at-Vector3.UP*.27,Vector3(.55,.49,.42),"d9a466")
		box(self,at,Vector3(.32,.19,.32),PALETTE[i],i==0)
		tag(self,at+Vector3(.18,.19,0),JOBS[i],.09).rotation.y = PI/2
		var prop := Node3D.new()
		add_child(prop)
		prop.position = at+Vector3.UP*.11
		parcels.append(prop)
		match i:
			0:
				box(prop,Vector3.ZERO,Vector3(.24,.1,.24),"fff1d0",true)
				box(prop,Vector3.UP*.04,Vector3(.19,.04,.19),"da5631",true)
			1:
				box(prop,Vector3.ZERO,Vector3(.24,.06,.1),"eed5a9")
				box(prop,Vector3.UP*.03,Vector3(.08,.02,.08),"fffcf2")
			2:
				box(prop,Vector3.ZERO,Vector3.ONE*.15,"e44132",true)
				box(prop,Vector3.UP*.08,Vector3(.07,.04,.04),"52a047",true)
			3:
				box(prop,Vector3.ZERO,Vector3(.18,.035,.035),"ffffff")
		if i==3:
			box(self,at+Vector3(.16,.015,0),Vector3(.02,.26,.31),"18463c")
			for j in 2:
				var stroke_mesh := box(self,at+Vector3(.18,.015,0),Vector3(.012,.024,.24) if j==0 else Vector3(.012,.21,.024),"fff9da")
				chalk_lines.append(stroke_mesh)
		if i==2:
			box(self,at+Vector3(.16,0,0),Vector3(.04,.125,.19),"fff1cf")
			tag(self,at+Vector3(.19,0,0),"2 元",.062).rotation.y = PI/2
		if i==1:
			for j in 2: box(self,at+Vector3(.16,0,0),Vector3(.035,.045,.15) if j==0 else Vector3(.035,.15,.045),"fff7eb")
		stations.append(item(self,at,Vector3(.48,.42,.42),"扮演"+JOBS[i]+" · "+TOOLS[i],play_role.bind(i)))
		for j in 2:
			var p := at+Vector3(0,.44+j*.29,0)
			box(self,p-Vector3.UP*.105,Vector3(.33,.032,.4),"edc989")
			var model := Node3D.new()
			add_child(model)
			model.position = p
			match i*2+j:
				0,4:
					box(model,Vector3.ZERO,Vector3.ONE*.16,"ed523e" if i==0 else "b6d34c",true)
					box(model,Vector3.UP*.08,Vector3(.06,.03,.08),"348852",true)
				1:
					box(model,Vector3.UP*.044,Vector3(.025,.18,.025),"ffe4ba")
					box(model,Vector3.DOWN*.047,Vector3(.067,.1,.09),"ffedc8",true)
				2: box(model,Vector3.ZERO,Vector3.ONE*.15,"fffdf6",true)
				3:
					box(model,Vector3.ZERO,Vector3(.05,.09,.26),"e5b58a")
					box(model,Vector3.RIGHT*.028,Vector3(.02,.075,.09),"fffbed")
				5:
					box(model,Vector3.ZERO,Vector3(.13,.17,.19),"e8ad5b")
					box(model,Vector3.UP*.091,Vector3(.025,.055,.1),"e8ad5b",true)
				6,7: box(model,Vector3.ZERO,Vector3(.04,.04,.23) if j==0 else Vector3(.04,.2,.04),"fff9da")
			supplies.append(model)
			tools.append(item(self,p,Vector3(.28,.23,.33),STEPS[i][j*2],use_tool.bind(i,j)))

func next_plan() -> void:
	pattern = (pattern+1)%PLANS.size()
	show_plan()

func show_plan() -> void:
	for part in sample.get_children(): part.queue_free()
	for x in 3:
		var column: Array = PLANS[pattern][x]
		for y in column.size(): piece(sample,Vector3((x-1)*.18,.1+y*.17,0),column[y])
	check_plan()

func check_plan() -> void:
	var best := 0
	for z in 4:
		for x in 7:
			var score := 0
			for j in 3:
				var tower: Array = stacks[z*9+x+j][1]
				var column: Array = PLANS[pattern][j]
				if tower.size()!=column.size(): continue
				var ok := true
				for y in column.size():
					if tower[y].get_meta("形状")!=column[y]: ok = false
				if ok: score += 1
			best = maxi(best,score)
	task.text = "%s  %d/3 列   ·   点样板换图" % [TITLES[pattern],best]
	if best==3 and pattern not in won:
		won.append(pattern)
		reward("手艺",.65)
		say("搭好了"+TITLES[pattern]+"！点上面的小模型试试下一件。")
		Foley.play(base,Foley.BELL,-10)

func piece(parent: Node3D, at: Vector3, kind: int) -> MeshInstance3D:
	var part := box(parent,at,Vector3.ONE*.17,PALETTE[kind],kind==4)
	if kind == 1:
		var roof := PrismMesh.new()
		part.mesh = roof
	elif kind == 4:
		part.scale.z = .09
		box(parent,at+Vector3.BACK*.05,Vector3(.07,.07,.015),"ffe8b0",true).reparent(part)
	elif kind == 5:
		tag(parent,at+Vector3.BACK*.09,"×")
	part.set_meta("形状",kind)
	return part

func select(i: int) -> void:
	brick = i
	for entry in stacks.values(): entry[0].label = "取下顶层" if i==5 else "放上"+["红砖","屋顶","绿砖","蓝砖","车轮"][i]

func build(index: int) -> void:
	var cell = stacks[index][0]
	var tower: Array = stacks[index][1]
	var old_height := tower.size()
	if brick == 5:
		if not tower.is_empty(): tower.pop_back().queue_free()
	elif tower.size()<4:
		var pos: Vector3 = cell.position
		pos.y = .1+tower.size()*.17
		tower.append(piece(base,pos,brick))
		reward("手艺",.03)
	if tower.size() != old_height:
		check_plan()
		Foley.play(cell, Foley.BLOCKS, -8.0, .94 + tower.size() * .05)
	cell.get_child(0).shape.size.y = .04+tower.size()*.17
	cell.get_child(0).position.y = cell.get_child(0).shape.size.y*.5

func color(i: int) -> void:
	pen = i
	say(["朱红","金黄","青绿","天蓝","葡萄紫","橡皮"][i]+" · 对着画纸按住 E")

func draw_point() -> void:
	var ray: RayCast3D = life.player.ray
	if ray.get_collider()!=sheet: return
	var hit: Vector3 = sheet.to_local(ray.get_collision_point())
	stroke(Vector2i((hit.x/1.32+.5)*239,(1-hit.y/.88)*159))

func stroke(to: Vector2i) -> void:
	if previous.x<0:
		Foley.play(sheet, Foley.PENCIL, -14.0)
		previous = to
	var steps := maxi(1,ceili(previous.distance_to(to)))
	for j in range(1,steps+1):
		var pt := Vector2i(Vector2(previous).lerp(Vector2(to),float(j)/steps))
		var w := 12 if pen==5 else 4
		paper.fill_rect(Rect2i(pt-Vector2i.ONE*(w/2),Vector2i.ONE*w),Color.WHITE if pen==5 else Color(PALETTE[pen]))
	previous = to
	texture.update(paper)

func save_art() -> void:
	var s: Dictionary = kg.story()
	if not s.has("画册"): s["画册"] = []
	var png := Marshalls.raw_to_base64(paper.save_png_to_buffer())
	var blank := paper.duplicate()
	blank.fill(Color.WHITE)
	if paper.get_data() == blank.get_data():
		say("先在画纸上画几笔吧")
		return
	if var_to_bytes(s.画册).size()+png.length()>524288:
		say("画册已满，这幅画先留在画板上。")
		return
	s.画册.append(png)
	album_index = s.画册.size()-2
	flip()
	paper.fill(Color.WHITE)
	texture.update(paper)
	reward("手艺")
	say("画收好了，点翻页能再看到它")

func flip() -> void:
	var pages: Array = kg.story().get("画册",[])
	if pages.is_empty(): return
	album_index = (album_index+1)%pages.size()
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(pages[album_index])) == OK:
		Foley.play(book, Foley.PAPER)
		book.material_override.albedo_texture = ImageTexture.create_from_image(img)
		caption.text = "我的收藏册   %d / %d" % [album_index+1,pages.size()]

func reset_role() -> void:
	if partner>=0 and partner<kg.kids.size():
		var child = kg.kids[partner][0]
		if kg._acts.has(child) and kg._acts[child].q.any(func(a): return a.has("顾客")):
			kg.act(child,kg._route(child.position,kg._table_seat(partner+1)[0]))
	step = 0
	for line in chalk_lines: line.hide()
	work_label.text = "娃娃街   ·   选一个角色，邀请伙伴"
	for i in 4:
		stations[i].label = "扮演"+JOBS[i]+" · "+TOOLS[i]
		for j in 2:
			var model = supplies[i*2+j]
			model.rotation = Vector3.ZERO
			model.position = Vector3(-4.54,1.04+j*.29,-5.05-i*.43)
			model.show()
			tools[i*2+j].collision_layer = 2 if visible else 0
	role = -1
	served = false
	partner = -1
	partner_name.hide()
	for i in parcels.size():
		parcels[i].visible = i==1
		parcels[i].position = Vector3(-4.54,.71,-5.05-i*.43)
		parcels[i].rotation = Vector3.ZERO

func play_role(i: int) -> void:
	if role == i and partner >= 0:
		operate(2)
		return
	reset_role()
	role = i
	work_label.text = "我是"+JOBS[i]+"   ·   去邀请一位小伙伴"
	say(work_label.text)

func use_tool(i: int, j: int) -> void:
	if role!=i or partner<0:
		say("先碰下方的"+TOOLS[i]+"扮演"+JOBS[i]+"，再邀请一个伙伴。")
		return
	operate(j)

func hint() -> void:
	var who: String = kg.kids[partner][1].n
	var instruction: String = STEPS[role][step] if step<4 else "送给"+who
	work_label.text = JOBS[role]+"  ·  "+instruction
	stations[role].label = instruction if step<4 and ORDERS[role][step]==2 else "下一步 · "+instruction
	say(who+"："+WANT[role]+"。  "+instruction)

func operate(action: int) -> void:
	if step==4 or ORDERS[role][step]!=action:
		hint()
		return
	if action in [0,1]:
		tools[role*2+action].collision_layer = 0
	if step==1:
		supplies[role*2].hide()
		if role==3: chalk_lines[0].show()
		else: parcels[role].show()
	if role==3 and step==2: chalk_lines[1].show()
	if step==3:
		supplies[role*2+1].hide()
		served = true
		if action==3:
			complete()
			return
	step += 1
	Foley.play(stations[role],Foley.BLOCKS,-12,1+step*.07)
	hint()

func complete() -> void:
	var k: Array = kg.kids[partner]
	say(k[1].n+"："+["番茄汤真香！","贴了创可贴，不疼啦！","苹果给我，这是两块钱。","一横一竖，十！"][role])
	k[1].f = mini(100,k[1].f+3)
	kg._befriend(k[1])
	var a = k[0]
	var react: String = ["抱着","伸手","鞠躬","拍手"][role]
	kg.act(a,[{"m":react,"d":1.7,"yaw":kg._yaw_to(a.position,here())}]+kg._route(a.position,kg._table_seat(partner+1)[0]))
	reward("社交")
	reset_role()

func interact(i: int) -> bool:
	if role<0: return false
	var k: Array = kg.kids[i]
	if partner < 0:
		partner = i
		waiting_at = Vector3(kg.room_x-3.71,.1,-4.82)
		var wait := {"m":"伸手","d":45,"yaw":kg._yaw_to(waiting_at,Vector3(kg.room_x-4.54,.6,-5.05-role*.43)),"顾客":true}
		kg.act(k[0],kg._route(k[0].position,waiting_at)+[wait])
		hint()
	elif partner!=i: say("先照顾好"+kg.kids[partner][1].n+"吧。")
	elif served: complete()
	else: operate(3)
	return true

func tick() -> void:
	if role>=0 and (absf(here().x-kg.room_x)>5 or here().z> -3.2):
		reset_role()
	if role>=0 and partner>=0:
		var kid = kg.kids[partner]
		partner_name.show()
		partner_name.text = kid[1].n+" · "+WANT[role]
		partner_name.global_position = kid[0].global_position+Vector3.UP*1.28
		if step in [1,3,4] and not (role==3 and step==3):
			var held = parcels[role] if served else supplies[role*2+(step-1)/2]
			var cam: Camera3D = life.player.cam
			if life.player.third_person:
				held.global_position = life.player._avatar.hands[1].global_position
			else:
				held.global_transform = cam.global_transform.translated_local(Vector3(.25,-.17,-.61))
	if life.player.target==sheet and life.player._key(KEY_E) > 0 and not life.opened:
		draw_point()
	else: previous.x = -1
