extends Control
const CityLife := preload("res://脚本/城市生活.gd")
const Profile := preload("res://脚本/市民档案.gd")
const FONT := preload("res://资源/字体.tres")
const THEME := preload("res://资源/界面主题.tres")
const PAPER := Color("efe6d2")
const INK := Color("23201c")
const MUTED := Color("5c5347")
const RED := Color("b8322a")
const BLUE := Color("1f3e7a")
const APPS := ["求职","出车","住房与车辆","装修","朋友","学业","休闲","过年","地图","钱包","网购","点外卖"]
const Parcels := preload("res://脚本/物流账.gd")
const LESSONS := ["地理课  ·  揽月河流经枕川","交通课  ·  星华广场是两条地铁线的换乘站","实践课  ·  公交到站要先停稳再开门"]
var city := CityLife.new()
var world: Travel
var hud: CanvasLayer
var page := ""
var note := ""
var buttons: Array[Button] = []
var origin := Vector2.ZERO
var actions := []
var info := ""
var person := 0
var selected := 0
var avatar: TextureRect
var seals := Control.new()  # 首页每个应用前面的一方印章，画在按钮上面
var bold := FontVariation.new()
var d: Dictionary:
	get: return world.player.life.data
var a: Dictionary:
	get: return d.city

func setup(map: Control) -> void:
	world = map.travel
	hud = get_parent()
	add_child(city)
	city.setup(map)
	hud.daily.actions.attach_city(city)
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = THEME
	bold.base_font = FONT
	bold.variation_embolden = 0.9
	for i in 15:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.add_theme_font_size_override("font_size",20)
		b.size = Vector2(305,64)
		if i in [11,12]: b.add_theme_color_override("font_color",RED)
		_indent(b,18)
		add_child(b)
		buttons.append(b)
		b.pressed.connect(press.bind(i))
	avatar = TextureRect.new()
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.size = Vector2(620,310)
	add_child(avatar)
	seals.mouse_filter = MOUSE_FILTER_IGNORE
	seals.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	seals.draw.connect(_seals)
	add_child(seals)
	resized.connect(layout)
	layout()

func layout() -> void:
	origin = (size-Vector2(690,756))*.5
	for i in buttons.size():
		var k := i if i<10 else i-3
		if i<10 or i>12:   # 首页十二个应用排六行，挤紧一点
			buttons[i].size.y = 62 if page=="" else 64
			buttons[i].position = origin+Vector2(32+(k%2)*321,(184 if page=="" else 192)+floori(k/2.0)*(68 if page=="" else 78))
		else:   # 底下一排：返回、紧急电话、收起
			buttons[i].size.x = 198
			buttons[i].position = origin+Vector2(32+[0,428,214][i-10],656)
	avatar.position = origin+Vector2(34,218)
	queue_redraw()

func open() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	page = "出车" if world.player.riding else ""
	note = ""
	show()
	refresh()

func close() -> void:
	hide()
	avatar.texture = null
	hud._pause(false)

## 搪瓷牌的左边距：首页给印章留位，其余页窄一些。暂时不能点的只褪色，不磕角。
var _styles := {}
func _indent(b: Button, left: int) -> void:
	if not _styles.has(left):
		var group := {}
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:
			var style: StyleBox = THEME.get_stylebox(state,"Button").duplicate()
			style.content_margin_left = left
			if state == "disabled": style.chipped = false
			group[state] = style
		_styles[left] = group
	for state in _styles[left]: b.add_theme_stylebox_override(state,_styles[left][state])

