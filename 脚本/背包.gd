extends Control
## 物资仍由生存档案持有。落地后只记录所在区域的局部坐标，随远行一起移动。
const Life := preload("res://脚本/生存.gd")
const FONT := preload("res://资源/字体.tres")
const TITLES := ["便当","饮用水","常用药"]
const UNITS := ["份","瓶","盒"]
const EFFECTS := ["饱腹 +45","水分 +50","健康 +30"]
const INK := Color("23201c")
const PAPER := Color("efe6d2")
const SLIP := Color("f7f0e0")
const BLUE := Color("1f3e7a")
const MUTED := Color("5c5347")
const WORN := Color("8a7e68")
const RED := Color("b8322a")
const GREEN := Color("6e8b3d")
const OCHRE := Color("a8642a")
const SIZE := Vector2(850,570)
const PAGE := 9
const TABS := ["全部","补给","水果","蔬菜","肉鱼","粮豆"]
const Tea := Life.Tea
const HAND := Rect2(565,394,116,58)
const PLACE := Rect2(694,394,116,58)
const USE := Rect2(565,319,245,58)
const DROP := Rect2(565,394,245,58)
const PREV := Rect2(38,476,97,52)
const NEXT := Rect2(411,476,97,52)
var frame := preload("res://脚本/炕围框.gd").new()
var enamel := preload("res://脚本/搪瓷牌.gd").new()
var bold := FontVariation.new()
var keys := Life.SUPPLIES.duplicate()
var groups := [1,1,1]
var tab := 0
var page := 0
var rows := []
var hud
var life: Life
var actions: Node
var ground: Array[StaticBody3D] = []
var selected := 0
var snapshot := []

class Supply extends StaticBody3D:
	var bag: Control
	var item: Dictionary
	func prompt() -> String:
		return "拾取" + bag.title_of(item.key) + (" %d 两" % item.liang if item.has("liang") else "") + " · 放入背包"
	func use() -> void:
		bag.pick(self)

func setup(ui) -> void:
	hud = ui
	life = ui.player.life
	actions = ui.daily.actions
	bold.base_font = FONT
	bold.variation_embolden = .9
	var goods := preload("res://脚本/菜市场.gd").GOODS
	for kind in ["水果","蔬菜","叶菜","鲜肉","水产","蛋粮","豆制品"]:
		for row in goods[kind]:
			keys.append(row[0])
			groups.append({"水果":2,"蔬菜":3,"叶菜":3,"鲜肉":4,"水产":4,"蛋粮":5,"豆制品":5}[kind])
	for key in Tea.MENU:
		keys.append(key)
		groups.append(1)
	keys.append_array(["鲫鱼","蜂蜜"])
	groups.append_array([4,5])
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	life.restored.connect(rebuild)
	rebuild()

func rebuild() -> void:
	close()
	tab = 0
	selected = 0
	page = 0
	for body in ground:
		body.collision_layer = 0
		body.queue_free()
	ground.clear()
	for item in life.data.drops: spawn(item)

