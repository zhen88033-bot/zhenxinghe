extends Node
## 地面布质活动垫：触碰布页后发声/翻开图案，带真实玩具爬行归筐。
## 成人在旁及时回应，已有双击空格说词机制接续当前见到的玩具，不替代第一声。
const Book := preload("res://脚本/童年活动账.gd")
const Story := preload("res://脚本/人生档案.gd")
const Spot := preload("res://脚本/人生互动.gd")
const GOODS := ["皮球","木勺","积木"]
const CALLS := ["球球","勺勺","木木"]
const COLORS := [Color("dc7964"),Color("e5b851"),Color("76a3c6")]
var nurse
var life
var home
var player: Player
var root: Node3D
var mat_spot: StaticBody3D
var basket_spot: StaticBody3D
var all_spots:Array[StaticBody3D]=[]
var interactive:=false
var flaps: Array[Node3D]=[]
var flap_marks: Array[Node3D]=[]
var note: Label3D
var opened := []
var active_day := -1
var prompt_word := ""
var teacher_id := -1
var requested := 0
func setup(owner) -> void:
	nurse=owner
	life=owner.life
	home=owner.home
	player=owner.player
	name="爬行探索"
func _part(parent:Node3D,draw:Callable)->MeshInstance3D:
	var s:=Shaper.quick()
	draw.call(s)
	var m:=s.build("布质活动道具")
	parent.add_child(m)
	home.light.indoors(m)
	return m
func _label(parent: Node3D,at:Vector3,words:String)->Label3D:
	var l:=Label3D.new()
	l.text=words
	l.font_size=48
	l.pixel_size=.004
	l.outline_size=5
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	l.position=at
	parent.add_child(l)
	return l
func eligible()->bool:
	return life.active() and life.years()>=7.0/12.0 and life.years()<1.5
func lay()->void:
	if is_instance_valid(root): root.queue_free()
	root=null
	flaps.clear();flap_marks.clear();opened.clear();all_spots.clear();interactive=false
	prompt_word="";teacher_id=-1
	if not eligible(): return
	root=Node3D.new()
	root.name="爬行发现角"
	home.add_child(root)
	root.position=home.floor_near(Vector3(-1.2,0,3.45))
	# 柔软矮垫不新增阻塞碰撞，婴儿自己爬近互动。
	_part(root,func(s:Shaper):
		s.box(-.47,.006,-.29,.47,.035,.29,Shaper.CLOTH,Color("a2c5b9"))
		for i in 3:
			s.box(-.44+i*.3,.036,-.26,-.16+i*.3,.042,.26,Shaper.CLOTH,COLORS[i].lightened(.5))
	)
	for i in 3:
		var p:=Node3D.new()
		root.add_child(p)
		p.position=Vector3(-.30+i*.3,.06,0)
		_part(p,func(s:Shaper):
			s.box(-.105,0,-.106,.105,.03,.106,Shaper.CLOTH,COLORS[i])
			s.ell(Vector3(0,.033,0),Vector3(.04,.005,.04),12,5,Shaper.CLOTH,Color("fff1c8"))
		)
		flaps.append(p)
		var mark:=Node3D.new()
		root.add_child(mark)
		mark.position=p.position+Vector3(0,-.018,0)
		_part(mark,func(s:Shaper):
			match i:
				0: s.ell(Vector3(0,.035,0),Vector3(.075,.034,.075),16,8,Shaper.CLOTH,Color("edaa43"))
				1: s.box(-.07,0,-.07,.07,.055,.07,Shaper.CLOTH,Color("68a9c0"))
				2:
					s.ell(Vector3(0,.025,0),Vector3(.075,.04,.055),14,7,Shaper.CLOTH,Color("f3cb52"))
					s.ell(Vector3(.045,.065,0),Vector3(.035,.035,.035),12,6,Shaper.CLOTH,Color("f4dc62"))
		)
		mark.hide()
		flap_marks.append(mark)
		var spot:=Spot.make(root,p.position-Vector3.UP*.035,Vector3(.24,.13,.25),"翻摸布页",touch.bind(i))
		spot.set_meta("页",i)
		all_spots.append(spot)
	var basket:=Node3D.new()
	root.add_child(basket)
	basket.position=Vector3(.76,.02,0)
	_part(basket,func(s:Shaper):
		s.box(-.265,0,-.21,.265,.035,.21,Shaper.CLOTH,Color("c3a281"))
		for x in [-.25,.25]: s.box(x-.02,.03,-.21,x+.02,.17,.21,Shaper.CLOTH,Color("a98b71"))
		for z in [-.19,.19]: s.box(-.23,.03,z-.02,.23,.17,z+.02,Shaper.CLOTH,Color("ceb18a"))
	)
	basket_spot=Spot.make(basket,Vector3.ZERO,Vector3(.50,.28,.42),"玩具篮",basket_hint)
	all_spots.append(basket_spot)
	note=_label(basket,Vector3(0,.39,0),"玩具回家")
	active_day=-1
	for s in all_spots:s.collision_layer=0
	tick(0)
