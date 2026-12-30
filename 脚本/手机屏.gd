extends Control
## 手机屏幕上的画面：状态栏、桌面、各个应用、通知。画在一块竖屏的小画面里，由 手机.gd 贴到手里那台机子上。
## 应用里有什么由 手机.gd 的 refresh() 一行行给，这里只管排版、滚动、翻页动画和手指点在哪儿。
const Icons := preload("res://脚本/手机图标.gd")
const Book := preload("res://脚本/手机账.gd")
const W := 330.0
const H := 714.0
const TOP := 92.0          # 应用标题栏底下
const BG := Color("f1f2f6")
const INK := Color("1b1d22")
const MUTED := Color("7c818c")
const LINE := Color("e3e5ea")
const RED := Color("e5453b")
const BLUE := Color("2f7de0")
const GREEN := Color("2fb457")
const DOCK := ["电话","信息","相机","地图"]
const WALLS := [["1b2a5c","d9876b"],["0f5a6b","bfe3b4"],["3a2a5e","e59ab4"],["2b3440","8fa3b5"]]

## 分层：桌面、应用（标题栏）、应用里能滚的那块、最上面的状态栏和通知
class Sheet extends Control:
	var paint: Callable
	func _draw() -> void: paint.call(self)

var phone
var home := Sheet.new()
var app := Sheet.new()
var list := Sheet.new()
var map: Control
var chrome := Sheet.new()
var font := SystemFont.new()
var bold := SystemFont.new()
var wall: Texture2D
var scroll := 0.0
var speed := 0.0
var tall := 0.0            # 内容一共多高
var opening := 1.0         # 应用从图标里展开到哪儿了
var closing := false
var lock := 0.0            # 刚举起来时的锁屏，1 盖满，0 解开
var banner := {}           # 顶上弹出来的通知：{who, text, t}
var toast := ""
var toast_t := 0.0
var flash := 0.0           # 按快门闪一下
var typing := 0.0          # 对面正在输入，还有几秒
var hits := []             # [Rect2, 编号, 能不能点, 哪一层]
var _from := Rect2(W/2-26,H/2-26,52,52)
var _down := {}
var _held := ""
var _tick := 0.0
var _wrapped := {}

func setup(owner_phone) -> void:
	phone = owner_phone
	name = "屏幕"
	size = Vector2(W,H)
	mouse_filter = MOUSE_FILTER_IGNORE
	for f in [font,bold]: f.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans SC","Noto Sans CJK SC","Source Han Sans SC"])
	bold.font_weight = 700
	for q in [[home,_home],[app,_app],[list,_list],[chrome,_chrome]]:
		q[0].paint = q[1]
		q[0].size = size
		q[0].mouse_filter = MOUSE_FILTER_IGNORE
	add_child(home)
	add_child(app)
	app.clip_contents = true
	app.add_child(list)
	list.clip_contents = true
	add_child(chrome)
	fresh()

# ───────── 换页 ─────────
func icon_of(title: String) -> Rect2:
	for q in hits: if q[1]=="页"+title and q[3]==home: return q[0]
	return Rect2(W/2-26,H/2-26,52,52)

## 进了哪一页。从桌面进是从图标展开，里头互相跳就直接换
func enter(from_home: bool, title: String) -> void:
	if from_home:
		_from = icon_of(title)
		opening = 0.0
	closing = false
	scroll = 0.0
	speed = 0.0
	_place()

func leave() -> void:
	closing = true
	opening = 1.0

func fresh() -> void:
	_wrapped.clear()
	hits.clear()
	_place()
	for s in [home,app,list,chrome]: s.queue_redraw()

func settle() -> void:
	opening = 1.0
	lock = 0.0
	if closing:
		closing = false
	_place()
	fresh()

func _head() -> float:
	return 0.0 if phone and phone.page in ["相机","通话"] else TOP

func _place() -> void:
	if not phone: return
	var on: bool = phone.page!="" or closing
	app.visible = on
	home.visible = phone.page!="相机" or opening<1
	var k := opening*opening*(3-2*opening) if not closing else opening
	var s := lerpf(_from.size.x/W,1.0,k)
	app.scale = Vector2.ONE*s
	app.position = _from.position.lerp(Vector2.ZERO,k)
	app.modulate.a = clampf(k*3,0,1)
	var foot: float = phone.foot() if phone.page else 0.0
	list.position = Vector2(0,_head())
	list.size = Vector2(W,H-_head()-foot)
	list.visible = phone.page not in ["相机","通话","地图"]
	if map:
		map.visible = phone.page=="地图"
		map.position = Vector2(0,TOP)
		map.size = Vector2(W,H-TOP)

