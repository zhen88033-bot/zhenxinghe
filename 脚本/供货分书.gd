extends Node3D
## 桃李实验小学独立的收货分班台，在固定校园原址，随分校流送不搬去其它小学。
const Supply := preload("res://脚本/供货链账.gd")
const Chain := preload("res://脚本/供货零售.gd")
const Carry := preload("res://脚本/搬货.gd")
const Actor := preload("res://脚本/旅人.gd")
const PICK := Vector3(6.6,.08,-7.6)
const CLASS := Vector3(6.6,.08,-22.5)
const SIDE := Vector3(7.7,0,0)
var city: City
var p: Player
var carry := Carry.new()
var teacher: Node3D
var box: MeshInstance3D
var shelf: Array[MeshInstance3D]=[]
var delivered: Array[MeshInstance3D]=[]
var readout: Label3D
var tally: Label3D
var take_spot: StaticBody3D
var give_spot: StaticBody3D
var mode := "候收"
var wait := 2.0
var walk := 0.0
var yaw := 0.0
var reserved := false
var slow := 0.0
var ready_ := false
func setup(c: City) -> void:
	city=c
	name="桃李图书分发台"
	var s:=Shaper.quick()
	for at in [PICK,CLASS]:
		s.solid_box(at.x-.65,.08,at.z-.34,at.x+.65,.18,at.z+.34,Shaper.WOOD,Color("867357"))
		s.solid_box(at.x-.65,.79,at.z-.34,at.x+.65,.87,at.z+.34,Shaper.WOOD,Color("d4bb85"))
		for x in [-.58,.58]:
			for z in [-.28,.28]:s.solid_box(at.x+x-.04,.18,at.z+z-.04,at.x+x+.04,.79,at.z+z+.04,Shaper.INDUSTRIAL_PAINT,Color("526b70"))
	add_child(s.build("图书入库与班级领取台"))
	Carry.text(self,"桃李小学 · 马兰印刷图书",PICK+Vector3(0,1.65,.1),.2,Color("294f60"))
	readout=Carry.text(self,"待发 0 捆",PICK+Vector3(0,1.28,.12),.16,Color("294f60"))
	Carry.text(self,"班级图书领取 · 交老师",CLASS+Vector3(0,1.65,.1),.2,Color("294f60"))
	tally=Carry.text(self,"已分 0 捆",CLASS+Vector3(0,1.28,.12),.16,Color("294f60"))
	for i in 4:
		var m:=Carry.carton("图书")
		add_child(m);m.position=PICK+Vector3((i%2-.5)*.55,.82+(i/2)*.32,0);shelf.append(m)
		var book:=Shaper.quick()
		for j in 4:book.box(-.21,j*.045,-.14,.21,j*.045+.04,.14,Shaper.PLAIN,[Color("558498"),Color("ca8158"),Color("6e9770"),Color("bba272")][j])
		var b:=book.build("已分配书捆")
		add_child(b);b.position=CLASS+Vector3((i%2-.5)*.55,.8+(i/2)*.2,0);delivered.append(b)
	take_spot=Carry.handle(self,PICK+Vector3.UP*.76,Vector3(1.3,.65,.69),take_words,take)
	give_spot=Carry.handle(self,CLASS+Vector3.UP*.76,Vector3(1.3,.65,.69),give_words,give)
	teacher=Actor.new();teacher.gear=false;teacher.grown("教师",true,37,913,false);add_child(teacher)
	teacher.position=Vector3(7.7,.08,-22.5)
	box=Carry.carton("图书");teacher.add_child(box);box.position=Vector3(0,.88,-.42);box.scale=Vector3.ONE*.77;box.hide()
	add_child(carry)
	_refresh()
func count() -> int:return Supply.available(p.life,"p","books") if p else 0
func take_words() -> String:
	if not ready_ or carry.held:return ""
	return "抱起一捆马兰图书到教学楼前领取台" if count()>int(reserved) else "还没有图书可以分发"
func give_words() -> String:return "把书交给老师 · 分到班级" if ready_ and carry.held else "班级领书点"
func take() -> void:
	if not ready_ or count()<=int(reserved) or carry.held:return
	carry.take({"title":"马兰印刷图书捆","tag":"图书","down_words":"归回这捆图书","down":drop_book})
	_refresh()
func drop_book() -> void:
	if carry.held:carry.clear()
	_refresh()
func consume() -> bool:
	if count()<=0:return false
	var tick:=Chain.now(city.travel.day_night)
	return Supply.consume(p.life,"p","books",1,Chain.event(p.life,"p","books",tick,"班级领书"),tick)
func give() -> void:
	if not carry.held or p.global_position.distance_to(to_global(CLASS))>3.2:return
	if count()<=int(reserved) or not consume():return
	carry.clear();_refresh()
	var hud=city.travel.get_parent().get_node_or_null("界面")
	if hud:hud.say("图书实际交给班级领取台，一捆已入分发记录。",4)
func reset() -> void:
	if carry.held:carry.clear()
	reserved=false;mode="候收";wait=2.0;box.hide();teacher.position=Vector3(7.7,.08,-22.5)
	_refresh()
func _refresh() -> void:
	var n:=count()
	var done:int=Supply.totals(p.life,"p","books").used if p else 0
	readout.text="待发 %d 捆 · 从真实到货领取"%n
	tally.text="班级已领 %d 捆"%done
	for i in shelf.size():shelf[i].visible=i<maxi(0,n-int(reserved)-int(not carry.held.is_empty()))
	for i in delivered.size():delivered[i].visible=i<mini(4,done)
func _move(to: Vector3,dt: float) -> bool:
	var d:=to-teacher.position
	if d.length()<.05:return true
	var nxt:=teacher.position.move_toward(to,dt*1.4)
	if p.global_position.distance_to(to_global(nxt))>.65:
		teacher.position=nxt
		yaw=lerp_angle(yaw,atan2(-d.x,-d.z),1-exp(-dt*6));walk+=dt*7
		teacher.pose(yaw,0,walk,false,false,reserved,false,false,Vector3(0,0,-1.3))
	else:teacher.pose(yaw,0,walk,false,false,reserved,false,false,Vector3.ZERO)
	if box.visible:
		for k in 2:teacher.reach(k,Vector3((k*2-1)*.22,1.0,-.45))
	return false
func _physics_process(dt: float) -> void:
	if not city or not city.travel or not city.travel.player:return
	if not p:
		p=city.travel.player;carry.setup(p);p.life.restored.connect(reset)
	var near:bool=city.travel.in_city and p.global_position.distance_to(global_position)<95
	ready_=near
	visible=near
	if not near:
		if carry.held:drop_book()
		return
	slow-=dt
	if slow<=0:slow=.3;_refresh()
	if mode=="候收":
		wait-=dt
		if wait<=0 and count()>int(not carry.held.is_empty()):reserved=true;mode="去拿书"
	elif mode=="去拿书":
		if _move(Vector3(7.7,.08,-7.6),dt):box.show();mode="送班级"
	elif mode=="送班级":
		if _move(Vector3(7.7,.08,-22.5),dt):
			if consume():box.hide();reserved=false;mode="候收";wait=6.0;_refresh()
