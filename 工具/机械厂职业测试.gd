extends "res://工具/厂子测试.gd"
## 实际主场景 C6 操作，DREAM_TEST=1隔离。可用 -- 实拍 目录 保存真实窗口画面。
const Progress:=preload("res://脚本/代表职业账.gd")
const Art:=preload("res://脚本/制造业美术.gd")
const Edu:=preload("res://脚本/机械厂职业.gd")
var career
var shots:=""
var checks:=0
func v(ok:bool,title:String)->void:
	check(ok,title);checks+=int(ok)
func photo(title:String)->void:
	if shots=="":return
	for i in 8:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(title+".png"))
func use_at(spot:StaticBody3D,z:float)->bool:
	var q:Vector3=unit.to_local(spot.global_position)
	await put(Vector3(q.x,F,z))
	return await use(spot,spot.prompt())
func count(event:String)->int:return Progress.row(p.life,"工人").counts.get(event,0)
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	var args:=OS.get_cmdline_user_args()
	if "实拍" in args:
		if DisplayServer.get_name()=="headless":print("必须运行真实图形窗口实拍");quit(2);return
		shots=args[-1];DirAccess.make_dir_recursive_absolute(shots)
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await physics_frame
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel
	ui.day_night.running=false;ui.day_night.date=DayNight.day_of(2026,10,14);ui.day_night.hour=10
	travel.arrange(true);p.life.data.erase("story");p.life.data.trade={};p.life.data.erase("career_development")
	p.life.data.enabled=false
	unit=plant("枕钢机械厂");post=unit.post
	p.global_position=at(Vector3(-2,F,-23));unit.finish_now();await frames(8)
	career=unit.worker_career
	v(is_instance_valid(career.root),"真实机械厂新增实体职业点位")
	post.row(true).on=true;post.row(true).last=post.today();post.locker();post._next=0
	if post.piece:post._put_down()
	v(post.duty,"实际机械厂员工才可操作")
	var o=unit.orders
	o.reset();o.chat=999.0
	for w in unit.crew.crew:w.chat=999.0
	# 原车床真实两件合格、一件废；不以 NPC 工序或废品计玩家功绩。
	var job=await give("机台")
	await put(Vector3(-12,F,-45.7));v(await face(unit.machine.spot),"对准实际车床")
	await _stroke(unit.machine);await _stroke(unit.machine);await _stroke(unit.machine,false)
	v(await wait_done(job,4),"实际三件车削均结束")
	post._next=0
	v(count("加工")==2 and post.row().owed>0,"只登记两件实际合格工件，原计件工资保留")
	var prev:=count("加工")
	unit.crew.player_work("机台",1,0)
	v(count("加工")==prev,"班组/NPC产量不得充作玩家证据")
	# 实物抽检：第一个合格件故意错分，另一个合格件按仪表正确分流。
	job=await give("抽检");var intentionally_wrong:=false
	for i in 3:
		await put(Vector3(Art.SAMPLE.x,F,-45.5))
		if not await use(job.sample,"实际取样"):break
		await put(Vector3(Art.CHECK.x,F,-45.5))
		if not await use(job.reader,"读数仪"):break
		if not await use(job.take_spot,"实际取回样件"):break
		var good:bool=job.reading>=job.spec[3] and job.reading<=job.spec[4]
		var accept:=good
		if good and not intentionally_wrong:accept=false;intentionally_wrong=true
		var tray:StaticBody3D=job.trays[accept]
		await put(Vector3(tray.position.x,F,-45.5))
		if not await use(tray,"实物分流"):break
		await frames(2)
	v(done(job) and count("合格质检")==1,"只有本人正确放入合格区的样件计合格质检")
	post._next=0
	await put(Vector3(Edu.CAL.x,F,Edu.CAL.z+1.1))
	v(await use_at(career.cal_spots[2],Edu.CAL.z+1.1) and count("设备调整")==0,"未调整不能提交设备核验")
	while career.pointer!=career.target:
		var i:=1 if career.pointer<career.target else 0
		if not await use_at(career.cal_spots[i],Edu.CAL.z+1.1):break
	v(await use_at(career.cal_spots[2],Edu.CAL.z+1.1) and count("设备调整")==1,"本人操作实体仪表完成模拟设备核验")
	v(await use_at(career.cal_spots[2],Edu.CAL.z+1.1) and count("设备调整")==1,"当天相同校验不得重复记录")
	await photo("真实设备校验")
	v(await use_at(career.approve_spot,-21.8) and career.rank()==0,"实际主管拒绝条件不足晋升")
	# 测试夹具补齐既往经过验证的晋升历史，仅为加速阶段测试，非游戏功能/工资。
	for d in 2:
		ui.day_night.date+=1;await frames(6)
		for i in 3:Progress.mark(p.life,"工人","加工",post.today(),"fixture:machine:%d:%d"%[d,i])
		for i in 2:Progress.mark(p.life,"工人","合格质检",post.today(),"fixture:qc:%d:%d"%[d,i])
	v(Progress.eligible(p.life,"工人"),"技师真实证据门槛夹具完整")
	v(await use_at(career.approve_spot,-21.8) and career.rank()==1,"实体主管确认技师")
	# 协作由原订单工友实际路线与专线推进；无直接修改 done。
	o.reset();o.chat=999.0
	for w in unit.crew.crew:w.chat=999.0
	unit.crew.passed=maxi(3,unit.crew.passed)
	unit.crew.boxes=0
	post._next=0;career.tick(.5)
	var cash:int=p.life.data.cash
	v(await use_at(career.orders_spots[0],-24.0) and career.phase==1 and unit.tool.thing==career.slip,"实体订单协作卡实际手持")
	v(await use_at(career.dispatch_spot,-28.45) and career.phase==2,"向真实订单工友交接实体工单")
	v(count("班组协作")==0 and count("批次复核")==0,"只派单不能记协作与批次复核")
	o.chat=0;o.npc_timer=.1
	await put(Vector3(-13.0,F,-31.0))
	v(await until(func():return career.assigned,10),"工友实际领取玩家新派订单")
	v(await until(func():return career.phase==3,50),"工友走到专线、完成并交验真实订单")
	v(o.row().done[0]==1 and o.row().player[0]==0 and unit.crew.boxes>=1,"真实订单账、成品库存来自原NPC验收")
	await put(Vector3(-9.4,F,-29.3));await frames(10)
	v(await use_at(career.sign_spot,-28.55) and career.phase==4 and unit.tool.thing==career.slip,"实际领取完成批次的签收联")
	var wrong:int=1-career.received_variant
	v(await use_at(career.choice_spots[wrong],-21.8),"实际选择错误环色")
	v(await use_at(career.approve_spot,-21.8) and career.phase==4 and count("批次复核")==0,"错环色拒绝复核")
	v(await use_at(career.choice_spots[1-wrong],-21.8),"根据真实批次签收联改选正确环色")
	v(await use_at(career.approve_spot,-21.8) and career.phase==0 and count("班组协作")==1 and count("批次复核")==1,"协作、批次复核只在本人回执实际核验后增加")
	v(p.life.data.cash==cash and count("生产计划")==0,"协作不假造薪资、生产计划或货物")
	await photo("实际生产管理和复核")
	# 资格历史夹具后验证班长后实际生产计划与重复提交。
	for d in 2:
		ui.day_night.date+=1;await frames(6)
		Progress.mark(p.life,"工人","班组协作",post.today(),"fixture:coord:%d"%d)
		Progress.mark(p.life,"工人","批次复核",post.today(),"fixture:batch:%d"%d)
	v(await use_at(career.approve_spot,-21.8) and career.rank()==2,"实体主管确认班长")
	o.reset();o.chat=999.0;unit.crew.passed=maxi(3,unit.crew.passed);career.tick(.5)
	v(await use_at(career.orders_spots[1],-24.0) and career.plan,"班长签发真实剩余常单生产计划")
	v(await use_at(career.dispatch_spot,-28.45) and career.preferred()==1,"计划仅改变现有订单优先级")
	o.chat=0;o.npc_timer=.1
	await put(Vector3(-13,F,-31))
	v(await until(func():return career.phase==3,50),"实际订单按计划完工")
	v(await use_at(career.sign_spot,-28.55),"签收真实完成的生产计划")
	v(await use_at(career.choice_spots[career.received_variant],-21.8),"计划完成后核对实际环色")
	v(await use_at(career.approve_spot,-21.8) and count("生产计划")==1,"真实生产计划交验才记一次")
	v(await use_at(career.approve_spot,-21.8) and count("生产计划")==1,"重复交验不造证据，未达标不晋升厂长")
	v(Progress.valid(p.life.data.get("career_development",{})),"职业证据账有效")
	print("机械厂职业实际主场景：",checks,"项业务检查通过，",failed,"项失败")
	quit(0 if failed==0 else 1)
