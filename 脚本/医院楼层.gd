extends Node3D
## 医院的一层楼：走廊、隔墙、门窗、吊顶、灯和牌子，两边的屋子，屋里的人，能动手的东西。附属医院楼上和别的医院都用它。
## 坐标：x 沿走廊，+Z 是临街那面，地面 y=.08（跟 医院陈设.gd 一样，节点比楼板面低 8 厘米）。
## 画网格放在别的线程里，搭好一间摆一间；等不及的时候 finish() 一口气做完。
const Art := preload("res://脚本/医院陈设.gd")
const Rooms := preload("res://脚本/医院科室.gd")
const Plan := preload("res://脚本/医院分科.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Care := preload("res://脚本/诊疗.gd")
const FONT := preload("res://资源/字体.tres")
const LAYER := 1<<13       ## 跟附属医院院内同一层：太阳月亮不照
const F := .08
const WHITE := Art.WHITE
const ALU := Art.ALU
const DARK := Art.DARK
const WALL := Color("eeeadf")
const DOOR := 2.2          ## 门洞多高
const NEAR := 15.0         ## 屋里的人多近才来
const MANY := 16           ## 一层最多同时几个人
const PACE := .95
const GUESTS := [8,10,11,6,7]
## 白大褂、护士服、手术衣、病号服……[行当, 女, 种子, 年纪, 颜色（空的照本行）]
const LOOKS := {"医生":[["医生",false,4101,43,""],["医生",true,4102,36,""]],"护士":[["护士",true,4103,27,""],["护士",false,4104,30,""]],"手术":[["护士",false,4105,39,"3f8f7c"]],"厨师":[["开小饭馆的",false,4106,46,""]],
	"病人":[["护士",false,4107,58,"b9cbdc"],["护士",true,4108,49,"d9c3cd"]]}

var q: Dictionary          # 这一层多大、怎么分，见 setup
var plan: Dictionary
var rooms := []            # 每间：见 _rooms
var people := []           # {node, room, role, at, yaw, seat}
var walkers := []
var light := preload("res://脚本/室内光.gd").new()
var world: Travel
var ready_ := false        # 走廊和隔墙好了没有
var tint: Color
var called := ""           # 走廊里喊的号
var seat := {}             # 玩家坐着：{room, at, yaw}
var bed := {}              # 玩家躺着：{room, at, yaw, t, scan}
var _shell: Shaper
var _words := []           # 牌子上的字，画网格时攒着，回头再挂
var _lamps := []           # 走廊的灯
var _tasks := []           # 还没画完的：[任务号, 房间（空的是走廊）]
var _posts := []           # 该有人的地方
var _spinning := []        # 会动的：[种类, 节点, 房间, 原位]
var _boards: Array[Label3D] = []
var _pointer: Label3D
var _look := 0.0
var _call := 0.0
var _number := 0
var _body: StaticBody3D
var _hour := -1

## q：{kind, storey, total, seed, x0, x1, z0, z1, h, zc, c, edges, segs, mid, wins, title, …}
## x0…z1 是屋里墙面，zc、c 是走廊的中线和半宽；edges、segs 见 医院分科.gd 的 lay；mid 是对着电梯的那块 {side, i0, i1, kind}；
## wins 两面墙上的窗 [从, 到, 底, 顶]；skip 走廊里不归这儿画的一段（附属医院的中庭）；ends 走廊两头 "窗"、"墙"、"通"；entry 大厅的门洞；more 另外要画的
func setup(spec: Dictionary,travel: Travel) -> void:
	q = spec
	world = travel
	plan = Plan.plan(q.kind,q.storey,q.total,q.seed)
	tint = plan.tint
	name = "%d层" % q.storey
	add_child(light)
	light.room(AABB(Vector3(q.x0,0,q.z0),Vector3(q.x1-q.x0,q.h+.3,q.z1-q.z0)),Vector3(0,1.6,q.zc),.36,.36,.3)
	_lay()
	_number = absi(hash([q.seed,q.storey]))%700
	_tasks.append([WorkerThreadPool.add_task(_draw_shell,true,"医院走廊"),{}])
	for r in rooms: _tasks.append([WorkerThreadPool.add_task(_draw_room.bind(r),false,"医院屋子"),r])
	_wardrobe()

func _exit_tree() -> void:
	for r in rooms:
		if is_instance_valid(r.get("hospitality")): r.hospitality.unmount()
	if seat: stand()
	if bed: rise()

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE:
		for t in _tasks: WorkerThreadPool.wait_for_task_completion(t[0])
		_tasks.clear()

# ───────── 分屋子 ─────────
func _lay() -> void:
	rooms = Plan.lay(plan,q.segs,q.edges,q.storey)
	var m: Dictionary = q.get("mid",{})
	if m: rooms.append({side=m.side,kind=m.kind,name=m.get("name",plan.name),act="",x0=q.edges[m.side][m.i0],x1=q.edges[m.side][m.i1],no=0})
	for r in rooms:
		var k: int = r.side*2-1    # 0 是背街那面，1 是临街那面
		r.w = r.x1-r.x0-.12
		r.xc = (r.x0+r.x1)/2
		r.d = q.zc-q.c-.12-q.z0 if k<0 else q.z1-q.zc-q.c-.12
		r.xf = Transform3D(Basis(Vector3.UP,PI if k>0 else 0.0),Vector3(r.xc,0,q.zc+k*(q.c+.12)))
		r.style = Rooms.FRONT.get(r.kind,"门")
		r.wide = r.kind in Plan.WIDE
		r.door = r.w/2-1.0 if r.style=="窗" else 0.0 if r.wide or r.w>5.2 else .55
		r.gap = 1.9 if r.wide else 1.15
		r.open = 0.0
		r.m = Rooms.blank()
		r.lamps = []
		r.node = Node3D.new()
		r.node.name = "%s%d" % [r.kind,r.no]
		r.node.transform = r.xf
		r.node.hide()
		add_child(r.node)

func _in(r: Dictionary,p: Vector3) -> bool:
	return p.x>r.x0 and p.x<r.x1 and (p.z<q.zc-q.c-.06 if r.side==0 else p.z>q.zc+q.c+.06) and p.z>q.z0-.3 and p.z<q.z1+.3

func room_at(p: Vector3) -> Dictionary:
	for r in rooms: if _in(r,p): return r
	return {}

# ───────── 走廊、隔墙（在别的线程里画） ─────────
func _draw_room(r: Dictionary) -> void:
	var s := Shaper.quick(q.seed+r.no)
	Rooms.draw(r.kind,s,r.w,r.d,q.h,tint,r.no+q.seed%7,r.m)
	r.s = s

func _ceil(s: Shaper,x0: float,z0: float,x1: float,z1: float,lamps: Array,cell := 1.2) -> void:
	var y: float = q.h+F
	Parts.lit(s,x0,y,z0,x1,y+.03,z1,Color("f1f0ea"),.46)
	s.col(x0,y+.03,z0,x1,y+.12,z1)
	var n := maxi(1,roundi((x1-x0)/cell))
	for i in range(1,n): s.box(lerpf(x0,x1,float(i)/n)-.01,y-.006,z0,lerpf(x0,x1,float(i)/n)+.01,y,z1,Shaper.PLAIN,Color("bcc0bd"))
	n = maxi(1,roundi((z1-z0)/cell))
	for i in range(1,n): s.box(x0,y-.006,lerpf(z0,z1,float(i)/n)-.01,x1,y,lerpf(z0,z1,float(i)/n)+.01,Shaper.PLAIN,Color("bcc0bd"))
	for p: Vector2 in lamps:
		s.box(p.x-.64,y-.028,p.y-.18,p.x+.64,y-.004,p.y+.18,Shaper.GLOSS,ALU)
		Parts.lit(s,p.x-.6,y-.034,p.y-.14,p.x+.6,y-.008,p.y+.14,Art.LAMP,1.7)

func _floor_of(kind: String) -> Array:
	match kind:
		"手术","重症": return [Shaper.GLOSS,Color("9fc4ba")]
		"办公","示教": return [Shaper.RUG,Color("8a9aa0").lerp(tint,.25)]
		"单间","新生儿","中医","小卖部": return [Shaper.BOARD,Color("c9a981")]
		"餐厅","卫生间": return [Shaper.FLOOR_TILE,Color("c6c2b6")]
		"康复": return [Shaper.VENEER,Color("d2b48a")]
	return [Shaper.QUARTZ,Color("cdc8bb").lerp(tint,.12)]

func _draw_shell() -> void:
	var s := Shaper.quick(q.seed)
	var top: float = q.h+F
	var made := {}
	for r in rooms:
		var k: int = r.side*2-1
		var w: float = r.w
		var d: float = r.d
		var h2 := w/2
		s.push(r.xf)
		var f := _floor_of(r.kind)
		s.solid_box(-h2-.06,-.2,-d-.12,h2+.06,F,.12,f[0],f[1])
		var nx := maxi(1,roundi(w/3.2))
		var nz := maxi(1,roundi(d/3.4))
		r.panels = []
		for i in nx: for j in nz: r.panels.append(Vector2(lerpf(-h2,h2,(i+.5)/nx),-lerpf(0,d,(j+.5)/nz)))
		_ceil(s,-h2,-d,h2,0,r.panels if r.kind!="手术" else [Vector2(-h2+.9,-d*.52),Vector2(h2-.9,-d*.52)])
		_front(s,r,top)
		_outer(s,r,top)
		s.pop()
		for x: float in [r.x0,r.x1]:   # 跟隔壁的墙，两家只画一道
			var key := [r.side,roundi(x*20)]
			if made.has(key): continue
			made[key] = true
			var z0: float = q.z0 if k<0 else q.zc+q.c
			var z1: float = q.zc-q.c if k<0 else q.z1
			s.wall_z(z0,z1,x,.12,F,top,[],Shaper.PAINT,WALL)
		for e: float in [-1.0,1.0]:   # 屋里的踢脚和墙裙
			s.push(r.xf)
			Art.skirt(s,false,e*h2,-d,0,-e,tint.lerp(Color("b9b3a4"),.35),false)
			s.pop()
	_corridor(s,top)
	if q.has("more"): q.more.call(s)
	_shell = s

## 屋子朝走廊的那面墙，屋子坐标：走廊那侧是 z=.12
func _front(s: Shaper,r: Dictionary,top: float) -> void:
	var h2: float = r.w/2+.06
	var dx: float = r.door
	var g: float = r.gap/2
	var hue: Color = tint
	if r.style=="敞":
		var high := minf(top-.25,2.75)
		s.wall_x(-h2,h2,.06,.12,F,top,[[-h2+.12,h2-.12,F,high]],Shaper.PAINT,WALL)
		s.box(-h2+.12,high-.02,-.02,h2-.12,high+.02,.14,Shaper.VENEER,Art.OAK)
		Parts.lit(s,-h2+.14,high-.03,.02,h2-.14,high-.02,.05,Color("ffe9c4"),1.5)
		if r.kind!="大厅" or r.w<20:
			Parts.lit(s,-1.5,high-.42,.05,1.5,high-.05,.1,hue,.6,Shaper.SCREEN)
			for e: float in [-1.0,1.0]: s.tube(Vector3(e*1.2,high-.05,.075),Vector3(e*1.2,high,.075),.01,.01,6,Shaper.CHROME,ALU)
			_words.append([r.xf*Vector3(0,high-.235,.108),r.xf.basis.get_euler().y,r.name,.24,WHITE,26.0])
			_words.append([r.xf*Vector3(0,high-.235,.042),r.xf.basis.get_euler().y+PI,"← 走廊 · 电梯 →",.17,WHITE,16.0])
		for e: float in [-1.0,1.0]: s.box(minf(e*h2,e*(h2-.14)),F,-.01,maxf(e*h2,e*(h2-.14)),high,.135,Shaper.VENEER,Art.OAK)
		return
	var holes := [[dx-g,dx+g,F,DOOR]]
	if r.style=="窗": holes.push_front([-h2+.25,dx-g-.3,.95,2.25])
	elif r.wide and r.w>5.6: holes = [[-h2+.35,-g-1.15,1.0,2.1]]+holes if r.kind in ["重症","检验","示教"] else holes
	s.wall_x(-h2,h2,.06,.12,F,top,holes,Shaper.PAINT,WALL)
	if holes.size()>1:   # 隔着玻璃看得见里头
		var o: Array = holes[0]
		s.glass(Vector3(o[0],o[2],.06),Vector3(o[1],o[2],.06),Vector3(o[1],o[3],.06),Vector3(o[0],o[3],.06),Vector3.BACK)
		s.col(o[0],o[2],.03,o[1],o[3],.09)
		var n := maxi(1,roundi((o[1]-o[0])/1.4))
		for i in n+1: s.box(lerpf(o[0],o[1],float(i)/n)-.025,o[2],0,lerpf(o[0],o[1],float(i)/n)+.025,o[3],.13,Shaper.GLOSS,WHITE)
		for y: float in [o[2],o[3]]: s.box(o[0]-.03,y-.03,-.01,o[1]+.03,y+.03,.14,Shaper.GLOSS,WHITE)
	for x: float in [dx-g,dx+g]: s.box(x-.045,F,-.015,x+.045,DOOR+.05,.135,Shaper.GLOSS,WHITE)
	s.box(dx-g-.045,DOOR,-.015,dx+g+.045,DOOR+.06,.135,Shaper.GLOSS,WHITE)
	s.box((dx-g*(3 if r.wide else 3.1)),DOOR+.06,.12,dx+g*(3 if r.wide else 1.1),DOOR+.13,.24,Shaper.GLOSS,ALU)   # 吊轨
	var by := minf(DOOR+.17,top-.42)
	var bw := 1.05 if r.w>4.2 else .92
	Parts.lit(s,dx-bw,by,.125,dx+bw,by+.32,.19,hue,.6,Shaper.SCREEN)
	for y: float in [by-.02,by+.32]: s.box(dx-bw-.02,y,.12,dx+bw+.02,y+.02,.2,Shaper.CHROME,ALU)
	var yaw: float = r.xf.basis.get_euler().y
	_words.append([r.xf*Vector3(dx,by+.16,.196),yaw,"%d  %s" % [r.no,r.name],minf(.17,1.75/(r.name.length()+4)),WHITE,24.0])
	var lamp := RED_ON if r.kind in ["手术","CT","DR"] else Color("5fd08a")
	Parts.lit(s,dx+g+.1,1.86,.12,dx+g+.3,1.93,.14,lamp,1.2)     # 门边的状态灯、刷卡器、洗手液
	s.box(dx+g+.12,1.2,.12,dx+g+.24,1.38,.14,Shaper.GLOSS,DARK)
	s.box(dx+g+.36,1.12,.12,dx+g+.5,1.4,.22,Shaper.GLOSS,WHITE)
	s.box(dx+g+.4,1.02,.13,dx+g+.46,1.12,.2,Shaper.GLOSS,hue)
	# 墙裙和扶手：让开门洞和门扇滑过去的那一段
	var shut := [dx-g*3-.05,dx+g*3+.05] if r.wide else [dx-g*3-.1,dx+g+.05]
	if r.style!="窗" and holes.size()==1:
		for e in [[-h2,shut[0]],[shut[1],h2]]: if e[1]-e[0]>.3: Art.skirt(s,true,.12,e[0],e[1],1,tint)
	for e in [[-h2,dx-g-.05],[dx+g+.05,h2]]:
		if e[1]-e[0]<.05: continue
		s.box(e[0],F,.12,e[1],.2,.135,Shaper.GLOSS,Color("7c878a"))
		Art.skirt(s,true,0,e[0],e[1],-1,tint.lerp(Color("b9b3a4"),.35),false)
	if r.kind in ["手术","CT","DR"]:
		s.at(dx-g-1.45 if not r.wide else dx+g+1.45,0,.12)
		for e in 3: s.tube(Vector3(0,1.72,.002),Vector3(cos(e*TAU/3+PI/2)*.15,1.72+sin(e*TAU/3+PI/2)*.15,.002),.05,.07,8,Shaper.PLAIN,Color("e0b23c"),true)
		s.pop()

const RED_ON := Color("ff5a4a")

## 屋子的外墙：窗、窗台、暖气、帘子
func _outer(s: Shaper,r: Dictionary,top: float) -> void:
	var h2: float = r.w/2
	var z: float = -r.d
	if r.kind=="大厅" and q.has("entry"):
		var e: Array = q.entry      # [半宽, 高]，正中的大门
		s.wall_x(-h2,h2,z-.06,.12,F,top,[[-e[0],e[0],F,e[1]]],Shaper.QUARTZ,Color("ded8ca"))
		return
	var holes := []
	if not r.kind in Plan.BLIND:
		for o in q.wins[r.side]:
			var a: float = (r.xf.affine_inverse()*Vector3(o[0],0,0)).x
			var b: float = (r.xf.affine_inverse()*Vector3(o[1],0,0)).x
			var lo := maxf(minf(a,b),-h2+.08)
			var hi := minf(maxf(a,b),h2-.08)
			if hi-lo>.35: holes.append([lo,hi,o[2],minf(o[3],top-.1)])
	holes.sort_custom(func(a,b): return a[0]<b[0])
	r.panes = holes
	s.wall_x(-h2,h2,z-.06,.12,F,top,holes,Shaper.PAINT,WALL)
	if r.kind!="卫生间": Art.skirt(s,true,z,-h2,h2,1,tint.lerp(Color("b9b3a4"),.35),false)
	for i in holes.size():
		var o: Array = holes[i]
		s.glass(Vector3(o[0],o[2],z-.08),Vector3(o[1],o[2],z-.08),Vector3(o[1],o[3],z-.08),Vector3(o[0],o[3],z-.08),Vector3.BACK)
		for x: float in [o[0],o[0]+(o[1]-o[0])*.62,o[1]]: s.box(x-.03,o[2],z-.12,x+.03,o[3],z-.03,Shaper.GLOSS,WHITE)
		for y: float in [o[2],o[2]+(o[3]-o[2])*.7,o[3]]: s.box(o[0],y-.03,z-.12,o[1],y+.03,z-.03,Shaper.GLOSS,WHITE)
		s.box(o[0]-.06,o[2]-.05,z-.03,o[1]+.06,o[2],z+.12,Shaper.QUARTZ,WHITE)
		if r.kind in ["病房","单间","诊室","中医","值班"]:
			for e in [[o[0]-.05,1.0],[o[1]+.05,-1.0]]:   # 两边收起来的布帘
				for j in 5:
					var x: float = e[0]+e[1]*j*.055
					s.box(x-.03,maxf(.3,o[2]-.35),z+.03+.03*(j%2),x+.03,o[3]+.12,z+.06+.03*(j%2),Shaper.CLOTH,tint.lerp(Color("f2ecdc"),.62))
			s.tube(Vector3(o[0]-.15,o[3]+.12,z+.06),Vector3(o[1]+.15,o[3]+.12,z+.06),.012,.012,8,Shaper.CHROME,ALU,true)
		elif (i+r.no)%2==0: s.box(o[0]+.02,o[3]-(o[3]-o[2])*(.25+.12*(r.no%3)),z-.02,o[1]-.02,o[3],z-.012,Shaper.CORRUGATED,Color("dfe2da"))   # 卷了一半的百叶
	if holes and not r.kind in ["卫生间","检验"]:
		var o: Array = holes[holes.size()/2]
		var x: float = (o[0]+o[1])/2
		for j in 9: s.box(x-.45+j*.1,.2,z+.02,x-.37+j*.1,minf(.72,o[2]-.1),z+.09,Shaper.GLOSS,Color("eceae2"))   # 暖气片

func _corridor(s: Shaper,top: float) -> void:
	var a: float = q.zc-q.c
	var b: float = q.zc+q.c
	var runs := [[q.x0,q.x1]]
	var skip: Array = q.get("skip",[])
	if skip: runs = [[q.x0,skip[0]],[skip[1],q.x1]]
	for u in runs:
		s.solid_box(u[0],-.2,a,u[1],F,b,Shaper.TERRAZZO,Color("cfc8b9"))
		for z: float in [a+.22,b-.34]: s.box(u[0],F,z,u[1],F+.0022,z+.12,Shaper.TERRAZZO,tint.lerp(Color("cfc8b9"),.35))
		var n := maxi(1,roundi((u[1]-u[0])/2.6))
		var lamps := []
		for i in n: lamps.append(Vector2(lerpf(u[0],u[1],(i+.5)/n),q.zc))
		_ceil(s,u[0],a,u[1],b,lamps)
		n = maxi(1,roundi((u[1]-u[0])/6.0))
		for i in n: _lamps.append(lerpf(u[0],u[1],(i+.5)/n))
	# 没有屋子的那几段墙；gaps 是空着给电梯厅、中庭的
	for side in 2:
		var z := a-.06 if side==0 else b+.06
		var busy: Array = rooms.filter(func(r): return r.side==side).map(func(r): return [r.x0,r.x1])
		for g in q.get("gaps",[]): if g[0]==side: busy.append([g[1],g[2]])
		busy.sort_custom(func(m,n): return m[0]<n[0])
		var at: float = q.x0
		for u in busy+[[q.x1,q.x1]]:
			if u[0]-at>.04:
				s.wall_x(at,u[0],z,.12,F,top,[],Shaper.PAINT,WALL)
				Art.skirt(s,true,a if side==0 else b,at,u[0],1 if side==0 else -1,tint)
				if u[0]-at>1.2:
					var k := 1 if side==0 else -1
					_hydrant(s,(at+u[0])/2 if u[0]-at<2.0 or at<0 else u[0]-.6,a if side==0 else b,k)
					if u[0]-at>2.2 and q.c>1.6 and at>0:   # 靠墙停着的推床
						s.at(at+1.2,0,(a if side==0 else b)+k*.62,PI/2)
						Art.bed(s,0,0,tint,false)
						s.pop()
					elif u[0]-at>2.0: Art.wheelchair(s,at+.6,(a if side==0 else b)+k*.5,0.0 if k>0 else PI)
			at = maxf(at,u[1])
	for e in 2:
		var x: float = [q.x0,q.x1][e]
		var k := 1-e*2
		var what: String = q.get("ends",["窗","窗"])[e]
		if what=="通": continue
		s.wall_z(a,b,x-k*.06,.12,F,top,[[q.zc-.85,q.zc+.85,.95,2.4]] if what=="窗" else [],Shaper.PAINT,WALL)
		if what!="窗": continue
		s.glass(Vector3(x-k*.06,.95,q.zc-.85),Vector3(x-k*.06,.95,q.zc+.85),Vector3(x-k*.06,2.4,q.zc+.85),Vector3(x-k*.06,2.4,q.zc-.85),Vector3(k,0,0))
		for z: float in [q.zc-.85,q.zc,q.zc+.85]: s.box(minf(x,x-k*.1),.95,z-.03,maxf(x,x-k*.1),2.4,z+.03,Shaper.GLOSS,WHITE)
		for y: float in [.95,2.4]: s.box(minf(x+k*.08,x-k*.1),y-.04,q.zc-.9,maxf(x+k*.08,x-k*.1),y+.04,q.zc+.9,Shaper.GLOSS,WHITE)
		Art.plant(s,x+k*.4,q.zc-q.c+.4,1.35)
		Art.plant(s,x+k*.4,q.zc+q.c-.4,1.1)
	# 横在走廊上头的导向牌：两面都有字
	var left: Array = rooms.filter(func(r): return r.no and r.xc<q.get("core",0.0))
	var right: Array = rooms.filter(func(r): return r.no and r.xc>q.get("core",0.0))
	for g in [[left,-1.0],[right,1.0]]:
		if g[0].is_empty(): continue
		var x: float = q.get("core",0.0)+g[1]*q.get("board",6.2)
		if skip and x>skip[0] and x<skip[1]: x = skip[0]-.6 if g[1]<0 else skip[1]+.6
		if x<q.x0+.4 or x>q.x1-.4: continue
		var y := top-.46
		s.box(x-.05,y,a+.3,x+.05,y+.34,b-.3,Shaper.GLOSS,DARK)
		for e: float in [-1.0,1.0]:
			Parts.lit(s,minf(x+e*.05,x+e*.055),y+.02,a+.32,maxf(x+e*.05,x+e*.055),y+.32,b-.32,tint.darkened(.25),.5,Shaper.SCREEN)
			s.tube(Vector3(x,y+.34,q.zc+e*(q.c-.5)),Vector3(x,top,q.zc+e*(q.c-.5)),.012,.012,6,Shaper.CHROME,ALU)
		var nos: Array = g[0].map(func(r): return r.no)
		nos.sort()
		var far := "%d — %d" % [nos[0],nos[-1]]
		_words.append([Vector3(x-g[1]*.06,y+.17,q.zc),-g[1]*PI/2,"%s\n%s" % [far,plan.name],.115,WHITE,20.0])
		_words.append([Vector3(x+g[1]*.06,y+.17,q.zc),g[1]*PI/2,"电梯 · 楼梯\n%d 层" % q.storey,.115,WHITE,20.0])
	# 走廊里的零碎：推床、轮椅、布告、长椅
	var rng := RandomNumberGenerator.new()
	rng.seed = q.seed*31+q.storey
	for r in rooms:
		if r.style!="门" or r.w<3.4: continue
		s.push(r.xf)
		var x: float = -r.w/2+.55
		if r.wide and r.w>5.6: x = -r.w/2+.5
		if r.door-r.gap*1.5-.2>x+.45 and rng.randf()<.5:
			s.at(x,0,.12,-PI/2)
			Art.poster(s,0,0,1,rng.randi()%5,1.55,.62,.86)
			s.pop()
		s.pop()

func _hydrant(s: Shaper,x: float,z: float,k: float) -> void:   # 嵌墙的消火栓箱
	s.at(x,0,z,0.0 if k>0 else PI)
	s.box(-.36,.95,0,.36,1.85,.05,Shaper.GLOSS,Color("b9302c"))
	s.box(-.29,1.25,.05,.29,1.78,.056,Shaper.GLOSS,Color("d9e2e4"))
	s.lathe(Vector3(0,1.5,.052),[[.0,0],[.18,0]],24,Shaper.PLAIN,Color("c9b48a"))
	s.box(-.2,1.03,.05,.2,1.15,.056,Shaper.PLAIN,WHITE)
	s.pop()

# ───────── 搭起来（主线程，一帧搭一样） ─────────
func _build_next() -> void:
	for i in _tasks.size():
		var t: Array = _tasks[i]
		if not ready_ and t[1]: break           # 先有走廊
		if not WorkerThreadPool.is_task_completed(t[0]): continue
		WorkerThreadPool.wait_for_task_completion(t[0])
		_tasks.remove_at(i)
		if t[1]: _furnish(t[1])
		else: _raise()
		return

## 等不及了：人马上就要站上来
func finish(all := false) -> void:
	while _tasks and (all or not ready_):
		var t: Array = _tasks.pop_front()
		WorkerThreadPool.wait_for_task_completion(t[0])
		if t[1]: _furnish(t[1])
		else: _raise()

func _raise() -> void:
	var mi := _shell.build("走廊")
	_quiet(mi)
	add_child(mi)
	_body = mi.get_node("碰撞")
	_shell = null
	for w in _words: _label(self,w[0],w[1],w[2],w[3],w[4],w[5])
	for x: float in _lamps: _lamp(self,Vector3(x,q.h-.05,q.zc),1.9,7.5)
	_boards_up()
	var s := Shaper.quick()
	Art.leaf(s,1)
	var leaf := s.mesh()
	for r in rooms:
		if r.style=="敞": continue
		r.leaves = []
		for k in (2 if r.wide else 1):
			var d := MeshInstance3D.new()
			d.name = "门%d_%d" % [r.no,k]
			d.mesh = leaf
			d.transform = r.xf*Transform3D(Basis.from_scale(Vector3(.98 if r.wide else 1.2,.853,1)),Vector3.ZERO)
			_quiet(d)
			d.visibility_range_end = 60
			add_child(d)
			r.leaves.append(d)
		_swing(r)
	_pointer = _label(self,Vector3.ZERO,0,"请到这里\n▼",.16,Color("ff9d2e"),40)
	_pointer.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_pointer.outline_size = 10
	_pointer.outline_modulate = Color("2a1c10")
	_pointer.hide()
	ready_ = true

func _quiet(node: Node) -> void:
	for g in [node]+node.find_children("*","GeometryInstance3D",true,false):
		if not g is GeometryInstance3D: continue
		g.layers = LAYER
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _label(to: Node3D,at: Vector3,yaw: float,words: String,size: float,ink := WHITE,far := 24.0) -> Label3D:
	var l := Label3D.new()
	l.font = FONT
	l.text = words
	l.font_size = 64
	l.outline_size = 0
	l.pixel_size = size/64
	l.modulate = ink
	l.position = at
	l.rotation.y = yaw
	l.layers = LAYER
	l.visibility_range_end = far
	to.add_child(l)
	return l

func _lamp(to: Node3D,at: Vector3,energy: float,reach: float,angle := 80.0,c := Color("fff2dc")) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = at
	l.rotation.x = -PI/2
	l.spot_range = reach
	l.spot_angle = angle
	l.spot_angle_attenuation = .4
	l.spot_attenuation = .7
	l.light_energy = energy
	l.light_specular = .3
	l.light_color = c
	l.light_cull_mask = LAYER
	l.distance_fade_enabled = true
	l.distance_fade_begin = 22
	l.distance_fade_length = 6
	l.add_to_group("自管灯")
	to.add_child(l)
	light.lamp(l,.7)
	return l

## 家具脚下压一块软影：照碰撞盒的底面画，一间屋子一张网格
static func soft(solids: Array,to: Node3D,floors := [[.0,.13,.0865]]) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for o in solids:
		var half: Vector3 = o[1]/2
		var at: Transform3D = o[0]
		var base := at.origin.y-half.y
		if absf(at.basis.y.y)<.99 or half.y*2>2.4 or maxf(half.x,half.z)>3.2: continue
		var y := -1.0
		for f in floors: if base>=f[0] and base<=f[1]: y = f[2]
		if y<0: continue
		any = true
		var e := Vector2(half.x,half.z)+Vector2.ONE*.34
		for k in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
			var p: Vector2 = k*e
			st.set_uv(p)
			st.set_uv2(Vector2(half.x,half.z))
			st.set_normal(Vector3.UP)
			var w := at.basis*Vector3(p.x,0,p.y)+at.origin
			st.add_vertex(Vector3(w.x,y,w.z))
	if not any: return
	st.set_material(_ink)
	var mi := MeshInstance3D.new()
	mi.name = "脚下的影"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)

