extends "res://工具/农场测试.gd"
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/farm-career/real/data" godot --headless --path . --fixed-fps 60 --script res://工具/农民职业实测.gd
const Biz:=preload("res://脚本/农场经营账.gd")
const Progress:=preload("res://脚本/代表职业账.gd")
const Story:=preload("res://脚本/人生档案.gd")
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2);return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await frames(2)
	ui=current_scene.get_node("界面");travel=ui.travel;p=travel.player
	ui.day_night.running=false;f=current_scene.get_node("农场")
	p.life.data.enabled=true;p.life.data.cash=1000
	p.global_position=f.to_global(Vector3(-20,.1,0))
	await season(1)
	await planting()
	var b:Dictionary=f.book()
	var q:Dictionary=b.baskets[0]
	check(q.origins.size()==3 and q.origins.all(func(id):return id>0),"实际逐窝收割原物保存三个真实来源")
	check(Biz.view(b).rent==Book.RENT["地"] and Biz.view(b).seed==Book.CROPS[1][1],"真实租地和种子现金投资账")
	check(Progress.row(p.life,"农民").counts.get("播种",0)==3 and Progress.row(p.life,"农民").counts.get("养护",0)==3 and Progress.row(p.life,"农民").counts.get("收割",0)==3,"原真实按键生产各事件仅一次")
	var field=f.areas["菜地"].patch
	await photo("农场实际种植收成",field.to_global(Vector3(2.5,2.8,-3.8)),field.to_global(Vector3(2.5,0,1.2)))
	await drop()
	await put(f,q.pos+Vector3(0,.1,.8))
	check(await use("抱起一筐土豆"),"真实地头抱起自有收成")
	var office=f.areas["场部"]
	check(await at(office,office.SCALE+Vector3(0,.1,1.9),"放上秤"),"真实抱到磅秤")
	await photo("自家收成实际过秤",office.to_global(office.SCALE+Vector3(1.2,1.5,1.7)),office.to_global(office.SCALE+Vector3(0,.5,0)))
	var prior:=Book.Supply.available(p.life,"farm_veg","veg")
	var cash:=money();var expect:=Book.price(q)
	check(await at(office,Vector3(1.8,.1,2.4),"卖给老田"),"原老田现场交付")
	check(money()==cash+expect and Book.Supply.available(p.life,"farm_veg","veg")==prior+3 and Biz.view(b).sales==1,"实际现金/供货源量/职业售出一次")
	# 第三个参与日重新实际种一窝，达到熟手，不能靠拨钟闲置增加天数。
	await hours(24)
	var active_days:int=Progress.row(p.life,"农民").days
	f.take_tool("锄头");check(await cell(field,0,func():return field.cells()[0]>0,3),"次茬真实翻地")
	await drop()
	check(await at(office,Vector3(-9.3,.1,.6),"买一把土豆种"),"下一次实际自付种子")
	check(await cell(field,0),"异日种下第二茬")
	check(Progress.row(p.life,"农民").days==active_days+1,"快进本身不记职业活动日，实际播种才记录")
	await drop()
	check(await at(field,Vector3(-.66,.1,-2.2),"提闸"),"新茬实际开启水渠")
	check(await until(func():return field.front>=1.0,10),"水到新茬根部")
	check(await use("落闸"),"关闭实际水渠")
	var fcash:=money();var prior_bags:=Biz.fertilizer_stock(b,travel.day_night.date)
	check(await at(office,Vector3(-5.0,.1,1.65),"买肥料袋"),"真实种子台旁购买实体肥料")
	check(f.holds("肥料") and f.hand.n==Biz.FERT_USES and money()==fcash-Biz.FERT_COST and Biz.fertilizer_stock(b,travel.day_night.date)==prior_bags-1,"原现金付费、库存少一袋和手上实际有限物件")
	var prior_growth:float=field.cells()[2]
	check(await cell(field,0) and f.holds("肥料") and f.hand.n==Biz.FERT_USES-1 and field.cells()[2]>prior_growth and field.cells()[2]<1,"实际准星按键施肥，有限增长不催熟")
	await photo("实际持袋给作物施肥",field.to_global(Vector3(1.2,2.0,1.4)),field.to_global(field.middle(0)+Vector3.UP*.4))
	var after_growth:float=field.cells()[2]
	await cell(field,0)
	check(f.hand.n==Biz.FERT_USES-1 and field.cells()[2]==after_growth,"相同实体作物不能重复施肥")
	await drop()
	check(await at(office,office.BOARD+Vector3(0,.1,1.5),"核对租地契"),"实体经营板实际准星使用")
	check(Progress.row(p.life,"农民").rank==1,"真实现场复核确认种植熟手")
	await photo("场部经营板",office.to_global(office.BOARD+Vector3(.2,1.6,1.9)),office.to_global(office.BOARD+Vector3(0,1.2,0)))
	# 真实大棚原试工与计件工作，另记职业经历，原现金只交一次。
	p.life.data.story=Story.born(19,travel.day_night.date-25*365)
	p.life.data.story.track="待业"
	p.life.data.story.last=travel.day_night.date-1
	Story.remember(p.life.data.story,travel.day_night.date,"成年农民职业测试")
	ui.life_story._restored()
	await frames(2)
	var cash0:=money()
	await house()
	var j=post("大棚")
	var hist:Dictionary=p.life.data.story.get("career",{}).get("jobs",{}).get(String(j.unit.name),{})
	check(hist.get("pieces",0)==2 and hist.get("received",0)==money()-cash0 and hist.get("received",0)>0,"正式大棚两件真实劳动记工资履历，现金只原面结")
	check(Book.valid(f.book()) and Progress.valid(p.life.data.career_development),"真实场景完整存档字段")
	print("农民职业真实场景失败 ",failed)
	quit(1 if failed else 0)
func photo(_title:String,_at:Vector3,_look:Vector3)->void: pass

# 这条测试经过多日生产，段姨可能已经走到别处采摘。找真人而不是假定她一直站在初始点。
func come(a)->bool:
	var until_wall:=Time.get_ticks_msec()+15000
	while not a.people.all(func(q):return q.actor!=null) and Time.get_ticks_msec()<until_wall:
		OS.delay_msec(2)
		await physics_frame
	return a.people.all(func(q):return q.actor!=null)
func put(n:Node3D,v:Vector3)->void:
	if n==f.areas.get("大棚") and v.is_equal_approx(Vector3(8.0,.1,-.5)):
		await super(n,v)
		await come(n)
		if n.boss.actor:
			await super(n,n.boss.at+Vector3(0,.08,1.6))
		return
	await super(n,v)
