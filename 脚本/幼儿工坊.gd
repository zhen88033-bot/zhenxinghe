extends "res://脚本/幼儿道具.gd"
## 积木在底板上逐格搭建，画纸使用准星的实际落点。
var base := Node3D.new()
var stacks := {}
var brick := 0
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
	tag(base,Vector3(0,1.08,-.36),"小小建筑师   ·   选积木，再点格子",.082)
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
	# 过家家：各拿一件道具，找伙伴问需求，回柜台取物再交给他。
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
		item(self,at,Vector3(.48,.42,.42),"扮演"+JOBS[i]+" · "+TOOLS[i],play_role.bind(i))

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
	if tower.size() != old_height: Foley.play(cell, Foley.BLOCKS, -8.0, .94 + tower.size() * .05)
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
	role = -1
	served = false
	partner = -1
	partner_name.hide()
	for i in parcels.size():
		parcels[i].position = Vector3(-4.54,.71,-5.05-i*.43)
		parcels[i].rotation = Vector3.ZERO

func play_role(i: int) -> void:
	if role == i and partner >= 0:
		served = true
		say("拿好了，送给"+kg.kids[partner][1].n)
		return
	reset_role()
	role = i
	say("你是"+JOBS[i]+"，去找小朋友一起过家家")

func interact(i: int) -> bool:
	if role<0: return false
	var k: Array = kg.kids[i]
	if partner < 0:
		partner = i
		kg.act(k[0],kg._visit(k[0],here(),[{"m":"伸手","d":2.5}]))
	if partner != i or not served:
		say(kg.kids[partner][1].n+"："+WANT[role]+"，去找"+TOOLS[role]+"吧！")
	else:
		say(k[1].n+"："+["番茄汤真香！","贴了创可贴，不疼啦！","苹果给我，这是两块钱。","我也会写一了！"][role])
		k[1].f = mini(100,k[1].f+3)
		kg._befriend(k[1])
		kg.act(k[0],kg._visit(k[0],here(),[{"m":"拍手","d":2}]))
		reward("社交")
		reset_role()
	return true

func tick() -> void:
	if role>=0 and partner>=0:
		var kid = kg.kids[partner]
		partner_name.show()
		partner_name.text = kid[1].n+" · "+WANT[role]
		partner_name.global_position = kid[0].global_position+Vector3.UP*1.28
		if served:
			var cam: Camera3D = life.player.cam
			parcels[role].global_position = cam.to_global(Vector3(.25,-.17,-.61)) if not life.player.third_person else life.player._avatar.hands[1].global_position
	if life.player.target==sheet and life.player._key(KEY_E) > 0 and not life.opened:
		draw_point()
	else: previous.x = -1
