extends "res://工具/婴儿第一次测试.gd"
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/early/data" godot --headless --path . --fixed-fps 60 --script res://工具/童年新增玩法实测.gd
const EBook:=preload("res://脚本/童年活动账.gd")
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1": quit(2); return
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	ui=current_scene.get_node("界面")
	life=ui.life_story;world=ui.travel;p=ui.player
	world.day_night.date=20622
	world.day_night.hour=10
	await world.go(true,world.city.get_node("进城的地方"))
	await baby_play()
	await kindergarten_play()
	unload_current_scene()
	await frames(5)
	print("童年真实新增玩法失败 ",fails)
	quit(1 if fails else 0)
func photo(_title:String,_at:Vector3,_look:Vector3)->void: pass
func baby_play()->void:
	await settle(pick("板楼"),9.0,10.0)
	everyone("陪你");needs(95);nurse._rest=60
	var x=nurse.explore
	check(is_instance_valid(x.root) and p.crawling and not p.lying,"月龄到，真实爬行发现角")
	if not is_instance_valid(x.root): return
	at_spot(world.birth_home.to_local(x.root.global_position)+Vector3(0,0,.65))
	await step_frames(10)
	for i in 3:
		at_spot(world.birth_home.to_local(x.flaps[i].global_position)+Vector3(0,0,.45))
		await step_frames(4)
		look_at_it(x.flaps[i].global_position)
		await step_frames(4)
		x.touch(i)
	check(x.opened.size()==3 and EBook.read(life.s).counts.get("感官",0)==1,"三片真实布页接触并记录一次")
	await photo("婴儿翻完三片感官布页",x.root.to_global(Vector3(.2,1.1,1.0)),x.root.to_global(Vector3(0,.1,0)))
	x.touch(0)
	check(EBook.read(life.s).counts.get("感官",0)==1,"重复摸不刷成长")
	var target=toy(x.GOODS[x.requested])
	at_spot(world.birth_home.to_local(x.basket_spot.global_position)+Vector3(0,0,.55))
	await step_frames(6)
	x.basket_hint()
	target.put(p.global_position+Vector3(0,.10,-.35))
	await step_frames(5)
	look_at_it(target.global_position)
	await step_frames(5)
	hands.take(target)
	await step_frames(8)
	look_at_it(x.basket_spot.global_position+Vector3.UP*.15)
	await step_frames(5)
	check(x.put(target) and hands.grasp==null and target.global_position.distance_to(x.basket_spot.global_position)<.4,"同一实体玩具入篮并离手")
	check(EBook.read(life.s).counts.get("归筐",0)==1,"归筐实际入账")
	await photo("宝宝自己把真实玩具归筐",x.root.to_global(Vector3(1.2,1.0,.9)),x.basket_spot.global_position+Vector3.UP*.1)
	x.basket_hint()
	if x.teacher_id>=0:
		var who=life.household.people.filter(func(q): return q.who==x.teacher_id)[0]
		who.at=world.birth_home.to_local(p.global_position)+Vector3(.9,0,0)
		life.household._idle(who)
		look_at_it(target.global_position)
		await step_frames(4)
		first.speak()
		check(EBook.read(life.s).words.has(x.CALLS[x.requested]),"实际看到玩具并说出教学词")
	else: check(false,"实际成年家人在旁教学")
	check(EBook.valid(life.s.early_play),"婴儿探索账存档")
func kindergarten_play()->void:
	while not Story.school_day(world.day_night.date): world.day_night.date+=1
	var st:Dictionary=life.s
	st.born=world.day_night.date-int(4.1*365.25)
	st.last=world.day_night.date-1
	world.day_night.hour=7.6
	life._restored()
	await frames(8)
	await life.go_school()
	var kg=life.kinder
	p.global_position=kg.to_global(Vector3(kg.room_x,0.14,-5.0))
	world.day_night.hour=7.1
	check(await until(func(): return kg.room!=null and kg.activity=="入园",10),"真实幼儿园入园场景加载")
	if kg.room==null: return
	var q=kg.room.puzzle
	var near:=func(at:Vector3):
		p.global_position=q.to_global(at+Vector3(-.75,-.64,0))
		p.velocity=Vector3.ZERO
	near.call(q.sources[0]);q.pick(0);q.insert(1)
	check(q.held==0 and q.placed.is_empty(),"错误凹槽不交付")
	near.call(q.slots[0]);q.insert(0)
	check(q.placed==[0] and q.held<0,"正确形状实体落槽")
	near.call(Vector3(-.4,.75,.64));q.request_friend()
	var k=kg.kids[0]
	p.global_position=k[0].global_position+Vector3(.65,0,0)
	kg._play(0)
	check(q.partner==0 and q.npc_piece>=0,"邀请同一个实际同学")
	near.call(q.sources[1]);q.pick(1);near.call(q.slots[1]);q.insert(1)
	await photo("幼儿邀请同学实际协作",q.to_global(Vector3(-1.55,1.6,1.25)),q.to_global(Vector3(0,.7,0)))
	var complete:=await until(func(): return q.finished,35)
	check(complete and q.npc_placed and q.placed.size()==3,"同学真实走到拼板亲手补最后一块")
	check(EBook.read(life.s).counts.get("拼图",0)==1 and EBook.read(life.s).counts.get("合作",0)==1,"真实合作与拼图都记一次")
	check(EBook.valid(life.s.early_play),"幼儿持久证据校验")
	await photo("三种实体图形合作拼齐",q.to_global(Vector3(-1.45,1.65,.85)),q.to_global(Vector3(0,.7,0)))
	q.reset_game()
	near.call(q.sources[0]);q.pick(0)
	p.global_position=kg.to_global(Vector3(0,0,0))
	q.tick(.1)
	check(q.held<0 and q.placed.is_empty(),"离开自由复位，不锁玩家")
