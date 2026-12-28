extends "res://脚本/农活.gd"
## 东院东墙根的自家菜园：院里原来那几垄菜，熟了就摘回家做饭，空出来的窝埋上自留的种，到压水井压一桶水来浇。
## 不要钱也不卖钱。菜是场景 东院.tscn 里「东墙菜园」摆的那些，这儿只管它们长没长、收没收；没动过的不进存档。
const YARD := "../东院"
const HERE := Vector3(16.5,0,1.7)       ## 菜园当中，院子坐标
const WELL := Vector3(14.2,0,7.5)
const KINDS := ["白菜","番茄","茄子","玉米"]
const FOOD := {"白菜":"大白菜","番茄":"番茄","茄子":"茄子","玉米":"玉米"}
const REACH := 0.55
const LADLES := 8            ## 一桶浇几瓢
const SPLASH := 0.95         ## 一瓢浇多宽

var yard: Node3D
var plants := []             # [节点, 哪样, 原来怎么摆, 院子坐标]
var _bed: StaticBody3D
var _well: StaticBody3D
var _damp: Array[MeshInstance3D] = []

func build() -> void:
	reach = 9
	yard = farm.world.get_node_or_null(YARD)
	if not yard: return
	transform = farm.global_transform.affine_inverse()*yard.global_transform*Transform3D(Basis.IDENTITY,HERE)
	for n in yard.get_node("东墙菜园").get_children():
		for k in KINDS: if String(n.name).begins_with(k): plants.append([n,k,n.transform,n.position])
	var mud := Art.kept("院里湿泥",func(s: Shaper) -> void:
		s.ell(Vector3.ZERO,Vector3(0.31,0.04,0.32),11,5,Shaper.SOIL,Color("594537"),0.06))
	for q in plants:
		var patch := Art.show(mud,22)
		add_child(patch)
		patch.position = q[3]-HERE
		patch.position.y = maxf(0.025,patch.position.y*0.1)
		_damp.append(patch)
	_bed = spot(Vector3(0,0,0),Vector3(2.6,0.3,14.6),_words,_use)
	_bed.set_meta("田",true)
	_well = spot(WELL-HERE,Vector3(0.9,1.15,0.9),_well_words,_well_use)
	refresh()

func cells() -> PackedFloat32Array:
	var a: PackedFloat32Array = book().garden
	if a.size()==plants.size()*2: return a
	a = PackedFloat32Array()
	for i in plants.size(): a.append_array([1.0,0.0])
	return a

## 每窝两个数：长了几成（-1 是空窝）、还湿几个钟头
func put_cell(i: int, grown: float, wet: float) -> void:
	var a := cells()
	a[i*2] = grown
	a[i*2+1] = wet
	book().garden = a
	draw(i)

func at_spot() -> Vector3: return to_local(player.ray.get_collision_point())+HERE
func looking() -> int:
	if player.target!=_bed: return -1
	var p := at_spot()
	var best := -1
	var gap := REACH
	for i in plants.size():
		var d := Vector2(plants[i][3].x-p.x,plants[i][3].z-p.z).length()
		if d<gap:
			gap = d
			best = i
	return best

func _words() -> String:
	if plants.is_empty(): return ""
	if farm.holds("水桶"): return "浇一瓢　还剩 %d 瓢"%farm.hand.n
	if not farm.empty(): return ""
	var i := looking()
	if i<0: return " "       # 得先算对准了，下一步才认得出是哪棵
	var a := cells()
	var what: String = plants[i][1]
	if farm.holding(_bed): return farm.bar("埋种" if a[i*2]<0 else "摘")
	if a[i*2]<0: return "空窝　地冻着，开春再种" if farm.frozen() else "按住　埋上自留的%s种"%what
	if a[i*2]>=1: return "按住　掰一根嫩玉米" if what=="玉米" else "按住　摘%s"%what
	if farm.frozen(): return "%s冻住了，开春才长"%what
	return "%s长了 %d 成%s"%[what,floori(a[i*2]*10),"" if a[i*2+1]>0 else "　土干了，去压水井打水来浇"]

