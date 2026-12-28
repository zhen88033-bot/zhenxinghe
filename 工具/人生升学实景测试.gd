extends "res://工具/厂子测试.gd"
## 正式主场景、真实校园位置、实体碰撞/准星键盘互动和步行；可在有图形会话时实拍。
const S:=preload("res://脚本/人生档案.gd")
const B:=preload("res://脚本/人生升学账.gd")
var life_story
var story:Dictionary
var shots:=""
var count_pass:=0
func verify(ok:bool,msg:String)->void:
	check(ok,msg);count_pass+=int(ok)
func gf(n:int)->void:
	await frames(n)
	for i in 3:await process_frame
func place_global(at:Vector3)->void:
	p.global_position=at;p.velocity=Vector3.ZERO
	travel._surround(true)
	await gf(8)
func stand_at(u,spot)->Vector3:
	var loc:Vector3=u.to_local(spot.global_position)
	return u.to_global(Vector3(loc.x,.13,1.2))
func aim_spot(spot)->void:
	var d:Vector3=(spot.global_position+Vector3.UP*.14-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func use_from(u,spot,stand:=Vector3.INF)->bool:
	await place_global(stand_at(u,spot) if stand==Vector3.INF else stand)
	aim_spot(spot);await gf(4)
	var good:bool=p.target==spot
	if not good:
		print("互动未命中 ",spot.prompt()," target=",p.target," p=",u.to_local(p.global_position))
		return false
	await tap(KEY_E);await gf(3)
	return true
func move_to(at:Vector3,tolerance:=.55,seconds:=16.)->bool:
	var local:=travel.city.to_local(at)
	p.touch_keys[KEY_W]=1.0
	for i in int(seconds*60):
		var goal:=travel.city.to_global(local)
		var d:=Vector2(goal.x-p.global_position.x,goal.z-p.global_position.z)
		if d.length()<tolerance:
			p.touch_keys.erase(KEY_W);await gf(4);return true
		p.look_to(atan2(-d.x,-d.y),-.12);await physics_frame
	p.touch_keys.erase(KEY_W)
	print("步行阻挡 ",travel.city.to_local(p.global_position)," target ",local)
	return false
func use_walk(u,spot)->bool:
	if not await move_to(stand_at(u,spot)):return false
	aim_spot(spot);await gf(4)
	if p.target!=spot:
		print("步行后互动未命中 ",spot.prompt()," target ",p.target)
		return false
	await tap(KEY_E);await gf(3)
	return true
func photo(title:String)->void:
	if shots=="":return
	for i in 9:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(title+".png"))
