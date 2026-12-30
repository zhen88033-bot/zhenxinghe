extends StaticBody3D
## 网格池仅负责显示。身份证由常走的路段和户号组成，重新加载仍是同一个人。
const Story := preload("res://脚本/人生档案.gd")
const SURNAMES := "陈王吴赵李刘钱胡韩高郭姚杜梁曹徐许马林任"
const FIRST := "文思朝云雨晓清远海若安星欣明舒乐小景子一"
const LAST := "宁涵轩禾川彤瑶林平悦航琪晨宇洋哲青杰然朵"
const ROLES := ["小学生","初中生","高中生","上班族","上班族","退休居民","快递员","店员","护士","街坊"]
const HOBBIES := ["最近在练毛笔字。","我喜欢听戏。","有空就跟朋友打球。","我爱拍傍晚的云。","我在阳台种了几盆花。","我喜欢边走边听歌。"]
var world: Travel
var person_seed := 0
var identity := ""
var title := ""
var job := ""
var activity := ""
var variant := 0
var last_chat := -10000
var hobby := ""
var struck: Callable  # 被玩家的车撞到时交给 街上.gd

func setup(travel: Travel) -> void:
	world = travel
	collision_layer = 0
	collision_mask = 0
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.56,1.8,.5)
	hit.shape = box
	hit.position.y = .9
	add_child(hit)
	visibility_changed.connect(_visibility)
	_visibility()

func _visibility() -> void:
	collision_layer = 2 | DriveVehicle.CROWD_MASK if is_visible_in_tree() and not get_parent().fall else 0

func bumped(v: Vector3, normal: Vector3) -> float:
	return struck.call(v,normal)

func assign(id: String, seed_id: int, action: String) -> void:
	if identity != id: last_chat = -10000
	identity = id
	person_seed = seed_id
	title = SURNAMES[int(seed_id/160000.0)%20]+FIRST[int(seed_id/20.0)%20]+LAST[int(seed_id/400.0)%20]
	variant = int(seed_id/8000.0)%3
	job = ROLES[seed_id%ROLES.size()]
	hobby = HOBBIES[int(seed_id/127.0)%HOBBIES.size()]
	activity = action

static func outing(seed_id: int, hour: float, school: bool, weekend: bool) -> String:
	var t := hour-(int(seed_id/32.0)%19)*.02
	match seed_id%ROLES.size():
		0,1,2:
			if not school: return "找同学玩" if (t>=9 and t<11 or t>=15 and t<18) else ""
			var bell := 15.82+(seed_id%10)*.8
			if t>=6.7 and t<7.6: return "上学"
			return "放学" if t>=bell and t<bell+1 else ""
		3,4:
			if weekend: return "逛街" if t>=10 and t<18 else ""
			if t>=7 and t<8.8: return "上班"
			if t>=11.6 and t<13: return "吃午饭"
			if t>=17 and t<18.6: return "下班"
			return "夜跑" if t>=19 and t<20.5 else ""
		5:
			if t>=5.6 and t<8: return "晨练"
			if t>=8 and t<10: return "买菜"
			if t>=16 and t<18: return "散步"
			return "去跳广场舞" if t>=18 and t<19 else ""
		6: return "派件" if t>=8 and t<18 else ""
		7: return "进货" if t>=6 and t<10 else "收摊回家" if t>=20 and t<23 else ""
		8: return "去值夜班" if t>=21 or t<1 else "下夜班" if t>=5 and t<7 else ""
		_: return "赶早市" if t>=6 and t<9 else "办事" if t>=9 and t<17 else "遛弯" if t>=17 and t<22 else ""

func prompt() -> String:
	return "和%s聊聊 · %s · %s" % [title,job,activity]

func use() -> void:
	if not is_visible_in_tree() or not collision_layer or world.player.riding: return
	var records: Dictionary = world.player.life.data.get_or_add("neighbors",{})
	var record: Dictionary = records.get(identity,{})
	var now := Time.get_ticks_msec()
	var score := int(record.get("score",0))
	var line := "你好，我叫%s，正要%s。" % [title,activity]
	if now-last_chat < 4000: line = hobby
	elif score>0: line = "又碰见啦！上回我在%s，今天要%s。" % [record.action,activity] if record.action!=activity else hobby
	if now-last_chat >= 4000:
		last_chat = now
		score = mini(10,score+1)
		records[identity] = {score=score,action=activity,place="街上"}
	world.notice.emit("%s　好感 %d/10　%s" % [title,score,line])

# 现场人员的交互点和身体分开，交互结束后人还在场。
static func street_body(actor: Node3D) -> void:
	var outside := actor.get_parent()
	var solid := pedestrian_body(actor)
	var sync := func(): solid.collision_layer = DriveVehicle.CROWD_MASK if actor.is_visible_in_tree() and actor.get_parent()==outside else 0
	actor.visibility_changed.connect(sync)
	actor.tree_entered.connect(sync)
	sync.call()

static func pedestrian_body(parent: Node3D) -> StaticBody3D:
	var solid := StaticBody3D.new()
	solid.collision_layer = DriveVehicle.CROWD_MASK
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .27
	capsule.height = 1.72
	hit.shape = capsule
	hit.position.y = .86
	solid.collision_mask = 0
	solid.add_child(hit)
	parent.add_child(solid)
	return solid
