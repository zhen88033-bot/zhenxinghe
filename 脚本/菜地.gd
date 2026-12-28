extends "res://脚本/农活.gd"
## 露地菜地：能包下来自己种。渠里的水是机井抽上来的，抽几回水泵要罢工，得自己去机井房拆开换皮带。
const Patch := preload("res://脚本/田.gd")
const WELL := preload("res://物件/机井房.tscn")
const WEAR := 4            ## 浇几回，水泵坏一回
const HOME := Vector3(-13.6,0,-13.2)

var patch := Patch.new()
var _nuts: Array[MeshInstance3D] = []
var _belt: MeshInstance3D
var _wheel: MeshInstance3D
var _box: StaticBody3D
var _run := 0.0
var _needle: MeshInstance3D
var _channel_jet: MeshInstance3D
const SPOUT := Vector3(-7.17,0.405,1.14)

func build() -> void:
	reach = 20
	patch.name = "露地"
	add_child(patch)
	patch.position = Vector3(-6,0,2)
	patch.setup(self,"地",false)
	patch.water = _draw_water
	var well := WELL.instantiate()
	add_child(well)
	well.position = HOME+Vector3(0,0,0)
	well.rotation.y = PI/2
	# 门外的抽水机：底座、电机、皮带轮、护罩上四颗螺母
	var s := Shaper.new(931)
	s.at(-10.4,0,-10.6)
	s.solid_box(-0.8,0,-0.45,0.8,0.22,0.45,Shaper.CONCRETE,Art.CONC)
	s.tube(Vector3(-0.62,0.52,0),Vector3(-0.05,0.52,0),0.22,0.22,16,Shaper.PAINT,Color("3a6a8a"),true)
	for i in 9: s.box(-0.58+i*0.06,0.3,-0.235,-0.56+i*0.06,0.74,0.235,Shaper.PAINT,Color("345f7c"))
	s.ell(Vector3(0.5,0.52,0),Vector3(0.26,0.3,0.26),14,10,Shaper.PAINT,Color("4a7a58"))
	s.tube(Vector3(0.5,0.75,0),Vector3(0.5,1.25,0),0.09,0.09,12,Shaper.METAL,Art.IRON,true)
	s.path([Vector3(0.5,1.2,0),Vector3(0.9,1.3,0.1),Vector3(2.4,0.7,1.9),Vector3(3.25,0.40,9.82),SPOUT+Vector3(10.4,0,10.6)],0.09,12,Shaper.PAINT,Color("586965"))
	s.col(-0.8,0.2,-0.3,0.8,0.8,0.3)
	s.pop()
	# 泵与田之间保留检修通道和可辨认的管路、压力表及备件。
	Dress.headland(s,Rect2(-12.1,-11.7,3.9,3.65),0.037)
	Dress.headland(s,Rect2(-8.3,-2,15.5,2.12),0.04)
	Dress.track(self,Rect2(7.18,0.41,1.96,14.1),0.025,Color("a08d6d"),Vector4(0.87,0.17,0,0))
	s.tube(Vector3(-9.9,0.98,-10.6),Vector3(-9.9,1.23,-10.6),0.028,0.028,8,Shaper.SATIN_STEEL,Art.IRON)
	s.tube(Vector3(-9.9,1.18,-10.59),Vector3(-9.9,1.18,-10.51),0.105,0.105,20,Shaper.METAL,Dress.STEEL,true)
	s.tube(Vector3(-9.9,1.18,-10.506),Vector3(-9.9,1.18,-10.501),0.085,0.085,20,Shaper.GLOSS,Color("e1dfca"),true)
	Dress.lamp(self,Vector3(-12.03,2.47,-10.95),5.4,0.68)
	# 油壶和备用皮带挂在不挡检修通道的靠墙架上。
	s.box(-12.98,0.79,-10.92,-12.28,0.87,-10.55,Shaper.GREY_WOOD,Art.WOOD)
	s.tube(Vector3(-12.78,0.86,-10.71),Vector3(-12.78,1.12,-10.71),0.11,0.092,14,Shaper.PAINT,Color("9c6b38"),true)
	s.tube(Vector3(-12.78,1.12,-10.71),Vector3(-12.69,1.25,-10.72),0.023,0.019,8,Shaper.METAL,Art.IRON,true)
	var spare := []
	for i in 21:
		var t := i*TAU/20
		spare.append(Vector3(-12.45+cos(t)*0.11,1.10+sin(t)*0.19,-10.73))
	s.path(spare,0.018,7,Shaper.PLAIN,Color("383231"))
	# 管箍落在石墩上，弯头在主闸上游吐水。
	for i in 4:
		var z := -7.98+i*2.6
		var x := lerpf(-7.89,-7.27,i/3.0)
		s.box(x-0.25,0,z-0.21,x+0.25,0.30,z+0.21,Shaper.CONCRETE,Color("9d9786"))
		s.box(x-0.115,0.29,z-0.068,x+0.115,0.37,z+0.068,Shaper.METAL,Art.IRON)
	s.lathe(SPOUT-Vector3(0,0.06,0),[[0.078,0],[0.12,0.02],[0.12,0.075],[0.08,0.091]],16,Shaper.SATIN_STEEL,Color("7b9894"))
	put(s,"抽水机与田头进水管",120)
	var edge := Shaper.quick(936)
	Dress.verge(edge,Rect2(9.16,0.43,0.68,13.1),88)
	Dress.verge(edge,Rect2(-8.2,0.22,1.28,12.2),71)
	Dress.wind(put(edge,"灌溉田埂草",66,false),0.027,0.47)
	var stream := Shaper.quick(934)
	stream.path([SPOUT-Vector3.UP*0.055,SPOUT-Vector3(0,0.145,-0.07),SPOUT-Vector3(0,0.23,-0.15)],0.055,9,Shaper.GLOSS,Color("638f85"))
	_channel_jet = put(stream,"田头出水",44,false)
	_channel_jet.hide()
	var pointer := Shaper.quick(933)
	pointer.box(-0.007,0,-0.003,0.007,0.069,0.003,Shaper.PAINT,Color("9f3f36"))
	_needle = put(pointer,"泵压指针",24)
	_needle.position = Vector3(-9.9,1.18,-10.497)
	_needle.rotation.z = 0.87
	plaque("机井　检修位",Vector3(-12.2,1.4,-10.37),0.19,1.56,Color("425e61"))
	_wheel = Art.show(Art.kept("皮带轮",func(w: Shaper) -> void:
		w.tube(Vector3(0,0,-0.03),Vector3(0,0,0.03),0.17,0.17,18,Shaper.METAL,Art.IRON,true)
		w.box(-0.012,0.03,0.031,0.012,0.15,0.036,Shaper.PLAIN,Color("c8a030"))),40)
	add_child(_wheel)
	_wheel.position = Vector3(-10.4-0.05,0.52,-10.6+0.36)
	_belt = Art.show(Art.kept("皮带",func(w: Shaper) -> void:
		var ring := []
		for i in 21: ring.append(Vector3(cos(i*TAU/20)*0.36,sin(i*TAU/20)*0.17,0))
		w.path(ring,0.016,6,Shaper.PLAIN,Color("1c1c1e"))),30)
	add_child(_belt)
	_belt.position = Vector3(-10.2,0.52,-10.6+0.42)
	for i in 4:
		var nut := Art.show(Art.kept("螺母",func(w: Shaper) -> void: w.tube(Vector3.ZERO,Vector3(0,0,0.03),0.028,0.028,6,Shaper.METAL,Color("c9a24a"),true)),20)
		add_child(nut)
		nut.position = Vector3(-10.2+(-0.42 if i%2 else 0.42),0.42+0.24*(i/2),-10.6+0.47)
		_nuts.append(nut)
	_box = spot(Vector3(-10.2,0.25,-10.6+0.45),Vector3(1.1,0.65,0.3),_pump_words,_pump_use)
	var t := Shaper.new(932)
	Art.rack(t,-12.2,-8.4,PI/2,["扳手"])
	put(t,"扳手架",60)
	spot(Vector3(-12.1,0,-8.4),Vector3(0.6,1.4,1.5),func() -> String: return "拿扳手" if farm.empty() else "把扳手挂回去" if farm.holds("扳手") else "",func() -> void:
		if farm.empty(): farm.take_tool("扳手")
		else: farm.clear())
	# 地头一摞空筐
	for i in 3:
		var m := Art.show(Art.basket("",0))
		m.position = Vector3(6.6,0.02+i*0.1,3.0)
		add_child(m)
	spot(Vector3(6.6,0,3.0),Vector3(0.7,0.6,0.7),func() -> String: return "拿个空筐" if farm.empty() else "把空筐摞回去" if farm.hand.has("q") and farm.hand.q.n==0 else "",func() -> void:
		if farm.empty(): farm.new_basket()
		else: farm.lose(farm.hand.q))
	refresh()