func spawn(item: Dictionary) -> void:
	var body := Supply.new()
	body.bag = self
	body.item = item
	body.collision_layer = 2
	body.collision_mask = 0
	var host: Node3D = hud.travel.city if item.city else hud.travel.wild
	host.add_child(body)
	body.position = item.at
	ground.append(body)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.32,.30,.32)
	shape.position.y = .15
	body.add_child(shape)
	if item.key in Tea.MENU:
		body.add_child(Tea.model(item.key))
		return
	match item.key:
		"food":
			actions._box(body,Vector3(0,.05,0),Vector3(.28,.10,.20),"93422a")
			actions._box(body,Vector3(0,.11,0),Vector3(.29,.04,.21),"f3cea2")
			actions._box(body,Vector3(0,.132,0),Vector3(.08,.006,.212),"c64e33")
		"water":
			for part in [[.065,.24,.12,"79bbcf"],[.068,.09,.12,"286599"],[.037,.05,.265,"fdf7dd"]]:
				var mesh := CylinderMesh.new()
				mesh.top_radius = part[0]
				mesh.bottom_radius = part[0]
				mesh.height = part[1]
				mesh.material = actions._material(part[3])
				var bottle := MeshInstance3D.new()
				bottle.mesh = mesh
				bottle.position.y = part[2]
				body.add_child(bottle)
		"medicine":
			actions._box(body,Vector3(0,.06,0),Vector3(.21,.12,.14),"fff6df")
			actions._box(body,Vector3(0,.121,0),Vector3(.09,.004,.03),"258877")
			actions._box(body,Vector3(0,.121,0),Vector3(.03,.004,.09),"258877")
		"蜂蜜":
			actions._box(body,Vector3(0,.067,0),Vector3(.115,.134,.115),"da891e")
			actions._box(body,Vector3(0,.14,0),Vector3(.12,.02,.12),"813822")
			actions._box(body,Vector3(0,.07,0),Vector3(.117,.055,.117),"ffecb5")
		_:
			# 菜和摊上共用模型；纸托让一两鸡蛋和小粒果实也容易找到。
			actions._box(body,Vector3(0,.012,0),Vector3(.29,.024,.23),"d6b684")
			var produce := MeshInstance3D.new()
			produce.mesh = hud.travel.city._details.interiors.market.bit("鲤鱼" if item.key == "鲫鱼" else item.key)
			var bounds := produce.mesh.get_aabb()
			var factor := clampf(.23 / maxf(.01,bounds.get_longest_axis_size()),.45,1.65)
			produce.scale = Vector3.ONE * factor
			produce.position.y = .025-bounds.position.y*factor
			produce.visibility_range_end = 45
			body.add_child(produce)

func title_of(key: String) -> String:
	return TITLES[Life.SUPPLIES.find(key)] if key in Life.SUPPLIES else key

func count(key: String) -> int:
	if key in Tea.MENU: return life.data.treats.get(key,0)
	if key in Life.SUPPLIES: return life.data[key]
	return life.data.pantry.get(key,{}).get("liang",0)

func pick(body: Supply) -> void:
	var p: Player = hud.player
	if not ground.has(body) or not actions._free() or hud.daily.showtime.action: return
	if p.global_position.distance_to(body.global_position) > 3.0: return
	var d := life.data
	var key: String = body.item.key
	if key in Tea.MENU:
		if count(key)>=9:
			hud.say("这款已经装满了")
			return
		d.treats[key]=count(key)+1
	elif body.item.has("liang"):
		if count(key)+body.item.liang > 999:
			hud.say("装不下这一份，食材留在原处")
			return
		preload("res://脚本/市场摊位.gd")._store(d.pantry,key,body.item.liang,body.item.fresh)
	else:
		if d[key] >= 9:
			hud.say("这一格已满，物品留在原处")
			return
		d[key] += 1
	d.drops.erase(body.item)
	ground.erase(body)
	body.collision_layer = 0
	body.queue_free()
	hud.say("已收好" + title_of(key))

func surface(p: Player) -> Dictionary:
	var space := p.get_world_3d().direct_space_state
	var start := p.cam.global_position if not p.third_person else p.eye()
	var front := -p.cam.global_basis.z
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+front*2.6,1,[p.get_rid()]))
	if hit: return hit
	front.y=0
	var end := start+front.normalized()*1.18
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1,[p.get_rid()])): return {}
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(end,end-Vector3.UP*2.1,1,[p.get_rid()]))

func put_down() -> String:
	var p: Player = hud.player
	var d := life.data
	var key: String = keys[selected]
	if not actions._free() or hud.daily.showtime.action: return "请先停在地面上"
	if count(key) <= 0: return "这格已经空了"
	if ground.size() >= Life.DROP_LIMIT: return "地上的物品太多，请先收回一些"
	var hit := surface(p)
	if not hit or hit.normal.y<.94 or not hit.collider is StaticBody3D: return "请对准平坦的桌面或地面"
	if hit.position.distance_to(p.global_position)<.38: return "稍微往远处放一点"
	for body in ground:
		if body.global_position.distance_to(hit.position) < .36: return "这里已有物品，换个位置吧"
	var host: Node3D = hud.travel.city if hud.travel.in_city else hud.travel.wild
	var item := {"key":key,"at":host.to_local(hit.position),"city":hud.travel.in_city}
	if key in Tea.MENU:
		Tea.take(d,key)
	elif key in Life.SUPPLIES:
		d[key] -= 1
	else:
		item.liang = mini(count(key),Life.PORTION)
		item.fresh = life.take([key])
	d.drops.append(item)
	spawn(item)
	close()
	return "已放下%s，低头对准它即可拾取" % title_of(key)

