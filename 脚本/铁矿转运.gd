extends RefCounted
## 两端按同一顺序分仓。手持矿箱随玩家换原点，矿区休眠不会把在途箱收走。
const Supply := preload("res://脚本/供货链账.gd")
const Carry := preload("res://脚本/搬货.gd")
const TONES := [Color("a75233"),Color("435461"),Color("88453e"),Color("794b33")]
const BLUE := Color("244657")
const TRIM := Color("edaa41")
const LIGHT := Color("dae1da")
const FEE := 68
class Freight extends "res://脚本/搬货.gd":
	var index := -1
	var atlas
	var destination := ""
	func release() -> void:
		if destination!="" and atlas.destination==destination: atlas.clear()
		destination = ""
		index = -1
		if held: clear()

var unit
var origin := false
var spots := []
var labels := []
var stacks := []
var cargo: Freight
var total: Label3D

func link(player: Player) -> void:
	cargo = Freight.new()
	player.add_child(cargo)
	cargo.setup(player)
	cargo.atlas = unit.hud.atlas
	player.life.restored.connect(cargo.release)

func build(u,source: bool,at: Vector3) -> void:
	unit = u
	origin = source
	var yaw := PI if source else 0.0
	var t := Transform3D(Basis(Vector3.UP,yaw),at)
	var s := Shaper.quick()
	s.push(t)
	# 通道前缘有黄线，装卸位退到线内，前面留出步行距离。
	s.solid_box(-5.5,0,-1.8,5.5,0.13,1.35,Shaper.CONCRETE,Color("838786"))
	s.box(-5.5,0.134,1.19,5.5,0.14,1.32,Shaper.PAINT,TRIM)
	s.solid_box(-5.5,0,-1.71,5.5,3.37,-1.55,Shaper.CORRUGATED,BLUE)
	s.solid_box(-5.75,3.38,-2,5.75,3.55,1.68,Shaper.CORRUGATED,BLUE)
	s.box(-5.75,3.28,1.59,5.75,3.52,1.71,Shaper.PAINT,TRIM)
	s.box(-5.51,2.57,0.94,5.51,3.3,1.06,Shaper.PAINT,BLUE)
	for x in [-5.34,0,5.34]:
		s.solid_box(x-.08,.13,.74,x+.08,3.4,.91,Shaper.METAL,BLUE)
		for j in 3: s.box(x-.09,.22+j*.3,.73,x+.09,.37+j*.3,.93,Shaper.PAINT,TRIM)
		for z in [-1,1]:
			s.tube(Vector3(x,2.21,.81),Vector3(x,3.4,.81+z*.79),.05,.05,8,Shaper.METAL,LIGHT)
	u._word("B4    北山发运    →    枕钢冶金联合厂" if source else "C10    北山矿料签收    /    送往配料台",t*Vector3(0,2.95,1.08),.34,LIGHT,yaw)
	total = u._word("",t*Vector3(0,2.34,1.06),.18,LIGHT,yaw)
	total.outline_size = 6
	for i in 4:
		var x := (i-1.5)*2.53
		var tone: Color = TONES[i]
		s.at(x,0,0)
		s.solid_box(-1.12,.13,-1.44,1.12,.84,.8,Shaper.INDUSTRIAL_PANEL,BLUE)
		s.box(-1.14,.8,-1.45,1.14,.87,.82,Shaper.METAL,LIGHT)
		s.box(-1.12,.21,.804,1.12,.34,.82,Shaper.PAINT,tone.lightened(.25))
		s.box(-1.12,1.76,-1.52,1.12,2.23,-1.45,Shaper.PAINT,tone)
		s.box(-.68,3.29,-.51,.68,3.37,-.29,Shaper.GLOW,LIGHT)
		var title: String = Supply.GOODS[Supply.ORES[i]][0]
		u._word("0%d   %s"%[i+1,title],t*Vector3(x,1.99,-1.43),.225,LIGHT,yaw)
		labels.append(u._word("",t*Vector3(x,.57,.832),.154,LIGHT,yaw))
		var rack := []
		for j in 4:
			var m := Carry.carton(title,tone)
			m.transform = t*Transform3D(Basis.IDENTITY,Vector3(x+(.34 if j%2 else -.34),.87+floori(j/2.0)*.335,.29))
			m.hide()
			u.add_child(m)
			rack.append(m)
		stacks.append(rack)
		spots.append(Carry.handle(u,t*Vector3(x,.77,.42),Vector3(2.12,.98,1.12),words.bind(i),act.bind(i)))
		s.pop()
	if source:
		# 两侧保留周转库，叉车位留在棚外。
		for side in [-1,1]:
			for j in 2:
				var x: float = side*(9.8+7*j)
				var tone: Color = TONES[j if side>0 else j+2]
				s.solid_box(x-3,0,-1.3,x+3,2.64,1.3,Shaper.CORRUGATED,tone)
				for y in [0,2.54]: s.box(x-3.04,y,1.29,x+3.04,y+.11,1.36,Shaper.METAL,BLUE)
				for k in [-2.93,-.15,.15,2.93]:
					s.box(x+k-.035,.1,1.3,x+k+.035,2.56,1.37,Shaper.METAL,LIGHT)
				s.box(x-2.66,1.61,1.301,x-1.29,2.21,1.33,Shaper.PAINT,LIGHT)
				u._word("B4   /   0%d"%(j+1 if side>0 else j+3),t*Vector3(x-1.98,1.91,1.35),.19,BLUE,yaw)
	s.pop()
	u._done(s,"北山矿料发运棚" if source else "枕钢矿料签收棚")

