extends StaticBody3D
## 每个居民只建一次，调时、换区时根据日程重新定位。碰撞挡人挡车，也供互动射线使用。
const Models := preload("res://脚本/街景造型.gd")
const Fall := preload("res://脚本/跌倒.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
var fall: Fall
var spot := Vector3.ZERO  # 倒在哪
var lag := Vector3.ZERO   # 爬起来以后离日程上的位置还差多远，快走几步追上
var _dodge := 0.0         # 正从玩家哪一侧绕过去
var world: Travel
var job: String
var address: String
var activity := ""
var place := ""
var schedule: Array[Dictionary] = []
var bag: MeshInstance3D
var body := MeshInstance3D.new()
var limbs: Array[MeshInstance3D] = []
var details: Array[MeshInstance3D] = []
var calendar := "" # 上学日或工作日
var holiday := false
var subject := ""
var hobby := ""
var seated := false
var last_chat := -10000
var npc_id := ""
var npc_room := 0
var npc_group := ""
var npc_profile:Dictionary={}

func register_npc(date:int)->Dictionary:
	var roles:Dictionary={"小学生":[6,11,"小学"],"初中生":[12,14,"初中"],"高中生":[15,17,"高中"],"大学生":[18,22,"本科"],"退休居民":[60,75,"未知"],"教师":[27,57,"本科"],"医生":[30,56,"本科"],"情侣":[21,32,"未知"],"一家三口":[28,43,"未知"],"顾客":[24,50,"未知"],"乘客":[19,59,"未知"]}
	var jr:Array=roles.get(job,[19,59,"未知"])
	var age:=int(jr[0])+posmod(hash(npc_id),int(jr[1])-int(jr[0])+1)
	if job=="一家三口" and body.scale.y<.8:age=7
	var role:=job if not job in ["情侣","一家三口","顾客","乘客","街坊"] else "未确认"
	var md:Dictionary={"name":String(name),"age":age,"job":role,"home":address,"inferred":["age"]}
	if jr[2]!="未知":md.education=jr[2]
	if not npc_group.is_empty():md.group=npc_group
	for pair in [["画","绘画"],["校队","篮球"],["口琴","口琴"],["跑步","运动"],["漫画","漫画"],["数学","读书"]]:
		if hobby.contains(pair[0]):md.interest=pair[1];break
	npc_profile=Npc.resident(world.player.life,npc_id,md,date)
	return npc_profile

func setup(travel: Travel, title: String, role: String, room: int, color: Color, height: float) -> void:
	world = travel
	name = title
	npc_room=room
	npc_id="街坊:%d:%s"%[room,title]
	job = role
	address = "城市的家 %d室" % room
	collision_layer = 0
	collision_mask = 0
	hide()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.62,1.85,0.58)*height
	shape.position.y = box.size.y/2
	shape.shape = box
	add_child(shape)
	var removable := role in ["小学生","初中生","高中生","大学生","上班族"]
	var parts := Models.walker(color,title.hash()%2 == 0,role,Models.DARK,room,removable)
	if removable:
		bag = MeshInstance3D.new()
		var pack := Models.Figure.new()
		pack.pack(Models.bag_color(role,room))
		bag.mesh = pack.mesh()
		details.append(bag)
		body.add_child(bag)
	body.scale *= height
	add_child(body)
	limbs = Models.pedestrian(body,parts)
	for limb in limbs:
		for child in limb.find_children("*","MeshInstance3D",true,false):
			details.append(child)

func plan(begin: float, end: float, site: String, action: String, start: Vector2, finish := Vector2.INF, speed := 1.25, delay := 0.0, once := false) -> void:
	schedule.append({begin=begin,end=end,site=site,action=action,start=start,finish=finish,speed=speed,delay=delay,one_way=once})

# 单程沿折线按游戏时刻求位置，调时、重进街区和读档都落在同一点。
func route(begin: float, end: float, site: String, action: String, points: PackedVector3Array, facing := Vector2.DOWN, sit := false) -> void:
	var length := 0.0
	for i in range(1,points.size()): length += points[i-1].distance_to(points[i])
	schedule.append({begin=begin,end=end,site=site,action=action,points=points,length=length,facing=facing,sit=sit})

func bumped(v: Vector3, _normal: Vector3) -> float:
	if fall: return 1.0
	if v.length()<Fall.SOFT: return 0.0
	fall = Fall.new(v,rotation.y,get_world_3d().direct_space_state,global_position)
	spot = position
	collision_layer = 0
	world.notice.emit("撞倒了%s！快慢下来，等人起来再走" % name)
	return 0.8

