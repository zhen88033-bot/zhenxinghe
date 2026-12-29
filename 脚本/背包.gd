extends Control
## 物资仍由生存档案持有。落地后只记录所在区域的局部坐标，随远行一起移动。
const Life := preload("res://脚本/生存.gd")
const FONT := preload("res://资源/字体.tres")
const TITLES := ["便当","饮用水","常用药"]
const UNITS := ["份","瓶","盒"]
const EFFECTS := ["饱腹 +45","水分 +50","健康 +30"]
const COLORS := [Color("c36a34"),Color("347fa5"),Color("47856b")]
const INK := Color("203d43")
const PAPER := Color("fff8e7")
const WIDTH := 432
const HEIGHT := 486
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
		return "拾取" + TITLES[Life.SUPPLIES.find(item.key)] + " · 放入背包"
	func use() -> void:
		bag.pick(self)

func setup(ui) -> void:
	hud = ui
	life = ui.player.life
	actions = ui.daily.actions
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	life.restored.connect(rebuild)
	rebuild()

func rebuild() -> void:
	close()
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

func pick(body: Supply) -> void:
	var p: Player = hud.player
	if not ground.has(body) or not actions._free() or hud.daily.showtime.action: return
	if p.global_position.distance_to(body.global_position) > 3.0: return
	var d := life.data
	var key: String = body.item.key
	if d[key] >= 9:
		hud.say("这一格已满，物品留在原处")
		return
	d[key] += 1
	d.drops.erase(body.item)
	ground.erase(body)
	body.collision_layer = 0
	body.queue_free()
	hud.say("已收好" + TITLES[Life.SUPPLIES.find(key)])

func put_down() -> String:
	var p: Player = hud.player
	var d := life.data
	var key: String = Life.SUPPLIES[selected]
	if not actions._free() or hud.daily.showtime.action: return "请先停在地面上"
	if d[key] <= 0: return "这格已经空了"
	if ground.size() >= Life.DROP_LIMIT: return "地上的物品太多，请先收回一些"
	var forward := -p.cam.global_basis.z
	forward.y = 0
	var start := p.global_position + Vector3.UP * .55
	var end := start + forward.normalized() * 1.18
	var space := p.get_world_3d().direct_space_state
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,3)): return "前面有遮挡"
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(end,end-Vector3.UP*1.1,3))
	if hit.is_empty() or hit.normal.y < .94 or not hit.collider is StaticBody3D: return "请找一块平地"
	for body in ground:
		if body.global_position.distance_to(hit.position) < .36: return "这里已有物品，换个位置吧"
	var host: Node3D = hud.travel.city if hud.travel.in_city else hud.travel.wild
	var item := {"key":key,"at":host.to_local(hit.position),"city":hud.travel.in_city}
	d[key] -= 1
	d.drops.append(item)
	spawn(item)
	close()
	return "已放下%s，低头对准它即可拾取" % TITLES[selected]

func consume() -> void:
	if not actions._free() or hud.daily.showtime.action: return
	close()
	if selected < 2:
		actions.quick(selected+1)
		return
	if not life.data.enabled:
		hud.say("请先在生活面板开启生存玩法")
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
	position = (view-Vector2(WIDTH,HEIGHT))*.5 + Vector2(190,0)
	var d := life.data
	var next := [d.food,d.water,d.medicine,int(d.needs[1]),int(d.needs[2]),int(d.needs[0]),d.city.get("kite","")]
	if snapshot != next:
		snapshot = next
		queue_redraw()

func tap(point: Vector2) -> bool:
	if not visible: return false
	var local := point-position
	if not Rect2(0,0,WIDTH,HEIGHT).has_point(local): return false
	if local.y < 72 and local.x > 354: close()
	for i in 3:
		if Rect2(20,88+i*86,392,78).has_point(local):
			selected = i
			queue_redraw()
	if Rect2(20,365,190,66).has_point(local): consume()
	elif Rect2(222,365,190,66).has_point(local): hud.say(put_down())
	return true

func panel(x: float,y: float,w: float,h: float,color: Color,r := 10) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(r)
	draw_style_box(style,Rect2(x,y,w,h))

func words(x: float,y: float,value: String,fs := 20,tint := INK) -> void:
	draw_string(FONT,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,tint)

func icon(i: int,y: int) -> void:
	var c: Color = COLORS[i]
	draw_circle(Vector2(66,y),29,Color(c,.14))
	match i:
		0:
			panel(47,y-7,38,22,c,5)
			panel(45,y-12,42,8,Color("944529"),3)
			panel(61,y-12,10,27,Color("f3bc63"),2)
		1:
			panel(59,y-21,14,6,INK,2)
			panel(55,y-14,22,34,c,7)
			panel(55,y-4,22,12,PAPER,1)
			draw_circle(Vector2(66,y+2),4,c)
		2:
			panel(47,y-14,38,30,c,4)
			draw_rect(Rect2(63,y-9,6,20),PAPER)
			draw_rect(Rect2(56,y-2,20,6),PAPER)

func _draw() -> void:
	panel(4,7,WIDTH,HEIGHT,Color("00000042"))
	panel(0,0,WIDTH,HEIGHT,INK,16)
	panel(2,68,WIDTH-4,HEIGHT-70,PAPER,14)
	words(24,46,"随身背包",28,PAPER)
	var extra: String = {"bag":"纸鸢 · 随身携带","truck":"纸鸢 · 广场皮卡"}.get(snapshot[6],"每格限带 9 件")
	words(172,45,extra,18,Color("b4d6ca"))
	words(378,48,"×",34,PAPER)
	for i in 3:
		var y := 88+i*86
		var c: Color = COLORS[i]
		if i == selected: panel(20,y,392,78,c)
		panel(22,y+2,388,74,PAPER.lerp(c,.12 if i==selected else .045))
		icon(i,y+39)
		words(108,y+34,TITLES[i],23)
		words(108,y+61,"%s   ·   当前 %d" % [EFFECTS[i],snapshot[3+i]],17,Color("4c605f"))
		words(326,y+36,"%d %s" % [snapshot[i],UNITS[i]],21)
		for n in 9: panel(305+n*10,y+50,7,7,c if n < snapshot[i] else Color("dad7c9"),2)
	panel(20,365,190,66,INK)
	panel(222,365,190,66,Color("ece2ce"))
	words(89,407,["吃饭","喝水","服药"][selected],23,PAPER)
	words(270,407,"放下一件",23)
	words(26,464,"点选物品，放下后对准拾取" if hud.settings.mobile() else "点击选择   ·   对准物品按 E 拾取   ·   F2 收起",17)
