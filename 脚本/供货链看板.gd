extends Node3D
## 真实供货总览只读观察牌。每行由实际唯一批次、已签收库存、消费生成，不执行运输或造货。
const S := preload("res://脚本/供货链账.gd")
const Spot := preload("res://脚本/人生互动.gd")
const FONT := preload("res://资源/字体.tres")
const IVORY := Color("efefe2")
const GREEN := Color("94d8aa")
const AMBER := Color("f2c77b")
const BLUE := Color("a8d6ed")
const GREY := Color("a5a9a7")
var world: Travel
var rows: Array[Label3D] = []
var detail: Label3D
var header: Label3D
var selected := 0
var timer := 0.0
func setup(parent: Node3D,travel: Travel,pos: Vector3,yaw:=0.0) -> void:
	world=travel
	name="十链供货观察牌"
	parent.add_child(self)
	position=pos
	rotation.y=yaw
	var s:=Shaper.quick()
	# 门边公开调度板，底部留空，两侧竖撑真实可见。
	s.solid_box(-2.55,.44,-.12,2.55,3.28,.02,Shaper.INDUSTRIAL_PAINT,Color("293e45"))
	s.box(-2.63,3.24,-.15,2.63,3.34,.08,Shaper.INDUSTRIAL_STEEL,Color("9caaa8"))
	s.box(-2.63,.38,-.15,2.63,.48,.08,Shaper.INDUSTRIAL_STEEL,Color("9caaa8"))
	for x in [-2.46,2.46]:
		s.solid_box(x-.05,0,-.12,x+.05,.44,.08,Shaper.INDUSTRIAL_STEEL,Color("63777b"))
		_post_foot(s,x)
	add_child(s.build("实时供货公告板"))
	header=_word("行业供货观察 · 按 E 查看下一条",Vector3(0,3.11,.045),.172,IVORY)
	for i in S.CHAINS.size(): rows.append(_word("",Vector3(0,2.84-i*.18,.045),.119,IVORY))
	detail=_word("",Vector3(0,.67,.045),.100,AMBER)
	var h:=Spot.make(self,Vector3(0,.40,.04),Vector3(5.05,2.9,.13),"查看下一条供货链",_next)
	# 站牌模型仅作观察，交互不会暂停或锁定玩家。
	_refresh()
func _post_foot(s: Shaper,x: float) -> void:
	s.box(x-.18,.0,-.22,x+.18,.05,.22,Shaper.INDUSTRIAL_STEEL,Color("74888b"))
func _word(words: String,p: Vector3,size: float,ink: Color) -> Label3D:
	var l:=Label3D.new();l.font=FONT;l.font_size=64;l.pixel_size=size/64.0;l.outline_size=1;l.modulate=ink;l.position=p;l.double_sided=false;l.visibility_range_end=32;l.text=words;add_child(l);return l
static func _short_unit(sku:String)->String: return "煤量" if sku=="coal" else S.GOODS[sku][1]
static func summary(life,i: int,ships: Array=[]) -> Dictionary:
	var chain: Array = S.CHAINS[i]
	var first: Array = S.LEGS[chain[0]]
	var last: Array = S.LEGS[chain.back()]
	var source:=S.available(life,first[0],first[2])
	var end_stock:=S.available(life,last[1],last[2])
	var used:=int(S.totals(life,last[1],last[2]).get("used",0))
	if ships.is_empty(): ships=S.shipments(life)
	var active: Dictionary={}
	# 仅选这一链最下游活跃批次，不混加不同单位的货物。
	for leg_id in chain:
		for r in ships:
			if r.leg==leg_id and r.stage in ["reserved","loaded","transit","arrived"]:
				active=r
				break
	var phase:="待生产"
	var route:=""
	var tone:=GREY
	if not active.is_empty():
		var leg:Array=S.LEGS[active.leg]
		phase={"reserved":"待装","loaded":"待发","transit":"在途","arrived":"待验"}[active.stage]
		route="%s→%s %d%s"%[S.SITES[leg[0]],S.SITES[leg[1]],active.qty,_short_unit(leg[2])]
		tone=AMBER
	elif end_stock>0:
		phase="终端有货";tone=BLUE
	elif source>0:
		phase="源库待发";tone=BLUE
	else:
		# 转化后的商品可能在下一腿起点，而上一腿的原料已全部用掉。
		# 既有消费记录不应遮住新批次正在中转的事实。
		for index in range(chain.size()-1,-1,-1):
			var leg:Array=S.LEGS[chain[index]]
			for site in [leg[1],leg[0]]:
				if site==last[1] or (site==first[0] and leg[2]==first[2]):continue
				var stock:=S.available(life,site,leg[2])
				if stock>0:
					phase="中间库存";tone=BLUE
					route="%s · %s %d%s"%[S.SITES[site],S.GOODS[leg[2]][0],stock,_short_unit(leg[2])]
					break
			if phase=="中间库存":break
		if phase=="待生产" and used>0:phase="已消费 · 待新单";tone=GREEN
	return {"name":S.LABELS[i],"phase":phase,"route":route,"tone":tone,"source":source,"source_unit":_short_unit(first[2]),"end":end_stock,"end_unit":_short_unit(last[2]),"used":used,"chain":chain}
func _refresh() -> void:
	if not world or not is_instance_valid(world.player):return
	var life=world.player.life
	var ships:=S.shipments(life)
	var active:=ships.filter(func(r):return r.stage in ["reserved","loaded","transit","arrived"]).size()
	header.text="%d 条供货链 · 活跃运单 %d  |  E 查看详情"%[rows.size(),active]
	for i in rows.size():
		var m:=summary(life,i,ships)
		rows[i].text="%02d %s  %s  源 %d%s  末库 %d%s  已用 %d%s"%[i+1,m.name,m.phase,m.source,m.source_unit,m.end,m.end_unit,m.used,m.end_unit]
		rows[i].modulate=m.tone
	var d:=summary(life,selected,ships)
	var places:=[]
	for i in d.chain.size():
		var leg:Array=S.LEGS[d.chain[i]]
		if i==0:places.append(S.SITES[leg[0]])
		places.append(S.SITES[leg[1]])
	detail.text="%s：%s"%[d.name," → ".join(places)]
	if not d.route.is_empty():detail.text+="\n"+d.route
func _next()->void:
	selected=(selected+1)%rows.size()
	_refresh()
func _physics_process(dt:float)->void:
	if not world or not is_instance_valid(world.player) or not world.in_city:return
	if global_position.distance_to(world.player.global_position)>95:return
	timer-=dt
	if timer<=0:
		timer=.7
		_refresh()