# 照着日程走，停不下来，迎面碰上玩家就从旁边让过去，免得把人顶着走。
func _sidestep(at: Vector3, d: Vector3) -> Vector3:
	var rel := at-world.where()
	var along := rel.dot(d)
	if world.player.riding or absf(rel.y)>1.5 or absf(along)>=0.85:
		_dodge = 0
		return at
	var across := d.cross(Vector3.UP)
	var off := rel.dot(across)
	var need := sqrt(0.85*0.85-along*along)
	if _dodge==0: _dodge = 1.0 if off>=0 else -1.0
	return at if absf(off)>=need else at+across*(_dodge*need-off)

func _stagger(at: Vector3) -> Vector3:
	var dt := get_physics_process_delta_time()
	if fall:
		if spot.distance_squared_to(at)>1600: fall = null
		else:
			spot += fall.step(dt,world.get_node("街上").escape(spot,fall))
			if not fall.done(): return spot
			fall = null
			lag = spot-at
	if lag==Vector3.ZERO: return at
	lag = lag.move_toward(Vector3.ZERO,dt*2.2)
	return at+lag

func retire() -> void:
	fall = null
	lag = Vector3.ZERO
	if visible:
		hide()
		collision_layer = 0
		activity = ""
		place = ""

func update(hour: float, seconds: float, nearby: Dictionary, crossing: float, returning: bool) -> void:
	for event in schedule:
		if bool(event.get("holiday",false)) != holiday: continue
		if hour < event.begin or hour >= event.end: continue
		if not nearby.has(event.site): break
		var p: Vector2 = event.get("start",Vector2.ZERO)
		var y := 0.0
		var direction := Vector2.DOWN
		var action: String = event.action
		# 身体状态和个人兴趣改变非必要的休闲节奏，不改变固定上学/工作/过街路线。
		var leisure_walk:bool=action in ["跑步","晨练"] and not npc_profile.is_empty() and (npc_profile.health<55 or npc_profile.mood<25)
		if leisure_walk:action="散步"
		var moving := false
		var fade := 0.0
		seated = event.get("sit",false)
		subject = ""
		if action == "上课":
			subject = ["语文","数学","英语","科学" if job=="小学生" else "物理","历史"][posmod(world.day_night.date+int(event.begin*10)+int(event.get("class_id",0)),5)]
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
		var site: Transform3D = nearby[event.site]
		var at := site*Vector3(p.x,y,p.y)
		var yaw := site.basis.get_euler().y+atan2(-direction.x,-direction.y)
		if moving: at = _sidestep(at,Vector3(-sin(yaw),0,-cos(yaw)))
		if fall or lag!=Vector3.ZERO: at = _stagger(at)
		var jumped := not visible or position.distance_squared_to(at)>4
		position = at
		rotation.y = yaw if not fall else lerp_angle(rotation.y,fall.facing,0.3)
		activity = action
		place = event.site
		if not visible:
			show()
		collision_layer = 2 | DriveVehicle.CROWD_MASK if fade<0.5 and not fall else 0
		if body.transparency != fade:
			body.transparency = fade
			for limb in limbs: limb.transparency = fade
			for part in details: part.transparency = fade
		if bag: bag.visible = not seated and activity!="办公"
		_pose(seconds,moving and (world.day_night.running or not (event.has("points") or event.one_way)))
		if fall:
			body.rotation.x = fall.lean()
			body.position.y = fall.lift()
			fall.sprawl(limbs)
		if jumped: reset_physics_interpolation()
		return
	retire()