func refresh() -> void:
	patch.refresh()
	_show_pump()

func leave() -> void:
	patch.shut()
	_channel_jet.hide()
func pass_time(h: float) -> void:
	var plot: Array = book().plots["地"]
	var rain: bool = farm.day.weather_mode in [3,4]
	plot[1] = Book.grow(plot[1],h,[1.0,1.15,0.85,0.0][maxi(0,farm.season())],rain)
	if farm.awake: patch.refresh()

func tick(dt: float) -> void:
	patch.tick(dt)
	var feeding: bool = not broken() and patch.front>=0
	_channel_jet.visible = feeding
	if feeding: _channel_jet.transparency = 0.13+0.09*sin(farm.clock*13.0)
	var running: bool = feeding or not broken() and _run>0
	var gauge: float = -0.67+0.035*sin(farm.clock*25.0) if running else 0.87
	_needle.rotation.z = move_toward(_needle.rotation.z,gauge,dt*3.5)
	if running:
		_run = maxf(0,_run-dt)
		_wheel.rotation.z -= dt*14

# ───────── 水泵 ─────────
## pump：[浇了几回, 修到第几步]。步子：0 好的，1–4 坏了、拧下来几颗，5 旧皮带摘了等着装新的
func broken() -> bool: return book().pump[1]>0

