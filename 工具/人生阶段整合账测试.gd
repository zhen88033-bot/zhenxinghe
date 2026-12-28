extends SceneTree
const Story:=preload("res://脚本/人生档案.gd")
const Flow:=preload("res://脚本/人生时间.gd")
const Early:=preload("res://脚本/童年活动账.gd")
const School:=preload("res://脚本/校园成长账.gd")
const Study:=preload("res://脚本/人生升学账.gd")
const Family:=preload("res://脚本/人生家庭账.gd")
const Career:=preload("res://脚本/人生职业账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Trip:=preload("res://脚本/人生旅行账.gd")
const Survival:=preload("res://脚本/生存.gd")
var count:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	print("通过 " if ok else "失败 ",msg)
	count+=1
	if not ok:failed+=1
func run()->void:
	var d:=DayNight.day_of(2027,9,7)
	var s:=Story.born(42,d-int(22*365.25));s.track="大学";s.track_start=d-3*365;s.edu="高中"
	Flow.choose(s,Flow.DAILY)
	for i in 3:Early.record(s,"学词",s.born+280+i,"妈妈")
	School.record(s,s.born+7*365,"小学班务")
	School.record(s,s.born+13*365,"初中好友互助")
	check("语言表达" in s.early_play.interests and School.count(s,"小学班务")==1 and School.count(s,"初中好友互助")==1,"童年兴趣与校园成长延续到成人档案")
	check(Study.major(s,d,"计算机") and Study.project(s,d,"计算机") and Study.project(s,d+1,"计算机"),"不同日期亲手完成真实专业项目")
	s.skills["数学"]=60.0;s.skills["手艺"]=35.0
	check(Study.exam(s,d+1,"校内计算机实训证",8,10),"游戏内实训考核")
	check(Career.qualification(s,"机房技术员")=="","实际计算机项目加游戏内证书成为真实试工资格")
	check(Study.exam(s,d+2,"考研模拟",8,10),"考研准备已记账")
	for key in Story.SUBJECTS:s.skills[key]=40.0
	s.pending="大学毕业"
	var grad:=Story.choices(s,d+2).filter(func(v):return v[1]=="研究生")
	check(grad.size()==1 and grad[0][2],"实际考研模拟达标可走研究生选项")
	s.pending=""
	var hs:=Story.born(97,d-int(16.5*365.25));hs.track="高中";hs.track_start=d-365
	check(Study.select_electives(hs,d,["物理","生物","地理"]),"真实选科卡保存")
	check(Story.course_of(hs,"理科",d,0)=="物理" and Story.course_of(hs,"理科",d,1)=="生物" and Story.course_of(hs,"文科",d,5)=="地理","实际高中课表读取真实选科")
	Trip.record(s,d,"铁路","枕川东站")
	var data:Dictionary=Survival.INITIAL.duplicate(true);data.story=s
	check(Survival.valid(data),"兼容完整世界存档中的童年、时间、校园、升学与真实旅行字段")
	for key in ["early_play","school_growth","study_path","time_flow","travel_life"]:
		var bad:=data.duplicate(true);bad.story[key]=123
		check(not Survival.valid(bad),"存档拒绝畸形 "+key)
	var old:=Story.born(45,d-int(68*365.25));old.track="退休";old.married=true;old.partner="故人";old.kids=1
	var f:=Family.ensure(old,d);f.children[0].born=d-int(32*365.25)
	var q:=Family.companion(old,0,d)
	Family.companion_seen(old,0,d);Family.companion_seen(old,0,d+7)
	check(Family.record_union(old,0,q.decision),"自主成年子女家庭选择")
	var grand:=Family.grand_arrival(old,0,q.due,true)
	old.alive=false
	var next:=Story.inherit_child(old,0,q.due+365)
	check(next.married and next.partner==q.name and next.kids==1,"继承自动保留真实已有的子女家庭")
	check(Npc.partner_id(next)=="life:%d:%d"%[q.seed,q.born] and next.family_play.children[0].seed==grand.seed,"继承后配偶和孙辈稳定身份不中断")
	check(Story.valid(next) and not next.has("career") and not next.has("early_play"),"下一位玩家不会继承上一代职业资历和童年个人经历")
	print("STAGE INTEGRATION ",count-failed," / ",count," passed")
	quit(failed)
