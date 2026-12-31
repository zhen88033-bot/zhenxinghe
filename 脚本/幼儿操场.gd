extends "res://脚本/幼儿道具.gd"
## 走到道具前发起游戏。跑出操场就散队。
var game := ""
var elapsed := 0.0
var ball: MeshInstance3D
var speed := Vector3.ZERO
var rope := Node3D.new()
var jumps := 0
var rope_phase := 0.0
var last_me := Vector3.ZERO
var beat := -1
var found := []
var exercise := -1
var copied := -1
var coach: Label3D
var imitate := 0.0
const FIELD := Vector3(26,.3,5.4)
const CENTER := Vector3(10,.09,5.2)
const MOVES := ["拍手","伸手","跳舞"]
const HIDE := [Vector3(30,.08,10),Vector3(20,.08,12),Vector3(5,.08,12),Vector3(9,.08,9),Vector3(22,.08,6),Vector3(29,.08,4)]
var hiding := []
var seeking := false
var search_index := 0
var hint_time := 0.0
var tail := 4
var guard_time := 0.0
var formed := false
var heading := Vector3.LEFT
var marker: Label3D
var mother: Label3D
var return_pad: MeshInstance3D
const NEST := Vector3(17,.08,6.9)
const SAFE := Vector3(12.6,.08,4.35)
const COLORS := ["红","黄","绿","蓝","紫","白"]

func setup(g) -> void:
	kg = g
	life = g.life
	coach = tag(self,Vector3(18,2.1,4.5),"跟老师做",.18)
	coach.hide()
	for i in 3:
		var at := Vector3(12.6+i*2,.56,3.5)
		var title: String = ["捉迷藏","老鹰抓小鸡","追逐"][i]
		box(self,at,Vector3(1.68,.52,.12),PALETTE[i])
		box(self,at-Vector3.UP*.24,Vector3(.09,.5,.09),"976b47")
		for side in [-1,1]:
			tag(self,at+Vector3.BACK*.08*side,title,.19).rotation.y = PI if side<0 else 0
		item(self,at,Vector3(1.7,.6,.23),"叫上朋友玩"+title,start.bind(title))
	marker = tag(self,Vector3.ZERO,"",.14)
	mother = tag(self,Vector3.ZERO,"鸡妈妈",.14)
	for label in [marker,mother]:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return_pad = box(self,SAFE,Vector3(1.5,.04,1.5),"ffcc55",true)
	for i in HIDE.size():
		var at: Vector3 = HIDE[i]+Vector3(0,.44,-.56)
		box(self,at,Vector3(1.6,.96,.24),PALETTE[i])
		for side in [-1,1]:
			box(self,at+Vector3(.79*side,0,0),Vector3(.09,1.08,.31),"edca92")
			box(self,at+Vector3(.79*side,.55,0),Vector3.ONE*.19,PALETTE[i],true)
			tag(self,at+Vector3(0,0,.13*side),"★",.31).rotation.y = PI if side<0 else 0
	ball = box(self,FIELD,Vector3.ONE*.42,"faf2ce",true)
	for i in 5:
		var dir := Vector3(cos(i*TAU/5),0,sin(i*TAU/5))
		box(ball,dir*.46,Vector3(.25,.48,.25),"25445a",true)
	item(ball,Vector3.ZERO,Vector3(1.3,2.5,1.3),"朝视线方向踢球",kick)
	for z in [4,6.8]: box(self,Vector3(31.5,.75,z),Vector3(.1,1.4,.1),"ffffff")
	box(self,Vector3(31.5,1.45,5.4),Vector3(.1,.1,2.9),"ffffff")
	add_child(rope)
	rope.position = CENTER+Vector3.UP*.65
	for side in [-1,1]:
		var at := CENTER+Vector3(side*1.32,.4,0)
		box(self,at,Vector3(.15,.8,.15),"f39142")
		item(self,at,Vector3(.45,1,.45),"和朋友跳绳 · 走到绳中间起跳",start.bind("跳绳"))
	for i in range(-14,15):
		var f := i/14.0
		box(rope,Vector3(f*1.29,-.62*(1-f*f),0),Vector3.ONE*.12,"ffcb52",true)
	stop()