static func _shaded(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m
static var _ink := _shaded("res://着色器/墨影.gdshader")
static var pulse := _shaded("res://着色器/监护仪.gdshader")

func _furnish(r: Dictionary) -> void:
	var s: Shaper = r.s
	r.erase("s")
	if s.surf:
		var mi := s.build("家什")
		r.node.add_child(mi)
		r.body = mi.get_node_or_null("碰撞")
	soft(s.solids,r.node)
	for p: Vector2 in _spread(r.get("panels",[])): r.lamps.append(_lamp(r.node,Vector3(p.x,q.h-.02,p.y),2.0,6.5,84))
	var panes: Array = r.get("panes",[])
	if panes:
		var o: Array = panes[panes.size()/2]
		light.window(Vector3((o[0]+o[1])/2,o[3]-.1,-r.d+.1),Vector3(0,-.6,1),5.5,1.3)
		var l: Light3D = light._windows[-1][0]
		l.light_cull_mask = LAYER
		l.reparent(r.node,false)
	for i in r.m.screen.size(): _screen(r,r.m.screen[i],i)
	for x in r.m.move: _moving(r,x)
	_quiet(r.node)
	_uses(r)
	if r.kind=="餐厅" and is_instance_valid(world):
		r.hospitality=load("res://脚本/餐旅岗位.gd").canteen(world,r,String(q.get("title","医院"))+"食堂")
	for i in r.m.staff.size(): _posts.append({room=r,role=r.m.staff[i][2],at=r.m.staff[i][0],yaw=r.m.staff[i][1],key=[r.no,"岗",i]})
	for i in r.m.lie.size():
		if _taken_bed(r,i): _posts.append({room=r,role="病人",at=r.m.lie[i][0],yaw=r.m.lie[i][1],lie=true,key=[r.no,"床",i]})
	for i in r.m.sit.size():
		if absi(hash([q.seed,r.no,i,"坐"]))%100<(30 if r.kind in ["候诊","输液","大厅","餐厅"] else 12 if r.kind in ["病房","诊室"] else 0):
			_posts.append({room=r,role="客",at=r.m.sit[i][0],yaw=r.m.sit[i][1],sit=true,key=[r.no,"座",i]})

func _taken_bed(r: Dictionary,i: int) -> bool: return r.kind=="手术" and r.act=="" or r.kind in ["病房","单间","重症"] and absi(hash([q.seed,r.no,i,"住"]))%100<62

static func _spread(list: Array) -> Array:   # 灯盘多的屋子，灯隔着放
	if list.size()<=2: return list
	var out := []
	for i in list.size(): if i%2==0: out.append(list[i])
	return out.slice(0,4)

func _screen(r: Dictionary,at: Array,i: int) -> void:
	var m := QuadMesh.new()
	m.size = Vector2(.45,.32)
	m.material = pulse
	var mi := MeshInstance3D.new()
	mi.name = "监护仪屏"
	mi.mesh = m
	mi.position = at[0]
	mi.rotation.y = at[1]
	r.node.add_child(mi)
	mi.set_instance_shader_parameter("beat",1.05+.09*((i*3+r.no)%5))
	mi.set_instance_shader_parameter("shift",i*1.7+r.no)

func _boards_up() -> void:   # 走廊吊着的叫号屏
	var x: float = q.get("led",q.get("core",0.0))
	if q.has("skip"): return
	var s := Shaper.quick()
	var y: float = q.h-.42
	s.box(-.06,y,-1.0,.06,y+.4,1.0,Shaper.GLOSS,Color("20262a"))
	for e: float in [-1.0,1.0]:
		Parts.lit(s,minf(e*.06,e*.064),y+.03,-.97,maxf(e*.06,e*.064),y+.37,.97,Color("071410"),.5,Shaper.SCREEN)
		s.tube(Vector3(0,y+.4,e*.7),Vector3(0,q.h+F,e*.7),.012,.012,6,Shaper.CHROME,ALU)
	var mi := s.build("叫号屏")
	mi.position = Vector3(x,0,q.zc)
	_quiet(mi)
	add_child(mi)
	for e: float in [-1.0,1.0]: _boards.append(_label(mi,Vector3(e*.07,y+.2,0),e*PI/2,"",.12,Color("ff9a5c"),20))

# ───────── 会动的 ─────────
func _bit(r: Dictionary,title: String,at: Vector3,draw: Callable) -> MeshInstance3D:
	var s := Shaper.quick()
	draw.call(s)
	var mi := s.build(title)
	mi.position = at
	r.node.add_child(mi)
	return mi

func _moving(r: Dictionary,x: Array) -> void:
	var at: Vector3 = x[1]
	var node: Node3D
	match x[0]:
		"烟","热气":
			node = Node3D.new()
			node.position = at
			r.node.add_child(node)
			for i in 5:
				var mi := _bit(r,"气",Vector3.ZERO,func(s: Shaper) -> void: s.ell(Vector3.ZERO,Vector3(.045,.05,.045),8,5,Shaper.FROST,Color("eef0ee")))
				mi.reparent(node,false)
		"风箱": node = _bit(r,"风箱",at,func(s: Shaper) -> void: s.tube(Vector3(0,-.16,0),Vector3(0,.16,0),.1,.1,18,Shaper.CORRUGATED,Color("2f4a55"),true))
		"娃娃": node = _bit(r,"小宝宝",at,func(s: Shaper) -> void:
			s.ell(Vector3(0,.05,.12),Vector3(.1,.075,.2),16,10,Shaper.CLOTH,[Color("f3d3d6"),Color("cfe0ee"),Color("f2e6c4")][roundi(at.x*3+40)%3])
			s.ell(Vector3(0,.06,-.13),Vector3(.065,.062,.07),16,10,Shaper.PAINT,Color("eec3a6"))
			s.ell(Vector3(0,.08,-.15),Vector3(.066,.055,.068),14,8,Shaper.CLOTH,Color("fbf6ee")))
		"扫描床": node = _bit(r,"扫描床板",at,func(s: Shaper) -> void:
			s.box(-.24,0,-1.0,.24,.05,1.0,Shaper.GLOSS,Color("eceeea"))
			s.box(-.21,.05,-.96,.21,.1,.96,Shaper.CLOTH,Color("35454d"))
			s.ell(Vector3(0,.13,-.8),Vector3(.16,.045,.12),12,7,Shaper.CLOTH,Color("e9ece8")))
		"扫描环": node = _bit(r,"扫描环",at,func(s: Shaper) -> void:
			for i in 3: Parts.lit(s,cos(i*TAU/3)*.5-.05,sin(i*TAU/3)*.5-.05,0,cos(i*TAU/3)*.5+.05,sin(i*TAU/3)*.5+.05,.012,Color("7fe0ff"),2.2))
		"离心机": node = _bit(r,"离心机",at,func(s: Shaper) -> void:
			for i in 6: s.tube(Vector3(cos(i*TAU/6)*.15,0,sin(i*TAU/6)*.15),Vector3(cos(i*TAU/6)*.15,.03,sin(i*TAU/6)*.15),.03,.03,8,Shaper.GLOSS,Color("c8433a") if i%2 else Color("e0b23c"),true))
		"样品盘": node = _bit(r,"样品盘",at,func(s: Shaper) -> void:
			s.tube(Vector3(0,0,0),Vector3(0,.02,0),.34,.34,28,Shaper.CHROME,ALU,true)
			for i in 14: s.tube(Vector3(cos(i*TAU/14)*.28,.02,sin(i*TAU/14)*.28),Vector3(cos(i*TAU/14)*.28,.1,sin(i*TAU/14)*.28),.016,.016,7,Shaper.GLOSS,[Color("bb3946"),Color("e0b23c"),Color("7a4aa0")][i%3],true))
		"跑步带": node = _bit(r,"跑步带",at,func(s: Shaper) -> void:
			for i in 8: s.box(-.36,0,-.8+i*.2,.36,.006,-.72+i*.2,Shaper.PLAIN,Color("4a5358")))
	if node: _spinning.append([x[0],node,r,at])

func _spin(t: float) -> void:
	for x in _spinning:
		var n: Node3D = x[1]
		if not n.is_visible_in_tree(): continue
		var at: Vector3 = x[3]
		match x[0]:
			"烟","热气":
				for i in n.get_child_count():
					var u := fposmod(t*.22+i*.2,1.0)
					var c: Node3D = n.get_child(i)
					c.position = Vector3(sin(t*1.3+i*2)*.05*u+(i-2)*(.1 if x[0]=="热气" else 0.0),u*.75,cos(t*1.1+i)*.04*u)
					c.scale = Vector3.ONE*(.35+u*1.1)*(1-smoothstep(.65,1,u))+Vector3.ONE*.01
			"风箱": n.scale.y = .62+.38*sin(t*1.9+at.x)
			"娃娃": n.scale = Vector3.ONE*(1+.02*sin(t*3.3+at.x*5))
			"扫描环": n.rotation.z = t*(5.0 if bed and bed.room==x[2] else .5)
			"离心机": n.rotation.y = t*9
			"样品盘": n.rotation.y = floorf(t*.8)*TAU/14+smoothstep(.6,1.0,fposmod(t*.8,1.0))*TAU/14
			"跑步带": n.position.z = at.z+fposmod(t*.5,.2)

# ───────── 人 ─────────
static var _made := {}      # [行当, 第几个] -> {look, data, mesh}
static var _sewing := -1

## 衣裳先在别的线程里裁好
static func _wardrobe() -> void:
	if _sewing>=0 or not _made.is_empty(): return
	for role: String in LOOKS:
		for i in LOOKS[role].size():
			var o: Array = LOOKS[role][i]
			var a := Actor.new()
			a.coat = Color(o[4]) if o[4] else Color.WHITE
			a.grown(o[0],o[1],o[2],o[3],o[4]!="")
			if role=="病人":
				a.look.hat = ""
				if a.look.get("gear") is Array: a.look.gear = []
			_made[[role,i]] = {look=a.look}
			a.free()
	_sewing = WorkerThreadPool.add_task(func() -> void: for k in _made: _made[k].data = Actor.tailor_data(_made[k].look),true,"医院衣裳")

static func _sewn() -> bool:
	if _sewing<0: return true
	if not WorkerThreadPool.is_task_completed(_sewing): return false
	WorkerThreadPool.wait_for_task_completion(_sewing)
	_sewing = -1
	return true

static func dressed(role: String,i: int) -> Node3D:
	if not _sewn(): return null
	var list: Array = LOOKS[role]
	var o: Dictionary = _made[[role,i%list.size()]]
	var a := Actor.new()
	a.gear = false
	a.look = o.look
	if o.has("mesh"): Actor._wardrobe[o.look.hash()] = o.mesh
	else:
		a.prepared = o.data
		o.mesh = a._tailor()
	return a

func _night() -> bool: return _hour<7 or _hour>=21

func _wanted(p: Dictionary) -> bool:
	if p.role=="病人" and p.room.kind=="手术": return not _night()
	if p.role in ["医生","护士","手术","厨师","客"] and _night() and (p.room.kind in Rooms.DAYTIME or p.role in ["客","手术"]): return false
	if p.get("sit",false) and seat and seat.room==p.room and seat.at.distance_to(p.at)<.3: return false
	return true

func _crowd(you: Vector3) -> void:
	var here := {}
	for a in people.duplicate():
		here[a.post.key] = true
		if you.distance_to(a.post.room.xf*a.post.at)>NEAR+7 or not _wanted(a.post): _send_home(a)
	if people.size()>=MANY: return
	var best := {}
	var gap := NEAR
	for p in _posts:
		if here.has(p.key): continue
		var d: float = you.distance_to(p.room.xf*p.at)
		if d<gap and _wanted(p):
			gap = d
			best = p
	if best: _come(best)

func _send_home(a: Dictionary) -> void:
	people.erase(a)
	a.node.queue_free()

func _come(p: Dictionary) -> void:
	var a: Node3D
	if p.role=="客":
		var folk = world.city._details.interiors.folk
		if folk==null or folk.kept.is_empty(): return
		a = folk.person(GUESTS[absi(hash(p.key))%GUESTS.size()])
	else: a = dressed(p.role,absi(hash(p.key)))
	if a==null: return
	p.room.node.add_child(a)
	a.position = p.at
	var who := {node=a,post=p,yaw=p.yaw}
	people.append(who)
	if p.get("lie",false):
		_lie(a,p.at,p.yaw,p.room.kind,0.0)
		var s := Shaper.quick()   # 盖着的被子，鼓起来一块
		var c := Color("4f9f92") if p.room.kind=="手术" else tint.lerp(Color.WHITE,.55)
		s.ell(Vector3(0,.8,.42),Vector3(.5,.3,.72),22,12,Shaper.CLOTH,c)
		s.ell(Vector3(0,.82,-.22),Vector3(.43,.24,.16),18,10,Shaper.CLOTH,Color("fbfbf7") if p.room.kind!="手术" else c)
		var over := s.build("被子")
		over.transform = Transform3D(Basis(Vector3.UP,p.yaw),Vector3(p.at.x,0,p.at.z))
		p.room.node.add_child(over)
		_quiet(over)
		a.tree_exited.connect(over.queue_free)
	elif p.get("sit",false):
		a.position = p.at+Vector3(0,-.35,0)
		a.sit(p.yaw,-.25)
	else: a.pose(p.yaw,0,0,false,false)
	_quiet(a)
	if p.role in ["医生","护士","病人"] and not p.room.kind in ["手术"]:
		var words: String = {"医生":"跟医生聊两句","护士":"问护士","病人":"看看病人"}[p.role]
		var spot := Spot.make(p.room.node,p.at+(Vector3.UP*.02 if p.get("lie",false) else Vector3.UP*.9),Vector3(.7,.5,.9) if p.get("lie",false) else Vector3(.55,.85,.45),words,_chat.bind(who))
		a.tree_exited.connect(spot.queue_free)

func _lie(a: Node3D,at: Vector3,yaw: float,kind: String,t: float) -> void:
	a.reset_pose(false)
	a.position = at+Basis(Vector3.UP,yaw)*Vector3(0,.04,.8)
	a.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-PI/2)*Basis(Vector3.UP,PI)*Basis.from_scale(a.scale)
	for leg in a.legs: leg.visible = false   # 腿在被子里
	for i in 2: a.reach(i,Vector3((i*2-1)*.13,1.0,-.17-.012*sin(t*1.5)))
	a.expression(0.0 if _night() or kind in ["重症","手术"] else .8)

