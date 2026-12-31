extends "res://脚本/幼儿道具.gd"
## 只在首次到园当天布置。每站都能先逛，敲钟后按任意顺序集花。
const NAMES := ["入园铃","晨操场","我的班","小餐桌","午睡角"]
const LINES := [
	"欢迎入园！沿着彩旗找四朵花，最后回到铃下挂上班牌。",
	"8:24 跟老师做操，9 点和下午 3:15 来这里找伙伴玩。",
	"9:45 数数，10:20 读拼音。下午 2:30 起床，可以画画、搭积木。",
	"7:30 吃早饭，11 点午饭。自己的座位在左桌，午饭能分给同桌。",
	"中午 12 点拉好小被子，醒了就能起身。下午 4:30 在园门口牵手回家。"]
var flowers := []
var boards := []
var badges := []
var bell: Node3D
var swing := 0.0
var mask := 0

func setup(g) -> void:
	kg = g
	life = g.life
	var x: float = g.room_x
	var points := [Vector3(2,.08,-1.36),Vector3(17,.08,2.3),Vector3(x+1.35,.1,-3.35),Vector3(x-1.74,.1,-6.4),Vector3(x-.94,.1,-12)]
	for i in points.size():
		var post := Node3D.new()
		add_child(post)
		post.position = points[i]
		if i==0: post.rotation.y = -1.15
		if i==1: post.rotation.y = PI
		box(post,Vector3.UP*.52,Vector3(.065,1.06,.065),"a46a43")
		box(post,Vector3.UP*1.1,Vector3(1.08,.32,.085),"246965")
		boards.append(tag(post,Vector3(0,1.1,.055),NAMES[i] if i else "欢迎新同学",.14))
		var flower := Node3D.new()
		post.add_child(flower)
		flowers.append(flower)
		flower.position = Vector3(0,.75,.11)
		if i==0:
			bell = flower
			box(bell,Vector3.ZERO,Vector3(.32,.34,.32),"f3ac28",true)
			box(bell,Vector3.DOWN*.11,Vector3(.41,.065,.41),"ffd269",true)
			box(bell,Vector3.DOWN*.18,Vector3.ONE*.105,"b76628",true)
			for j in 4:
				var badge := tag(post,Vector3((j-1.5)*.24,1.39,.08),"★",.2)
				badge.modulate = Color(PALETTE[j])
				badges.append(badge)
			for side in [-1,1]:
				box(post,Vector3(side*.59,.78,0),Vector3(.09,1.5,.09),"c38452")
				for j in 3:
					box(post,Vector3(side*.59,1.52+.13*j,0),Vector3(.32,.38,.32),PALETTE[(j+side+1)%4],true)
		else:
			for j in 6:
				var v := Vector3.RIGHT.rotated(Vector3.BACK,j*TAU/6)
				box(flower,v*.12,Vector3(.16,.16,.07),PALETTE[i-1],true)
			box(flower,Vector3.BACK*.045,Vector3(.16,.16,.07),"ffe598",true)
		item(post,Vector3(0,.89,.1),Vector3(.86,.68,.36),"敲响入园铃" if i==0 else "摘花 · "+NAMES[i],visit.bind(i))
	enable(false)

func tick(dt: float) -> void:
	var s: Dictionary = kg.story()
	var active: bool = s.get("迎新日",-1)==life.day.date and kg.activity!=""
	if visible!=active:
		enable(active)
		if active:
			mask = s.get("迎新花",0)
			refresh()
	if visible and swing>0:
		swing = maxf(0,swing-dt)
		bell.rotation.z = sin(swing*12)*swing*.5

func refresh() -> void:
	var next := ""
	for i in range(1,5):
		flowers[i].visible = not (mask & (1<<i))
		if flowers[i].visible and next=="": next = NAMES[i]
		badges[i-1].visible = not flowers[i].visible
		boards[i].text = NAMES[i] if flowers[i].visible else "✓ "+NAMES[i]
		if i==1: boards[i].billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spots[i].label = ("摘花 · " if flowers[i].visible else "再听一次 · ")+NAMES[i]
	if mask==63:
		boards[0].text = kg.class_name_text()
		spots[0].label = "再敲一次入园铃"
	elif mask>0:
		boards[0].text = "挂班牌" if mask==31 else "去找"+next
		spots[0].label = boards[0].text

func visit(i: int) -> void:
	if not visible: return
	if i==0:
		swing = 1.4
		Foley.play(bell,Foley.BELL,-8)
		if mask==31:
			mask = 63
			reward("社交",.6)
			kg.Story.remember(kg.story(),life.day.date,"入园第一天，敲响入园铃，集齐四朵花，亲手挂上了"+kg.class_name_text()+"的班牌。")
			say("欢迎加入"+kg.class_name_text()+"！放学回到这里等家长。")
			for k in kg.kids:
				if k[0].position.distance_to(here())<6:
					kg.act(k[0],[{"m":"拍手","d":2,"yaw":kg._yaw_to(k[0].position,here())}])
		elif mask==0:
			mask = 1
			say(LINES[0]+" 先去操场，再找"+kg.class_name_text()+"。")
		else: say(boards[0].text+" · 放学回这里等家长。")
	elif mask==0:
		say(LINES[i]+" 先去园门口敲入园铃。")
		return
	else:
		mask |= 1<<i
		say(LINES[i]+(" 花齐了，回园门口挂班牌！" if mask==31 else ""))
	kg.story()["迎新花"] = mask
	refresh()