func _pose(t: float, moving: bool) -> void:
	var dance := activity == "广场舞"
	var beat := t*3
	var phase := t*(9.0 if activity=="跑步" else 4.5 if job=="退休居民" else 6.0)+name.hash()%7
	if job == "外卖骑手":
		for i in 4: limbs[i].rotation.x = 1.12 if i%2 == 0 else .35
		return
	var drop := Models.walk_cycle(limbs,beat if dance else phase,.56 if dance else 1.0 if moving else 0.0)
	body.position = Vector3(sin(beat)*.14 if dance else 0.0,-drop*body.scale.y,0)
	for i in [1,3]: limbs[i].position.y += drop
	body.rotation.x = 0
	body.rotation.z = sin(beat)*.09 if dance else 0.0
	for i in [0,2]:
		var arm := limbs[i]
		var elbow := arm.get_child(0) as Node3D
		var side: int = i-1
		if seated:
			var thigh := limbs[i+1]
			thigh.rotation.x = PI/2
			thigh.get_child(0).rotation.x = -PI/2
			body.position.y = .52-.846*body.scale.y
			arm.rotation.x = .66+.05*sin(phase)
			elbow.rotation.x = 1.04+.12*cos(phase)
			if activity=="午休":
				body.rotation.x = -.28
				arm.rotation.x = .85
				elbow.rotation.x = 1.56
			elif activity=="吃午饭" and i==2:
				elbow.rotation.x += 1.23*smoothstep(-.5,.75,sin(beat))
			elif activity=="上课" and i==2 and fposmod(t+name.hash()%17,28)<2:
				arm.rotation.x = 2.66
				elbow.rotation.x = .44
		elif activity == "办公":
			arm.rotation.x = .42
			elbow.rotation.x = 1.12+.12*sin(phase+side)
		elif activity == "晨练":
			arm.rotation.z = side*(1.2+.96*sin(t*1.8))
		elif activity == "讲课" and i==2:
			arm.rotation.x = 1.24+.5*sin(t*2)
		elif dance:
			arm.rotation.z = (1.1+sin(beat)*.62)*side+cos(beat)*.52
			arm.rotation.x = .5+sin(beat*.5)*.45
			elbow.rotation.x = .46+.31*cos(beat)
		elif job == "环卫工人":
			arm.rotation = Vector3(.28+.14*sin(t*4),0,-.74 if i==0 else .07)
			elbow.rotation.x = .56
		elif job == "交警" and i == 2:
			arm.rotation = Vector3(0,0,1.48)
			elbow.rotation.x = .18+.16*sin(beat)
		elif activity in ["吃午饭","买夜宵"] and i == 2:
			var bite := smoothstep(-.5,.75,sin(beat))
			arm.rotation = Vector3(.43+.59*bite,0,-.29)
			elbow.rotation.x = .93+1.31*bite
		elif not moving:
			arm.rotation.x += .04*sin(t*2+name.hash()%7)
		if i == 2 and not moving and not dance and Time.get_ticks_msec()-last_chat < 1600:
			var wave := (Time.get_ticks_msec()-last_chat)*.001
			var amount := smoothstep(0,.24,wave)*(1-smoothstep(1.24,1.6,wave))
			arm.rotation.z = lerpf(arm.rotation.z,1.98,amount)
			elbow.rotation.z = (.88+.33*sin(wave*13))*amount
		else:
			elbow.rotation.z = 0

func prompt() -> String:
	return "和%s聊聊 · %s · %s" % [name,job,activity+(" · "+subject if subject else "")]

func use() -> void:
	if not is_visible_in_tree() or not collision_layer or world.player.riding: return
	var records: Dictionary = world.player.life.data.get_or_add("neighbors",{})
	var old: Dictionary = records.get(name,{})
	var now := Time.get_ticks_msec()
	var score := int(old.get("score",0))
	var line: String = WORDS.get(activity,"今天过得怎么样？")
	if old.is_empty():
		line = "我叫%s，%s" % [name,line]
	elif now-last_chat < 4000:
		line = hobby if hobby else "我住在%s，回头见！" % address
	elif old.place != place or old.action != activity:
		line = "上回在%s见你时，我正%s呢。" % [old.place,old.action]
	elif score >= 3:
		line = "老朋友，改天来%s坐坐吧！" % address
	else:
		line = "又见面啦！"+line
	if old.is_empty() or now-last_chat >= 4000:
		score = mini(10,score+1)
		records[name] = {score=score,place=place,action=activity}
		last_chat = now
	if npc_profile.is_empty():register_npc(world.day_night.date)
	if not npc_profile.is_empty():
		Npc.encounter(world.player.life,npc_profile,world.day_night.date,place,activity,"邻居")
		if score>=1:
			var personal:=Npc.personal_line(world.player.life,npc_profile,world.day_night.date)
			if not personal.is_empty():line+="　"+personal
	world.notice.emit("%s　好感 %d/10　%s" % [name,score,line])

const WORDS := {
	"上课":"嘘，老师刚讲到这儿。","课间":"终于下课啦，起来活动一下！","自习":"还差两道题就写完啦。","午休":"趴一会儿，下午还有课。","讲课":"有问题下课来问我。","办公":"正在整理今天的登记单。","晨练":"一起伸伸肩膀吧。","散步":"走慢点，看看沿路的花。","跑步":"再跑一圈就回家！","遛弯":"吃完饭出来消消食。",
	"上学":"早读快开始了，得快点儿！","放学":"作业写完就去打球！","上班":"今天得赶上这班地铁。",
	"下班":"总算下班了，去吃点热乎的。","吃午饭":"这家的烧麦得趁热吃。","等公交":"这趟车早上人可多了。",
	"广场舞":"跟着我，左两步，右两步！","逛街":"前面那排摊子真香。","买夜宵":"再来一串，少放辣！",
	"等红灯":"等绿灯了咱们再走。","过马路":"先过街，回头聊！","送餐":"借过，汤还热着呢！",
	"派件":"包裹送到楼下啦。","清扫":"今早风大，落了一地叶子。","执勤":"过街记得看灯。",
	"看门":"放学时请给孩子们留条路。","出诊":"最近睡得好吗？","出摊":"来看看，刚出锅的！",
	"回家":"到家了，明儿见！","出门":"早啊，今天也得加油。","购物":"给家里带点什么好呢？"
}
