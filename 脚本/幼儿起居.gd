extends "res://脚本/幼儿道具.gd"

var bag: MeshInstance3D
var train := Node3D.new()
var bunny := Node3D.new()
var dinner := Node3D.new()
var screen
var plate
var packed := 0
var page := 0
var day := -1
var watched := false
var ate := false
var clock := 0.0
var covers := []
var books := []
var stars := []
var dreaming := false
var companion
var stride := 0.0
var trail: Array[Vector3] = []
var destination := ""
var chat := 0
var talk_spot
var ride_spot
var wake_items := []
var clothes := []

func setup(g) -> void:
	kg = g
	life = g.life
	var house = get_parent()
	var bed: Vector3 = house.bed.position
	# 两件外套沿床边一前一后平放在被子上，床尾那半截点了是钻被窝
	item(self,bed+Vector3(0,.1,1.7),Vector3(house.bed_half*2-.12,.22,.76),"钻进被窝 · 赖床或睡觉",sleep)
	var p := bed+Vector3(house.bed_half-.3,.145,.67)
	for i in 2:
		var at := p+Vector3(0,0,.42*i)
		covers.append(box(self,at,Vector3(.45,.09,.34),PALETTE[i+2]))
		clothes.append(item(self,at,Vector3(.48,.2,.4),"穿上"+["绿色","蓝色"][i]+"外套",dress.bind(i)))
	var door: Vector3 = house.entry.position
	var sink := door+Vector3(-.8,.45,.2)
	box(self,sink-Vector3.UP*.22,Vector3(.45,.44,.46),"cf9757")
	box(self,sink,Vector3(.52,.2,.52),"ffffff",true)
	box(self,sink+Vector3.UP*.06,Vector3(.46,.12,.46),"77cfde",true)
	item(self,sink,Vector3(.55,.35,.55),"洗脸刷牙",wash)
	var at := door+Vector3(.77,.28,.24)
	bag = box(self,at,Vector3(.43,.53,.26),"ce553f")
	box(self,at-Vector3.BACK*.14,Vector3(.34,.22,.05),"f8bc58")
	item(self,at,Vector3(.46,.56,.33),"背上书包，和"+kg.carer()+"步行上学",go)
	var bag_label: String = spots.back().label
	spots.back().words = func() -> String: return life.keep.bag_words() if life.keep.bag_words() else bag_label
	for i in 2:
		var q := at+Vector3(0,-.23,-.43-i*.35)
		books.append(box(self,q,Vector3(.33,.09,.28),PALETTE[i+2]))
		wake_items.append(item(self,q,Vector3(.34,.18,.3),"装进书包 · "+["绘本","铅笔盒"][i],pack.bind(i)))
	add_child(train)
	train.position = Vector3(-.75,.12,2.95)
	for i in 3:
		box(train,Vector3(i*.26,0,0),Vector3(.23,.17,.18),PALETTE[i])
		for side in [-1,1]: box(train,Vector3(i*.26,-.06,.09*side),Vector3(.11,.11,.04),"364855",true)
	item(train,Vector3(.25,0,0),Vector3(.86,.28,.32),"推小火车",push)
	box(self,Vector3(0,.57,.77),Vector3(.48,.09,.29),"287691")
	item(self,Vector3(0,.57,.77),Vector3(.5,.18,.34),"和家人读绘本 · 翻页",storytime)
	var tv := Vector3(-house.block.h+.46,.76,2.1)
	screen = box(self,tv,Vector3(.02,.33,.52),"42749c")
	item(self,tv,Vector3(.14,.48,.62),"开关动画片",cartoon)
	add_child(bunny)
	bunny.position = tv+Vector3.RIGHT*.03
	box(bunny,Vector3.ZERO,Vector3(.03,.12,.12),"fff4db",true)
	for side in [-1,1]:
		box(bunny,Vector3(0,.07,.026*side),Vector3(.025,.09,.03),"fff4db",true)
		box(bunny,Vector3(.016,0,.023*side),Vector3.ONE*.015,"39393c",true)
	bunny.hide()
	add_child(dinner)
	dinner.position = Vector3(0,.45,2.38)
	box(dinner,Vector3(0,-.22,0),Vector3(.75,.42,.55),"a86840")
	for i in 3: box(dinner,Vector3((i-1)*.22,.05,0),Vector3(.2,.14,.2),"fff5cf",true)
	plate = item(dinner,Vector3.ZERO,Vector3(.82,.34,.58),"和家人吃晚饭",eat)
	for i in 3:
		var star := tag(self,Vector3((i-1)*.94,1.05,2.4+i*.64),"★",.36)
		star.modulate = Color("ffde69")
		stars.append([star,item(self,star.position,Vector3.ONE*.46,"拾起今天的梦",collect.bind(i))])
	starry(false)
	companion = kg.kin()
	companion.reparent(self,false)
	talk_spot = item(companion,Vector3(0,.96,0),Vector3(.53,1.78,.55),"和"+kg.carer()+"聊聊天",talk)
	box(companion,Vector3(.43,.76,-.16),Vector3(.34,.38,.22),"c44d3e")
	box(companion,Vector3(.43,.72,-.29),Vector3(.25,.19,.05),"ffcb65")
	ride_spot = item(companion,Vector3(.43,.76,-.16),Vector3(.41,.55,.36),"",ride)
	journey(kg.story().get("亲子同行",""))
	_process(0)

