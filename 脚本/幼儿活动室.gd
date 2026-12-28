extends "res://脚本/幼儿道具.gd"

const PINYIN := [["mā 妈","m","n","b"],["bā 八","b","p","d"],["dà 大","d","t","b"],["pá 爬","p","b","m"],["nǐ 你","n","l","m"]]
var puzzle := preload("res://脚本/幼儿拼图.gd").new()
var workshop := preload("res://脚本/幼儿工坊.gd").new()
var board: Label3D
var heading: Label3D
var cards := []
var answers := Node3D.new()
var trays := Node3D.new()
var seat
var seated := false
var sitting_at := Vector3.ZERO
var hand_time := 0.0
var next_play := 0.0
var count_beads := Node3D.new()
var cots := Node3D.new()
var foods := []
var prompt_id := -1
var correct := 0
var solved := false
var lesson := false
var fidget
var shared := false
var mark: Label3D
var next_patrol := 0.0
var stars := Node3D.new()
var dream_time := 0.0

func setup(g) -> void:
	kg = g
	life = g.life
	add_child(workshop)
	workshop.setup(g)
	add_child(puzzle)
	puzzle.setup(g)
	add_child(cots)
	add_child(answers)
	add_child(trays)
	add_child(count_beads)
	add_child(stars)
	for i in range(5,9):
		var p := cot(i)
		box(cots,p-Vector3.UP*.075,Vector3(.74,.15,1.86),"8dbdc6")
		box(cots,p+Vector3(0,.04,-.68),Vector3(.62,.12,.4),"fff4ce",true)
	var x: float = kg.room_x
	# 后墙的数数列车，车厢从左到右唱数，给算术课作参照。
	for i in 10:
		var at := Vector3(x+(i-4.5)*.66,2.99+.08*cos(i*.66),-13.62)
		box(self,at,Vector3(.57,.43,.085),PALETTE[i%5])
		tag(self,at+Vector3.BACK*.055,str(i+1),.245)
		for side in [-1,1]:
			box(self,at+Vector3(.16*side,-.24,0),Vector3(.14,.14,.07),"384361",true)
	for side in [-1,1]:
		box(self,Vector3(x+side*4.86,.55,-8.9),Vector3(.055,.88,9.6),"a9d3c6")
		box(self,Vector3(x+side*4.82,1,-8.9),Vector3(.08,.08,9.6),"ecb26e")
		for j in 3:
			var pos := Vector3(x+side*3.47+(j-1)*.53,1.43,-13.62)
			box(self,pos,Vector3(.48,.68,.055),"fff2cc")
			tag(self,pos+Vector3.BACK*.05,["a","o","e"][j] if side<0 else ["i","u","ü"][j],.32).modulate = Color(PALETTE[j])
	var b := Vector3(x,1.58,-13.53)
	box(self,b,Vector3(4.52,1.83,.09),"b48251")
	box(self,b+Vector3.BACK*.06,Vector3(4.36,1.69,.05),"236458")
	heading = tag(self,b+Vector3(0,.57,.1),"",.22)
	heading.modulate = Color("ffe28a")
	board = tag(self,b+Vector3(0,-.14,.1),"",.255)
	mark = tag(self,b+Vector3(0,.57,.12),"",.22)
	mark.modulate = Color("ffe28a")
	for i in 3:
		var p := Vector3(x+(i-1)*.48,.68,-11.42)
		box(answers,p,Vector3(.42,.38,.07),PALETTE[i])
		box(answers,p-Vector3.UP*.38,Vector3(.05,.68,.05),"d2a16b")
		var label := tag(answers,p+Vector3.BACK*.05,"",.23)
		cards.append([label,item(self,p,Vector3(.44,.45,.15),"回答",answer.bind(i))])
	var desk := Vector3(x-2.6,.72,-6.72)
	seat = item(self,Vector3(x-2.99,.46,-7.1),Vector3(.39,.22,.4),"坐下来听课 · 移动起身",sit)
	for i in 10:
		var pos: Vector3 = kg._table_seat(i)[0]
		pos.z = (-6.4 if pos.z>-7.8 else -9.2)+(.26 if kg._table_seat(i)[1]==0 else -.26)
		pos.y = .66
		box(trays,pos,Vector3(.35,.045,.23),"deeff0")
		for j in 3: box(trays,pos+Vector3((j-1)*.1,.055,0),Vector3.ONE*.095,["fff0bc","ea904a","73ad64"][j],true)
	# 我的桌上也放一套可拿起的答案卡，不必跑到黑板前。
	for i in 3:
		var pos := desk+Vector3((i-1)*.25-.31,.02,.06)
		box(answers,pos,Vector3(.226,.19,.04),PALETTE[i]).rotation.y = PI
		var l := tag(answers,pos-Vector3.BACK*.03,"",.135)
		l.rotation.y = PI
		cards.append([l,item(self,pos,Vector3(.23,.21,.08),"举手",answer.bind(i))])
	for i in 2:
		var p := desk+Vector3((i-.5)*.63,0,0)
		var food := box(self,p,Vector3(.37,.13,.23),"fff4bf" if i==0 else "ee8b40",true)
		foods.append([food,item(self,p,Vector3(.45,.2,.26),"吃馒头" if i==0 else "吃鸡蛋",eat.bind(i))])
	fidget = item(self,desk+Vector3(.38,0,.08),Vector3(.53,.21,.31),"摆弄桌上的积木",wiggle)
	for i in 9:
		var p: Vector3 = kg._bed(0)+Vector3(randf_range(-.68,.68),randf_range(.6,1.4),randf_range(-.7,.7))
		tag(stars,p,"★",.13).modulate = Color("ffda72")
	stars.hide()