func line_at(x: float,y: float,words: String,fs := 19, color := INK, font: Font = FONT) -> void:
	draw_string(font,origin+Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,630,fs,color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(INK,0.55))
	# 黑色机身，里面一块麻纸屏。
	var body := StyleBoxFlat.new()
	body.set_corner_radius_all(46)
	body.bg_color = Color("1a1a1c")
	body.set_border_width_all(2)
	body.border_color = Color("3a3a3e")
	draw_style_box(body,Rect2(origin-Vector2(16,16),Vector2(722,788)))
	var screen := StyleBoxFlat.new()
	screen.set_corner_radius_all(32)
	screen.bg_color = PAPER
	draw_style_box(screen,Rect2(origin,Vector2(690,756)))
	line_at(34,46,"月城  ·  "+world.day_night.clock()+"  ·  生活第 %d 天" % (1+floori(a.hours/24)),17,MUTED)
	line_at(560,50,"¥ %d" % d.cash,26,INK,bold)
	draw_line(origin+Vector2(28,66),origin+Vector2(662,66),INK,1.5)
	line_at(32,108,page if page else "星河生活",32,INK,bold)
	var shown: PackedStringArray = (hud.touch.words(info) if hud.touch else info).split("\n")
	for i in shown.size(): line_at(34,142+i*29,shown[i],18)
	line_at(34,615,note if note else "点返回键收起手机" if hud.touch else "P  收起手机      ·      I  补给与外卖      ·      N  大地图",18,RED if note else MUTED)

func _seals() -> void:
	if page != "": return
	for i in APPS.size():
		var b := buttons[_slot(i)]
		if not b.visible: continue
		var box := Rect2(b.position+Vector2(14,(b.size.y-4-44)/2),Vector2(44,44))
		var fade := 1.0 if not b.disabled else 0.45
		var white := (i + floori(i / 2.0)) % 2 == 0  # 白文红底白字、朱文红框红字，棋盘式交错像一页印谱
		if white: seals.draw_rect(box,Color(RED,fade))
		else:
			seals.draw_rect(box,PAPER)
			seals.draw_rect(box.grow(-1.5),Color(RED,fade),false,3)
		var name: String = APPS[i].trim_prefix("点")
		for j in 2:
			seals.draw_string(bold,box.position+Vector2(0,20+j*19),name[j],HORIZONTAL_ALIGNMENT_CENTER,44,17,Color(PAPER if white else RED,fade))

## 第几个应用、第几行用哪个按钮：10 到 12 是底下那排
static func _slot(i: int) -> int: return i if i<10 else i+3

func add(label: String, code: String, ok := true) -> void:
	var b := buttons[_slot(actions.size())]
	b.text = label
	b.visible = true
	b.disabled = not ok
	actions.append(code)

func nav(title: String) -> void:
	add("导航  ·  "+title,"去"+title)