func consume() -> void:
	if not actions._free() or hud.daily.showtime.action: return
	close()
	if selected < 2:
		actions.quick(selected+1)
		return
	var treat: String = keys[selected]
	if treat in Tea.MENU:
		if count(treat)<=0: return
		Tea.take(life.data,treat)
		var drink := Tea.drink(treat)
		var row: Array = Tea.MENU[treat]
		if life.data.enabled:
			life.change(1,row[1])
			life.change(2,row[2])
			life.change(5,row[3])
		Foley.play(hud.player,Foley.SIP if drink else Foley.PLATE)
		hud.say(("喝了" if drink else "吃了")+treat+(" · "+Tea.effect(treat) if life.data.enabled else ""))
		return
	if not life.data.enabled:
		hud.say("请先在生活面板开启生存玩法")
		return
	if selected >= 3:
		var key: String = keys[selected]
		if count(key) <= 0: return
		if key in Life.FRUIT:
			if life.data.needs[1] >= 100 and life.data.needs[2] >= 100:
				hud.say("已经吃饱喝足了")
				return
			var portion := mini(count(key),Life.PORTION)
			var fresh := life.take([key])
			life.change(1,portion*3)
			life.change(2,portion*2)
			life.change(5,portion*fresh)
			Foley.play(hud.player,Foley.PLATE)
			hud.say("吃了 %d 两%s，还剩 %d 两" % [portion,key,count(key)])
		else:
			actions.home_daily.take_selected(key)
		return
	var block := life.medicine_block()
	if block:
		hud.say(block)
		return
	life.data.medicine -= 1
	life.change(0,30)
	Foley.play(hud.player,Foley.SIP)
	hud.say("服用常用药，健康恢复至 %d" % life.data.needs[0])

func toggle() -> void:
	if visible:
		close()
		return
	if not actions._free() or hud.daily.showtime.action or hud.metro.visible or hud.transport.visible:
		hud.say("请先下车、落地再整理背包")
		return
	if life.data.in_hand:
		tab=1
		selected=keys.find(life.data.in_hand)
		var before := 3
		for key in Tea.MENU:
			if key==life.data.in_hand: break
			if count(key)>0: before+=1
		page=floori(before/float(PAGE))
		refresh()
	show()
	hud.aim(true)
	_process(0)
	queue_redraw()

func close() -> void:
	if not visible: return
	hide()
	hud.aim(get_tree().paused or hud.phone.visible)

func _process(_dt: float) -> void:
	if not visible: return
	if get_tree().paused or hud.player.locked or hud.player.flying or hud.player.riding or hud.phone.visible or hud.transport.visible or hud.daily.showtime.action or hud.dream.state != Dream.AWAKE:
		close()
		return
	var view := get_viewport_rect().size
	position = ((view-SIZE)*.5).round()
	var d := life.data
	var next := [d.food,d.water,d.medicine,int(d.needs[1]),int(d.needs[2]),int(d.needs[0]),
		hash(d.pantry),hud.day_night.quarter(),actions.home_daily.basket_target(),d.city.get("kite",""),hash(d.treats),d.in_hand]
	if snapshot != next:
		snapshot = next
		refresh()

func refresh() -> void:
	rows.clear()
	for i in keys.size():
		if tab and groups[i] != tab: continue
		if i < 3 or count(keys[i]) > 0: rows.append(i)
	page = clampi(page,0,pages()-1)
	if not rows.is_empty() and selected not in rows.slice(page*PAGE,(page+1)*PAGE):
		selected = rows[page*PAGE]
	queue_redraw()

func pages() -> int:
	return maxi(1,ceili(rows.size()/float(PAGE)))

func cell(i: int) -> Rect2:
	return Rect2(38+(i%3)*160,122+floori(i/3.0)*116,150,104)

func category(i: int) -> Rect2:
	return Rect2(38+i*116,45,108,55)