func _act(you: Vector3,t: float) -> void:
	for a in people:
		if not a.post.room.node.visible: continue
		var n: Node3D = a.node
		var p: Dictionary = a.post
		if p.get("lie",false): _lie(n,p.at,p.yaw,p.room.kind,t+p.at.x)
		elif not p.get("sit",false):
			var gap: Vector3 = p.room.xf.affine_inverse()*you-p.at
			var want: float = p.yaw
			if Vector2(gap.x,gap.z).length()<3.6 and p.role!="手术": want = p.yaw+clampf(angle_difference(p.yaw,atan2(-gap.x,-gap.z)),-1.0,1.0)
			a.yaw = lerp_angle(a.yaw,want,.08)
			n.pose(a.yaw,0,0,false,false)
			if p.role=="手术" or p.room.kind=="餐厅": for i in 2: n.reach(i,Vector3((i*2-1)*.14,1.12+.03*sin(t*2.2+i*2),-.4-.04*cos(t*1.7+i)))
			elif want==p.yaw and p.room.kind in ["检验","药房","采血","诊室"]: for i in 2: n.reach(i,Vector3((i*2-1)*.17,1.02+.025*sin(t*2.6+i*1.7),-.38))

const LINES := {"医生":["有哪儿不舒服，坐下慢慢说。","片子出来了我看看，别自己吓自己。","按时吃药，少熬夜，比什么都强。","今天号有点多，辛苦您等一会儿。","多喝水，多走动，下周来复查。"],
	"护士":["有事按床头的铃，我马上到。","轻一点，里头病人刚睡着。","找几床？我给您看看。","电梯出来左手边，看墙上的颜色走。","探视到晚上八点，别太晚啊。"],
	"病人":["谢谢你来看我，好多了。","大夫说再住两天就能回家。","隔壁床老爷子下棋可厉害了。","窗外那棵树，我数过，一百多片叶子。","今天能下床走两步了。"]}