func refresh() -> void:
	actions.clear()
	for b in buttons: b.hide()
	avatar.visible = page == "相册"
	var foot := world.player.riding == null
	var housed := city.housed()
	var indoors := world.in_city and world.house.at_home(world.player.global_position)
	match page:
		"":
			info = "枕川   ·   在「%s」里回家、上学" % ("人生" if hud.life_story.active() else "更多") if hud.touch else "枕川   ·   G 往返星兜沟    /    J 回家    /    U 上学"
			if a.guest >= 0: info += "\n与%s相约在%s" % [CityLife.PEOPLE[a.guest],a.date]
			elif a.route: info += "\n%s出车中    下一站  %s" % [a.route,target()]
			else: info += "\n从广场店员开始，或到星华广场认识小满。"
			for app in APPS: add(app,"页"+app,(foot or app in ["出车","地图","钱包"]) and hud.life_story.allows(app))
		"求职":
			info = "当前  ·  %s      完成 %d 班      待领 ¥%d\n每班 3 小时，毕业后每班多领 ¥60。到岗前记得补给。" % [a.work if a.work else "待业",a.shifts,a.wages]
			for job in Profile.JOBS:
				add("应聘"+job+"  ¥"+str(pay(job)),"聘"+job,a.work != job)
				nav(Profile.JOBS[job])
			if a.work:
				add("到岗  ·  "+Profile.JOBS[a.work],"上班",city.near(Profile.JOBS[a.work]))
			add("领取工资","工资",a.wages>0)
			nav("枕川物流园")
			info += "  物流园能分拣、开车送货，当场结钱。"
			add("送外卖  ·  导航去"+(d.job if d.job else "最近的外卖柜"),"外卖")
		"出车":
			info = "车队停在星华广场，靠近按 E 上车，停稳后按 Y 打开手机办理上下客。\n出租  广场 → 望山路     公交  医院 → 广场 → 万民会堂"
			if a.route:
				info = "%s  ·  第 %d 站     %s    /    已完成 %d 趟\n请驾驶指定车辆，在站点 65 米内停稳。" % [a.route,a.stage+1,target(),a.fares]
				nav(a.route)
				nav(target())
				add("停靠  ·  "+target(),"停靠",world.player.riding == city.cars[a.route] and city.near(target(),65))
				add("取消本趟","取消")
			else:
				for kind in Profile.RIDES:
					add(kind+"出车  +¥"+str(fare(kind)),"接"+kind,d.job=="")
					nav(kind)
				if d.job: info = "送完或放弃手里的外卖后可出车。"
		"住房与车辆":
			info = "城市的家  ·  13 层    /    "+("已购" if a.owned else "剩余 %.1f 小时"%a.lease if housed else "借住中")
			info += "\n签约后可装修、直达家门。租期结束家具自动寄存。"
			add("续租 72 小时  ¥90" if housed else "租房 72 小时  ¥90","租",not a.owned)
			add("买下公寓  ¥1800","买",not a.owned)
			add("私家跑车  ¥680","车",not a.car)
			if a.car: nav("私家车")
			nav("城市的家")
			add("直达 13 层","回家",housed)
			add("布置房间","页装修",housed)
		"装修":
			info = "在 13 层室内购买，家具摆在脚下。走到新位置可移动选中家具。"
			if not housed or not indoors:
				add("前往住房与车辆","页住房与车辆")
			else:
				for thing in Profile.GOODS: add(thing+"  ¥"+str(Profile.GOODS[thing]),"购"+thing,a.items.size()<40)
				if a.items:
					selected = clampi(selected,0,a.items.size()-1)
					info += "\n已选 %d / %d   %s   ·   %s" % [selected+1,a.items.size(),a.items[selected][0],["赤陶","青绿","麦黄","雾蓝"][a.items[selected][3]]]
					add("选下一件","下件")
					add("移到脚下","移")
					add("转 90°","转")
					add("换色","色")
					add("回售  ·  半价","卖")
		"朋友":
			info = "到附近打招呼，加好友后可发消息。好感 3 可约饭，5 可出游。"
			for i in 3:
				add("%s    ·    %s" % [CityLife.PEOPLE[i],"好感 "+str(a.contacts[i]) if a.contacts[i] else "认识一下"],"友"+str(i),a.contacts[i]>0 or city.near(CityLife.MEET[i]))
				nav(CityLife.MEET[i])
			if a.guest>=0:
				info += "\n"+CityLife.PEOPLE[a.guest]+" 等你去"+a.date
				nav(a.date)
				add("一起吃饭  ¥28" if a.date=="望山路" else "一起郊游","赴约",city.near(a.date))
				add("取消邀约","爽约")
		"聊天":
			info = CityLife.PEOPLE[person]+"     好感 %d\n"%a.contacts[person]+a.chat[person]
			add("最近在忙什么？","聊近况")
			add("周末去哪儿？","聊周末")
			add("约饭  ·  望山路","约望山路",a.contacts[person]>=3 and a.guest<0)
			add("出游  ·  河畔营地","约河畔营地",a.contacts[person]>=5 and a.guest<0)
			add("查看约定","页朋友")
		"学业":
			info = "星河大学南校区   /   城市研修班      到北门附近办理入学与上课。"
			nav("星河大学北门")
			var school := city.near("星河大学北门",85)
			if a.course<0: add("报名入学","入学",school)
			elif a.exam==2: info += "\n已毕业  ·  城市研修证书    工资每班 +¥60"
			elif a.course<3:
				info += "\n已修 %d / 3     每节课 1 小时"%a.course
				add("上课  ·  "+LESSONS[a.course].split("  ")[0],"上课",school)
			elif a.exam==0:
				info += "\n期末考试  ·  哪一站能换乘地铁 1、2 号线？"
				for ans in ["望山路","星华广场","万民会堂"]: add(ans,"考"+ans,school)
			else: add("领取毕业证","毕业",school)
		"休闲":
			city.update_market()
			info = "河畔营地的钓位按 E 抛竿，鱼漂下沉再按 E 提竿。\n望山路夜市 18:00 至次日 04:00，对准摊位吃烤串、卖鱼。  鱼篓  %d 尾"%a.fish
			nav("河畔营地")
			nav("望山路")
			add("露营休息 4 小时","营",city.near("河畔营地"))
			add("收帐篷","收",a.camp and city.near("河畔营地"))
		"网购":
			var book := Parcels.of(d)
			info = "随下一趟货车从物流园送到枕星驿站，凭取件码自己去架上拿。"
			var codes: String = hud.freight.codes()
			var road: int = book.parcels.filter(func(q): return q.state=="路上").size()
			info += "\n"+("取件码  "+codes if codes else "没有待取的快递")+("      路上 %d 件"%road if road else "")
			for item in Parcels.GOODS: add("%s  ¥%d"%[item,Parcels.GOODS[item][0]],"订"+item,world.in_city and book.parcels.size()<Parcels.MOST)
			nav("枕星驿站")
			nav("枕川物流园")
		"点外卖":
			info = "骑手从店里骑过来，停在路边走到你跟前，对准他按 E 接过来。配送费 ¥%d。"%Parcels.FEE
			if hud.freight.meal: info += "\n%s  ·  骑手%s"%[hud.freight.meal.title,"已经到了" if hud.freight.meal.stage!="路上" else "离你 %d 米"%hud.freight.scooter.left()]
			for food in Parcels.MEALS: add("%s  ¥%d"%[food,Parcels.MEALS[food][2]+Parcels.FEE],"点"+food,world.in_city and foot and hud.freight.meal.is_empty())
		"过年":
			info = "每 7 个生活日可过一次年。城里备年货，回星兜沟东院吃团圆饭。\n"+["准备年货","年货已备，东院挂起了红灯笼","新年快乐！下个周期再聚。"][a.festival]
			add("置办年货  ¥50","年货",world.in_city and a.festival!=1 and a.year!=floori(a.hours/168))
			add("回星兜沟","返乡",world.in_city and a.festival==1)
			nav("东院大门")
			add("吃年夜饭  ·  拜年","拜年",not world.in_city and a.festival==1 and city.near("东院大门",24))
		"地图":
			info = "常用目的地    /    拍照保存在本机游戏数据目录"
			for dest in ["星华广场","望山路","星河大学北门","河畔营地","城市的家","东院大门"]: nav(dest)
			add("拍照","拍")
			add("查看最近一张","相册",FileAccess.file_exists("user://最近.jpg"))
		"紧急电话":
			info = "出了急事打这里，接通以后照实回答，按数字键。\n撞车、车坏在路上、红绿灯坏了打 122。没有急事别乱打。"
			for q in [["110","报警"],["119","火警"],["120","急救"],["122","交通事故"]]: add("%s  ·  %s"%q,"拨"+q[0])
		"相册": info = "最近一次拍摄"
		"钱包":
			info = "手机支付  ·  最近五笔手机交易"
			for row in a.ledger: add(row,"",false)
			add("扫码买便当  ¥12","便当",d.food<9 and world.player.riding==null)
			add("扫码买水  ¥3","水",d.water<9 and world.player.riding==null)
	buttons[10].show()
	buttons[10].text = "返回首页" if page else "拍照"
	buttons[11].show()
	buttons[11].text = "收起手机"
	buttons[12].visible = page != "紧急电话"
	buttons[12].text = "紧急电话"
	var home := page == ""
	layout()
	for i in range(15):
		if i in [10,11,12]: continue
		buttons[i].alignment = HORIZONTAL_ALIGNMENT_LEFT if home else HORIZONTAL_ALIGNMENT_CENTER
		_indent(buttons[i],74 if home else 18)
	queue_redraw()
	seals.queue_redraw()