func stop() -> void:
	for i in kg.kids.size():
		if owns(i):
			kg._acts.erase(kg.kids[i][0])
			kg.kids[i][4].label = "和%s玩" % kg.kids[i][1].n
	marker.hide()
	mother.hide()
	return_pad.hide()
	game = ""
	coach.hide()
	imitate = 0
	speed = Vector3.ZERO
	rope.rotation.x = 0
	ball.position = FIELD
	for k in kg.kids: k[2] = k[0].position
	enable(false)

func start(which: String) -> void:
	stop()
	enable(true)
	game = which
	elapsed = 0
	found.clear()
	seeking = false
	guard_time = 0
	formed = false
	tail = 4
	heading = Vector3.LEFT
	hint_time = 12
	if game=="捉迷藏":
		hiding = range(HIDE.size())
		hiding.shuffle()
		return_pad.show()
	if game=="老鹰抓小鸡":
		marker.show()
		mother.show()
	jumps = 0
	rope_phase = 0
	last_me = here()
	beat = 0
	for i in kg.kids.size():
		var a = kg.kids[i][0]
		if not owns(i): continue
		if kg._acts.has(a):
			for action in kg._acts[a].q:
				if action.has("seat") and action.seat.guest==a: action.seat.guest = null
		kg._acts.erase(a)
		a.rotation = Vector3.ZERO
		if game=="捉迷藏":
			kg.act(a,kg._route(a.position,HIDE[hiding[i]]))
			kg.kids[i][4].label = "找到"+kg.kids[i][1].n
		if game=="老鹰抓小鸡":
			kg.act(a,kg._route(a.position,NEST+Vector3((i-2)*.75,0,0)))
		if game=="跳绳": kg.act(a,kg._route(a.position,CENTER+Vector3((i*2-1)*1.46,0,0)))
	say({"捉迷藏":"找出三个躲在彩墙后面的朋友，找到就碰一下。","追逐":"一个追、一个堵！急转弯甩开他们，坚持十五秒！","老鹰抓小鸡":"你是老鹰，绕过鸡妈妈，碰到队尾的小鸡！","跳绳":"站在绳子中间，绳到脚边就跳！","踢球":"把球踢进白色球门！"}[game])

func owns(i: int) -> bool:
	match game:
		"跳绳": return i<2
		"捉迷藏": return i<3
		"老鹰抓小鸡": return i<5
		"追逐": return i<2
		"踢球": return i==0
	return false

func interact(i: int) -> bool:
	if game in ["老鹰抓小鸡","跳绳","追逐","踢球"] and owns(i): return true
	if game=="捉迷藏" and owns(i):
		if seeking or i in found: return true
		var a = kg.kids[i][0]
		if kg._acts.has(a) or elapsed<4:
			say("还没藏好，数到四再找！")
			return true
		if a.position.distance_to(here())>1.55 or screened(here(),a.position):
			say("绕到彩墙背后，靠近了再找！")
			return true
		found.append(i)
		say("找到"+kg.kids[i][1].n+"！还剩"+str(3-found.size())+"个")
		kg.kids[i][4].label = "已经找到啦"
		kg.act(a,kg._route(a.position,SAFE+Vector3(i-1,0,1.1)))
		if found.size()==3:
			reward("社交")
			seeking = true
			elapsed = 0
			search_index = 0
			hiding.shuffle()
			say("换你藏！八秒内躲到彩墙后，等伙伴离开黄圈，再跑回黄圈！")
		return true
	if game=="早操":
		copy_move()
		return true
	return false

func copy_move() -> void:
	if exercise==copied: return
	copied = exercise
	imitate = 1.95
	reward("运动",.12)
	say("跟上啦！"+MOVES[exercise%3])

func finish(line: String, success := true) -> void:
	if success: reward("运动")
	say(line)
	stop()

func kick() -> void:
	if game!="踢球": start("踢球")
	var d: Vector3 = -kg.global_basis.inverse()*life.player.cam.global_basis.z
	d.y = 0
	speed = d.normalized()*7.5

