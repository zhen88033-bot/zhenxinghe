extends RefCounted
## 固定街坊名册。只保存路线、档案引用和当前任务，不持有模型或物理资源。
const Festival := preload("res://脚本/社区节日活动.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
var name: String
var color: Color
var height: float
var actor: StaticBody3D
var visible: bool:
	get: return is_instance_valid(actor) and actor.visible
var activity: String:
	get: return actor.activity if visible else ""
var global_position: Vector3:
	get: return actor.global_position if visible else Vector3.INF
var event := {}
var source := "日程推演"
var age := 0
var at := Vector3.ZERO
var yaw := 0.0
var moving := false
var fade := 0.0
var action := ""
var priority := INF
var world: Travel
var job: String
var address: String
var schedule: Array[Dictionary] = []
var calendar := ""
var hobby := ""
var last_chat := -10000
var npc_id := ""
var npc_room := 0
var npc_group := ""
var npc_profile:Dictionary={}

func register_npc(date:int)->Dictionary:
	# 读档时只重绑已有资料，避免把人生系统已更新的住址或职业写回初始值。
	npc_profile = Npc.get_(world.player.life,"居民:"+npc_id)
	if not npc_profile.is_empty():
		address = npc_profile.home
		return npc_profile
	address = "城市的家 %d室" % npc_room
	var roles:Dictionary={"小学生":[6,11,"小学"],"初中生":[12,14,"初中"],"高中生":[15,17,"高中"],"大学生":[18,22,"本科"],"退休居民":[60,75,"未知"],"教师":[27,57,"本科"],"医生":[30,56,"本科"],"情侣":[21,32,"未知"],"一家三口":[28,43,"未知"],"顾客":[24,50,"未知"],"乘客":[19,59,"未知"]}
	var jr:Array=roles.get(job,[19,59,"未知"])
	var initial_age:=int(jr[0])+posmod(hash(npc_id),int(jr[1])-int(jr[0])+1)
	if job=="一家三口" and height<.8:initial_age=7
	var role:=job if not job in ["情侣","一家三口","顾客","乘客","街坊"] else "未确认"
	var md:Dictionary={"name":String(name),"age":initial_age,"job":role,"home":address,"inferred":["age"]}
	if jr[2]!="未知":md.education=jr[2]
	if not npc_group.is_empty():md.group=npc_group
	for pair in [["画","绘画"],["校队","篮球"],["口琴","口琴"],["跑步","运动"],["漫画","漫画"],["数学","读书"]]:
		if hobby.contains(pair[0]):md.interest=pair[1];break
	npc_profile=Npc.resident(world.player.life,npc_id,md,date)
	return npc_profile

func setup(travel: Travel, title: String, role: String, room: int, coat: Color, size: float) -> void:
	world = travel
	color = coat
	height = size
	name = title
	npc_room=room
	npc_id="街坊:%d:%s"%[room,title]
	job = role
	address = "城市的家 %d室" % room

func plan(begin: float, end: float, site: String, action: String, start: Vector2, finish := Vector2.INF, speed := 1.25, delay := 0.0, once := false) -> void:
	var extent := maxf(start.length(),finish.length() if finish.is_finite() else 0.0)
	schedule.append({extent=extent,begin=begin,end=end,site=site,action=action,start=start,finish=finish,speed=speed,delay=delay,one_way=once})

# 单程沿折线按游戏时刻求位置，调时、重进街区和读档都落在同一点。
func route(begin: float, end: float, site: String, action: String, points: PackedVector3Array, facing := Vector2.DOWN, sit := false) -> void:
	var length := 0.0
	for i in range(1,points.size()): length += points[i-1].distance_to(points[i])
	var extent := 0.0
	for point in points: extent = maxf(extent,point.length())
	schedule.append({extent=extent,begin=begin,end=end,site=site,action=action,points=points,length=length,facing=facing,sit=sit})


# 直接定位目标日期的半开区间，不回放漏掉的小时。空档只做数据推演。
func select_task(day: int, hour: float, off: bool, hosting: bool, hidden: bool) -> float:
	event = {}
	action = ""
	age = Npc.Book.age_at(npc_profile,day) if not npc_profile.is_empty() else 0
	if hidden or not npc_profile.get("alive",true): return 24.0
	if hosting:
		var point := Festival.OFFSET + Festival.HOST
		event = {extent=point.length(),site="星华广场",action="节日主持",start=Vector2(point.x,point.z),finish=Vector2.INF}
		action = event.action
		return 24.0
	# 已改行的角色不继续扮演原岗位。未绑定新岗位时仅保留休闲时段。
	var changed_job: bool = npc_profile.get("job",job) not in [job,"未确认"]
	if changed_job: off = true
	var next := 24.0
	for item in schedule:
		if bool(item.get("holiday",false)) != off: continue
		if hour < item.begin:
			next = minf(next,item.begin)
		elif hour < item.end:
			event = item
			action = item.action
			if action == "自由活动":
				var traits: Dictionary = npc_profile.get("traits",{})
				var sociable := int(traits.get("外向",50)) + posmod(hash([npc_id,day]),17)-8 >= 55
				if npc_profile.get("health",90)<55 or npc_profile.get("mood",70)<25:
					action = "歇脚"
				elif age < 18 and ("篮球" in npc_profile.get("interests",[]) or sociable):
					action = "原地小跳"
				elif age >= 60 or job=="退休居民":
					action = "舒展筋骨" if sociable or "运动" in npc_profile.get("interests",[]) else "远眺"
				else:
					action = "活动肩膀" if sociable else "远眺"
			return minf(next,item.end)
	var habits: Dictionary = npc_profile.get("habits",{})
	if hour < habits.get("rise",7) or hour >= habits.get("sleep",22):
		action = "睡觉"
	elif job=="大学生" and not off and hour>=8 and hour<16:
		action = "校内学习"
	elif hour >= 12 and hour < 13:
		action = "午饭"
	else:
		action = "居家休息" if age>=60 or job=="退休居民" else "自由安排"
	return next

# 同一套取样供距离筛选和真实演员使用。折线按游戏时间，过街跟红绿灯。
func sample(hour: float, seconds: float, site: Transform3D, crossing: float, returning: bool) -> void:
	var p: Vector2 = event.get("start",Vector2.ZERO)
	var y := 0.0
	var direction := Vector2.DOWN
	if event.action != "自由活动": action = event.action
	# 身体状态和个人兴趣改变非必要的休闲节奏，不改变固定上学/工作/过街路线。
	var leisure_walk:bool=action in ["跑步","晨练"] and not npc_profile.is_empty() and (npc_profile.health<55 or npc_profile.mood<25)
	if leisure_walk:action="散步"
	moving = false
	fade = 0.0
	if event.has("points"):
		var points: PackedVector3Array = event.points
		var remain: float = event.length*(hour-event.begin)/(event.end-event.begin)
		var point := points[0]
		direction = event.facing
		for i in range(1,points.size()):
			var segment := points[i]-points[i-1]
			var length := segment.length()
			if remain <= length:
				point = points[i-1].move_toward(points[i],remain)
				direction = Vector2(segment.x,segment.z)
				moving = true
				break
			remain -= length
		p = Vector2(point.x,point.z)
		y = point.y
	elif action == "过马路":
		p = p.lerp(event.finish,1-crossing if returning else crossing)
		direction = event.start.direction_to(event.finish)
		if returning: direction *= -1
		moving = crossing > 0 and crossing < 1
		if not moving: action = "等红灯"
	elif event.finish != Vector2.INF:
		var length := p.distance_to(event.finish)
		var pace:=1.0
		if not npc_profile.is_empty() and action in ["跑步","散步","晨练","遛弯"]:
			pace=0.55 if leisure_walk else (0.86+.045*float(npc_profile.habits.exercise)+(0.08 if "运动" in npc_profile.interests else 0.0))
		var distance: float = (seconds+event.delay)*float(event.speed)*pace
		var t := pingpong(distance,length)
		if event.one_way:
			t = length*clampf((hour-event.begin)/(event.end-event.begin),0,1)
			fade = 1.0-smoothstep(0,0.7,minf(t,length-t))
		direction = p.direction_to(event.finish)
		p += direction*t
		if not event.one_way and fposmod(distance,2*length) >= length: direction *= -1
		moving = true
	elif action == "等公交": direction = Vector2.LEFT if event.start.x>0 else Vector2.RIGHT
	elif action in ["吃午饭","买夜宵","购物"]: direction = Vector2.UP
	at = site*Vector3(p.x,y,p.y)
	yaw = site.basis.get_euler().y+atan2(-direction.x,-direction.y)