func pay(job: String) -> int:
	return (135 if job=="广场店员" else 165)+(60 if a.exam==2 else 0)

func fare(kind: String) -> int:
	return 115 if kind=="出租" else 230

func target() -> String:
	return Profile.RIDES[a.route][a.stage]

func money(amount: int, what: String) -> bool:
	if amount+d.cash<0:
		note = "余额不足，还差 ¥%d"%(-amount-d.cash)
		return false
	d.cash += amount
	note = what+"    "+("+" if amount>0 else "-")+"¥"+str(absi(amount))
	a.ledger.push_front(note)
	if a.ledger.size()>5: a.ledger.pop_back()
	return true

func route(title: String) -> void:
	close()
	city.atlas.update_map(1,true)
	city.atlas.navigate(city.point(title),title)

func press(i: int) -> void:
	if not visible or buttons[i].disabled or not buttons[i].visible: return
	note = ""
	if i==11:
		close()
		return
	if i==10:
		if page:
			page = ""
			refresh()
		else: photo()
		return
	if i==12:
		page = "紧急电话"
		refresh()
		return
	var code: String = actions[i if i<10 else i-3]
	if code.begins_with("页"): page = code.substr(1)
	elif code.begins_with("去"):
		route(code.substr(1))
		return
	else: execute(code)
	if visible: refresh()