func run_to(i: int, dest: Vector3, v: float, dt: float) -> void:
	var a = kg.kids[i][0]
	var d: Vector3 = dest-a.position
	d.y = 0
	if d.length()<.12: return
	a.position += d.normalized()*minf(d.length(),v*dt)
	a.position.y = .08
	a.pose(atan2(-d.x,-d.z),0,elapsed*12+i,false,false,false,false,false,Vector3(0,0,-v))

func tick(dt: float) -> void:
	var pe: bool = kg.activity=="早操"
	if pe:
		game = "早操"
		exercise = int(kg.clock/3)
		var m: String = MOVES[exercise%3]
		coach.text = m+" · 对着老师或同伴跟做"
		coach.show()
		if imitate>0:
			imitate -= dt
			var avatar = life.player._avatar
			if life.player.third_person and life.player.velocity.length()<.2:
				kg.pose_mode(avatar,MOVES[copied%3],2-imitate,life.player.facing(),0)
			elif not life.player.third_person:
				life.player.cam.position.y += .05*absf(sin(imitate*4))
		for a in [kg.teacher]+kg.kids.map(func(k): return k[0]):
			if not kg._acts.has(a): kg.pose_mode(a,m,kg.clock,PI if a==kg.teacher else 0,.08)
		return
	coach.hide()
	if kg.activity!="户外": return
	if not visible: enable(true)
	if game=="": return
	var me := here()
	if me.z<1 or me.z>15 or me.x<3 or me.x>34:
		stop()
		return
	elapsed += dt
	var first = kg.kids[0][0]
	if game=="捉迷藏": hide_tick(me,dt)
	match game:
		"追逐":
			var lead := ((me-last_me)/maxf(dt,.001)).limit_length(3.5)
			last_me = me
			run_to(0,me,2.25,dt)
			var cutoff := me+lead*.83
			cutoff.x = clampf(cutoff.x,3.4,33.6)
			cutoff.z = clampf(cutoff.z,1.4,14.6)
			if elapsed>2: run_to(1,cutoff,2.0,dt)
			var second = kg.kids[1][0]
			marker.show()
			marker.text = "追逐   %d 秒" % maxi(0,ceili(15-elapsed))
			marker.position = first.position+Vector3.UP*1.3
			if elapsed>=15: finish("十五秒到了，没被捉住！")
			elif elapsed>2 and (first.position.distance_to(me)<.65 or second.position.distance_to(me)<.65):
				finish("被追上了，下次试试突然转弯！",false)
		"老鹰抓小鸡": eagle_tick(me,dt)
		"跳绳":
			var ready := true
			for i in 2:
				var child = kg.kids[i][0]
				if kg._acts.has(child): ready = false
				if not kg._acts.has(child):
					child.pose(PI/2 if i else -PI/2,0,0,false,false)
					child.reach(i,Vector3(.12,1+.23*sin(rope_phase),-.35))
			if not ready or elapsed<3: return
			rope_phase += dt*minf(5.5,3.6+jumps*.16)
			rope.rotation.x = rope_phase
			var lap := int(rope_phase/TAU)
			if lap!=beat:
				beat = lap
				if Vector2(me.x-CENTER.x,me.z-CENTER.z).length()>=.9:
					jumps = 0
					return
				if me.y>.23:
					jumps += 1
					say("连跳 %d 下！" % jumps)
					reward("运动",.08)
				else:
					jumps = 0
					say("碰绳啦，再试试！")
		"踢球":
			ball.position += speed*dt
			ball.rotate_z(-speed.x*dt*4)
			speed = speed.move_toward(Vector3.ZERO,3.6*dt)
			run_to(0,Vector3(30.7,.08,clampf(ball.position.z,4.1,6.7)),1.7,dt)
			if ball.position.distance_to(first.position)<.54 and speed.x>0: speed.x *= -.7
			if ball.position.x>31.5 and absf(ball.position.z-5.4)<1.4: finish("进球了！")
			elif ball.position.z<2 or ball.position.z>7.8 or ball.position.x>33 or ball.position.x<20: finish("出界，回到开球点。",false)