func tap(point: Vector2) -> bool:
	if not visible: return false
	var local := point-position
	if not Rect2(Vector2.ZERO,SIZE).has_point(local): return false
	if Rect2(756,36,60,65).has_point(local):
		close()
		return true
	for i in TABS.size():
		if category(i).has_point(local):
			tab = i
			page = 0
			selected = 0
			refresh()
			return true
	if PREV.has_point(local) or NEXT.has_point(local):
		page += -1 if PREV.has_point(local) else 1
		refresh()
		return true
	if rows.is_empty(): return true
	for i in mini(PAGE,rows.size()-page*PAGE):
		if cell(i).has_point(local):
			selected = rows[page*PAGE+i]
			queue_redraw()
			return true
	if count(keys[selected]) > 0:
		if USE.has_point(local): consume()
		elif keys[selected] in Tea.MENU:
			if HAND.has_point(local):
				life.data.in_hand="" if life.data.in_hand==keys[selected] else keys[selected]
				close()
			elif PLACE.has_point(local): hud.say(put_down())
		elif DROP.has_point(local): hud.say(put_down())
	return true

func words(x: float,y: float,value: String,fs := 20,tint := INK,heavy := false) -> void:
	draw_string(bold if heavy else FONT,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,tint)

func center(rect: Rect2,value: String,fs := 20,tint := INK,heavy := false) -> void:
	var font: Font = bold if heavy else FONT
	var baseline := rect.get_center().y+(font.get_ascent(fs)-font.get_descent(fs))*.5
	draw_string(font,Vector2(rect.position.x,baseline),value,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,fs,tint)

func plate(rect: Rect2,value: String,active := true) -> void:
	if active: draw_style_box(enamel,rect)
	else:
		draw_rect(rect,SLIP)
		draw_rect(rect,WORN,false,1.5)
	center(rect,value,21,BLUE if active else WORN,true)

func _draw() -> void:
	if snapshot.is_empty(): return
	frame.season(hud.day_night.quarter())
	draw_rect(Rect2(Vector2(5,7),SIZE),Color(INK,.28))
	draw_style_box(frame,Rect2(Vector2.ZERO,SIZE))
	var tag := PackedVector2Array([Vector2(322,-23),Vector2(516,-23),Vector2(528,0),Vector2(528,23),Vector2(334,23),Vector2(322,0)])
	draw_colored_polygon(tag,PAPER)
	tag.append(tag[0])
	draw_polyline(tag,INK,2,true)
	var heading: String = {"bag":"背包 · 纸鸢随身","truck":"背包 · 纸鸢在皮卡"}.get(snapshot[9],"随 身 背 包")
	center(Rect2(322,-23,206,46),heading,25 if snapshot[9]=="" else 20,INK,true)
	for i in TABS.size():
		var r := category(i)
		draw_rect(r,BLUE if tab==i else SLIP)
		draw_rect(r,INK,false,1.5)
		center(r,TABS[i],21,PAPER if tab==i else INK,tab==i)
	center(Rect2(756,36,60,65),"×",35,BLUE)
	draw_line(Vector2(535,122),Vector2(535,532),INK,1.5)
	for i in PAGE:
		var r := cell(i)
		if i+page*PAGE >= rows.size():
			for a in 4:
				var corners := [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]
				draw_dashed_line(corners[a],corners[(a+1)%4],WORN,1,5)
			center(r,"空",18,WORN)
			continue
		var idx: int = rows[i+page*PAGE]
		var key: String = keys[idx]
		var chosen := idx == selected
		draw_rect(Rect2(r.position+Vector2(2,3),r.size),Color(INK,.2))
		draw_rect(r,SLIP)
		draw_rect(r,BLUE if chosen else INK,false,3 if chosen else 1.5)
		if chosen: draw_rect(r.grow(-5),BLUE,false,1)
		icon(key,r.position+Vector2(34,36))
		center(Rect2(r.position+Vector2(57,13),Vector2(84,44)),title_of(key),21,INK,true)
		var qty := "%d %s" % [count(key),UNITS[idx] if idx<3 else ("杯" if Tea.drink(key) else "份") if key in Tea.MENU else "两"]
		words(r.position.x+19,r.position.y+84,qty,18,BLUE if count(key)>0 else WORN)
		if key in Tea.MENU:
			if key==life.data.in_hand: words(r.position.x+82,r.position.y+84,"手持",17,RED)
		elif idx>=3:
			words(r.position.x+86,r.position.y+84,"%d%%" % roundi(life.data.pantry[key].fresh*100),16,MUTED)
		else:
			for j in 9:
				var mark := Rect2(r.position+Vector2(77+(j%3)*17,65+floori(j/3.0)*8),Vector2(13,6))
				draw_rect(mark,[OCHRE,BLUE,RED][idx] if j<count(key) else PAPER)
				draw_rect(mark,INK,false,1)
	plate(PREV,"上页",page>0)
	plate(NEXT,"下页",page+1<pages())
	center(Rect2(138,476,270,52),"第 %d / %d 页" % [page+1,pages()],19,MUTED)
	if rows.is_empty():
		center(Rect2(550,180,270,60),"这栏还没有食材",21,INK,true)
		center(Rect2(550,238,270,50),"去菜市场挑选、称重、付款",18,MUTED)
		return
	detail(keys[selected])