func tick(dt: float) -> void:
	var busy := false
	if closing:
		opening = move_toward(opening,0.0,dt*5.5)
		busy = true
		if opening<=0:
			closing = false
			opening = 1.0
		_place()
	elif opening<1:
		opening = move_toward(opening,1.0,dt*4.5)
		busy = true
		_place()
	if lock>0:
		lock = move_toward(lock,0.0,dt*(1.0 if lock>0.55 else 3.4))
		busy = true
	if banner:
		banner.t += dt
		busy = true
		if banner.t>5: banner = {}
	if toast_t>0:
		toast_t -= dt
		busy = true
	if flash>0:
		flash = move_toward(flash,0.0,dt*4)
		busy = true
	if typing>0:
		typing -= dt
		if typing<=0:
			phone.arrived()
			bottom()
		list.queue_redraw()
	if not _down and absf(speed)>4:
		scroll += speed*dt
		speed *= exp(-dt*4.5)
		list.queue_redraw()
	var far := clampf(scroll,0,maxf(0,tall-list.size.y))
	if not _down and absf(far-scroll)>0.2:
		scroll = lerpf(scroll,far,1-exp(-dt*14))
		list.queue_redraw()
	_tick += dt
	if busy: chrome.queue_redraw()
	if _tick>0.25:
		_tick = 0
		chrome.queue_redraw()
		if phone.page in ["","通话"]:
			home.queue_redraw()
			app.queue_redraw()
		elif phone.live(): phone.refresh()
	if map and map.visible: map.tick()

func bottom() -> void:
	list.queue_redraw()
	scroll = 1e6
	_measure()

func _measure() -> void:
	var y := 8.0
	for i in phone.rows.size(): y += _row(null,phone.rows[i],y,i)
	tall = y+26
	scroll = clampf(scroll,0,maxf(0,tall-list.size.y))

# ───────── 手指 ─────────
func _add_hit(on: Control, box: Rect2, code: String, ok := true) -> void: hits.append([box,code,ok,on])

func _find(at: Vector2) -> Array:
	var nearest := []
	var distance := INF
	var top := hits.duplicate()
	var layers := [home,app,list,chrome]
	top.sort_custom(func(x,y): return layers.find(x[3])<layers.find(y[3]))
	for i in range(top.size()-1,-1,-1):
		var q: Array = top[i]
		var on: Control = q[3]
		if not on.is_visible_in_tree(): continue
		var p := at
		if on==list:
			if not Rect2(list.position,list.size).has_point(at): continue
			p = at-list.position+Vector2(0,scroll)
		if on==home and (phone.page!="" or closing): continue
		if q[0].has_point(p): return q
		if phone.hud.touch:
			# 小图标扩到至少 44 个屏内单位，实际命中优先，空隙归最近的按钮。
			var box: Rect2 = q[0]
			var gap := (p-box.get_center()).abs()
			if gap.x <= maxf(22,box.size.x/2) and gap.y <= maxf(22,box.size.y/2) and gap.length_squared()<distance:
				nearest = q
				distance = gap.length_squared()
	return nearest

func pointer(at: Vector2, what: String) -> void:
	if opening<1 and not closing: settle()
	match what:
		"down":
			if not Rect2(Vector2.ZERO,size).has_point(at): return
			var q := _find(at)
			speed = 0.0
			_down = {at=at,last=at,hit=q[1] if q and q[2] else "",dead=q[1] if q and not q[2] else "",drag=false,foot=at.y>H-26,t=Time.get_ticks_msec()}
			_held = _down.hit
		"move":
			if not _down: return
			var by: Vector2 = at-_down.last
			_down.last = at
			if not _down.drag and at.distance_to(_down.at)>7:
				_down.drag = true
				_held = ""
			if _down.drag and not _down.foot:
				if map and map.visible and _down.at.y>TOP: map.drag(by)
				elif list.visible and phone.page:
					scroll -= by.y
					var now: int = Time.get_ticks_msec()
					speed = lerpf(speed,-by.y/maxf(0.008,(now-_down.t)/1000.0),0.4)
					_down.t = now
		"up":
			if not _down: return
			var was := _down
			_down = {}
			_held = ""
			if was.foot and (was.at.y-at.y>40 or not was.drag): phone.tap("主屏")
			elif was.drag:
				if Time.get_ticks_msec()-was.t>90: speed = 0.0
				if banner and was.at.y<100 and at.y<was.at.y-20: banner = {}
			elif was.hit: phone.tap(was.hit)
			elif was.dead: phone.refuse(was.dead)
			elif map and map.visible and at.y>TOP:
				map.tap(at-map.position)
				phone.refresh()
	for s in [home,app,list,chrome]: s.queue_redraw()

func wheel(way: float, at: Vector2) -> void:
	if map and map.visible: map.grow(1.3 if way<0 else 1/1.3,at-map.position)
	elif phone.page:
		speed += way*420
		list.queue_redraw()