func _chat(a: Dictionary) -> void:
	var role: String = a.post.role
	if role=="病人" and (_night() or a.post.room.kind=="重症"): return _say("睡得正沉，别吵醒了" if a.post.room.kind!="重症" else "仪器一下一下地响，他睡着呢")
	if role!="病人" and role=="护士":
		var to := _directions()
		if to: return _say("护士："+to)
	var list: Array = LINES[role]
	_say(("%s：" % role if role!="病人" else "病人：")+list[absi(hash([a.post.key,floori(Time.get_ticks_msec()/4000.0)]))%list.size()])
	if role=="病人": _change(5,3)

# ───────── 走廊里来回走的 ─────────
func _walkers() -> void:
	if walkers or not _sewn() or not ready_: return
	for i in 2:
		var a := dressed(["护士","病人"][i],q.storey+i)
		if a==null: return
		add_child(a)
		var prop := Shaper.quick()
		if i==0: Art.trolley(prop)
		else: Art.drip(prop,0,0)
		var mi := prop.build("推着的")
		mi.position = Vector3(0,0,-.72) if i==0 else Vector3(.34,-F,-.3)
		mi.get_node_or_null("碰撞").queue_free() if mi.has_node("碰撞") else null
		a.add_child(mi)
		_quiet(a)
		var span := _walk_span()
		var z: float = q.zc+(.55 if i==0 else -.6)*minf(1,q.c/1.45)
		a.position = Vector3(lerpf(span[0],span[1],.25+.5*i),F,z)
		walkers.append({node=a,z=z,to=span[i],i=i,yaw=0.0,phase=0.0,wait=0.0,near=false})

