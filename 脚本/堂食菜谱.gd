extends RefCounted
# 门店进货单位沿用切配食材包，按份拆包。菜名、售价、饱腹、解渴、心情、风味、配料、配色、用量。
const MENU := [
	["葱爆羊肉",36,52,4,14,"葱香鲜嫩","羊肉和大葱",["98492f","81a342","ece3cb"],2],
	["番茄炒蛋",16,31,9,9,"酸甜","番茄和鸡蛋",["df4226","ffcc46","ffad31"],1],
	["醋溜土豆丝",12,26,3,7,"酸脆","土豆和青椒",["f7d581","efd290","68aa45"],1],
	["羊肉烩菜",32,58,15,12,"浓汤咸鲜","羊肉、土豆和白菜",["904529","f4c571","b2c571"],2],
	["涮羊肉",38,54,10,14,"清汤鲜香","羊肉和白菜",["c8826b","e9b295","a7ca62"],2]
]

# 切配包是一份门店库存，原料、锅中菜和成品都按本单菜谱绘制。
static func ingredients(row:Array,pan:bool) -> MeshInstance3D:
	var s:=Shaper.quick()
	if not pan:
		s.lathe(Vector3.ZERO,[[.12,0],[.18,.04],[.17,.05],[.11,.02],[0,.02]],20,Shaper.METAL,Color("c6d2d4"))
	for i in 12:
		var tint:=Color(row[7][i%3])
		var at:=Vector3(cos(i*2.4),0,sin(i*2.4))*(.035+i*.008)
		at.y=-.035 if pan else .053
		if row[0]=="醋溜土豆丝":
			s.box(at.x-.045,at.y,at.z-.01,at.x+.045,at.y+.016,at.z+.01,Shaper.PLAIN,tint)
		else:
			s.ell(at,Vector3(.036,.024,.028),9,5,Shaper.PLAIN,tint)
	return s.build("锅中菜" if pan else "配料盘")

static func plate(row:Array) -> MeshInstance3D:
	var s:=Shaper.quick()
	var soup:bool=row[0] in ["羊肉烩菜","涮羊肉"]
	var h:=.085 if soup else .024
	s.lathe(Vector3.ZERO,[[.08,0],[.105,.007],[.17,h],[.164,h+.005],[.092,.014],[0,.014]],32,Shaper.GLOSS,Color("ece9d7"))
	s.lathe(Vector3.ZERO,[[.16,h],[.166,h+.005]],32,Shaper.GLOSS,Color("245e71"))
	var tray:=s.build(row[0])
	tray.layers=1<<11
	for i in 4:
		s=Shaper.quick()
		for j in 10:
			var angle:=i*PI/2+j*.15
			var at:=Vector3(cos(angle),0,sin(angle))*(.032+(j*7%10)*.01)
			at.y=h+.011+(j%3)*.008
			var tint:=Color(row[7][j%3])
			if row[0]=="醋溜土豆丝":
				var end:=Vector3(.036,0,sin(j)*.038)
				s.tube(at-end,at+end,.004,.004,6,Shaper.PLAIN,tint,true)
			elif row[0]=="羊肉烩菜":
				s.box(at.x-.018,at.y-.018,at.z-.018,at.x+.018,at.y+.018,at.z+.018,Shaper.PLAIN,tint)
			elif row[0] in ["葱爆羊肉","涮羊肉"]:
				s.path([at+Vector3(-.027,.006,.008),at,at+Vector3(.025,.012,-.012)],.011,6,Shaper.PLAIN,tint)
			else:
				s.ell(at,Vector3(.026,.014,.019),9,5,Shaper.PLAIN,tint)
			if soup:
				s.ell(Vector3(at.x,.067,at.z),Vector3(.028,.009,.028),8,4,Shaper.GLOSS,Color("bd7e3c"))
		var part:=s.build("菜"+str(i))
		part.layers=tray.layers
		tray.add_child(part)
	return tray