func _draw_water() -> String:
	var p: Array = book().pump
	if farm.frozen(): return "渠里结着冰，露地这会儿也不用浇"
	if p[1]>0: return "渠是干的，水泵不转　去西北角机井房看看"
	p[0] += 1
	if p[0]>WEAR:
		p[1] = 1
		_show_pump()
		return "刚出了一股水，水泵“嘣”地一声停了　多半是皮带断了，去西北角机井房看看"
	return ""

func _pump_words() -> String:
	var step: int = book().pump[1]
	if step==0:
		if patch.front>=0 or _run>0: return "水泵运行中　压力稳定"
		return "短时试转水泵" if farm.empty() else ""
	if step==5: return farm.bar("套上新皮带") if farm.holding(_box) else "按住　套上新皮带"
	if not farm.holds("扳手"): return "皮带断了　要拿扳手拆护罩"
	return farm.bar("拧螺母") if farm.holding(_box) else "按住　拧第 %d 颗螺母"%step

func _pump_use() -> void:
	var p: Array = book().pump
	if p[1]==0 and farm.empty() and patch.front<0 and _run<=0:
		_run = 3.0
		Foley.play(self,Foley.PUMP,-7.0,1.0,_box.position)
	elif p[1]==5:
		farm.hold(_box,2.2,func() -> void:
			book().pump = [0,0]
			_run = 6
			_show_pump()
			Foley.play(self,Foley.PUMP,-6.0,1.0,_box.position)
			farm.owe("老田","修好水泵",1.4,1.3),func(_k: int) -> void: Foley.play(self,Foley.CLOTH,-10.0,0.8,_box.position))
	elif p[1]>0 and farm.holds("扳手"):
		farm.hold(_box,1.3,func() -> void:
			p[1] += 1
			_show_pump()
			if p[1]==5: farm.say("护罩开了，断皮带掉出来了　新的就搁在底座上，套上去"),func(_k: int) -> void: Foley.play(self,Foley.WRENCH,-8.0,1.0,_box.position),0.65)

func _show_pump() -> void:
	var step: int = book().pump[1]
	for i in 4: _nuts[i].visible = step==0 or i>=step-1
	_belt.visible = step!=5 
	_belt.rotation.z = 0.0 if step==0 else 0.35
	_belt.scale.y = 1.0 if step==0 else 0.4

func coop_need() -> bool:
	return not farm.frozen() and not farm.holding(_box) and not farm.holds("扳手") and book().pump[1]<=1

func coop_perform(assisted: bool) -> bool:
	if not coop_need(): return false
	if book().pump[1]==1:
		if not assisted and farm.day.hour<17.0: return false
		# 只接手未拆开的故障，绝不收走玩家拆到一半的泵。
		book().pump = [0,0]
		_show_pump()
	_run = 5.0
	Foley.play(self,Foley.PUMP,-10.0,1.0,_box.position)
	return true
