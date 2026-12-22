extends "res://脚本/幼儿道具.gd"
## 走到道具前发起游戏。跑出操场就散队。
var game := ""
var elapsed := 0.0
var ball: MeshInstance3D
var speed := Vector3.ZERO
var rope := Node3D.new()
var jumps := 0
var beat := -1
var found := []
var exercise := -1
var copied := -1
var coach: Label3D
var imitate := 0.0
const FIELD := Vector3(26,.3,5.4)
const CENTER := Vector3(10,.09,5.2)
const MOVES := ["拍手","伸手","跳舞"]
const HIDE := [Vector3(30,.08,10),Vector3(20,.08,12),Vector3(5,.08,12)]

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
		box(self,HIDE[i]+Vector3(0,.44,-.56),Vector3(1.6,.85,.3),PALETTE[i])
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
	jumps = 0
	beat = -1
	for i in kg.kids.size():
		var a = kg.kids[i][0]
		if not owns(i): continue
		kg._acts.erase(a)
		if game=="捉迷藏": kg.act(a,kg._route(a.position,HIDE[i]))
		if game=="跳绳": kg.act(a,kg._route(a.position,CENTER+Vector3((i*2-1)*1.46,0,0)))
	say({"捉迷藏":"找出三个躲在彩墙后面的朋友，找到就碰一下。","追逐":"快跑！别被追上，坚持十五秒！","老鹰抓小鸡":"你是老鹰，绕过鸡妈妈，碰到队尾的小鸡！","跳绳":"站在绳子中间，绳到脚边就跳！","踢球":"把球踢进白色球门！"}[game])

func owns(i: int) -> bool:
	match game:
		"跳绳": return i<2
		"捉迷藏": return i<3 and i not in found
		"老鹰抓小鸡": return i<5
		"追逐","踢球": return i==0
	return false

func interact(i: int) -> bool:
	if game=="捉迷藏" and owns(i) and not kg._acts.has(kg.kids[i][0]):
		found.append(i)
		say("找到"+kg.kids[i][1].n+"！还剩"+str(3-found.size())+"个")
		if found.size()==3: finish("大家都找到了！")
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
				kg.pose_mode(avatar,MOVES[copied%3],2-imitate,life.player.cam.rotation.y,0)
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
	if me.z<1 or me.x<3 or me.x>34:
		stop()
		return
	elapsed += dt
	var first = kg.kids[0][0]
	if game=="捉迷藏":
		for i in 3:
			var child = kg.kids[i][0]
			if i not in found and not kg._acts.has(child):
				kg.pose_mode(child,"蹲哄",elapsed,0,.08)
	match game:
		"追逐":
			run_to(0,me,2.2,dt)
			if elapsed>2 and first.position.distance_to(me)<.65: finish("被追上了，再来一局吧！",false)
			elif elapsed>15: finish("十五秒到了，没被捉住！")
		"老鹰抓小鸡":
			var center := Vector3(17,.08,6.4)
			var d := (me-center).normalized()
			run_to(0,center+d*1.6,2.15,dt)
			for i in range(1,5):
				var ahead: Vector3 = kg.kids[i-1][0].position
				run_to(i,ahead-d*.76,1.95,dt)
			if elapsed<3: return
			if first.position.distance_to(me)<.67: finish("鸡妈妈挡住了你！",false)
			elif kg.kids[4][0].position.distance_to(me)<.8: finish("抓到最后一只小鸡！")
		"跳绳":
			for i in 2:
				var child = kg.kids[i][0]
				if not kg._acts.has(child):
					child.pose(PI/2 if i else -PI/2,0,0,false,false)
					child.reach(i,Vector3(.12,1+.23*sin(elapsed*3.6),-.35))
			if elapsed<3: return
			rope.rotation.x = elapsed*3.6
			var lap := int(elapsed*3.6/TAU)
			if lap!=beat and Vector2(me.x-CENTER.x,me.z-CENTER.z).length()<.9:
				beat = lap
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