func dress(i: int) -> void:
	Foley.play(life.player, Foley.CLOTH)
	life.player.set_outerwear(true)
	life.player._avatar.wear_coat(Color(PALETTE[i+2]))
	clothes[i].collision_layer = 0
	clothes[1-i].collision_layer = 2
	covers[i].hide()
	covers[1-i].show()
	say("穿好了，去门边收拾书包吧。")

func wash() -> void:
	Foley.play(life.player, Foley.WATER)
	life.player.life.change(4,45)
	say("刷好牙，洗干净脸啦。")

func pack(i: int) -> void:
	packed |= 1<<i
	Foley.play(life.player, Foley.BAG)
	books[i].hide()
	wake_items[i].collision_layer = 0
	bag.scale.y = .57 if packed!=3 else .62
	say("书包收拾好啦！" if packed==3 else "还有一件，看看书包旁边。")

func go() -> void:
	if life.keep.into_bag(): return
	if not kg.Story.school_day(life.day.date) or life.day.hour>=11.5 or life.day.hour<5.5:
		say("现在不用去幼儿园。")
	elif kg.Story.sick(kg.story()): life.ask_leave()
	else: journey("星河幼儿园")

## 用住宅的局部坐标记录脚印，城市切换原点后仍能跟着孩子转弯、进楼。
func journey(to: String) -> void:
	destination = to
	kg.story()["亲子同行"] = to
	companion.visible = to!=""
	trail.clear()
	talk_spot.collision_layer = 2 if companion.visible else 0
	ride_spot.collision_layer = talk_spot.collision_layer
	life.household.set_escort(life.household.NAMES.find(kg.carer()) if companion.visible else -1)
	if to=="": return
	companion.global_position = life.player.global_position+life.player.cam.global_basis.x*.83
	if to=="出生的家" and is_instance_valid(kg.guardian): companion.global_position = kg.guardian.global_position
	var atlas = life.hud.atlas
	if atlas.places.has(to): atlas.navigate(atlas.places[to],to)
	ride_spot.label = "请"+kg.carer()+"带你快点到"+to
	say(kg.carer()+"：一起走吧。跟我说话，或者碰红书包直接到目的地。")

func ride() -> void:
	if life.player.locked or life.world._busy or destination=="": return
	var to := destination
	journey("")
	if to=="出生的家": life.go_home_with("牵着"+kg.carer()+"的手一起回家")
	else: life.go_school()

func talk() -> void:
	var lines := ["过马路要看红绿灯。","今天想和哪个小朋友一起玩？","放学我在园门口等你。"] if destination=="星河幼儿园" else ["今天学了什么新本领？","晚饭后给你讲小兔的故事，好吗？","积木车有几个轮子呀？"]
	say(kg.carer()+"："+lines[chat%lines.size()])
	chat += 1