func _walk_span() -> Array:
	var skip: Array = q.get("skip",[])
	return [q.x0+1.6,q.x1-1.6] if skip.is_empty() else [skip[1]+1.0,q.x1-1.6]

func _stroll(dt: float,you: Vector3) -> void:
	for w in walkers:
		var a: Node3D = w.node
		a.visible = not (_night() and w.i==1)
		if not a.visible: continue
		if w.wait>0:
			w.wait -= dt
			a.pose(w.yaw,0,0,false,false)
			if w.i==0: for k in 2: a.reach(k,Vector3((k*2-1)*.2,.97,-.4))
			if w.wait<=0 and w.near:
				w.near = false
				w.to = _walk_span()[1]
			continue
		var way := signf(w.to-a.position.x)
		var gap := you-a.position
		var held_up: bool = absf(gap.z)<.75 and gap.x*way>0 and absf(gap.x)<1.7
		var pace := 0.0 if held_up else PACE*(.55 if w.i==1 else 1.25 if w.near else .85)
		a.position.x = move_toward(a.position.x,w.to,pace*dt)
		w.phase += pace*dt*5.8
		w.yaw = lerp_angle(w.yaw,-PI/2 if way>0 else PI/2,1-exp(-dt*6))
		a.pose(w.yaw,0,w.phase,false,false,false,false,false,Vector3(0,0,-pace))
		if w.i==0: for k in 2: a.reach(k,Vector3((k*2-1)*.2,.97,-.4))
		else: a.reach(1,Vector3(.34,1.15,-.3))
		if absf(a.position.x-w.to)<.05:
			w.wait = 4.0
			if w.near: _say("护士：来了来了，怎么了？……没事就好，有事再按")
			else:
				var span := _walk_span()
				w.to = span[0] if absf(w.to-span[1])<.1 else span[1]