func detail(key: String) -> void:
	var amount := count(key)
	var portion := mini(amount,Life.PORTION)
	var action: String
	var hint: String
	var effect: String
	icon(key,Vector2(605,164),1.65)
	words(657,173,title_of(key),29,INK,true)
	draw_line(Vector2(565,210),Vector2(810,210),WORN,1.5)
	if key in Tea.MENU:
		var holding: bool = life.data.in_hand==key
		words(565,244,"随身 %d / 9 %s" % [amount,"杯" if Tea.drink(key) else "份"],21,INK,true)
		words(565,284,Tea.effect(key),17,BLUE)
		plate(USE,"喝一杯" if Tea.drink(key) else "吃一份")
		plate(HAND,"收进包" if holding else "拿在手上")
		plate(PLACE,"放下")
		center(Rect2(545,468,285,33),"对准桌面或地面再放下",17,MUTED)
		center(Rect2(545,503,285,32),"手持计入随身数量" if holding else "放下后可以重新拾取",17,BLUE)
		return
	if selected<3:
		words(565,244,"随身 %d / 9 %s" % [amount,UNITS[selected]],21,INK,true)
		effect = "%s   ·   当前 %d" % [EFFECTS[selected],snapshot[3+selected]]
		action = ["吃便当","喝水","服药"][selected]
		hint = "在补给点或商店购买" if selected<2 else "可在药房购买常用药"
	else:
		var fresh := roundi(life.data.pantry[key].fresh*100)
		words(565,244,"%d 两   ·   新鲜度 %d%%" % [amount,fresh],20,INK,true)
		if key in Life.FRUIT:
			effect = "饱腹 +%d    水分 +%d" % [portion*3,portion*2]
			action = "吃 %d 两" % portion
			hint = "越新鲜，吃后心情越好"
		else:
			var dish := life.dish(key)
			effect = "可做  " + dish[0]
			action = "取菜篮"
			hint = "取出后到菜板上备菜" if snapshot[8] else "对准厨房菜篮后取菜"
	words(565,284,effect,19,BLUE)
	plate(USE,action,amount>0)
	plate(DROP,"放下一件" if selected<3 else "放下 %d 两" % portion,amount>0)
	center(Rect2(545,468,285,33),hint,17,MUTED)
	center(Rect2(545,503,285,32),"对准物品点拾取" if hud.settings.mobile() else "E 拾取    ·    F2 收起",17,BLUE)

# 格子和右侧详情共用同一套小图，轮廓用墨线，内填炕围画的矿物色。
func oval(x: float,y: float,w: float,h: float,tint: Color,turn := 0.0) -> void:
	var points := PackedVector2Array()
	for i in 28:
		var a := i*TAU/28
		points.append(Vector2(x,y)+Vector2(w*cos(a),h*sin(a)).rotated(turn))
	draw_colored_polygon(points,tint)
	points.append(points[0])
	draw_polyline(points,INK,1.4,true)

func box(x: float,y: float,w: float,h: float,tint: Color) -> void:
	var r := Rect2(x,y,w,h)
	draw_rect(r,tint)
	draw_rect(r,INK,false,1.5)