func cot(i: int) -> Vector3:
	return Vector3(kg.room_x+(-4.28 if i%2 else 4.28),.26,-9.75+(i-5)/2*3.15)

func disable() -> void:
	stand()
	enable(false)
	workshop.enable(false)
	puzzle.enable(false)

func change() -> void:
	stand()
	enable(true)
	next_play = 4
	var a: String = kg.activity
	lesson = a in ["数学","语文"]
	shared = false
	prompt_id = -1
	next_patrol = 7
	workshop.enable(a not in ["午睡","等家长","六一"])
	workshop.reset_role()
	puzzle.reset_game()
	puzzle.enable(a in ["入园","画画","户外"])
	cots.visible = a=="午睡"
	mark.text = ""
	fidget.collision_layer = 2 if lesson else 0
	heading.visible = not lesson
	answers.visible = lesson
	seat.collision_layer = 2 if lesson else 0
	trays.visible = a=="午饭"
	for i in 4: trays.get_child(i).show()
	count_beads.visible = a=="数学"
	for row in cards:
		row[0].visible = lesson
		row[1].collision_layer = 2 if lesson else 0
	for row in foods:
		row[0].visible = a=="早饭"
		row[1].collision_layer = 2 if row[0].visible else 0
	heading.text = kg.class_name_text()+"    ·    "+a
	board.text = "左边搭积木、过家家\n右边画画、翻收藏册"
	if lesson: ask(0)

func ask(n: int) -> void:
	prompt_id = n
	solved = false
	correct = (life.day.date+n)%3
	var opts := []
	if kg.activity=="数学":
		var a: int = 1+(life.day.date+n)%4
		var b: int = 1+n%3
		var minus := n%2==1 and a>=b
		var total := a-b if minus else a+b
		for child in count_beads.get_children(): child.queue_free()
		for j in a+(0 if minus else b):
			var col := "f8ca59" if j<(total if minus else a) else ("516f67" if minus else "f78b69")
			box(count_beads,Vector3(kg.room_x+(j-3)*.22,1.08,-13.38),Vector3.ONE*.165,col,true)
		board.text = ("拿走几个，数剩下的" if minus else "把两堆合起来数")+"\n%d  %s  %d  =  ？" % [a,"−" if minus else "+",b]
		opts = [str(total),str(total+1),str(total+2 if total==0 else total-1)]
	else:
		var q: Array = PINYIN[(life.day.date+n)%PINYIN.size()]
		board.text = "跟我读  "+q[0]+"\n开头的声母是什么？"
		opts = q.slice(1)
	for i in cards.size():
		cards[i][0].text = opts[(i-correct+3)%3]
		cards[i][1].label = "举手回答 "+cards[i][0].text
	mark.text = kg.teacher_name()+"  ·  "+kg.activity+"  ·  "+kg.class_name_text()

func answer(i: int) -> void:
	if solved or not lesson: return
	hand_time = 1.6
	if i%3!=correct:
		say(kg.teacher_name()+"：再听一遍，试试另一张卡片。")
		return
	solved = true
	reward(kg.activity,.45)
	mark.text = "答对啦！  ★"
	kg.act(kg.teacher,[{"m":"拍手","d":1.8,"yaw":PI}])
	say("老师：对啦，是 "+cards[i][0].text+"！")

func sit() -> void:
	if seated:
		stand()
		return
	var p: Player = life.player
	sitting_at = kg.to_global(Vector3(kg.room_x-2.99,.41,-7.1))
	p.global_position = sitting_at
	seated = true
	seat.label = "起身"
	p.look_to(kg.global_rotation.y-.5,.05)

func stand() -> void:
	if not seated: return
	seated = false
	seat.label = "坐下来听课 · 移动起身"
	life.player.cam.position.y = life.player._cam_y