func carried() -> Freight:
	if origin: return cargo
	var spare = unit.player.spare
	if is_instance_valid(spare) and spare.get_parent() is Freight: return spare.get_parent()
	return null

func refresh() -> void:
	if not unit.player: return
	var count := 0
	for i in 4:
		var n := Supply.available(unit.player.life,"b4" if origin else "c10",Supply.ORES[i])
		if origin and cargo and cargo.index==i: n -= 1
		count += n
		for j in 4: stacks[i][j].visible = n>j
		labels[i].text = "%s   %d 箱"%[Supply.GOODS[Supply.ORES[i]][0],n]
	total.text = ("待运 %d 箱    ·    每箱运费 ¥68" if origin else "待配料 %d 箱    ·    每炉优先用一箱")%count

func words(i: int) -> String:
	if not unit.player: return ""
	var title: String = Supply.GOODS[Supply.ORES[i]][0]
	if origin:
		if not cargo or not unit.mine_crew._open() or not unit.mine_crew._free_player() or cargo.held: return ""
		if Supply.available(unit.player.life,"b4",Supply.ORES[i])<1: return title+"缺货 · 从料仓送到班组复核台补货"
		return "提取"+title+" · 送枕钢冶金联合厂 ¥68"
	var shipment := carried()
	if not shipment: return "北山来料 · "+title
	if shipment.index!=i: return "请送到 0%d 号位"%(shipment.index+1)
	return "签收"+title+" · 结运费 ¥68"

func act(i: int) -> void:
	if words(i).is_empty() or unit.player.global_position.distance_to(spots[i].global_position)>3.5: return
	var sku: String = Supply.ORES[i]
	var title: String = Supply.GOODS[sku][0]
	if origin:
		if Supply.available(unit.player.life,"b4",sku)<1:
			unit.hud.say(words(i))
			return
		var why := cargo.take({"title":title,"tag":title,"tint":TONES[i],"down_words":"取消运送，退回北山发运棚","down":cargo.release})
		if why!="":
			unit.hud.say(why)
			return
		cargo.index = i
		var atlas = cargo.atlas
		var mill = unit.world.city.get_node_or_null("枕钢冶金联合厂")
		if mill and not atlas.target.is_finite():
			var local: Vector3 = mill.transform*(mill.ore_dock.spots[i].position+Vector3.BACK*1.5)
			cargo.destination = "枕钢签收棚 0%d · %s"%[i+1,title]
			atlas.navigate(atlas._city+atlas.flat(local),cargo.destination)
		unit.hud.say("带上%s，可乘车前往枕钢冶金联合厂。进门左侧签收棚 0%d 号位交货。"%[title,i+1],7)
	else:
		var shipment := carried()
		if not shipment or shipment.index!=i:
			unit.hud.say(words(i))
			return
		var now: int = unit.world.day_night.date*24+floori(unit.world.day_night.hour)
		if not Supply.receive_ore(unit.player.life,sku,now):
			unit.hud.say("收货未成功，矿箱仍在手里。")
			return
		shipment.release()
		unit.player.life.data.cash += FEE
		unit.hud.say("枕钢签收%s一箱，运费 ¥%d。下炉优先使用北山来料。"%[title,FEE],5)
	refresh()