func ready()->bool:
	return eligible() and is_instance_valid(root) and life.at_home() and player.baby!=null and not player.held and not player.locked and not player.lying
func close(at:Vector3,far:=.9)->bool:
	return ready() and player.eye().distance_to(at)<far
func _adult():
	for p in nurse._awake():
		if home.to_local(player.global_position).distance_to(p.at)<4.0: return p
	return null
func _record(k:String,words: String,word: String="")->bool:
	var old:Array=Book.read(life.s).interests.duplicate()
	if not Book.record(life.s,k,life.day.date,word): return false
	player.life.change(5,4)
	var p=_adult()
	if p!=null:
		nurse._warm(p.who,1.5)
		if nurse.who==null: nurse.house.attend(p.who,3.0)
	if Book.read(life.s).counts[k]==1: Story.remember(life.s,life.day.date,words)
	if Book.read(life.s).interests.size()>old.size(): Story.remember(life.s,life.day.date,"小时候，我慢慢喜欢上了"+Book.LABEL[k]+"。")
	return true
func touch(i:int)->void:
	if i<0 or i>=flaps.size() or not close(flaps[i].global_position) or i in opened: return
	opened.append(i)
	flaps[i].rotation.z=-1.3
	flap_marks[i].show()
	Foley.play(flaps[i],Foley.PAPER if i==1 else Foley.BELL,-15.0,1.1)
	var p=_adult()
	if p!=null: life.hud.say("%s：%s！再摸摸另一片"%[nurse.NAMES[p.who],["圆圆的","方方的","小鸭子"][i]],3)
	if opened.size()==3:
		_record("感官","自己爬到活动垫，翻开三片布页听声音、看图案。")
		life.hud.say("三片布页都翻开了！可以接着找玩具，也可以爬去别处。",4)
func basket_hint()->void:
	if not close(basket_spot.global_position): return
	var p=_adult()
	if p!=null:
		prompt_word=CALLS[requested]
		teacher_id=p.who
		life.hud.say("%s：找一找%s，拿过来放进篮子。看着它，试着说“%s”。"%[nurse.NAMES[p.who],GOODS[requested],prompt_word],5)
	else: life.hud.say("把"+GOODS[requested]+"放回篮里。",3)
func wants(toy)->String:
	if toy==null or not is_instance_valid(basket_spot) or not close(basket_spot.global_position,1.05): return ""
	var d:Vector3=basket_spot.global_position+Vector3.UP*.15-player.eye()
	if d.angle_to(-player.cam.global_basis.z)>.75: return ""
	return "放进玩具篮" if toy.title==GOODS[requested] else ""
func put(toy)->bool:
	if wants(toy).is_empty(): return false
	# 真实手中玩具移到篮里，既可再次拿出，也不制造复制品。
	nurse.hands.let_loose()
	toy.put(basket_spot.global_position+Vector3.UP*.19)
	_record("归筐","抱着"+toy.title+"爬回篮边，自己把玩具收好。")
	life.hud.say(toy.title+"回到篮子里了！",3)
	return true
func taught(word:String)->void:
	if prompt_word.is_empty() or word!=prompt_word or teacher_id<0 or not life.at_home(): return
	var p=_adult()
	if p==null or p.who!=teacher_id: return
	if _record("学词","跟"+nurse.NAMES[p.who]+"学说“"+word+"”。",word):
		life.hud.say(nurse.NAMES[p.who]+"：说对啦，"+word+"！",4)
	prompt_word="";teacher_id=-1
func tick(_dt:float)->void:
	if not is_instance_valid(root):
		if eligible(): lay()
		return
	root.visible=eligible()
	var on:=ready()
	if interactive!=on:
		interactive=on
		for s in all_spots:s.collision_layer=2 if on else 0
	if not eligible(): return
	if active_day!=life.day.date:
		active_day=life.day.date
		requested=posmod(active_day,GOODS.size())
		opened.clear()
		for i in flaps.size():
			flaps[i].rotation.z=0
			flap_marks[i].hide()
		prompt_word="";teacher_id=-1
		note.text="玩具回家 · "+GOODS[requested]
func reset()->void:
	prompt_word="";teacher_id=-1