# ───────── 每一帧 ─────────
func _swing(r: Dictionary) -> void:
	var k := smoothstep(0,1,r.open)
	var g: float = r.gap/2
	if r.wide:
		r.leaves[0].position = r.xf*Vector3(r.door-.98-k*.94,0,.165)
		r.leaves[1].position = r.xf*Vector3(r.door+k*.94,0,.165)
	else: r.leaves[0].position = r.xf*Vector3(r.door-.6-k*1.12,0,.165)

func _process(dt: float) -> void:
	if _tasks: _build_next()
	if world==null or not ready_: return
	var cam := get_viewport().get_camera_3d()
	if cam==null or not is_visible_in_tree(): return
	var you := to_local(world.player.global_position)
	var level: bool = you.y>-1.0 and you.y<q.h
	var eye := to_local(cam.global_position)
	var own := room_at(eye)
	for r in rooms:
		if r.style!="敞":
			var o: Vector3 = r.xf.affine_inverse()*you
			var want: bool = level and absf(o.x-r.door)<r.gap/2+.65 and o.z>-1.7 and o.z<2.1
			var was: float = r.open
			r.open = move_toward(r.open,float(want),dt*2.0)
			if r.open!=was: _swing(r)
		var see: bool = own.is_empty() or own.style=="敞" or own.open>.01 or own.get("glazed",false)
		r.node.visible = is_same(r,own) or see and level and (r.style!="门" or r.open>.01 or r.kind in ["重症","检验","示教"] and r.w>5.6) and absf(eye.x-r.xc)<48
	var t := Time.get_ticks_msec()*.001
	_spin(t)
	_act(you,t)
	_stroll(dt,you)
	if seat: _sitting(dt)
	if bed: _lying(dt)
	_look -= dt
	if _look>0: return
	_look = .12
	_tick(you)

