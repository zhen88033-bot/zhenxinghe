extends SceneTree
## 手里的手机：掏出来世界不停、能走路；鼠标真点在屏幕上；转头、返回、短信、地图、相机、电话、手电筒、存档都查。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/手机测试.gd
const Book := preload("res://脚本/手机账.gd")
const Social := preload("res://脚本/社交账.gd")
var ui
var phone
var p: Player
var failed := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok: failed += 1

func frames(n: int) -> void:
	for i in n: await physics_frame

func key(code: Key) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	root.push_input(k,true)
	await frames(2)

func spot(at: Vector2) -> Vector2: return phone._at(at/phone.screen.size)

func mouse(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.button_index = button
	e.pressed = down
	root.push_input(e,true)

func slide(at: Vector2, by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.relative = by
	root.push_input(e,true)

## 找到屏幕上那个编号在哪，照着画面里的位置点下去
func click(code: String) -> bool:
	phone.screen.settle()
	for i in 3: await process_frame
	for q in phone.screen.hits:
		if q[1]!=code or not q[3].is_visible_in_tree(): continue
		var at: Vector2 = q[0].get_center()
		if q[3]==phone.screen.list: at += phone.screen.list.position-Vector2(0,phone.screen.scroll)
		mouse(spot(at),true)
		await process_frame
		mouse(spot(at),false)
		await frames(2)
		return true
	check(false,"屏幕上有「%s」"%code)
	return false

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("先把 APPDATA 指到 .godot/test/ 底下")
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	phone = ui.phone
	p = ui.player
	await frames(50)
	ui.travel.arrange(true)
	p.global_position = ui.travel.city.get_node("进城的地方").global_position
	await frames(60)
	ui.day_night.hour = 11
	p.third_person = true
	# 掏出来
	await key(KEY_Y)
	check(phone.visible and not paused,"按 Y 掏出手机，世界不停")
	check(not p.third_person,"第三人称时低头看手机，换成自己的眼睛")
	await frames(90)
	check(phone.body.stance=="看" and phone.body.visible,"举到眼前")
	var uv: Vector2 = phone._uv(spot(Vector2(80,300)))*phone.screen.size
	check(uv.distance_to(Vector2(80,300))<0.5,"画面上的点和屏幕上的点对得上（%s）"%uv)
	var was := p.global_position
	p.touch_keys[KEY_W] = 1.0
	await frames(40)
	p.touch_keys.clear()
	check(p.global_position.distance_to(was)>0.8,"举着手机照样走，走了 %.1f 米"%p.global_position.distance_to(was))
	await frames(40)
	var yaw := p._yaw
	mouse(Vector2(120,450),true)
	slide(Vector2(160,450),Vector2(40,0))
	mouse(Vector2(160,450),false)
	check(absf(p._yaw-yaw)>0.03,"按着空处拖能转头")
	# 进城后仍能找到村里的岗位，园区各单位也要能从求职页导航。
	await click("页求职")
	for title in ["农场大棚","奶牛牧场","苍岚山石料场","枕钢热电厂","城南供电所","城南自来水厂","枕川公用事业园"]:
		var matches: Array = phone.rows.filter(func(row): return row.get("code","")=="去"+title)
		check(matches.size()==1 and matches[0].ok and ui.atlas.places.has(title),"求职页能导航到"+title)
	await click("返回")
	# 真点
	await click("页网购")
	check(phone.page=="网购","点图标打开网购")
	var cash: int = p.life.data.cash
	await click("订整箱矿泉水")
	check(p.life.data.cash==cash-10 and ui.freight.book.parcels.size()==1,"点「购买」下单付钱")
	phone.screen.wheel(1,Vector2(160,400))
	await frames(30)
	check(phone.screen.scroll>20,"滚轮翻页，翻了 %d"%phone.screen.scroll)
	mouse(spot(Vector2(160,300)),true)
	for i in 6: slide(spot(Vector2(160,300+i*30)),Vector2.ZERO)
	mouse(spot(Vector2(160,450)),false)
	await frames(60)
	check(phone.screen.scroll<5 and phone.page=="网购","按着往下拖翻回顶上，不算点")
	await click("返回")
	check(phone.page=="","点返回回桌面")
	if DisplayServer.get_name()=="headless":
		await click("页元安末路")
		check(phone.page=="元安末路" and phone.game.visible and p.phone_game_active,"桌面打开元安末路，方向键交给游戏")
		check(phone.game.pid<0 and not phone.game.status.is_empty(),"无画面测试不拉起子游戏")
		await key(KEY_ESCAPE)
		check(phone.page=="" and not phone.game.visible and not p.phone_game_active,"退出游戏还原手机与移动按键")
		await frames(30)
	# 地图
	await click("页地图")
	phone.tap("去望山路")
	var s = phone.screen
	check(s.app.get_index()<s.map.get_index() and s.map.get_index()<s.chrome.get_index() and s.map.is_visible_in_tree(),"地图盖在应用底色上，按钮盖在地图上")
	check(ui.atlas.destination=="望山路" and phone.visible,"手机地图导航，路线跟大地图是同一条")
	phone.tap("全程")
	var visible_map := Rect2(0,0,s.map.size.x,s.map.size.y-156)
	check(visible_map.has_point(s.map.screen(s.map.here)) and visible_map.has_point(s.map.screen(ui.atlas.target)),"手机查看跨区全程能同时看到起点和终点")
	await click("停导")
	check(not ui.atlas.target.is_finite(),"结束导航")
	s.map.follow = false
	s.map.origin = ui.atlas.stops["望山路"]
	s.map.zoom = 4.0
	s.map.tick()
	await frames(3)
	for title in ["望山路","望山路夜市"]:
		var point: Vector2 = ui.atlas.stops.get(title,ui.atlas.places[title])
		s.map.tap(s.map.screen(point))
		check(s.map.picked==title and s.map.pick==point,"手机地图单独点选"+title)
	phone.tap("不选")
	mouse(spot(Vector2(120,330)),true)
	mouse(spot(Vector2(120,330)),false)
	check(phone.screen.map.pick.is_finite(),"点地图标个地方")
	await click("导这")
	check(ui.atlas.target.is_finite(),"导航到标的地方")
	phone.tap("停导")
	await key(KEY_ESCAPE)
	check(phone.page=="" and phone.visible,"Esc 先回桌面")
	await key(KEY_ESCAPE)
	check(not phone.visible and p.third_person and not paused,"再按一下收起，换回第三人称")
	p.third_person = false
	await frames(60)
	check(not phone.body.visible,"手放下了")
	# 短信
	phone.receive("枕星驿站","取件码 1-1-01")
	check(p.has_meta("foley_message"),"新短信触发提示音")
	check(Book.unread(p.life.data)==1,"收起时来短信，记着没读")
	await key(KEY_Y)
	await click("页信息")
	await click("信枕星驿站")
	check(phone.page=="短信" and Book.unread(p.life.data)==0,"点开就读了")
	phone.receive("外卖骑手","到楼下了")
	check(phone.screen.banner.who=="外卖骑手","举着时从顶上弹出来")
	check(Book.valid(p.life.data.phone) and p.life.valid(p.life.data),"短信能存档")
	check(p.life.valid({}.merged(p.life.data).merged({"phone":{}},true)),"旧档没有手机记录也能读")
	check(not Book.valid({"msgs":[1],"wall":0,"quiet":false}),"坏记录不认")
	p.remove_meta("foley_message")
	phone.box().quiet = true
	phone.receive("外卖骑手","已送达")
	check(not p.has_meta("foley_message"),"勿扰时短信静音")
	phone.box().quiet = false
	# 朋友
	p.global_position=phone.city.friends[0].global_position+Vector3(0,.1,-1)
	await frames(8)
	phone.city.friend_meet(0)
	var familiarity:int=p.life.data.city.contacts[0]
	phone.main_page()
	await click("页朋友")
	await click("友0")
	await click("聊近况")
	var social:=Social.of(p.life)
	check(phone.page=="聊天" and social.pending.has("城市熟人:0") and p.life.data.city.contacts[0]==familiarity,"问候排队，不刷好感")
	var due:int=social.pending.get("城市熟人:0",{}).get("due",phone.minutes()+60)
	ui.day_night.date=floori(due/1440.0)
	ui.day_night.hour=float(posmod(due,1440))/60.0+.02
	await frames(8)
	check(not social.pending.has("城市熟人:0") and social.msgs.any(func(q):return not q.me),"在合理游戏时间回复")
	# 相机、手电筒
	phone.main_page()
	await click("页相机")
	await frames(60)
	check(phone.body.stance=="拍" and not phone.body.palm.visible,"取景")
	mouse(Vector2(300,300),true,MOUSE_BUTTON_WHEEL_UP)
	if DisplayServer.get_name()=="headless":
		phone.tap("快门")
		check(p.has_meta("foley_shutter"),"拍照触发快门声")
	check(phone.zoom==2,"滚轮变焦")
	await key(KEY_ESCAPE)
	check(phone.page=="" and phone.zoom==1,"退出相机")
	await click("页手电筒")
	await frames(2)
	check(phone.lit and phone.body.torch.visible,"开手电筒")
	await key(KEY_Y)
	await frames(60)
	check(phone.body.stance=="低" and phone.body.visible,"收起后拿在手里照路")
	phone.lit = false
	# 电话
	await key(KEY_Y)
	await click("页电话")
	for ch in ["1","2"]: await click("键"+ch)
	await key(KEY_0)
	check(phone.dialed=="120","点键盘、按数字键都能输号码")
	check(p.has_meta("foley_dial_0") and p.has_meta("foley_dial_1") and p.has_meta("foley_dial_10"),"屏幕和键盘分别触发对应双音")
	await click("拨出")
	check(ui.emergency.talk.num=="120" and not phone.visible,"拨出去了")
	await frames(60)
	check(phone.page=="通话" and phone.body.stance=="低","通话时拿在手里")
	await key(KEY_Y)
	check(ui.emergency.talk.num=="","按 Y 挂断")
	await frames(60)
	check(phone.page=="" and not phone.body.visible,"挂了放回兜里")
	phone.open()
	phone.tap("页电话")
	for ch in "123": phone.tap("键"+ch)
	phone.tap("拨出")
	check(ui.emergency.talk.num=="" and phone.screen.toast.contains("空号"),"空号打不通")
	# 收得起来
	ui._pause(true)
	check(not phone.visible,"开设置时收起")
	ui._pause(false)
	phone.open()
	p.set_flying(true)
	await frames(3)
	check(not phone.visible,"飞起来就收起")
	p.set_flying(false)
	print("手机测试没过 ",failed)
	quit(int(failed>0))
