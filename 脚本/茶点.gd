extends RefCounted

# 售价、饱腹、水分、心情、主色。手持只标记当前选中的一份。
const DRINKS := ["珍珠奶茶","抹茶鲜奶","芋泥奶茶"]
const PASTRIES := ["可可慕斯","三色切件","黄油可颂","草莓蛋糕","曲奇饼干","杯子蛋糕","焦糖布丁"]
const MENU := {
	"珍珠奶茶":[10,8,32,8,"ca874e"],
	"抹茶鲜奶":[13,10,28,12,"89ae58"],
	"芋泥奶茶":[14,16,24,10,"b48ad2"],
	"草莓蛋糕":[16,28,4,14,"e45265"],
	"可可慕斯":[15,32,2,12,"79402c"],
	"焦糖布丁":[9,18,8,9,"ecaa42"],
	"三色切件":[12,23,3,12,"d18e99"],
	"黄油可颂":[9,27,1,8,"d58d40"],
	"曲奇饼干":[6,16,0,6,"995e34"],
	"杯子蛋糕":[11,21,4,11,"78a5aa"]
}

static func drink(key: String) -> bool:
	return key in DRINKS

static func effect(key: String) -> String:
	var row: Array = MENU[key]
	return "饱腹+%d 水分+%d 心情+%d" % row.slice(1,4)

static func take(d: Dictionary,key: String) -> void:
	if key==d.in_hand: d.in_hand=""
	d.treats[key]-=1
	if not d.treats[key]: d.treats.erase(key)

static func model(key: String) -> MeshInstance3D:
	var q := Shaper.new()
	var cream := Color("fff1d4")
	var tint := Color(MENU[key][4])
	var dark := Color("432125")
	if drink(key):
		q.lathe(Vector3.ZERO,[[0,0],[.046,0],[.064,.18],[0,.18]],24,Shaper.PLAIN,tint)
		q.lathe(Vector3.ZERO,[[.054,.063],[.059,.119]],24,Shaper.PLAIN,cream)
		q.lathe(Vector3.ZERO,[[.067,.177],[.068,.19],[.058,.19],[.05,.203],[0,.203]],24,Shaper.PLAIN,cream)
		q.lathe(Vector3(.02,0,0),[[.007,.20],[.007,.285],[0,.285]],10,Shaper.PLAIN,dark)
		for i in 22:
			var a := i*2.4
			q.ell(Vector3(cos(a)*.047,.015+.017*(i%3),sin(a)*.047),Vector3.ONE*.009,8,4,Shaper.PLAIN,dark if key=="珍珠奶茶" else tint.darkened(.32))
		for i in 4:
			q.ell(Vector3(cos(i*PI/2)*.056,.09,sin(i*PI/2)*.056),Vector3(.013,.018,.013),10,5,Shaper.PLAIN,tint)
	else:
		pastry(q,PASTRIES.find(key))
	var m := MeshInstance3D.new()
	m.mesh=q.mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override=mat
	return m


static func pastry(s: Shaper,n: int) -> void:
	match n:
		0,3:   # 裱花蛋糕
			var c := Color("7a4a30") if n==0 else Color("f6eadb")
			s.lathe(Vector3.ZERO,[[0.12,0],[0.12,0.006],[0.02,0.008]],20,Shaper.GLOSS,Color("f4f4f0"))
			s.lathe(Vector3(0,0.008,0),[[0.10,0],[0.10,0.075],[0.094,0.084],[0,0.086]],18,Shaper.PLAIN,c)
			s.lathe(Vector3(0,0.034,0),[[0.1012,0],[0.1012,0.012]],18,Shaper.PLAIN,Color("c0485a") if n else Color("f0dcc0"))
			for i in 8:
				var o := Vector3(cos(i*TAU/8)*0.078,0.094,sin(i*TAU/8)*0.078)
				s.lathe(o,[[0.016,0],[0.012,0.010],[0,0.020]],7,Shaper.PLAIN,Color("fff8ec"))
				if i%2: s.ell(o+Vector3.UP*0.022,Vector3(0.011,0.013,0.011),7,4,Shaper.GLOSS,Color("c8282c"))
		1:   # 三块切件
			for i in 3:
				var o := Vector3((i-1)*0.085,0,0.0)
				var c: Color = [Color("f0dcb4"),Color("6a3c28"),Color("d8a0a8")][i]
				for q in 3: s.hexa([o+Vector3(-0.036,q*0.027,-0.06),o+Vector3(0.036,q*0.027,-0.06),o+Vector3(0.004,q*0.027,0.06),o+Vector3(-0.004,q*0.027,0.06),
					o+Vector3(-0.036,q*0.027+0.022,-0.06),o+Vector3(0.036,q*0.027+0.022,-0.06),o+Vector3(0.004,q*0.027+0.022,0.06),o+Vector3(-0.004,q*0.027+0.022,0.06)],Shaper.PLAIN,c if q!=1 else Color("fff4e0"))
				s.ell(o+Vector3(0,0.084,-0.035),Vector3(0.011,0.011,0.011),7,4,Shaper.GLOSS,Color("c8282c"))
		2:   # 可颂一盘
			s.box(-.135,0,-.10,.135,.008,.10,Shaper.WOOD,Color("8a5a34"))
			for i in 4:
				var o := Vector3((i%2-0.5)*0.125,0.032,(i/2-0.5)*0.095)
				for q in 5:
					var a := (q-2)*0.5
					s.ell(o+Vector3(sin(a)*0.052,0,(1-cos(a))*0.045),Vector3(0.017,0.026-absf(q-2)*0.006,0.030-absf(q-2)*0.006),7,5,Shaper.GLOSS,Color("c98a3e").darkened(q%2*0.10))
		4:   # 曲奇罐
			s.lathe(Vector3.ZERO,[[0.06,0],[0.066,0.01],[0.066,0.12],[0.05,0.14]],16,Shaper.GLOSS,Color("d8e2e2"))
			s.lathe(Vector3(0,0.14,0),[[0.055,0],[0.055,0.022],[0.012,0.026],[0.014,0.042],[0,0.044]],16,Shaper.WOOD,Color("975a35"))
			for i in 3: s.lathe(Vector3.ZERO,[[0.0672,0.018+i*0.034],[0.0672,0.040+i*0.034]],16,Shaper.PLAIN,Color("c08a4a").darkened(i%2*0.12))
		5:   # 杯子蛋糕
			for i in 6:
				var o := Vector3((i%3-1)*0.085,0,(i/3-0.5)*0.09)
				s.lathe(o,[[0.022,0],[0.032,0.036]],10,Shaper.WOOL,Color("a9606a") if i%2 else Color("5a7f8a"))
				s.lathe(o+Vector3.UP*0.036,[[0.036,0],[0.034,0.012],[0.024,0.018],[0.026,0.026],[0.014,0.034],[0,0.046]],10,Shaper.PLAIN,[Color("fff4e2"),Color("e8b0b8"),Color("7a4a30")][i%3])
		6:
			s.lathe(Vector3.ZERO,[[0,0],[.08,0],[.106,.012],[.106,.016],[0,.01]],24,Shaper.PLAIN,Color("fff1d4"))
			s.lathe(Vector3.ZERO,[[.07,.01],[.053,.086],[0,.086]],24,Shaper.PLAIN,Color("ecaa42"))
			s.lathe(Vector3.ZERO,[[.056,.073],[.054,.089],[0,.089]],24,Shaper.PLAIN,Color("ab4820"))