func actual_exam(u,i:int)->void:
	verify(await use_from(u,u.exam_spots[i]),"对准实际卷纸按E")
	verify(u.carry.thing==u.specimen,"领卷后真实手持纸质材料")
	verify(await use_walk(u,u.bench_spot),"实际抱卷步行至中央答题台")
	verify(u.phase==1,"在台上放卷才进入作答")
	await photo("实际答题-"+u.exam_kind)
	while u.phase==1:
		var j:int=u.questions[u.index].answer
		if not await use_from(u,u.answer_spots[j]):
			verify(false,"实际答题片无法操作");return
	verify(u.phase==2,"题组完成仍未交卷计分")
	verify(await use_from(u,u.bench_spot) and u.phase==3,"在真实答题台取回原卷")
	verify(await use_walk(u,u.submit_spot),"持卷实际步行到导师交验")
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	var args:=OS.get_cmdline_user_args()
	if "实拍" in args:
		if DisplayServer.get_name()=="headless":print("需实际游戏图形窗口，不造截图");quit(2);return
		shots=args[-1];DirAccess.make_dir_recursive_absolute(shots)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await gf(12)
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel;life_story=ui.life_story
	travel.arrange(true);ui.day_night.running=false
	var d:=DayNight.day_of(2026,10,14);ui.day_night.date=d;ui.day_night.hour=10
	# 定向快测：同一真实主场景内检查交验盘与三份考卷准星无遮挡。
	if "大学快测" in args:
		story=S.born(927,d-20*366);story.track="大学";story.track_start=d-366;story.edu="高中";story.last=d-1
		p.life.data.story=story;p.life.data.enabled=true;life_story._restored();await gf(15)
		var degree=life_story.study_hub.degree_hub
		verify(degree.active,"真实大学工坊快测")
		verify(await use_from(degree,degree.major_spots[0]),"选择机械专业")
		verify(await use_from(degree,degree.choice_spot),"实际确认专业")
		for i in [0,2]:await actual_exam(degree,i)
		verify(B.grad_ready(story),"考研真实卷纸交验达成资格")
		verify("校内英语水平证" in story.study_path.certs,"英语证卷纸仍能交验")
		print("升学大学快测：",count_pass,"项通过，",failed,"项失败")
		quit(0 if failed==0 else 1);return
	story=S.born(927,d-17*366);story.track="高中";story.track_start=d-366;story.edu="初中";story.last=d-1
	p.life.data.story=story;p.life.data.enabled=true;life_story._restored();await gf(15)
	var h=life_story.study_hub.senior_hub
	verify(h.active and h.get_parent().name=="星河高级中学","高中真实校区进阶工坊")
	for i in [0,2,3]:verify(await use_from(h,h.elective_spots[i]),"真实选科卡 %d"%i)
	verify(await use_from(h,h.choice_spot) and story.get("study_path",{}).get("electives",[])==["物理","化学","生物"],"实体指导站确认3门选科")
	if not story.has("study_path"):quit(1);return
	await photo("高中选科卡")
	await actual_exam(h,0)
	verify(story.study_path.mock_score==750 and story.score==0,"模拟卷实交后计750，未篡改正式高考")
	verify(await use_from(h,h.dorm_spot) and story.study_path.dorm,"宿舍实际钥匙登记")
	verify(await use_from(h,h.bed_spot,h.to_global(Vector3(6.65,.12,-1.76))),"真实床边开始休息")
	await photo("高中宿舍床位")
	await gf(390)
	verify(story.study_path.dorm_count==1,"实际住校休息完成才记录")
	verify(await use_from(h,h.wish_spots[0]),"现场登记本科志愿")
	verify(await use_from(h,h.admit_spot) and story.track=="高中","没有正式出分不能升学")
	story.pending="高考";story.score=500;story.zk_seen=true
	verify(await use_from(h,h.admit_spot) and story.track=="大学","正式成绩可现场录取并进入大学")
	story.born=d-20*366;life_story._restored();await gf(12)
	var u=life_story.study_hub.degree_hub
	verify(u.active and u.get_parent().name=="卓越楼内景" and not h.active,"同一世界的真实大学工坊，不重复显示高中")
	var old=life_story.study_hub
	await place_global(old.to_global(Vector3(-2.1,.12,1.2)))
	old.pick_spot.use();await gf(5)
	verify(old.carry.thing==old.specimen,"原阅读桌仍可领取实体教材")
	verify(await move_to(old.to_global(Vector3(2.1,.1,1.2)),.55),"原学习桌实际步行未被新工坊挡住")
	old.desk_spot.use();await gf(325)
	verify(story.get("study_work",{}).get("read",0)==1,"原阅读流程和亲历课时不受影响")
	verify(await use_from(u,u.major_spots[0]),"实际专业文件可对准")
	verify(await use_from(u,u.choice_spot) and story.study_path.major=="机械工程","导师台确认专业")
	var correct:=posmod(ui.day_night.date+int(story.seed),3)
	verify(await use_from(u,u.project_spots[(correct+1)%3]),"实际借用模拟不合格部件")
	verify(await use_walk(u,u.bench_spot) and story.study_path.projects.is_empty(),"实物核验失败不计学分")
	verify(await use_from(u,u.project_spots[correct]),"实际拿起正确模拟部件")
	verify(await use_walk(u,u.bench_spot) and u.phase==2,"实际步行送实体量规检验")
	await photo("大学实体项目")
	verify(await use_from(u,u.bench_spot),"取回通过核验的项目部件")
	verify(await use_walk(u,u.submit_spot) and story.study_path.projects.get("机械工程",0)==1,"导师实物验收才记专业实践")
	await actual_exam(u,0)
	verify("校内英语水平证" in story.study_path.certs,"通过原创校内证书答卷")
	await actual_exam(u,2)
	verify(B.grad_ready(story),"交验真实考研模拟卷")
	var cash:int=p.life.data.cash
	verify(await use_from(u,u.placement_spots[1]) and story.study_path.placement.get("kind","")=="实习","专业实训达标后登记实际单位实习")
	verify(await use_from(u,u.submit_spot) and not story.study_path.placement.is_empty() and story.study_path.intern_count==0 and p.life.data.cash==cash,"没有原岗位计件不得验收，不发假工资")
	verify(S.valid(story) and B.valid(story.study_path),"主场景升学存档兼容")
	print("升学实际主场景：",count_pass,"项通过，",failed,"项失败")
	quit(0 if failed==0 else 1)