func wiggle() -> void:
	var a = kg.kids[0][0]
	a.head.rotation.y = .6
	var bead := box(self,Vector3(kg.room_x-2.85,.72,-6.7),Vector3.ONE*.13,PALETTE[randi()%4])
	var t := create_tween()
	t.tween_property(bead,"position:x",kg.room_x-2.18,.7)
	t.tween_callback(bead.queue_free)
	if kg.teacher.position.distance_to(here()) < 5: say("老师：小手放好，仔细听。")

func eat(i: int) -> void:
	if kg._ate: return
	kg._eat()
	Foley.play(life.player, Foley.PLATE)
	for row in foods:
		row[0].hide()
		row[1].collision_layer = 0
	say("早餐吃了"+["馒头","鸡蛋"][i])

func share(i: int) -> void:
	if shared: return
	shared = true
	Foley.play(life.player, Foley.BAG)
	var p: Vector3 = kg.kids[i][0].position
	var food := box(self,p+Vector3.UP*.68,Vector3(.2,.12,.18),"f29749",true)
	var t := create_tween()
	t.tween_property(food,"scale",Vector3.ONE*.01,2)
	t.tween_callback(food.queue_free)

func dream() -> void:
	stars.show()
	dream_time = 7

func interact(i: int) -> bool:
	return workshop.visible and workshop.interact(i)

func tick(dt: float) -> void:
	var t: float = kg.clock
	var player: Player = life.player
	if seated and (not lesson or player.global_position.distance_to(sitting_at)>.18 or player.velocity.length()>.2):
		stand()
	hand_time -= dt
	if seated and not player.third_person:
		player.cam.position.y = player._cam_y*.72
	if player.third_person and (seated or hand_time>0) and not player.locked:
		var a = player._avatar
		if seated:
			a.sit(player.facing(),.05,1 if hand_time>0 else -1)
			a.position.y = .06-.83*a.scale.y
		elif hand_time>0: a.reach(1,Vector3(.3,1.92,-.1))
	if dream_time>0:
		dream_time -= dt
		stars.position.y = .12*sin(t*2)
		if dream_time<=0: stars.hide()
	if workshop.visible: workshop.tick()
	if puzzle.visible: puzzle.tick(dt)
	if lesson and int(t/16)!=prompt_id: ask(int(t/16))
	if kg.activity=="午饭":
		for i in 4: trays.get_child(i).visible = not kg._ate and (i!=3 or not shared)
		for k in kg.kids:
			if k[5]!=kg._grab: k[4].label = ("分一口午饭给" if not shared and not kg._ate else "和同桌聊天 · ")+k[1].n
	if kg.activity in ["午睡","六一","等家长","早操"]: return
	var teacher = kg.teacher
	if not kg._acts.has(teacher):
		if lesson:
			teacher.position.x = kg.room_x+1.45*sin(t*.55)
			teacher.pose(PI+.35*cos(t),0,t*5,false,false,false,false,false,Vector3(.55*cos(t*.55),0,0))
			teacher.reach(0,Vector3(-.45,1.44+.3*sin(t*2),-.3))
			teacher.head.rotation.y = .34*sin(t)
			if not solved and fmod(t,16)>13:
				mark.text = kg.kids[prompt_id%kg.kids.size()][1].n+"：我觉得是 "+cards[correct][0].text
		elif t>next_patrol:
			next_patrol = t+8
			var k: Array = kg.kids[randi()%kg.kids.size()]
			kg.act(teacher,kg._visit(teacher,k[0].position,[{"m":"蹲哄","d":2.0}]))
	if kg.activity=="户外": return
	if kg.activity=="画画" and t>next_play:
		next_play = t+3.2
		var kid = kg.kids[int(t/3.2)%kg.kids.size()][0]
		if not kg._acts.has(kid):
			var side := -1 if int(t/3.2)%2 else 1
			var pos := Vector3(kg.room_x+side*4.15,.1,-7.8)
			kg.act(kid,kg._visit(kid,pos,[{"m":"伸手","d":2.5},{"m":"拍手","d":.9}]))
	for k in kg.kids:
		var a = k[0]
		if kg._acts.has(a): continue
		var i: int = k[5]
		var phase := t+i*2.7
		if kg.activity=="入园":
			kg.pose_mode(a,"拍手" if sin(phase)>.4 else "站",phase,PI/2,.08)
			continue
		var yaw: float = kg._yaw_to(a.position,teacher.position) if lesson else kg._table_seat(i+1)[1]
		var raised: bool = lesson and fmod(t,16)>6 and (i+prompt_id)%3==0 and not solved
		a.sit(yaw,.13+.1*sin(phase),1 if raised else -1)
		a.head.rotation.y = .15*sin(phase*1.9)
		a.head.rotation.x = .11*cos(phase)
		if kg.activity in ["早饭","午饭","画画"]:
			a.reach(1,Vector3(.17,1.13+.23*sin(phase*3),-.32))