func _tick(you: Vector3) -> void:
	var hour := int(world.day_night.hour)
	if hour!=_hour:
		_hour = hour
		for r in rooms:   # 夜里病房关大灯，只留床头那一点；没人的屋子也关
			var dark: bool = _night() and r.kind in ["病房","单间"]+Rooms.DAYTIME
			for l: Light3D in r.lamps: l.visible = not dark
	_crowd(you)
	_walkers()
	var visit: Dictionary = world.player.life.data.get("visit",{})
	var to := Care.next(visit)
	var goal: Dictionary = {}
	if not visit.is_empty(): for r in rooms: if r.act==to: goal = r
	_pointer.visible = not goal.is_empty()
	if goal: _pointer.position = goal.xf*Vector3(goal.door,q.h-.35+.04*sin(Time.get_ticks_msec()*.004),.7)
	_call -= .12
	if _call>0: return
	_call = 7.0
	_number = (_number+1)%900
	var list: Array = rooms.filter(func(r): return r.kind in ["诊室","超声","CT","DR","口腔","眼科","中医","内镜","采血"])
	var clock := "%02d:%02d" % [int(world.day_night.hour),int(fmod(world.day_night.hour,1.0)*60)]
	if goal: called = "%s  请您到 %d %s" % [clock,goal.no,goal.name]
	elif list.is_empty() or _night(): called = "%s   %s" % [clock,plan.name]
	else:
		var r: Dictionary = list[_number%list.size()]
		called = "%s  请 A%03d 号\n到 %d %s" % [clock,20+_number,r.no,r.name]
	for l in _boards: l.text = called

# ───────── 能动手的 ─────────
func _say(words: String) -> void: world.notice.emit(words)
func _change(what: int,k: float) -> void: if world.player.life.data.enabled: world.player.life.change(what,k)

func _uses(r: Dictionary) -> void:
	for u in r.m.use:
		var code: String = u[3]
		var words: String = u[2]
		if code in ["就诊","手术室","药房"]:
			if code=="药房" and r.act!="药房": words = "看看药架"
			elif code=="手术室" and r.act!="手术室": continue
			else: words = {"就诊":"%s · 就诊 ¥12" % r.name,"手术室":"确认手术 ¥30","药房":"处方取药 ¥8"}[code]
		var spot := Spot.make(r.node,u[0],u[1],words,_use.bind(code,r,u[0]))
		if code=="打饭": r.hospitality_food_spot = spot
		if code=="喝水": spot.words = func() -> String: return "饮水服药" if Care.next(_visit())=="服药" else "接杯温水"
	if r.act=="复苏室" and r.m.lie: Spot.make(r.node,r.m.lie[0][0]+Vector3(0,.02,0),Vector3(1.2,.6,1.8),"术后观察",_use.bind("复苏室",r,Vector3.ZERO))
	for i in r.m.sit.size():
		Spot.make(r.node,r.m.sit[i][0]+Vector3(0,.02,0),Vector3(.56,.92,.56),"坐一会儿",_sit.bind(r,i))
	if r.kind in ["病房","单间","诊室","超声","值班","中医"]:
		for i in r.m.lie.size(): if not _taken_bed(r,i):
			Spot.make(r.node,r.m.lie[i][0]-Vector3.UP*.4,Vector3(1.0,.5,1.9) if absf(sin(r.m.lie[i][1]))<.5 else Vector3(1.9,.5,1.0),"躺下歇会儿",_lie_down.bind(r,r.m.lie[i][0],r.m.lie[i][1],false))

func _visit() -> Dictionary: return world.player.life.data.get("visit",{})

## 下一步该去哪：照着就诊单说
func _directions() -> String:
	if _visit().is_empty(): return ""
	var to := Care.next(_visit())
	return "您下一步是%s，%s" % [to,q.where.call(to) if q.has("where") else "看走廊的牌子"]

func _care(action: String) -> void: world.hospital._use(action)