## 视线是否穿过某块彩墙。正反两面都能躲，藏在墙角露出身子会被看到。
func screened(a: Vector3, b: Vector3) -> bool:
	if absf(a.z-b.z)<.001: return false
	for p in HIDE:
		var t: float = (p.z-.56-a.z)/(b.z-a.z)
		if t>0 and t<1 and absf(lerpf(a.x,b.x,t)-p.x)<.8: return true
	return false

func hide_tick(me: Vector3, dt: float) -> void:
	var first = kg.kids[0][0]
	if not seeking:
		for i in 3:
			var child = kg.kids[i][0]
			if i in found or kg._acts.has(child): continue
			kg.pose_mode(child,"蹲哄",elapsed,0,.08)
			if elapsed>=hint_time:
				hint_time = elapsed+9
				say(kg.kids[i][1].n+"：嘻嘻，我这边有一面"+COLORS[hiding[i]]+"色的墙。")
		return
	marker.show()
	marker.position = SAFE+Vector3.UP*1.4
	if elapsed<8:
		marker.text = "快藏好   %d" % ceili(8-elapsed)
		return
	marker.text = "跑回黄圈"
	if kg._acts.has(first): return
	var seen: bool = first.position.distance_to(me)<5.5 and not screened(me,first.position)
	var dest: Vector3 = HIDE[hiding[search_index]]
	if seen: dest = me
	elif first.position.distance_to(dest)<.35: search_index = (search_index+1)%HIDE.size()
	run_to(0,dest,3.1 if seen else 2.3,dt)
	if seen and first.position.distance_to(me)<.68: finish("被发现啦！下次等他绕过彩墙再跑。",false)
	elif me.distance_to(SAFE)<.78 and first.position.distance_to(SAFE)>1.4: finish("安全到家！大家都没追上你。")
	elif elapsed>42: finish("时间到了，大家回来集合啦。",false)

func eagle_tick(me: Vector3, dt: float) -> void:
	var mom = kg.kids[0][0]
	var last = kg.kids[tail][0]
	mother.position = mom.position+Vector3.UP*1.29
	marker.position = last.position+Vector3.UP*1.24
	marker.text = "队尾  ·  剩 %d 只" % tail
	if not formed:
		for i in 5:
			if kg._acts.has(kg.kids[i][0]):
				marker.text = "排队中"
				return
		formed = true
		guard_time = .8
	var toward := me-NEST
	toward.y = 0
	if toward.length()>.1:
		heading = heading.rotated(Vector3.UP,clampf(heading.signed_angle_to(toward.normalized(),Vector3.UP),-1.7*dt,1.7*dt))
	var side := heading.cross(Vector3.UP)
	run_to(0,NEST+heading*1.57+side*.32*sin(elapsed*2),2.6,dt)
	mom.rotation.y = kg._yaw_to(mom.position,me)
	for arm in 2: mom.reach(arm,Vector3((arm*2-1)*.78,1.26,-.12))
	for i in range(1,5):
		var chick = kg.kids[i][0]
		if i>tail:
			run_to(i,Vector3(13+i*.75,.08,9.6),2.8,dt)
			continue
		var ahead: Vector3 = kg.kids[i-1][0].position
		var follow: Vector3 = (chick.position-ahead).normalized()
		var away := (follow-heading*1.3+side*.25*sin(elapsed*3-i)).normalized()
		run_to(i,ahead+away*.74,2.85,dt)
		chick.rotation.y = kg._yaw_to(chick.position,ahead)
		for arm in 2: chick.reach(arm,Vector3((arm*2-1)*.19,1.12,-.54))
	guard_time -= dt
	if guard_time>0: return
	var attack: Vector3 = me-mom.position
	attack.y = 0
	var behind: Vector3 = kg.kids[1][0].position-mom.position
	behind.y = 0
	if attack.length()<.93 and (attack.length()<.36 or attack.dot(behind.normalized())<.32):
		guard_time = 1.2
		say("鸡妈妈张开翅膀！绕到另一侧再扑。")
	elif last.position.distance_to(me)<.84:
		tail -= 1
		guard_time = 1.25
		Foley.play(last,Foley.RING)
		if tail==0: finish("四只小鸡都抓到了！")
		else: say("抓到了！追新的队尾，还剩 %d 只。" % tail)