func _use() -> void:
	if farm.holds("水桶"):
		_pour()
		return
	var i := looking()
	if i<0 or not farm.empty(): return
	var same := func() -> bool: return looking()==i
	var a := cells()
	if a[i*2]<0:
		if farm.frozen(): return farm.say("土冻得梆硬，刨不开")
		farm.hold(_bed,0.9,func() -> void: put_cell(i,0.0,cells()[i*2+1]),func(_k: int) -> void: Foley.play(player,Foley.DIG,-12.0,1.2),0.45,same)
	elif a[i*2]>=1: farm.hold(_bed,0.5,_pick.bind(i),Callable(),0.6,same)

func _pick(i: int) -> void:
	var what: String = plants[i][1]
	Foley.play(player,Foley.SNIP,-9.0)
	put_cell(i,-1.0,cells()[i*2+1])
	if what=="玉米":
		player.life.change(1,8)
		player.life.change(5,2)
		farm.say("嫩玉米，剥了皮就啃，甜的",3)
		return
	var liang: int = Book.GOODS[FOOD[what]][0]
	var shelf: Dictionary = player.life.data.pantry
	var old: Dictionary = shelf.get(FOOD[what],{"liang":0,"fresh":1.0})
	shelf[FOOD[what]] = {"liang":mini(999,old.liang+liang),"fresh":(old.fresh*old.liang+liang)/float(old.liang+liang)}
	farm.say("摘了 %.1f 斤%s放进菜篮子，灶台上能做"%[liang/10.0,FOOD[what]],3)

func _pour() -> void:
	var p := at_spot()
	Foley.play(player,Foley.SPLASH,-9.0,1.1)
	farm._swing = 0.6
	for i in plants.size():
		if Vector2(plants[i][3].x-p.x,plants[i][3].z-p.z).length()<SPLASH: put_cell(i,cells()[i*2],Book.WATERED)
	farm.hand.n -= 1
	farm.hand.title = "水桶（%d 瓢）"%farm.hand.n
	if farm.hand.n<=0:
		farm.clear()
		farm.say("水浇完了，桶放回井边")

func _well_words() -> String:
	if farm.holds("水桶"): return "把水倒回去，放下桶"
	if not farm.empty(): return ""
	if farm.frozen(): return "井头冻住了"
	return farm.bar("压水") if farm.holding(_well) else "按住　压一桶水"

func _well_use() -> void:
	if farm.holds("水桶"):
		farm.clear()
		return
	if not farm.empty() or farm.frozen(): return
	farm.hold(_well,2.6,func() -> void:
		farm.take({kind="水桶",title="水桶（%d 瓢）"%LADLES,mesh=Art.load_mesh("桶"),two=true,n=LADLES}),func(_k: int) -> void: Foley.play(self,Foley.PUMP,-9.0,1.15,_well.position),0.65)

func pass_time(h: float) -> void:
	if book().garden.is_empty() or farm.season()<0: return
	var a := cells()
	var rain: bool = farm.day.weather_mode in [3,4]
	for i in plants.size():
		if rain: a[i*2+1] = maxf(a[i*2+1],Book.WATERED*0.5)
		var wet := minf(h,a[i*2+1])
		a[i*2+1] -= wet
		if a[i*2]>=0 and not farm.frozen():
			a[i*2] = minf(1,a[i*2]+wet/Book.CROPS.filter(func(c): return c[3]==FOOD[plants[i][1]])[0][2])
	book().garden = a
	for i in plants.size(): draw(i)

func refresh() -> void: for i in plants.size(): draw(i)

func draw(i: int) -> void:
	var q: Array = plants[i]
	var a := cells()
	var g := a[i*2]
	_damp[i].visible = a[i*2+1]>0
	_damp[i].transparency = 0.7*(1.0-clampf(a[i*2+1]/Book.WATERED,0,1))
	q[0].visible = g>=0
	if g>=0: q[0].transform = Transform3D(q[2].basis*Basis.from_scale(Vector3.ONE*lerpf(0.16,1.0,g)),q[2].origin)