# ───────── 笔 ─────────
func words(on: Control, x: float, y: float, s: String, px := 15, c := INK, heavy := false, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	on.draw_string(bold if heavy else font,Vector2(x,y),s,align,width,px,c)

func wide(s: String, px: int, heavy := false) -> float:
	return (bold if heavy else font).get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func folded(s: String, width: float, px: int) -> PackedStringArray:
	var key := [s,width,px]
	if _wrapped.has(key): return _wrapped[key]
	var out := PackedStringArray()
	for part in s.split("\n"):
		var now := ""
		var x := 0.0
		for ch in part:
			var w := font.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			if x+w>width and not ch in "，。？！、：；）":
				out.append(now)
				now = ""
				x = 0.0
			now += ch
			x += w
		out.append(now)
	_wrapped[key] = out
	return out

func pill(on: Control, box: Rect2, s: String, code: String, ok := true, tone := BLUE, px := 14) -> void:
	var c := tone if ok else Color("c9ccd3")
	if _held==code: c = c.darkened(0.18)
	Icons.fill(on,box,box.size.y/2,c)
	words(on,box.position.x,box.get_center().y+px*0.37,s,px,Color.WHITE,true,box.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	_add_hit(on,box,code,ok)

func _drop(on: Control) -> void: hits = hits.filter(func(q): return q[3]!=on)

# ───────── 桌面 ─────────
func _paper(on: Control) -> void:
	var n: int = phone.box().wall
	if n<0 and wall:
		var s := wall.get_size()
		var k := maxf(W/s.x,H/s.y)
		on.draw_texture_rect(wall,Rect2((size-s*k)/2,s*k),false)
		on.draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,0.18))
		return
	var tone: Array = WALLS[maxi(0,n)]
	on.draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(W,0),Vector2(W,H),Vector2(0,H)]),PackedColorArray([Color(tone[0]),Color(tone[0]).lightened(0.08),Color(tone[1]),Color(tone[1]).darkened(0.1)]))
	for i in 3:   # 远处三道山
		var ridge := PackedVector2Array()
		for x in 23: ridge.append(Vector2(x*15,H*0.66+i*70-sin(x*0.42+i*2.1)*26-sin(x*0.9+i)*9))
		ridge.append(Vector2(W,H))
		ridge.append(Vector2(0,H))
		on.draw_colored_polygon(ridge,Color(Color(tone[0]).darkened(0.15+i*0.2),0.42))

