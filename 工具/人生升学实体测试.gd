extends "res://工具/楼宇岗位测试.gd"
## 轻量真实角色、工坊、实体交互与手持对象夹具；无全城建图、无菜单跳关。
const Story:=preload("res://脚本/人生档案.gd")
const Ledger:=preload("res://脚本/人生升学账.gd")
const Hub:=preload("res://脚本/人生升学工坊.gd")
var n:=0
var life
class Fixture extends RefCounted:
	var player:Player
	var world:Travel
	var day:DayNight
	var hud
	var rng:=RandomNumberGenerator.new()
	var s:Dictionary:
		get:return player.life.data.story
	func active()->bool:return player.life.data.has("story")
	func stage()->String:return Story.stage(s,day.date)
	func _after(_events:Array,_quiet:bool)->void:pass
func verify(ok:bool,msg:String)->void:
	check(ok,msg);n+=int(ok)
func at(u,spot)->void:
	p.global_position=spot.global_position+u.global_basis.z*1.05
	p.global_position.y=u.global_position.y+.10
	p.velocity=Vector3.ZERO
func use_at(u,spot)->void:
	at(u,spot);spot.use()
func exam(u,which:int,complete:=true)->void:
	use_at(u,u.exam_spots[which])
	verify(u.carry.thing==u.specimen and u.job=="exam","实际领取卷纸，玩家手持实物")
	use_at(u,u.bench_spot)
	verify(u.phase==1 and not u.carry.thing and u.specimen.visible,"卷纸实际放到台上才作答")
	if not complete:
		u._reset();return
	while u.phase==1:
		var j:int=u.questions[u.index].answer
		use_at(u,u.answer_spots[j])
	verify(u.phase==2,"回答完整题组，未提前结算")
	use_at(u,u.bench_spot)
	verify(u.phase==3 and u.carry.thing==u.specimen,"答完需拿起原卷带去验收")
	use_at(u,u.submit_spot)
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	light_setup()
	p.set_physics_process(false);p.can_drive=true;p.life.data.enabled=true
	var day0:=DayNight.day_of(2026,10,14)
	world.day_night.date=day0;world.day_night.hour=10
	life=Fixture.new();life.player=p;life.world=world;life.day=world.day_night;life.hud=ui
	var s:=Story.born(321,day0-17*366);s.track="高中";s.track_start=day0-365;s.edu="初中";p.life.data.story=s
	var u:=Hub.new();u.setup(life,true,world.city,Vector3(220,0,420));u.set_process(false)
	verify(u.active and u.course_cards.size()==6 and u.mentor.visible,"高中有真实六张选科课卡、指导老师和住宿家具")
	for i in [0,2,3]:use_at(u,u.elective_spots[i])
	use_at(u,u.choice_spot)
	verify(s.study_path.electives==["物理","化学","生物"],"逐张课卡操作后到老师台确认选科")
	exam(u,0,false)
	verify(s.study_path.mock_count==0,"未交卷取消不记录模考")
	exam(u,0)
	verify(s.study_path.mock_score==750 and s.score==0 and s.study_path.mock_count==1,"真实模考满分，与正式高考成绩分离")
	use_at(u,u.dorm_spot)
	verify(s.study_path.dorm,"实际床位钥匙登记")
	at(u,u.bed_spot);u.bed_spot.use();p.global_position+=Vector3(15,0,0);u._process(.2)
	verify(s.study_path.dorm_count==0,"离开宿舍床边取消恢复")
	at(u,u.bed_spot);u.bed_spot.use()
	for i in 61:u._process(.1)
	verify(s.study_path.dorm_count==1,"在真实床位停留后恢复精力")
	use_at(u,u.wish_spots[0]);use_at(u,u.admit_spot)
	verify(s.track=="高中","未参加正式高考不能直接升大学")
	s.pending="高考";s.score=500;s.zk_seen=true
	use_at(u,u.admit_spot)
	verify(s.track=="大学" and not u.active,"通过正式成绩选择志愿，实际切换学段")
	u.queue_free();await frames(2)
	var rng:=RandomNumberGenerator.new();rng.seed=48
	s.born=day0-20*366;Story.new_class(s,rng,false,17)
	var uni:=Hub.new();uni.setup(life,false,world.city,Vector3(250,0,420));uni.set_process(false)
	verify(uni.active and uni.parts.size()==3 and uni.mate_actor!=null,"大学真实专业材料、导师与成人同学")
	use_at(uni,uni.major_spots[0]);use_at(uni,uni.choice_spot)
	verify(s.study_path.major=="机械工程","实际专业文件确认")
	var correct:=posmod(day0+int(s.seed),3)
	use_at(uni,uni.project_spots[(correct+1)%3]);use_at(uni,uni.bench_spot)
	verify(s.study_path.projects.is_empty() and uni.job=="","量规核验错误，退件不计学分")
	use_at(uni,uni.project_spots[correct]);use_at(uni,uni.bench_spot)
	verify(uni.phase==2 and uni.specimen.visible and s.study_path.projects.is_empty(),"真实部件送检通过，尚未交导师")
	use_at(uni,uni.bench_spot);use_at(uni,uni.submit_spot)
	verify(s.study_path.projects.get("机械工程",0)==1,"取回真实验收部件并交导师才记学分")
	exam(uni,0)
	verify(s.study_path.certs==["校内英语水平证"],"通过真实英语答卷获得游戏证书")
	exam(uni,2)
	verify(Ledger.grad_ready(s),"实际考研模拟卷达标")
	use_at(uni,uni.confess_spot)
	verify(not Story.dating(s),"相处不足不会强绑恋爱")
	use_at(uni,uni.mate_spot)
	verify(uni.walk_phase==0,"真实同学接受散步邀请")
	for goal in Hub.DATE_GOALS:
		p.global_position=uni.to_global(goal+Vector3.UP*.1)
		for i in 160:uni._walk(.1)
	verify(s.study_path.dates==1 and uni.walk_phase==-1,"真实两处散步点同学到达才记一次")
	verify(not Story.dating(s),"散步不会自动改变感情关系")
	for d in [1,2]:
		world.day_night.date=day0+d
		uni.refresh()
		use_at(uni,uni.mate_spot)
		for goal in Hub.DATE_GOALS:
			p.global_position=uni.to_global(goal+Vector3.UP*.1)
			for i in 160:uni._walk(.1)
	verify(s.study_path.dates==3 and s.partner=="","真实不同日期约会，仍未自动恋爱")
	# 充分熟悉的实际同学夹具：确保此次自愿表白概率达上限并校验同一身份。
	uni.mate_info.f=100
	use_at(uni,uni.confess_spot)
	verify(s.partner==uni.mate_info.n and s.family_play.candidate==s.partner and s.family_play.partner_npc_id==uni.mate_key and not s.married,"自愿成功后同一真实同学接续成年伴侣候选，未自动成家")
	verify(Ledger.valid(s.study_path) and Story.valid(s),"全部实体流程产生合法存档")
	uni.queue_free();await frames(2)
	for major_index in [1,2]:
		var other:=Story.born(321+major_index,day0-20*366)
		other.track="大学";other.track_start=day0-366;other.edu="高中"
		Story.new_class(other,rng,false,17)
		p.life.data.story=other
		world.day_night.date=day0
		var h:=Hub.new();h.setup(life,false,world.city,Vector3(250,0,420));h.set_process(false)
		use_at(h,h.major_spots[major_index]);use_at(h,h.choice_spot)
		var good:int=posmod(day0+int(other.seed),3) if major_index==1 else 1
		verify(h.parts[good].mesh!=null and h.part_labels[good].text.contains(["a+b","a-b","a*b"][good] if major_index==1 else "80/60"),Ledger.MAJORS[major_index]+" 独立专业实体及不同检验内容")
		use_at(h,h.project_spots[(good+1)%3]);use_at(h,h.bench_spot)
		verify(other.study_path.projects.is_empty(),Ledger.MAJORS[major_index]+" 实物核验错件退回")
		use_at(h,h.project_spots[good]);use_at(h,h.bench_spot);use_at(h,h.bench_spot);use_at(h,h.submit_spot)
		verify(other.study_path.projects.get(Ledger.MAJORS[major_index],0)==1,Ledger.MAJORS[major_index]+" 实际送验项目完成")
		if major_index==1:
			exam(h,1);verify(other.study_path.certs==["校内计算机实训证"],"计算机证书独立题组通过才发游戏证")
		h.queue_free();await frames(2)
	print("升学实体：",n,"通过，",fails,"失败")
	quit(0 if fails==0 else 1)
