extends RefCounted

# 售价、饱腹、水分、心情、主色。手持只标记当前选中的一份。
const MENU := {
	"珍珠奶茶":[10,8,32,8,"ca874e"],
	"抹茶鲜奶":[13,10,28,12,"89ae58"],
	"芋泥奶茶":[14,16,24,10,"b48ad2"],
	"草莓蛋糕":[16,28,4,14,"e45265"],
	"可可慕斯":[15,32,2,12,"79402c"],
	"焦糖布丁":[9,18,8,9,"ecaa42"]
}

static func drink(key: String) -> bool:
	return MENU[key][2]>MENU[key][1]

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
		q.lathe(Vector3.ZERO,[[0,0],[.08,0],[.106,.012],[.106,.016],[0,.01]],24,Shaper.PLAIN,cream)
		if key=="焦糖布丁":
			q.lathe(Vector3.ZERO,[[.07,.01],[.053,.086],[0,.086]],24,Shaper.PLAIN,tint)
			q.lathe(Vector3.ZERO,[[.056,.073],[.054,.089],[0,.089]],24,Shaper.PLAIN,Color("ab4820"))
		else:
			for i in 5:
				var y := .012+i*.019
				q.lathe(Vector3.ZERO,[[.081,y],[.081,y+.019],[0,y+.019]],24,Shaper.PLAIN,cream if i%2 else tint if key=="可可慕斯" or i==2 else Color("f6c178"))
			for i in 8:
				var o := Vector3(cos(i*PI/4)*.055,.107,sin(i*PI/4)*.055)
				q.lathe(o,[[.019,0],[.016,.014],[0,.029]],10,Shaper.PLAIN,cream)
				if i%2: q.ell(o+Vector3.UP*.025,Vector3(.014,.018,.014),10,5,Shaper.PLAIN,tint)
	var m := MeshInstance3D.new()
	m.mesh=q.mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override=mat
	return m