func _home(on: Control) -> void:
	_drop(on)
	_paper(on)
	words(on,22,106,phone.clock(),52,Color.WHITE,false)
	words(on,24,132,phone.date_words(),14,Color(1,1,1,0.92))
	Icons.glyph(on,phone.sky_icon(),Vector2(W-52,86),17,Color.WHITE,Color("5b86b8"))
	words(on,W-130,132,phone.sky_words(),14,Color(1,1,1,0.92),false,108,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in phone.GRID.size():
		_icon(on,phone.GRID[i],Rect2(20+i%4*79.3,154+floori(i/4.0)*84,52,52),true)
	var tip: Array = phone.tip()
	Icons.fill(on,Rect2(16,500,W-32,76),20,Color(1,1,1,0.9) if _held!=tip[2] else Color(0.86,0.88,0.92,0.95))
	Icons.draw(on,tip[3],Rect2(28,518,40,40))
	words(on,80,532,tip[0],15,INK,true,W-110)
	var under: PackedStringArray = folded(tip[1],W-116,12)
	for i in mini(2,under.size()): words(on,80,550+i*16,under[i],12,MUTED)
	_add_hit(on,Rect2(16,500,W-32,76),tip[2])
	Icons.fill(on,Rect2(12,H-106,W-24,78),28,Color(1,1,1,0.28))
	for i in 4: _icon(on,DOCK[i],Rect2(26+i*75.3,H-93,52,52),false)

func _icon(on: Control, title: String, box: Rect2, named: bool) -> void:
	var ok: bool = phone.can_open(title)
	if _held=="页"+title: box = box.grow(-3)
	if title=="元安末路":
		on.draw_texture_rect(phone.game.ICON,box,false,Color(1,1,1,1.0 if ok else 0.45))
	else: Icons.draw(on,title,box,1.0 if ok else 0.45)
	if title=="手电筒" and phone.lit: on.draw_circle(box.position+Vector2(43,9),4,Color("ffe27a"),true,-1,true)
	var n: int = phone.news(1000).size() if title=="信息" else 0
	if n>0:
		on.draw_circle(box.position+Vector2(50,3),10,RED,true,-1,true)
		words(on,box.position.x+38,box.position.y+8,str(mini(n,99)),12,Color.WHITE,true,24,HORIZONTAL_ALIGNMENT_CENTER)
	if named: words(on,box.position.x-14,box.end.y+16,phone.SHORT.get(title,title),12,Color(1,1,1,1.0 if ok else 0.6),false,box.size.x+28,HORIZONTAL_ALIGNMENT_CENTER)
	_add_hit(on,box.grow(6),"页"+title,ok)

# ───────── 应用 ─────────
func _app(on: Control) -> void:
	_drop(on)
	var page: String = phone.page
	match page:
		"相机":
			_camera(on)
			return
		"通话":
			_call(on)
			return
	on.draw_rect(Rect2(0,0,W,H),BG)
	if page=="": return
	on.draw_polyline(PackedVector2Array([Vector2(26,57),Vector2(17,66),Vector2(26,75)]),BLUE if _held!="返回" else MUTED,2.6,true)
	_add_hit(on,Rect2(0,44,60,48),"返回")
	words(on,60,73,phone.title(),19,INK,true,W-120,HORIZONTAL_ALIGNMENT_CENTER)
	if page!="钱包" and page in phone.PAID: words(on,W-96,72,"¥"+preload("res://脚本/生存.gd").yuan(phone.d.cash),14,MUTED,false,80,HORIZONTAL_ALIGNMENT_RIGHT)
	on.draw_line(Vector2(0,TOP-0.5),Vector2(W,TOP-0.5),LINE,1)

func _list(on: Control) -> void:
	if phone.page in ["","相机","通话","地图"]: return
	_drop(on)
	_measure_soft()
	on.draw_set_transform(Vector2(0,-scroll))
	var y := 8.0
	for i in phone.rows.size():
		var h := _row(null,phone.rows[i],y,i)
		if y+h>scroll-40 and y<scroll+list.size.y+40: _row(on,phone.rows[i],y,i)
		y += h
	on.draw_set_transform(Vector2.ZERO)
	if tall>list.size.y+2:
		var k := list.size.y/tall
		Icons.fill(on,Rect2(W-5,clampf(scroll/tall,0,1-k)*list.size.y+3,3,maxf(20,list.size.y*k-6)),1.5,Color(0,0,0,0.2))

func _measure_soft() -> void:
	var y := 8.0
	for i in phone.rows.size(): y += _row(null,phone.rows[i],y,i)
	tall = y+26

## 一行内容占多高；on 不空就顺手画出来
func _row(on: Control, r: Dictionary, y: float, i: int) -> float:
	var rows: Array = phone.rows
	match r.k:
		"字":
			var lines: PackedStringArray = folded(r.text,W-56,14)
			var h: float = lines.size()*21+18.0
			if on:
				Icons.fill(on,Rect2(12,y,W-24,h),14,Color.WHITE)
				for j in lines.size(): words(on,28,y+24+j*21,lines[j],14,Color(r.get("tone",Color("454a54"))))
			return h+10
		"头":
			if on: words(on,24,y+22,r.text,13,MUTED)
			return 30.0
		"行":
			var h: float = 58.0 if r.get("sub","") else 48.0
			var first: bool = i==0 or rows[i-1].k!="行"
			var last: bool = i==rows.size()-1 or rows[i+1].k!="行"
			if on:
				var box := Rect2(12,y,W-24,h)
				var c := Color("e6e9ef") if _held==r.code and r.code else Color.WHITE
				_piece(on,box,first,last,c)
				var x := 28.0
				var dim: float = 1.0 if r.ok or r.get("plain",false) else 0.42
				if r.get("face",""):
					on.draw_circle(Vector2(46,y+h/2),19,Color(_tint(r.face),dim),true,-1,true)
					words(on,27,y+h/2+6,r.face.left(1),17,Color.WHITE,true,38,HORIZONTAL_ALIGNMENT_CENTER)
					x = 76
				elif r.get("icon",""):
					Icons.draw(on,r.icon,Rect2(24,y+h/2-15,30,30),dim)
					x = 66
				var right: String = r.get("right","")
				var gap := wide(right,13)+(14 if right else 0)
				words(on,x,y+(25 if r.get("sub","") else h/2+5.5),r.text,15,Color(Color(r.get("tone",INK)),dim),false,W-40-x-gap)
				if r.get("sub",""): words(on,x,y+44,r.sub,12,Color(MUTED,dim),false,W-40-x-(gap if r.get("dot",0)==0 else 34.0))
				if right: words(on,W-150,y+(24 if r.get("sub","") else h/2+5),right,13,Color(r.get("shade",MUTED),dim),false,114,HORIZONTAL_ALIGNMENT_RIGHT)
				if r.get("dot",0)>0:
					on.draw_circle(Vector2(W-45,y+41),9,RED,true,-1,true)
					words(on,W-57,y+45,str(r.dot),11,Color.WHITE,true,24,HORIZONTAL_ALIGNMENT_CENTER)
				if r.has("on"):
					Icons.fill(on,Rect2(W-74,y+h/2-12,42,24),12,GREEN if r.on else Color("d3d6dd"))
					on.draw_circle(Vector2(W-44 if r.on else W-62,y+h/2),10,Color.WHITE,true,-1,true)
				elif r.code and not r.get("plain",false): on.draw_polyline(PackedVector2Array([Vector2(W-27,y+h/2-5),Vector2(W-22,y+h/2),Vector2(W-27,y+h/2+5)]),Color("c3c7cf"),1.6,true)
				if not last: on.draw_line(Vector2(x,y+h),Vector2(W-12,y+h),LINE,1)
				if r.code: _add_hit(on,box,r.code,r.ok)
			return h+(12 if last else 0)
		"货":
			if on:
				Icons.fill(on,Rect2(12,y,W-24,74),14,Color.WHITE)
				Icons.fill(on,Rect2(22,y+10,54,54),12,Color(_tint(r.text),0.18))
				Icons.glyph(on,r.icon,Vector2(49,y+37),15,_tint(r.text),Color.WHITE)
				words(on,88,y+28,r.text,15,INK,true,W-190)
				words(on,88,y+46,r.sub,12,MUTED,false,W-190)
				words(on,88,y+65,"¥%d"%r.price,15,RED,true)
				pill(on,Rect2(W-88,y+23,64,29),r.do,r.code,r.ok,r.get("tone",Color("f0531c")),13)
			return 84.0
		"钮":
			if on: pill(on,Rect2(12,y+2,W-24,44),r.text,r.code,r.ok,r.get("tone",BLUE),16)
			return 56.0
		"泡":
			if typing>0 and r.get("newest",false) and not r.me:
				if on:
					Icons.fill(on,Rect2(58,y,62,34),15,Color.WHITE)
					for j in 3: on.draw_circle(Vector2(76+j*13,y+17+sin(typing*9-j)*2.5),3.2,Color("a9aeb8"),true,-1,true)
				return 44.0
			var lines: PackedStringArray = folded(r.text,196,14)
			var w := 0.0
			for l in lines: w = maxf(w,wide(l,14))
			var h: float = lines.size()*20+15.0
			if on:
				var x: float = W-14-w-26 if r.me else 58.0
				if not r.me:
					on.draw_circle(Vector2(33,y+17),17,_tint(r.who),true,-1,true)
					words(on,16,y+23,r.who.left(1),16,Color.WHITE,true,34,HORIZONTAL_ALIGNMENT_CENTER)
				Icons.fill(on,Rect2(x,y,w+26,h),15,Color("95e07c") if r.me else Color.WHITE)
				for j in lines.size(): words(on,x+13,y+21+j*20,lines[j],14)
			return h+10
		"时":
			if on: words(on,0,y+17,r.text,11,MUTED,false,W,HORIZONTAL_ALIGNMENT_CENTER)
			return 26.0
		"卡":   # 钱包余额
			if on:
				Icons.fill(on,Rect2(12,y,W-24,128),20,Color("3a4a6b"),Color("161c2a"))
				on.draw_arc(Vector2(W-40,y+20),74,0,TAU,48,Color(1,1,1,0.05),26,true)
				words(on,32,y+34,"星河银行",14,Color(1,1,1,0.8))
				words(on,32,y+78,"¥ "+preload("res://脚本/生存.gd").yuan(phone.d.cash),36,Color.WHITE,true)
				words(on,32,y+108,"可用余额",12,Color(1,1,1,0.6))
			return 140.0
		"社图":
			var photo:Texture2D=phone.thumb(r.path)
			var h:=180.0
			if on:
				Icons.fill(on,Rect2(12,y,W-24,h),12,Color("e8eaef"))
				if photo:
					var factor:=minf((W-36)/photo.get_width(),(h-10)/photo.get_height())
					var dimensions:=photo.get_size()*factor
					on.draw_texture_rect(photo,Rect2(Vector2((W-dimensions.x)/2,y+(h-dimensions.y)/2),dimensions),false)
			return h+8.0
		"图":
			var side := (W-6)/3
			var n: int = r.list.size()
			if on:
				for j in n:
					var box := Rect2(j%3*(side+3),y+floori(j/3.0)*(side+3),side,side)
					var tex: Texture2D = phone.thumb(r.list[j])
					if tex: _cover(on,tex,box)
					else: on.draw_rect(box,LINE)
					_add_hit(on,box,"图%d"%j)
			return ceilf(n/3.0)*(side+3)
		"照":
			var tex: Texture2D = phone.big
			var h := 470.0
			if on:
				on.draw_rect(Rect2(0,y-8,W,h),Color("101216"))
				if tex:
					var s := tex.get_size()
					var k := minf(W/s.x,h/s.y)
					on.draw_texture_rect(tex,Rect2((W-s.x*k)/2,y-8+(h-s.y*k)/2,s.x*k,s.y*k),false)
			return h
		"键":
			_pad(on,y)
			return 418.0
		"天":
			if on:
				Icons.fill(on,Rect2(12,y,W-24,150),20,Color("5fb0f2"),Color("2f73cf"))
				Icons.glyph(on,phone.sky_icon(),Vector2(W-78,y+62),32,Color.WHITE,Color("3b80d6"))
				words(on,32,y+40,phone.where_words(),15,Color(1,1,1,0.9))
				words(on,32,y+84,phone.sky_words(),32,Color.WHITE,true)
				words(on,32,y+124,phone.date_words(),13,Color(1,1,1,0.85))
			return 162.0
		"钟点":
			if on:
				Icons.fill(on,Rect2(12,y,W-24,92),16,Color.WHITE)
				for j in r.list.size():
					var x: float = 12+(W-24)/r.list.size()*(j+0.5)
					words(on,x-28,y+24,r.list[j][0],12,MUTED,false,56,HORIZONTAL_ALIGNMENT_CENTER)
					Icons.glyph(on,r.list[j][1],Vector2(x,y+47),10,Color("9db4cf"),Color.WHITE)
					words(on,x-28,y+80,r.list[j][2],12,INK,false,56,HORIZONTAL_ALIGNMENT_CENTER)
			return 104.0
		"纸":
			if on:
				for j in 4:
					var box := Rect2(16+j*76,y,68,130)
					Icons.fill(on,box,12,Color(WALLS[j][0]),Color(WALLS[j][1]))
					if phone.box().wall==j: on.draw_polyline(_shut(Icons.round_box(box.grow(3),14)),BLUE,2.5,true)
					_add_hit(on,box,"壁%d"%j)
			return 144.0
	return 0.0

func _shut(p: PackedVector2Array) -> PackedVector2Array:
	p.append(p[0])
	return p

func _piece(on: Control, box: Rect2, first: bool, last: bool, c: Color) -> void:
	if first and last: return Icons.fill(on,box,14,c)
	if not first and not last: return on.draw_rect(box,c)
	Icons.fill(on,box,14,c)
	on.draw_rect(Rect2(box.position.x,box.position.y+(box.size.y/2 if first else 0.0),box.size.x,box.size.y/2),c)

func _tint(s: String) -> Color: return Color.from_hsv(fposmod(s.unicode_at(0)*0.137+s.length()*0.21,1.0),0.55,0.82)

func _cover(on: Control, tex: Texture2D, box: Rect2) -> void:
	var s := tex.get_size()
	var k := minf(s.x/box.size.x,s.y/box.size.y)
	var part := box.size*k
	on.draw_texture_rect_region(tex,box,Rect2((s-part)/2,part))

func _pad(on: Control, y: float) -> void:
	if not on: return
	words(on,0,y+44,phone.dialed if phone.dialed else " ",34,INK,false,W,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 12:
		var ch: String = "123456789*0#"[i]
		var at := Vector2(W/2+(i%3-1)*84,y+96+floori(i/3.0)*66)
		on.draw_circle(at,29,Color("d3d7df") if _held=="键"+ch else Color.WHITE,true,-1,true)
		words(on,at.x-29,at.y+10,ch,27,INK,false,58,HORIZONTAL_ALIGNMENT_CENTER)
		_add_hit(on,Rect2(at-Vector2.ONE*32,Vector2.ONE*64),"键"+ch)
	var call_at := Vector2(W/2,y+364)
	on.draw_circle(call_at,30,GREEN if phone.dialed else Color("b9dfc4"),true,-1,true)
	Icons.glyph(on,"电话",call_at,15,Color.WHITE,GREEN)
	_add_hit(on,Rect2(call_at-Vector2.ONE*32,Vector2.ONE*64),"拨出",phone.dialed!="")
	if phone.dialed:
		var x := W/2+84
		on.draw_polyline(_shut(PackedVector2Array([Vector2(x-16,call_at.y),Vector2(x-7,call_at.y-10),Vector2(x+16,call_at.y-10),Vector2(x+16,call_at.y+10),Vector2(x-7,call_at.y+10)])),MUTED,2,true)
		for k: float in [-1,1]: on.draw_line(Vector2(x-1,call_at.y-4*k),Vector2(x+8,call_at.y+4*k),MUTED,2,true)
		_add_hit(on,Rect2(x-30,call_at.y-30,60,60),"键删")

# ───────── 相机、通话 ─────────
const VIEW := Rect2(0,78,W,440)

func _camera(on: Control) -> void:
	on.draw_rect(Rect2(0,0,W,VIEW.position.y),Color.BLACK)
	on.draw_rect(Rect2(0,VIEW.end.y,W,H-VIEW.end.y),Color.BLACK)
	for i in [1,2]:
		on.draw_line(Vector2(W*i/3,VIEW.position.y),Vector2(W*i/3,VIEW.end.y),Color(1,1,1,0.22),1)
		on.draw_line(Vector2(0,VIEW.position.y+VIEW.size.y*i/3),Vector2(W,VIEW.position.y+VIEW.size.y*i/3),Color(1,1,1,0.22),1)
	var stops: Array = phone.lenses()
	for i in stops.size():
		var at := Vector2(W/2+(i-1)*48,VIEW.end.y-28)
		var on_it: bool = is_equal_approx(phone.zoom,stops[i])
		on.draw_circle(at,18,Color(0,0,0,0.5),true,-1,true)
		words(on,at.x-18,at.y+5,"%d×"%stops[i],13,Color("ffd84a") if on_it else Color.WHITE,true,36,HORIZONTAL_ALIGNMENT_CENTER)
		_add_hit(on,Rect2(at-Vector2.ONE*22,Vector2.ONE*44),"倍%d"%stops[i])
	words(on,0,VIEW.end.y+32,"照片",14,Color("ffd84a"),true,W,HORIZONTAL_ALIGNMENT_CENTER)
	var at := Vector2(W/2,VIEW.end.y+94)
	on.draw_arc(at,37,0,TAU,64,Color.WHITE,4,true)
	on.draw_circle(at,26 if flash>0 else 30,Color.WHITE,true,-1,true)
	_add_hit(on,Rect2(at-Vector2.ONE*42,Vector2.ONE*84),"快门")
	var box := Rect2(28,at.y-25,50,50)
	Icons.fill(on,box,10,Color("33373f"))
	if phone.photos:
		var tex: Texture2D = phone.thumb(phone.photos[0])
		if tex: _cover(on,tex,box)
	_add_hit(on,box,"页相册")
	words(on,W-90,at.y+6,"退出",15,Color.WHITE,false,62,HORIZONTAL_ALIGNMENT_CENTER)
	_add_hit(on,Rect2(W-90,at.y-25,62,50),"返回")

func _call(on: Control) -> void:
	var talk = phone.hud.emergency.talk
	Icons.fill(on,Rect2(0,0,W,H),0,Color("26394f"),Color("0d141d"))
	on.draw_circle(Vector2(W/2,176),52,RED,true,-1,true)
	words(on,W/2-52,190,talk.num,34,Color.WHITE,true,104,HORIZONTAL_ALIGNMENT_CENTER)
	words(on,0,270,talk.TITLE.get(talk.num,""),24,Color.WHITE,true,W,HORIZONTAL_ALIGNMENT_CENTER)
	words(on,0,300,"正在拨号……" if talk.step=="拨号" else "%02d:%02d"%[int(talk.total)/60,int(talk.total)%60],16,Color(1,1,1,0.7),false,W,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 5:   # 说话的声波
		var tall_ := 6+absf(sin(talk.total*7+i*1.3))*26*(1.0 if talk.step!="拨号" else 0.2)
		Icons.fill(on,Rect2(W/2-34+i*15,372-tall_/2,7,tall_),3.5,Color(1,1,1,0.75))
	for i in 3:
		var at := Vector2(W/2+(i-1)*88,476)
		on.draw_circle(at,29,Color(1,1,1,0.95 if i==2 else 0.16),true,-1,true)
		words(on,at.x-29,at.y+5,["静音","键盘","免提"][i],13,INK if i==2 else Color.WHITE,false,58,HORIZONTAL_ALIGNMENT_CENTER)
	on.draw_circle(Vector2(W/2,602),35,RED,true,-1,true)
	Icons.glyph(on,"挂断",Vector2(W/2,602),17,Color.WHITE,RED)

# ───────── 状态栏、通知 ─────────
func _chrome(on: Control) -> void:
	_drop(on)
	var bright: bool = phone.page in ["","相机","通话"] or lock>0.1
	var c := Color.WHITE if bright else INK
	if lock>0:
		var up := (1-smoothstep(0,0.55,lock))*H
		on.draw_set_transform(Vector2(0,-up))
		_paper(on)
		words(on,0,196,phone.clock(),76,Color.WHITE,false,W,HORIZONTAL_ALIGNMENT_CENTER)
		words(on,0,228,phone.date_words(),16,Color.WHITE,false,W,HORIZONTAL_ALIGNMENT_CENTER)
		Icons.glyph(on,"锁",Vector2(W/2,96),13,Color.WHITE,Color.BLACK)
		var y := 280.0
		for q in phone.news(3):
			_note(on,q,y)
			y += 74
		on.draw_set_transform(Vector2.ZERO)
	if phone.page=="地图" and lock<=0 and opening>=1: _map_card(on)
	if banner and phone.page not in ["相机","通话"] and lock<=0:
		var y: float = lerpf(-80,44,smoothstep(0,0.25,banner.t)*(1-smoothstep(4.7,5.0,banner.t)))
		_note(on,banner,y)
		_add_hit(on,Rect2(12,y,W-24,66),"页朋友圈" if banner.get("feed",false) else "联"+banner.sid if banner.has("sid") else "信"+banner.who)
	if toast_t>0 and toast:
		var lines: PackedStringArray = folded(toast,W-90,14)
		var h: float = lines.size()*20+18
		var fade := clampf(toast_t*3,0,1)
		Icons.fill(on,Rect2(28,H-120-h,W-56,h),16,Color(0.1,0.11,0.13,0.88*fade))
		for i in lines.size(): words(on,28,H-120-h+23+i*20,lines[i],14,Color(1,1,1,fade),false,W-56,HORIZONTAL_ALIGNMENT_CENTER)
	words(on,26,33,phone.clock(),14,c,true)
	on.draw_circle(Vector2(W/2,27),7.5,Color.BLACK,true,-1,true)
	var bars: int = phone.signal_bars()
	for i in 4: Icons.fill(on,Rect2(W-92+i*5,33-(4+i*2.4),3.4,4+i*2.4),1,Color(c,1.0 if i<bars else 0.3))
	words(on,W-70,33,"5G" if bars>2 else "4G" if bars else "无",11,c,true)
	on.draw_polyline(_shut(Icons.round_box(Rect2(W-50,22.5,22,11.5),3.4)),Color(c,0.55),1.1,true)
	var charge: float = phone.charge()
	Icons.fill(on,Rect2(W-48,24.5,18*charge,7.5),1.8,c if charge>0.2 else RED)
	Icons.fill(on,Rect2(W-26.6,26,1.8,4.6),0.9,Color(c,0.55))
	if phone.box().quiet: on.draw_arc(Vector2(76,28),4.6,-0.4,PI+0.9,16,c,2.4,true)
	Icons.fill(on,Rect2(W/2-55,H-11,110,4),2,Color(c,0.75 if phone.page!="地图" else 0.9))
	if flash>0: on.draw_rect(VIEW,Color(1,1,1,flash*0.85))

func _note(on: Control, q: Dictionary, y: float) -> void:
	Icons.fill(on,Rect2(12,y+2,W-24,66),18,Color(0,0,0,0.12))
	Icons.fill(on,Rect2(12,y,W-24,66),18,Color(0.98,0.98,1,0.97))
	Icons.draw(on,"信息",Rect2(23,y+15,36,36))
	words(on,70,y+26,q.who,14,INK,true,W-150)
	words(on,W-80,y+26,"现在",11,MUTED,false,56,HORIZONTAL_ALIGNMENT_RIGHT)
	words(on,70,y+48,q.text,13,Color("454a54"),false,W-96)

func _map_card(on: Control) -> void:
	for q in [["＋",TOP+14,"大"],["－",TOP+58,"小"],["◎",TOP+102,"定"]]:
		var box := Rect2(W-52,q[1],38,38)
		Icons.fill(on,Rect2(box.position+Vector2(0,1.5),box.size),12,Color(0,0,0,0.14))
		Icons.fill(on,box,12,Color.WHITE if _held!=q[2] else LINE)
		if q[2]=="定":
			on.draw_arc(box.get_center(),8,0,TAU,24,BLUE,2,true)
			on.draw_circle(box.get_center(),3,BLUE,true,-1,true)
		else:
			on.draw_line(box.get_center()-Vector2(7,0),box.get_center()+Vector2(7,0),INK,2.2,true)
			if q[2]=="大": on.draw_line(box.get_center()-Vector2(0,7),box.get_center()+Vector2(0,7),INK,2.2,true)
		_add_hit(on,box,q[2])
	var card: Array = phone.map_card()   # [标题, 小字, [[按钮, 编号, 颜色]…]]
	var h := 128.0 if card[2] else 84.0
	var y := H-h-24
	Icons.fill(on,Rect2(10,y+2,W-20,h),20,Color(0,0,0,0.14))
	Icons.fill(on,Rect2(10,y,W-20,h),20,Color.WHITE)
	_add_hit(on,Rect2(10,y,W-20,h),"没事")
	words(on,28,y+32,card[0],18,INK,true,W-56)
	words(on,28,y+56,card[1],13,MUTED,false,W-56)
	if not card[2]: return
	var w: float = (W-52-(card[2].size()-1)*8)/card[2].size()
	for i in card[2].size():
		var q: Array = card[2][i]
		pill(on,Rect2(26+i*(w+8),y+74,w,38),q[0],q[1],true,q[2])
