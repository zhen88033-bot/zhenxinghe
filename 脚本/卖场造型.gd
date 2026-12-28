extends RefCounted
const E := preload("res://脚本/店铺经营.gd")
const Rooms := preload("res://脚本/店铺内景.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Person := preload("res://脚本/旅人.gd")
const Hall := preload("res://脚本/厂房内景.gd")
const Plants := preload("res://脚本/厂子表.gd")
const COLORS := {"零食":"ed9130","饮料":"ce4942","洗漱包":"32ab92","选便当":"be5238","选矿泉水":"3089c9","买药":"389879"}
const INK := "233846"
const WOOD := "bb7951"
const IVORY := "fff1d5"
var b := Rooms.new()
var meshes := {}

class Spot extends StaticBody3D:
	var shop: Node
	var id: String
	var action: String
	func prompt() -> String: return shop.hint(self)
	func use() -> void: shop.act(self)

func point(shop: Node,root: Node3D,id: String,action: String,pos: Vector3,size: Vector3) -> Spot:
	var node := Spot.new()
	node.name = action
	node.shop = shop
	node.action = action
	node.id = id
	root.add_child(node,true)
	node.position = pos
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	node.add_child(shape)
	return node

func pack(item: String,ours := false) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = look(item,ours)
	piece.visibility_range_end = 32
	return piece

## ours：厂里发来的那种。奶瓶就是线上灌的那只，月饼装了盒
func look(item: String,ours := false) -> Mesh:
	if ours and item=="饮料": return Hall.piece("奶")
	if ours:
		if not meshes.has("月饼"):
			var s := Shaper.new()
			s.box(-.105,0,-.055,.105,.225,.055,Shaper.PAINT,Color("a8322a"))
			s.box(-.106,.19,-.056,.106,.206,.056,Shaper.METAL,Color("e8b84a"))
			s.box(-.106,.018,-.056,.106,.03,.056,Shaper.METAL,Color("e8b84a"))
			s.tube(Vector3(0,.11,.055),Vector3(0,.11,.058),.074,.074,24,Shaper.PLAIN,Color(IVORY),true)
			s.push(Transform3D(Basis(Vector3.RIGHT,PI/2)*.62,Vector3(0,.11,.056)))
			Hall._piece(s,"月饼",0)
			s.pop()
			meshes["月饼"] = s.mesh()
		return meshes["月饼"]
	if not meshes.has(item):
		var s := Shaper.new()
		var c := Color(COLORS[item])
		var white := Color(IVORY)
		if item in ["选矿泉水","饮料"]:
			var water := item=="选矿泉水"
			var glass := Color("a3dcec") if water else Color("773623")
			s.tube(Vector3.ZERO,Vector3.UP*.19,.058,.058,14,Shaper.GLOSS,glass,true)
			s.tube(Vector3.UP*.19,Vector3.UP*.235,.058,.028,14,Shaper.GLOSS,glass,true)
			s.tube(Vector3.UP*.235,Vector3.UP*.265,.031,.031,14,Shaper.PAINT,c,true)
			s.tube(Vector3.UP*.06,Vector3.UP*.15,.06,.06,14,Shaper.PAINT,c)
			s.tube(Vector3.UP*.08,Vector3.UP*.096,.061,.061,14,Shaper.PAINT,white)
		elif item=="选便当":
			s.box(-.11,0,-.085,.11,.07,.085,Shaper.GLOSS,Color(INK))
			s.box(-.105,.07,-.08,.105,.09,.08,Shaper.PLAIN,white)
			for i in 3:
				s.tube(Vector3(.055*i-.065,.09,0),Vector3(.055*i-.065,.112,0),.024,.025,10,Shaper.PLAIN,Color(["dc8642","71a53b","ac4631"][i]),true)
			s.box(.05,.015,-.088,.087,.116,.088,Shaper.PAINT,c)
		else:
			s.box(-.098,0,-.06,.098,.218,.06,Shaper.GLOSS,white if item=="买药" else c)
			s.box(-.099,.016,.06,.099,.049,.063,Shaper.PAINT,c if item=="买药" else white)
			if item=="买药":
				s.box(-.016,.076,.061,.016,.18,.064,Shaper.PAINT,c)
				s.box(-.054,.11,.061,.054,.145,.064,Shaper.PAINT,c)
			elif item=="洗漱包":
				s.box(-.046,.218,-.015,.046,.25,.015,Shaper.METAL,white)
				s.box(-.069,.074,.06,.069,.147,.064,Shaper.PLAIN,white)
			else:
				s.box(-.105,.2,-.035,.105,.24,.035,Shaper.PAINT,Color("b74a30"))
				s.tube(Vector3(0,.122,.06),Vector3(0,.122,.066),.055,.055,14,Shaper.PLAIN,white,true)
				s.tube(Vector3(0,.122,.066),Vector3(0,.122,.07),.034,.034,7,Shaper.PLAIN,Color("bc5933"),true)
		meshes[item] = s.mesh()
	return meshes[item]

func banner(root: Node3D,pos: Vector3,width: float,text: String,tint: String) -> Label3D:
	b.box(root,pos,Vector3(width,.44,.06),tint)
	return b.sign_text(root,pos+Vector3(0,0,.036),text,.0036)

func shelf(shop: Node,room: Node3D,id: String,item: String,x: float,z: float) -> void:
	var columns := 13 if item=="买药" else 10
	var cap: int = E.SHOPS[id].goods[item][1]
	var width := columns*.249+.12
	var rows := ceili(float(cap)/columns)
	var rack := point(shop,room,id,item,Vector3(x,1,z),Vector3(width,2,.56))
	b.box(rack,Vector3(0,0,-.22),Vector3(width,2,.08),INK)
	for side in [-1,1]:
		b.box(rack,Vector3(side*(width/2-.035),0,0),Vector3(.07,2,.53),WOOD)
	banner(rack,Vector3(0,1.21,.26),width,item.trim_prefix("选")+"   ¥%d"%E.PRICE[item],COLORS[item])
	shop.slots[item] = []
	for row in rows:
		var y := .59-row*.355
		b.box(rack,Vector3(0,y-.04,0),Vector3(width,.07,.53),IVORY)
		b.box(rack,Vector3(0,y-.043,.27),Vector3(width,.051,.02),COLORS[item])
		for j in columns:
			if row*columns+j>=cap: break
			var piece := pack(item)
			rack.add_child(piece)
			piece.position = Vector3((j-(columns-1)*.5)*.249,y,.095)
			shop.slots[item].append(piece)
	if id=="x01" and Plants.brand(item):   # 厂里的货到了，架上挂一张牌
		var card := b.box(rack,Vector3(0,.546,.287),Vector3(1.24,.1,.012),IVORY)
		var words := b.sign_text(card,Vector3(0,0,.012),"",.00118)
		words.modulate = Color(INK)
		words.outline_modulate = Color(INK)
		words.outline_size = 5
		card.hide()
		shop.cards[item] = card
	var back := point(shop,room,id,"退"+item,Vector3(x,1.93,z+.31),Vector3(width,.21,.08))
	b.box(back,Vector3.ZERO,Vector3(width,.2,.06),INK)
	b.sign_text(back,Vector3(0,0,.04),"放回一件",.0021)

func till(shop: Node,room: Node3D,id: String,tint: String) -> void:
	var desk := point(shop,room,id,"收银",Vector3(0,.48,-2.55),Vector3(2.66,.96,.83))
	b.box(desk,Vector3.ZERO,Vector3(2.66,.96,.83),WOOD)
	b.box(desk,Vector3(0,.13,.41),Vector3(2.66,.49,.03),tint)
	b.box(desk,Vector3(0,.48,0),Vector3(2.72,.075,.88),IVORY)
	b.sign_text(desk,Vector3(0,.14,.435),"收 银 台",.0048)
	var screen := point(shop,room,id,"收银屏",Vector3(-.88,1.26,-2.48),Vector3(.82,.36,.11))
	b.box(screen,Vector3.ZERO,Vector3(.82,.36,.1),INK)
	b.box(screen,Vector3(0,-.18,0),Vector3(.1,.22,.08),INK)
	shop.screens[id] = b.sign_text(screen,Vector3(0,0,.06),"欢迎光临",.002)
	var scanner := point(shop,room,id,"扫码台",Vector3(0,1.03,-2.67),Vector3(.48,.08,.42))
	b.box(scanner,Vector3.ZERO,Vector3(.48,.08,.42),INK)
	b.box(scanner,Vector3(0,.043,0),Vector3(.38,.01,.019),"ea3838")
	var tray := point(shop,room,id,"退货",Vector3(.91,1.08,-2.4),Vector3(.69,.2,.42))
	b.box(tray,Vector3.ZERO,Vector3(.69,.18,.42),"a44937")
	b.sign_text(tray,Vector3(0,0,.22),"退一件",.0023)
	for i in 3:
		b.box(room,Vector3(0,.023,-1.31+i*.87),Vector3(1.17,.016,.072),"edb638")
	banner(room,Vector3(0,2.52,-3.92),2.44,"请排队结账",tint)

func plate() -> MeshInstance3D:
	var s := Shaper.new()
	s.tube(Vector3.ZERO,Vector3.UP*.057,.14,.205,24,Shaper.CERAMIC,Color(IVORY),true)
	for i in 13:
		var at := Vector3(sin(i*2.4),0,cos(i*2.4))*sqrt(i)*.035
		s.tube(at+Vector3.UP*.057,at+Vector3.UP*.1,.039,.032,7,Shaper.GLOSS,Color(["b85b29","709732","e3b061"][i%3]),true)
	return s.build("热菜")

func furniture(shop: Node,room: Node3D,id: String,tint: String) -> void:
	var cafe := id=="x06"
	for side in [-1,1]:
		var x: float = side*2.17
		var table := point(shop,room,id,("机位" if cafe else "餐桌")+str(side),Vector3(x,.4,.2),Vector3(1.65,.8,1))
		b.box(table,Vector3(0,.38,0),Vector3(1.7,.09,1.06),WOOD)
		for leg in [-.68,.68]:
			b.box(table,Vector3(leg,0,0),Vector3(.09,.78,.76),INK)
		var chair := point(shop,room,id,table.action,Vector3(x,.225,1.26),Vector3(.59,.45,.55))
		chair.collision_mask = 0
		b.box(chair,Vector3(0,.2,0),Vector3(.59,.08,.55),tint)
		b.box(chair,Vector3(0,.43,.255),Vector3(.59,.68,.065),tint)
		for leg in [-.22,.22]: b.box(chair,Vector3(leg,0,0),Vector3(.065,.42,.46),INK)
		table.set_meta("chair",chair)
		shop.tables[table.action] = table
		if cafe:
			var monitor := point(shop,room,id,table.action,Vector3(x,1.21,0),Vector3(.93,.59,.11))
			b.box(monitor,Vector3.ZERO,Vector3(.93,.59,.11),INK)
			b.box(monitor,Vector3(0,0,.06),Vector3(.86,.5,.02),"20658e")
			b.sign_text(monitor,Vector3(0,0,.079),"上网 ¥3" if side<0 else "游戏 ¥6",.0033)
			table.set_meta("display",preload("res://脚本/电脑桌面.gd").surface(monitor,Vector3(0,0,.09),.86))
			b.box(table,Vector3(0,.49,-.21),Vector3(.12,.18,.09),INK)
			b.box(table,Vector3(0,.44,-.21),Vector3(.35,.025,.23),INK)
			b.box(table,Vector3(0,.452,.21),Vector3(.61,.035,.19),INK)
			for row in 5:
				for col in 15:
					b.box(table,Vector3((col-7)*.039,.474,.14+row*.034),Vector3(.034,.012,.029),"49576a")
			b.box(table,Vector3(.47,.435,.22),Vector3(.26,.012,.32),INK)
			b.box(table,Vector3(.47,.465,.22),Vector3(.083,.048,.13),"66778a")
			b.box(table,Vector3(.47,.49,.19),Vector3(.008,.009,.038),INK)
		else:
			b.box(table,Vector3(.61,.55,-.23),Vector3(.23,.25,.09),tint)
			b.sign_text(table,Vector3(.61,.55,-.175),"¥16",.0017)
			var food := plate()
			table.add_child(food)
			food.position = Vector3(0,.44,.1)
			food.hide()
			shop.plates[table.action] = food
	banner(room,Vector3(0,2.26,-4.83),5.1,"星 河 网 咖" if cafe else "家 常 小 炒    ·    今日套餐  ¥16",tint)
	b.box(room,Vector3(0,.45,-4.35),Vector3(6,.9,.84),INK,true)
	b.box(room,Vector3(0,.92,-4.35),Vector3(6.1,.07,.89),IVORY)
	for side in [-1,1]:
		for i in 3:
			b.box(room,Vector3(side*(1.25+i*.62),.48,-3.921),Vector3(.58,.72,.032),WOOD)
			b.box(room,Vector3(side*(1.25+i*.62),.69,-3.89),Vector3(.25,.035,.042),IVORY)
		if not cafe:
			b.box(room,Vector3(side*2.1,1.51,-4.71),Vector3(1.68,.06,.31),WOOD)
			for i in 5:
				var x: float = side*(1.52+i*.29)
				b.box(room,Vector3(x,1.67,-4.69),Vector3(.17,.26,.15),["ae4631","e8aa43","518878"][i%3])
				b.box(room,Vector3(x,1.82,-4.69),Vector3(.18,.05,.16),IVORY)
	if not cafe:
		shop.pan = plate()
		room.add_child(shop.pan)
		shop.pan.position = Vector3(0,.96,-4.2)
		shop.pan.hide()
		for i in [-2,-1,0,1,2]:
			b.box(room,Vector3(i,2.96,-.51),Vector3(.025,.98,.025),INK)
			b.box(room,Vector3(i,2.51,-.51),Vector3(.38,.26,.38),"e7a344")

const STAFF := {
	"x01":["超市收银员","周晓燕","林静"],"x02":["超市收银员","刘畅","郭芳"],
	"x03":["饭店服务员","杨梅","高雪"],"x04":["药店店员","田宁","冯慧"],
	"x05":["银行职员","陈璐"],"x06":["程序员","马骏","徐磊","包强"],
	"x07":["银行职员","白露","孙悦","何欣"],"g01":["工厂工人","张勇","宝力"],
	"g02":["开修车铺的","赵峰","王刚"]
}

func employee(shop: Node,room: Node3D,id: String,index: int) -> Dictionary:
	var row: Array = STAFF[id]
	var base := Vector3(0,0,-3.29)
	match id:
		"x03","x06": base = Vector3(0,0,-3.24)
		"x05","x07": base = Vector3(-1.7,0,-3.75)
		"g01": base = Vector3(-3.75,0,11.65)
		"g02": base = Vector3(0,0,-3)
	var node := point(shop,room,id,"店员",base+Vector3.UP*.9,Vector3(.54,1.8,.43))
	var person := Person.new()
	person.look = Looks.look(0 if id in ["g01","g02","x06"] else 1,row[0],1,index,25+index*6,hash(row[index+1]))
	node.add_child(person)
	person.position.y = -.9
	person.pose(PI,0,0,false,false)
	var label := b.sign_text(node,Vector3(0,1.06,0),row[index+1],.00245)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 9
	var phone := b.box(person,Vector3(.14,1.16,-.36),Vector3(.086,.158,.022),INK)
	var cloth := b.box(person,Vector3(.15,1.025,-.48),Vector3(.22,.025,.15),"86b9ae")
	var parcel := pack("买药" if id=="x04" else "零食")
	person.add_child(parcel)
	parcel.position = Vector3(-.27,1.06,-.41)
	parcel.hide()
	var dish := plate()
	person.add_child(dish)
	dish.position = Vector3(0,1.1,-.43)
	for prop in [phone,cloth,dish]: prop.hide()
	return {node=node,base=node.position,person=person,phone=phone,cloth=cloth,parcel=parcel,dish=dish,index=index,title=row[index+1]}

func build(shop: Node,room: Node3D,id: String,tint: String) -> void:
	match id:
		"x01","x02","x04":
			till(shop,room,id,tint)
			var i := 0
			for item in E.SHOPS[id].goods:
				shelf(shop,room,id,item,[-3.45,3.45,-3.45][i],[-1.37,-1.37,1.84][i])
				i += 1
			if id=="x02":
				b.cart(room,shop.street)
				var cart := point(shop,room,id,"推车",Vector3(-3.5,1.18,2.5),Vector3(1.06,.4,.1))
				banner(cart,Vector3.ZERO,1.06,"推 车",INK)
		"x03","x06": furniture(shop,room,id,tint)
		"g01":
			for x in [-7.1,-4.9,4.9,7.1]:
				var pump := point(shop,room,id,"加油",Vector3(x,1.46,11.39),Vector3(.66,.52,.12))
				b.sign_text(pump,Vector3(0,0,.08),"加油 ¥12",.00225)
		"g02":
			for i in 3:
				var x := (i-1)*3.18
				var station := point(shop,room,id,["喷漆","修车","改装"][i],Vector3(x,.54,-1.93),Vector3(1.68,1.08,.75))
				b.box(station,Vector3.ZERO,Vector3(1.68,1.08,.75),tint)
				for y in [-.38,-.18,.02]: b.box(station,Vector3(0,y,.38),Vector3(1.46,.045,.045),IVORY)
				b.sign_text(station,Vector3(0,.29,.39),station.action,.0036)
				for side in [-1,1]:
					b.box(room,Vector3(x+side*.65,.052,.14),Vector3(.28,.08,3.1),"e8ae39")
					b.box(station,Vector3(side*.54,.64,0),Vector3(.12,.25,.16),INK)
