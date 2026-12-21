extends StaticBody3D
## 每个居民只建一次，调时、换区时根据日程重新定位。碰撞只供互动射线使用。
const Models := preload("res://脚本/街景造型.gd")
var world: Travel
var job: String
var address: String
var activity := ""
var place := ""
var schedule: Array[Dictionary] = []
var body := MeshInstance3D.new()
var limbs: Array[MeshInstance3D] = []
var last_chat := -10000

func setup(travel: Travel, title: String, role: String, room: int, color: Color, height: float) -> void:
	world = travel
	name = title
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
	var parts := Models.walker(color,title.hash()%2 == 0,role)
	body.mesh = parts[0]
	body.scale *= height
	add_child(body)
	for side in [-1,1]:
		for arm in [true,false]:
			var limb := MeshInstance3D.new()
			limb.mesh = parts[1 if arm else 2]
			limb.position = Vector3(side*0.226,1.35,0) if arm else Vector3(side*0.1,0.846,0)
			body.add_child(limb)
			limbs.append(limb)

func plan(begin: float, end: float, site: String, action: String, start: Vector2, finish := Vector2.INF, speed := 1.25, delay := 0.0, once := false) -> void:
	schedule.append({begin=begin,end=end,site=site,action=action,start=start,finish=finish,speed=speed,delay=delay,one_way=once})

func retire() -> void:
	if visible:
		hide()
		collision_layer = 0
		activity = ""
		place = ""

func update(hour: float, seconds: float, nearby: Dictionary, crossing: float, returning: bool) -> void:
	for event in schedule:
		if hour < event.begin or hour >= event.end: continue
		if not nearby.has(event.site): break
		var p: Vector2 = event.start
		var direction := Vector2.DOWN
		var action: String = event.action
		var moving := false
		var fade := 0.0
		if action == "过马路":
			p = p.lerp(event.finish,1-crossing if returning else crossing)
			direction = event.start.direction_to(event.finish)
			if returning: direction *= -1
			moving = crossing > 0 and crossing < 1
			if not moving: action = "等红灯"
		elif event.finish != Vector2.INF:
			var length := p.distance_to(event.finish)
			var distance: float = (seconds+event.delay)*float(event.speed)
			var t := fposmod(distance,length) if event.one_way else pingpong(distance,length)
			if event.one_way:
				# 路段两端短暂淡入淡出，避免人物从门里瞬移到身边。
				fade = 1.0-smoothstep(0,1.4,minf(t,length-t))
			direction = p.direction_to(event.finish)
			p += direction*t
			if not event.one_way and fposmod(distance,2*length) >= length: direction *= -1
			moving = true
		elif action == "等公交": direction = Vector2.LEFT
		elif action in ["吃午饭","买夜宵","购物"]: direction = Vector2.UP
		var site: Transform3D = nearby[event.site]
		var at := site*Vector3(p.x,0,p.y)
		var jumped := not visible or position.distance_squared_to(at)>4
		position = at
		rotation.y = site.basis.get_euler().y+atan2(-direction.x,-direction.y)
		activity = action
		place = event.site
		if not visible:
			show()
		collision_layer = 2 if fade<0.5 else 0
		if body.transparency != fade:
			body.transparency = fade
			for limb in limbs: limb.transparency = fade
		_pose(seconds,moving)
		if jumped: reset_physics_interpolation()
		return
	retire()

func _pose(t: float, moving: bool) -> void:
	var dance := activity == "广场舞"
	var swing := sin(t*6+name.hash()%7)*0.45 if moving else 0.0
	body.position.x = sin(t*3)*0.18 if dance else 0.0
	body.rotation.z = sin(t*3)*0.12 if dance else 0.0
	for i in 4:
		var angle := swing if i in [0,3] else -swing
		var spread := 0.0
		if i%2 == 0:
			if dance:
				var side := -1 if i==0 else 1
				spread = (1.1+sin(t*3)*0.62)*side+cos(t*3)*0.52
				angle = 0.5+sin(t*1.5)*0.45
			elif job == "外卖骑手": angle = 1.12
			elif job == "环卫工人": angle = 0.48+sin(t*4)*0.26
			elif job == "交警": spread = 1.48 if i == 2 else 0.0
			elif activity in ["吃午饭","买夜宵"] and i == 2: angle = 1.45+sin(t*3)*0.74
		elif dance: angle = sin(t*3)*0.24*(-1 if i==1 else 1)
		elif job == "外卖骑手": angle = 0.35
		limbs[i].rotation = Vector3(angle,0,spread)

func prompt() -> String:
	return "和%s聊聊 · %s · %s" % [name,job,activity]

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
		line = "我住在%s，回头见！" % address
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
	world.notice.emit("%s　好感 %d/10　%s" % [name,score,line])

const WORDS := {
	"上学":"早读快开始了，得快点儿！","放学":"作业写完就去打球！","上班":"今天得赶上这班地铁。",
	"下班":"总算下班了，去吃点热乎的。","吃午饭":"这家的烧麦得趁热吃。","等公交":"这趟车早上人可多了。",
	"广场舞":"跟着我，左两步，右两步！","逛街":"前面那排摊子真香。","买夜宵":"再来一串，少放辣！",
	"等红灯":"等绿灯了咱们再走。","过马路":"先过街，回头聊！","送餐":"借过，汤还热着呢！",
	"派件":"包裹送到楼下啦。","清扫":"今早风大，落了一地叶子。","执勤":"过街记得看灯。",
	"看门":"放学时请给孩子们留条路。","出诊":"最近睡得好吗？","出摊":"来看看，刚出锅的！",
	"回家":"到家了，明儿见！","出门":"早啊，今天也得加油。","购物":"给家里带点什么好呢？"
}
