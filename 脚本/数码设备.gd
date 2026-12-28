extends RefCounted
## 以下短名也用作存档键。电脑的处理效果按性能逐档增加。
const PHONES := ["青芽","晴海","星瞳"]
const PCS := ["云笺","炽羽","极光"]
const FILTERS := ["黑白","鲜明","柔光"]
const ITEMS := {
	"青芽": ["小屏手机",699,"6+128G","50bca2",5],
	"晴海": ["折叠手机",2399,"12+256G","ad86e0",8],
	"星瞳": ["影像手机",3599,"16+512G","ed9956",12],
	"云笺": ["轻薄本",2299,"16+512G","4faadc",1],
	"炽羽": ["游戏本",4599,"32+1T","ee605e",2],
	"极光": ["台式工作站",6999,"64+2T","9375ef",3],
}

static func spec(id: String) -> String:
	var q: Array = ITEMS[id]
	return q[2]+" · "+("%d× 变焦"%q[4] if id in PHONES else "可处理照片 · %d 种效果"%q[4])

static func slot(id: String) -> String:
	return "handset" if id in PHONES else "computer"

static func owned(book: Dictionary,id: String) -> bool:
	return id in book.get("devices",[])

static func equip(book: Dictionary,id: String) -> void:
	if not book.has("devices"): book.devices = []
	if not owned(book,id): book.devices.append(id)
	book[slot(id)] = id

static func lenses(book: Dictionary) -> Array:
	var id: String = book.get("handset","")
	return [1.0,2.0,float(ITEMS[id][4])] if id in PHONES else [1.0,2.0,4.0]

static func effects(book: Dictionary) -> Array:
	var id: String = book.get("computer","")
	return FILTERS.slice(0,ITEMS[id][4]) if id in PCS else []

static func process_copy(img: Image,style: String) -> void:
	match style:
		"黑白": img.adjust_bcs(1.0,1.12,0.0)
		"鲜明": img.adjust_bcs(1.04,1.12,1.38)
		"柔光": img.adjust_bcs(1.12,0.87,0.82)

# 机身朝 +Z，底面落在展桌上。每款合成一块网格，两侧共用。
static func model(s: Shaper,id: String) -> void:
	var ink := Color("182134")
	var c := Color(ITEMS[id][3])
	var silver := Color("cad5e2")
	var phone := id in PHONES
	var tower := id=="极光"
	var w := float({"青芽":.082,"晴海":.166,"星瞳":.097,"云笺":.32,"炽羽":.39,"极光":.46}[id])
	var h := w*.59 if not phone else (.19 if id=="星瞳" else .165)
	var x := -.07 if tower else 0.0
	var y := .065 if phone or tower else .025
	var casing := silver if id=="云笺" else ink
	if phone:
		s.box(-.058,0,-.065,.058,.012,.062,Shaper.PLAIN,silver)
		s.box(-.024,.012,-.054,.024,.126,-.034,Shaper.PLAIN,silver)
	elif tower:
		s.box(-.16,0,-.04,.02,.009,.06,Shaper.PLAIN,ink)
		s.box(-.09,.009,-.03,-.05,.14,-.01,Shaper.PLAIN,ink)
		s.box(.183,0,-.12,.304,.326,.112,Shaper.PLAIN,ink)
		for j in 2:
			var o := Vector3(.244,.09+.14*j,.114)
			s.tube(o,o+Vector3.BACK*.003,.052,.052,24,Shaper.PLAIN,c,true)
			s.tube(o,o+Vector3.BACK*.005,.042,.042,24,Shaper.PLAIN,ink,true)
			for k in 8:
				var d := Vector3(cos(k*PI/4),sin(k*PI/4),0)
				s.tube(o+Vector3.BACK*.007,o+Vector3.BACK*.007+d*.034,.003,.006,6,Shaper.PLAIN,c,true)
	if not phone:
		s.box(x-w*.48,0,.014,x+w*.48,.018,.22,Shaper.PLAIN,casing)
		for j in 5:
			for k in 13:
				var u := x+(k-6)*w*.068
				var v := .032+j*.023
				s.box(u-w*.03,.018,v,u+w*.03,.022,v+.019,Shaper.PLAIN,c if id=="炽羽" and k<4 else Color("42526a"))
		s.box(x-.05,.018,.155,x+.05,.019,.213,Shaper.PLAIN,silver.darkened(.2))
	s.push(Transform3D(Basis(Vector3.RIGHT,-.30 if phone else -.15),Vector3(x,y,.018)))
	s.box(-w/2,0,-.012,w/2,h,0,Shaper.PLAIN,c if phone else casing)
	s.box(-w/2+.003,.004,0,w/2-.003,h-.004,.001,Shaper.PLAIN,ink)
	for j in 24:
		var t := j/24.0
		s.box(-w*.45,h*(.06+.88*t),.001,w*.45,h*(.06+.88*(j+1)/24),.002,Shaper.PLAIN,c.lerp(ink,t*.87))
	for j in 5:
		var u := (j-2)*w*.153
		s.box(u-w*.047,h*.11,.002,u+w*.047,h*.18,.003,Shaper.PLAIN,[silver,c,Color("fdc559"),Color.WHITE,Color("69efd2")][j])
	s.box(-w*.29,h*.72,.002,w*.29,h*.76,.003,Shaper.PLAIN,Color.WHITE)
	s.box(-w*.16,h*.65,.002,w*.16,h*.67,.003,Shaper.PLAIN,silver)
	if id=="晴海": s.box(-.002,0,.003,.002,h,.004,Shaper.PLAIN,ink)
	if id=="星瞳":
		for i in 3:
			var o := Vector3(-.027,h-.02-i*.026,-.013)
			s.tube(o,o+Vector3.FORWARD*.006,.012,.012,14,Shaper.PLAIN,ink,true)
	s.pop()