func execute(code: String) -> void:
	var value := code.substr(1)
	var life := world.player.life
	var hours := 0.0
	match code.left(1):
		"拨":
			close()
			hud.emergency.talk.dial(value)
		"聘":
			a.work = value
			note = "已录用，到"+Profile.JOBS[value]+"打卡上班"
		"接":
			a.route = value
			a.stage = 0
			route(target() if world.player.riding == city.cars[value] else value)
		"订": note = hud.freight.buy(value)
		"点": note = hud.freight.order(value)
		"购":
			if money(-Profile.GOODS[value],value):
				a.items.append([value,floor_point(),0,0])
				selected = a.items.size()-1
				city.sync()
		"友":
			person = int(value)
			if not a.contacts[person]:
				a.contacts[person] = 1
				a.chat[person] = "你好呀，常联系！"
			page = "聊天"
		"聊":
			a.contacts[person] = mini(100,a.contacts[person]+1)
			a.chat[person] = (["刚下班，想去望山路吃烧麦。","在图书馆复习，考完就放假啦。","在河边看人钓鱼，水面都晒金了。"] if value=="近况" else ["去夜市吧，我知道一家烤串摊。","想去营地拍一组日落。","去揽月河吧，记得带帐篷。"])[person]
			hours = .15
		"约":
			a.guest = person
			a.date = value
			page = "朋友"
			city.sync()
		"考":
			a.exam = int(value=="星华广场")
			note = "考试通过！可以办理毕业。" if a.exam else "未通过，复习交通课后再试。"
			hours = .5
		_:
			match code:
				"上班":
					if not life.can_run() or d.needs[3]<20: note = "请先吃饭、喝水或休息"
					else:
						a.shifts += 1
						a.wages += pay(a.work)
						hours = 3
						note = "下班了，记得领取工资。"
				"工资":
					money(a.wages,"工资到账")
					a.wages = 0
				"外卖":
					close()
					hud.daily._locate()
					hud.daily._route(d.job if d.job else hud.daily.nearest,d.job != "")
				"停靠":
					a.stage += 1
					if a.stage == Profile.RIDES[a.route].size():
						money(fare(a.route),a.route+"车费")
						a.fares += 1
						end_trip()
					else:
						city.sync()
						route(target())
				"取消": end_trip()
				"租":
					if money(-90,"租金"): a.lease += 72.0
					city.sync()
				"买":
					if money(-1800,"买房"):
						a.owned = true
						a.lease = 0.0
						city.sync()
				"车":
					if money(-680,"私家车"):
						a.car = true
						city.sync()
				"回家":
					var gate := Marker3D.new()
					world.house.get_node("家").add_child(gate)
					gate.position = Vector3(7.85,.1,2.7)
					close()
					await world.go(true,gate,"城市的家  ·  13 层")
					gate.queue_free()
				"返乡":
					close()
					world.go(false,null,"星兜沟  ·  去东院吃年夜饭吧")
				"下件": selected = (selected+1)%a.items.size()
				"移","转","色","卖":
					var item: Array = a.items[selected]
					if code=="移": item[1] = floor_point()
					if code=="转": item[2] = (item[2]+1)%4
					if code=="色": item[3] = (item[3]+1)%4
					if code=="卖":
						money(floori(Profile.GOODS[item[0]]*.5),"回售")
						a.items.remove_at(selected)
					city.sync()
				"赴约","爽约":
					if code=="赴约":
						if a.date=="望山路":
							if not money(-28,"约饭"): return
							life.change(1,65)
							life.change(2,50)
						a.contacts[a.guest] = mini(100,a.contacts[a.guest]+10)
						life.change(5,40)
						hours = 1
						note = CityLife.PEOPLE[a.guest]+"：今天很开心，下次再约！  好感 +10"
					a.guest = -1
					a.date = ""
					city.sync()
				"入学": a.course = 0
				"上课":
					note = LESSONS[a.course]
					a.course += 1
					hours = 1
				"毕业": a.exam = 2
				"营":
					a.camp = true
					city.sync()
					hud.daily.sleeping = true
					life.change(5,20)
					hours = 4
					note = "在帐篷里休息了四小时"
				"收":
					a.camp = false
					city.sync()
				"年货":
					if money(-50,"年货"):
						a.festival = 1
						city.sync()
				"拜年":
					a.festival = 2
					a.year = floori(a.hours/168)
					for k in [1,2,3,5]: life.change(k,100)
					money(88,"压岁钱")
					hours = 2
					note = "一家人围桌吃饺子。新年快乐！收到压岁钱 ¥88"
				"拍": photo()
				"相册":
					var img := Image.load_from_file("user://最近.jpg")
					if img:
						avatar.texture = ImageTexture.create_from_image(img)
						page = "相册"
				"便当":
					if money(-12,"便当"): d.food += 1
				"水":
					if money(-3,"水"): d.water += 1
	if hours:
		world.day_night.advance_time(hours)
		hud.daily.sleeping = false
		if hud.daily.showtime.pending_fall: close()

func floor_point() -> Vector3:
	var p := world.house.to_local(world.player.global_position)
	p.y = world.house.get_node("家").position.y+.008
	return p

func end_trip() -> void:
	a.stage = 0
	a.route = ""
	city.sync()
	city.atlas.clear()

func photo() -> void:
	close()
	if DisplayServer.get_name()=="headless": return
	hud.hide()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	hud.show()
	var path := "user://星河_%d.jpg"%int(Time.get_unix_time_from_system()*1000)
	if img and img.save_jpg(path,.93)==OK and DirAccess.copy_absolute(path,"user://最近.jpg")==OK:
		hud.say("已拍照  ·  手机地图页可查看最近一张")
	else: hud.say("照片保存失败")