func follow(dt: float) -> void:
	if destination=="出生的家" and life.at_home() or destination=="星河幼儿园" and kg.inside():
		var school := destination=="星河幼儿园"
		journey("")
		if school:
			kg.farewell(companion.global_position)
			kg.guide()
		return
	var at := to_local(life.player.global_position)
	if trail.is_empty() or trail.back().distance_to(at)>.32: trail.append(at)
	var a = companion
	var before: Vector3 = a.position
	if before.distance_to(at)>8:
		a.global_position = life.player.global_position+life.player.cam.global_basis.x*.75
		before = a.position
		trail.clear()
	else:
		var budget := clampf(before.distance_to(at)*2.4,1.6,5.5)*dt
		while budget>0 and (trail.size()>3 or (not trail.is_empty() and a.position.distance_to(at)>1.25)):
			var distance: float = a.position.distance_to(trail.front())
			a.position = a.position.move_toward(trail.front(),budget)
			budget -= distance
			if distance<.001 or budget>=0: trail.pop_front()
	var delta: Vector3 = a.position-before
	delta.y = 0
	var v := delta.length()/maxf(dt,.001)
	stride += delta.length()*4.6
	var d: Vector3 = delta if v>.08 else at-a.position
	var yaw: float = lerp_angle(a.rotation.y,atan2(-d.x,-d.z),1-exp(-12*dt))
	a.pose(yaw,0,stride,false,false,false,false,false,Vector3(0,0,-v))
	a.reach(1,Vector3(.42,.96,-.16))

func push() -> void:
	var t := create_tween()
	t.tween_property(train,"position:x",.45 if train.position.x<0 else -.75,.85)

func storytime() -> void:
	Foley.play(life.player, Foley.PAPER)
	say(kg.carer()+"："+["小兔在沙堆里捡到一颗星星。","它和朋友搭了一座高高的积木塔。","它们站在塔顶，把星星送回了天空。"][page])
	page = (page+1)%3

func cartoon() -> void:
	watched = not watched
	Foley.play(life.player, Foley.CLICK)
	bunny.visible = watched

func eat() -> void:
	if ate: return
	ate = true
	Foley.play(life.player, Foley.PLATE)
	life.player.life.change(1,55)
	life.player.life.change(2,55)
	say(kg.carer()+"：今天幼儿园有什么好玩的呀？")

func starry(on: bool) -> void:
	dreaming = on
	for row in stars:
		row[0].visible = on
		row[1].collision_layer = 2 if on else 0

func collect(i: int) -> void:
	stars[i][0].hide()
	stars[i][1].collision_layer = 0
	life.player.life.change(5,3)
	say(["梦里，沙堡变成了星星。","小兔正开着积木车。","朋友们在云上荡秋千。"][i])
	if stars.all(func(row): return not row[0].visible): dreaming = false

func sleep() -> void:
	var h: float = life.day.hour
	if h>=19 or h<5.5:
		life.hud.daily.sleeping = true
		life.day.advance_time(6.5-h+(24 if h>=19 else 0))
		life.hud.daily.sleeping = false
		starry(true)
		say("天亮了，去客厅捡回昨夜的梦吧。")
	else:
		life.day.advance_time(.17)
		life.player.life.change(3,6)
		say("再赖十分钟……")

func _process(dt: float) -> void:
	if not kg or not kg.enabled: return
	clock += dt
	if destination!="" and life.world.in_city and not life.player.locked: follow(dt)
	if not life.at_home(): return
	if day!=life.day.date:
		day = life.day.date
		packed = 0
		ate = false
		for b in books: b.show()
		for b in wake_items: b.collision_layer = 2
	dinner.visible = life.day.hour>=life.household.Plan.supper_at(kg.story(),day,kg.leave_day==day) and not ate
	plate.collision_layer = 2 if dinner.visible else 0
	if watched:
		bunny.position.z = 2.1+.18*sin(clock*2)
		bunny.position.y = .73+.08*absf(sin(clock*6))
	if dreaming:
		for row in stars: row[0].position.y = 1+.15*sin(clock*2+row[0].position.x)