func icon(key: String,at: Vector2,factor := 1.0) -> void:
	draw_set_transform(at,0,Vector2.ONE*factor)
	var gold := Color("e0a43a")
	var violet := Color("705080")
	if key in Tea.MENU:
		var tint := Color(Tea.MENU[key][4])
		if Tea.drink(key):
			box(2,-23,4,13,INK)
			box(-12,-12,24,31,tint)
			box(-15,-15,30,5,SLIP)
			box(-12,-4,24,10,PAPER)
			for i in 3: oval(-7+7*i,13,2.6,2.6,INK)
		else:
			box(-17,-7,34,23,tint)
			box(-17,2,34,6,SLIP)
			oval(0,-7,17,6,SLIP)
			oval(0,-15,6,6,RED)
		draw_set_transform(Vector2.ZERO)
		return
	match key:
		"food":
			box(-18,-6,36,20,OCHRE)
			box(-20,-12,40,8,RED)
			box(-5,-12,10,26,gold)
		"water","蜂蜜":
			var w := 10 if key=="water" else 15
			box(-w,-14,w*2,32,Color("79aacf") if key=="water" else gold)
			box(-w,-5,w*2,13,SLIP)
			box(-w+2,-20,w*2-4,6,BLUE if key=="water" else RED)
			oval(0,1,3,4,BLUE if key=="water" else gold)
		"medicine":
			box(-18,-14,36,28,SLIP)
			draw_rect(Rect2(-3,-10,6,20),RED)
			draw_rect(Rect2(-10,-3,20,6),RED)
		"苹果","番茄","橙子":
			oval(0,3,17,14 if key=="番茄" else 17,gold if key=="橙子" else RED)
			draw_line(Vector2(0,-10),Vector2(-3,-22),INK,2)
			oval(6,-16,9,4,GREEN,-.45)
			oval(-7,-3,2,4,SLIP,.55)
		"葡萄","红枣":
			for p in [Vector2(0,13),Vector2(-6,4),Vector2(6,4),Vector2(-11,-6),Vector2(0,-6),Vector2(11,-6)]:
				oval(p.x,p.y,6,7,violet if key=="葡萄" else RED)
			oval(4,-16,9,4,GREEN,-.4)
		"香蕉":
			for j in 3:
				var origin := Vector2(-8+j*5,-8-j*3)
				draw_arc(origin,22,.05,1.8,20,INK,9,true)
				draw_arc(origin,22,.05,1.8,20,gold,6,true)
		"黄瓜","茄子","大葱":
			oval(0,1,10 if key=="茄子" else 6,22,violet if key=="茄子" else GREEN,.7)
			oval(11,-13,5,7,GREEN if key!="大葱" else SLIP,.7)
		"土豆","鸡蛋","香菇","花甲":
			for j in 2:
				oval(-8+j*15,-3+j*8,10,13,Color("c99756") if key=="土豆" else SLIP,.4-j*.8)
				if key=="香菇": oval(-8+j*15,-11+j*8,13,8,OCHRE)
				if key=="花甲": draw_arc(Vector2(-8+j*15,-3+j*8),7,0,PI,10,OCHRE,2,true)
		"大白菜","菠菜","豆芽":
			for j in [-1,1,0]:
				oval(j*9,-3,9,16,GREEN if key!="豆芽" else gold,j*.48)
				draw_line(Vector2(0,18),Vector2(j*10,-5),SLIP,4,true)
		"鲤鱼","鲫鱼","带鱼","大虾":
			oval(15,0,6,11,BLUE if key!="大虾" else RED)
			oval(-4,0,17,6 if key=="带鱼" else 11,Color("9ab7b8") if key!="大虾" else Color("dc7549"))
			draw_circle(Vector2(-13,-2),2,INK)
			draw_arc(Vector2(-10,0),7,-1.2,1.2,12,INK,1.5,true)
		"五花肉","牛腱子","羊腿肉","排骨":
			oval(9,-8,6,14,SLIP,.8)
			oval(-4,4,17,12,RED,-.6)
			oval(-5,3,10,6,Color("eba68c"),-.6)
		"豆腐","豆腐干":
			for j in 3: box(-16+j,6-9*j,31,10,SLIP if key=="豆腐" else OCHRE)
		_:
			box(-14,-16,28,34,SLIP)
			box(-16,-19,32,6,OCHRE)
			center(Rect2(-14,-13,28,30),key.left(1),18,RED,true)
	draw_set_transform(Vector2.ZERO)
