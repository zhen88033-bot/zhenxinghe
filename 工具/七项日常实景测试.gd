extends "res://工具/安卓入口测试.gd"
## 继承隔离守卫及触屏输入。--fixed-fps 60；仅定位站位和视线，互动走真实输入。
const Book:=preload("res://脚本/家庭日常账.gd")
const Market:=preload("res://脚本/村集账.gd")
var p:Player
var h
var flat:Dictionary
var day:DayNight

func use(touch:=false):
	if touch:
		tap(KEY_E)
		return
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=KEY_E
		e.pressed=down
		root.push_input(e,true)

func aim(at:Vector3,to:Vector3):
	p.global_position=at
	p.velocity=Vector3.ZERO
	await frames(8)
	var d:=(to-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	await frames(4)
	print("准星 ",p.target.prompt() if p.target else str(p.ray.get_collider())," ",p.global_position)

func face(t:String):
	var pos:Vector3={"领菜":Vector3(10.55,.02,1.05),"备菜":Vector3(10.95,.02,1.02),"灶":Vector3(10.45,.02,1.4),"餐":Vector3(9.60,.02,1.90),"床":Vector3(2.4,.02,.65),"扫帚":Vector3(10.5,.02,1.55),"污":Vector3(9.3,.02,1.35),"淋浴":Vector3(7.1,.02,.9),"如厕":Vector3(7.35,.02,1.22)}[t]
	var obj:Node3D=flat.root.get_node("如厕") if t=="如厕" else flat.spots[t]
	await aim(flat.root.to_global(pos),obj.global_position+Vector3.UP*(.36 if t=="如厕" else .05))
	check(p.target==obj,"公寓准星 "+t)

func market_use(obj:Node3D,touch:=false):
	var to:Vector3=obj.get_child(0).global_position
	await aim(to+Vector3(0,-1,1.1),to)
	check(p.target==obj,"村集准星 "+obj.prompt())
	if p.target==obj:use(touch)

func shop():
	var farm=current_scene.get_node("农场")
	var m=farm.get_node("星兜沟周一集")
	while Market.weekday(day.date)!=1:day.date+=1
	day.preview=2
	day.hour=9
	day._forecast()
	p.global_position=m.to_global(Vector3(0,.2,4))
	p.velocity=Vector3.ZERO
	await frames(40)
	check(m.active,"周一集营业")
	# 村集没有初始货物，先用原农场筐给摊主供货。
	farm.new_basket()
	for i in 3:check(farm.stow("番茄",farm.to_local(p.global_position)),"入筐")
	await market_use(m.scale_spot)
	await market_use(m.confirm,true)
	farm.put_down()
	await frames(4)
	var cash:int=p.life.data.cash
	await market_use(m.spots[3])
	check(m.selected=="番茄","选货")
	await market_use(m.cancel,true)
	check(m.selected=="" and p.life.data.cash==cash,"取消交易")
	p.life.data.cash=0
	await market_use(m.spots[3],true)
	await market_use(m.confirm)
	check(p.life.data.pantry.is_empty() and p.life.data.cash==0,"不足拒付")
	p.life.data.cash=cash
	await market_use(m.spots[3])
	await market_use(m.confirm,true)
	use()
	check(p.life.data.cash==cash-Market.retail("番茄") and p.life.data.pantry.get("番茄",{}).get("liang",0)==16,"只付一次，收到食材")

func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await frames(80)
	var free:Button=current_scene._items[1]
	check(free.text=="自由探索","封面")
	free.pressed.emit()
	await scene_changed
	while Cover.up():await process_frame
	hud=current_scene.get_node("界面")
	pad=hud.touch
	p=hud.player
	h=hud.daily.actions.home_daily
	flat=h.homes["公寓"]
	day=hud.day_night
	day.running=false
	day.hour=10
	await frames(40)
	var w:Travel=hud.travel
	check(not paused and pad.visible and p.life.data.enabled,"进入世界")
	await shop()
	# 村里床边开始后跨区，活动必须中止。
	var bed=h.homes["老家"].spots["床"]
	await aim(h.homes["老家"].root.to_global(Vector3(3.4,.22,-9.1)),bed.global_position+Vector3.UP*.05)
	if p.target==bed:use()
	check(h.task=="床","老家开始休息")
	var hour:=day.hour
	await w.go(true,w.house.get_node("家楼下"))
	check(h.task=="" and day.hour==hour,"进城中断村里休息")
	await frames(30)
	var d:Dictionary=p.life.data
	var r:=Book.row(p.life,"公寓")
	d.needs[1]=10.0
	r.dirt=0
	await face("领菜")
	use()
	use()
	check(r.stage==1 and h.held_type=="领菜" and d.pantry.get("番茄",{}).get("liang",0)==11,"领取一次")
	for t in ["备菜","灶","餐"]:
		await face(t)
		use(true)
		await frames(20)
		use()
		check(h.task=="" and r.stage==["","备菜","灶","餐"].find(t),"取消 "+t)
		use()
		await frames(55 if t=="餐" else 225)
		if t!="餐":check(r.stage==3 if t=="灶" else r.stage==2,"完成 "+t)
	check(r.get("eaten",0)==1 and r.dirt==1,"一口和一处污迹")
	var hunger:float=d.needs[1]
	check(Saves.save_game(current_scene,w.dream,w),"保存进食中")
	await frames(100)
	check(Saves.restore(current_scene,w.dream,w)=="已读取存档","读取进食中")
	await frames(15)
	d=p.life.data
	r=Book.row(p.life,"公寓")
	check(h.task=="" and r.get("eaten",0)==1 and d.needs[1]==hunger,"读档停止，保留一口")
	await face("餐")
	use(true)
	await frames(110)
	check(r.stage==0 and is_equal_approx(d.needs[1]-hunger,65.0*2/3),"只吃剩余部分")
	await face("扫帚")
	use()
	await face("污")
	use()
	await frames(20)
	use()
	check(r.dirt==1,"中止清扫")
	use(true)
	await frames(95)
	check(r.dirt==0 and not Book.clean(p.life,"公寓"),"清除污迹，不能重复清扫")
	h.drop()
	await face("如厕")
	hour=day.hour
	d.bladder=75.0
	use()
	await frames(20)
	use(true)
	await frames(6)
	check(not p.locked and d.bladder==75.0,"中止如厕")
	use()
	check(hud.daily.showtime.action=="如厕","如厕启动")
	await frames(205)
	check(d.bladder==0 and not p.locked and is_equal_approx(day.hour-hour,.05),"如厕只推进三分钟")
	hour=day.hour
	await face("淋浴")
	d.needs[4]=8.0
	use(true)
	await frames(75)
	use()
	check(d.needs[4]>22 and d.needs[4]<25 and h.task=="","淋浴中止")
	use()
	await frames(310)
	check(d.needs[4]>98 and h.task=="" and is_equal_approx(day.hour-hour,.2),"淋浴完成，与中断共十二分钟")
	await face("床")
	day.hour=23.5
	var date:=day.date
	d.needs[3]=15.0
	hunger=d.needs[1]
	use()
	await frames(70)
	use(true)
	check(h.task=="" and day.date==date+1 and is_equal_approx(day.hour,.5) and d.needs[3]>15 and d.needs[1]<hunger and r.dirt==1,"跨日一小时起床、需求与积尘")
	use()
	await frames(490)
	check(is_equal_approx(day.hour,8.5) and h.task=="" and not hud.daily.sleeping,"整夜休息")
	print("七项日常失败 ",errors)
	quit(int(errors>0))