func _use(code: String,r: Dictionary,at: Vector3) -> void:
	var life = world.hospital.life
	var d: Dictionary = world.player.life.data
	var dice := absi(hash([world.day_night.date,code,q.seed]))
	var to := Care.next(_visit())
	match code:
		"就诊":
			if r.act and to==r.act: _care(to)
			elif not _visit().is_empty() and to in ["内科","儿科","骨科","急诊外科"]: _say("医生：您挂的是%s，%s" % [to,q.where.call(to) if q.has("where") else "走廊牌子上有"])
			elif r.act: _say("医生：先到一楼挂个号，再来找我")
			else: _say("医生：%s" % LINES["医生"][dice%LINES["医生"].size()])
		"手术室","复苏室": _care(code)
		"药房":
			if r.act=="药房": _care(code)
			else: _say("架子上一格一格码得整整齐齐，标签朝外")
		"自助","问询":
			if to=="挂号" and Care.symptom(d)!="" : _care("挂号")
			elif to!="挂号": _say(("导诊：" if code=="问询" else "")+_directions())
			else: _say(q.guide.call() if q.has("guide") else "导诊：%d 层是%s" % [q.storey,plan.name])
		"如厕":
			var room: Node3D = r.node
			world.player.restroom.emit(room.global_transform * Transform3D(Basis(Vector3.UP,PI/2),at-Vector3.UP*.43),false)
		"喝水":
			if to=="服药": _care("服药")
			else:
				_change(2,15)
				_say("温水下肚，舒服多了")
		"洗手":
			_change(4,6)
			_say("打上洗手液，搓够二十秒，冲干净")
		"呼叫":
			if walkers.is_empty(): return _say("铃响了两声")
			walkers[0].to = r.xf.origin.x+r.door*r.xf.basis.x.x
			walkers[0].wait = 0.0
			walkers[0].near = true
			_say("铃响了，走廊那头护士推着车过来了")
		"视力": _say("捂住左眼，从上往下念……%.1f，%s" % [[4.7,4.9,5.0,5.1,5.2][dice%5],"眼睛不错" if dice%5>1 else "少看会儿手机"])
		"心电": _say("贴上电极躺平，纸慢慢吐出来：窦性心律，每分钟 %d 次" % (62+dice%22))
		"身高":
			var years: float = life.years() if life.active() else 25.0
			var tall := lerpf(52,168,clampf(years/17.0,0,1)**.62)+(dice%9 if years>17 else 0)
			_say("站直，别踮脚。身高 %.1f 厘米，体重 %.1f 公斤" % [tall,(tall/100)**2*(16.5+minf(years,30)*.18)])
		"血压": _say("袖带慢慢鼓起来……%d / %d，%s" % [108+dice%24,68+dice%14,"正常"])
		"肺活量": _say("深吸一口气，一口气吹到底——%d 毫升" % (2600+dice%1900))
		"抽血":
			_change(5,-2)
			_say("攥拳，松手……好了。棉签按住五分钟，报告半小时后自助机上打")
		"把脉": _say("大夫三根手指搭了半天：%s" % ["脉象平稳，早点睡","有点上火，少吃辣","累着了，歇两天","底子不错，接着练"][dice%4])
		"胸片": _say("胸口贴紧，吸气——憋住——好了。医生在隔壁看了一眼：没事")
		"扫描": _lie_down(r,at,0.0,true)
		"打饭":
			if d.enabled and d.cash<10: return _say("现金不足，一份饭 ¥10")
			if d.enabled: d.cash -= 10
			_change(1,34)
			_change(5,4)
			_say("一荤两素一碗米饭，阿姨手没抖，吃得挺饱")
		"果篮":
			if d.enabled and d.cash<15: return _say("现金不足，果篮 ¥15")
			if d.enabled: d.cash -= 15
			_change(5,8)
			_say("挑了个果篮，苹果红，橘子香。楼上有人等着呢")

# 坐：跟附属医院大厅的椅子一样，迈一步就起身
func _sit(i: int,r: Dictionary) -> void:
	var p: Player = world.player
	if p.baby or p.held or p.riding or p.flying or p.locked: return
	var at: Vector3 = r.m.sit[i][0]
	for a in people: if a.post.get("sit",false) and a.post.room==r and a.post.at.distance_to(at)<.3: return _say("这儿有人")
	stand()
	seat = {room=r,at=at,yaw=r.m.sit[i][1],t=0.0}
	if r.body: p.add_collision_exception_with(r.body)
	p.global_position = r.node.to_global(at+Vector3.UP*.02)
	p.velocity = Vector3.ZERO
	p.shop_seated = true
	p.look_to(r.node.global_rotation.y+seat.yaw,-.05)
	p.reset_physics_interpolation()
	_say("坐下歇会儿 · 迈一步就起身")

func stand() -> void:
	if not seat: return
	var p: Player = world.player
	var was := seat
	seat = {}
	p.shop_seated = false
	if was.room.body: p.remove_collision_exception_with(was.room.body)
	if p.global_position.distance_to(was.room.node.to_global(was.at))<1.5 and not p.riding:
		p.global_position = was.room.node.to_global(was.at+Basis(Vector3.UP,was.yaw)*Vector3(0,.02,-.62))
		p.reset_physics_interpolation()

func _sitting(dt: float) -> void:
	seat.t += dt
	if seat.t<.15: return
	var p: Player = world.player
	if p.locked or p.flying or p.riding or p.held or Vector2(p.velocity.x,p.velocity.z).length()>.4 or p.global_position.distance_to(seat.room.node.to_global(seat.at))>.5: return stand()
	_change(3,dt*.35)

# 躺：检查床、空病床、CT。身子归这儿管，按哪个方向键都是下床
func _lie_down(r: Dictionary,at: Vector3,yaw: float,scan: bool) -> void:
	var p: Player = world.player
	if p.baby or p.held or p.riding or p.flying or p.locked: return
	stand()
	bed = {room=r,at=at,yaw=yaw,t=0.0,scan=scan,board=null,from=p.global_position}
	if scan:
		for x in _spinning: if x[0]=="扫描床" and x[2]==r: bed.board = x
		bed.at = Vector3(at.x,.8,bed.board[3].z)
	p.held = true
	p.velocity = Vector3.ZERO
	p.look_to(r.node.global_rotation.y+yaw+PI,1.15)
	_say("躺平别动，床慢慢送进去了 · 迈一步就下来" if scan else "躺下歇会儿 · 迈一步就起来")

func _lying(dt: float) -> void:
	var p: Player = world.player
	bed.t += dt
	var t: float = bed.t
	var slide := 0.0
	if bed.scan:
		slide = -1.35*(smoothstep(.8,4.5,t)-smoothstep(9.0,12.0,t))
		if bed.board: bed.board[1].position.z = bed.board[3].z+slide
		if t>=12.2 and not bed.get("told",false):
			bed.told = true
			_say("操作间里医生冲你点点头：好了，图像很清楚，可以下来了")
	else: _change(3,dt*.6)
	var head: Vector3 = bed.at+Basis(Vector3.UP,bed.yaw)*Vector3(0,.05,-.72)+Vector3(0,0,slide)
	p.global_position = bed.room.node.to_global(head)
	p.velocity = Vector3.ZERO
	if not p.third_person: p.cam.position = Vector3(0,.16,0)
	else: _lay_body(p)
	if t>.4 and (p.riding or p.locked or not p.held or [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_SPACE].any(func(k): return p._key(k)>.3)): rise()

func _lay_body(p: Player) -> void:
	var a = p._avatar
	if a==null or not a.visible: return
	a.reset_pose(false)
	var yaw: float = bed.room.node.global_rotation.y+bed.yaw-p.global_rotation.y
	a.position = Basis(Vector3.UP,yaw)*Vector3(0,.06,1.55)
	a.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-PI/2)*Basis(Vector3.UP,PI)*Basis.from_scale(a.scale)

func rise() -> void:
	if not bed: return
	var p: Player = world.player
	var was := bed
	bed = {}
	if was.board: was.board[1].position.z = was.board[3].z
	if not p.held: return
	p.held = false
	p.global_position = was.from
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()

## 屋子在不在这层：给「请到哪层」用
func has_act(action: String) -> bool: return rooms.any(func(r): return r.act==action)
