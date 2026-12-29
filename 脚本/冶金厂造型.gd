extends RefCounted
## 北侧热区，南侧操作廊。静态钢构和碰撞合批，移动钢包、热坯独立。
const IRON := Color("445461")
const BLUE := Color("28546b")
const AL := Color("9aadb3")
const RUST := Color("95472e")
const GOLD := Color("f3a429")
const INK := Color("192934")
const FIRE := Color("ff7021")
const C := Color("797d7b")
var s := Shaper.quick()
var mill

func box(x,y,z,w,h,d,col,solid:=false,mat:=Shaper.METAL) -> void:
	if solid: s.solid_box(x-w*.5,y-h*.5,z-d*.5,x+w*.5,y+h*.5,z+d*.5,mat,col)
	else: s.box(x-w*.5,y-h*.5,z-d*.5,x+w*.5,y+h*.5,z+d*.5,mat,col)

func pipe(a:Vector3,b:Vector3,r:float,col:Color,end:=-1.0) -> void:
	s.tube(a,b,r,r if end<0 else end,20,Shaper.METAL,col,true)

func drum(x,z,y,h,r,col,end:=-1.0) -> void:
	pipe(Vector3(x,y,z),Vector3(x,y+h,z),r,col,end)

func deck(x,z,y,w,d) -> void:
	box(x,y,z,w,.28,d,IRON)
	for side in [-1,1]:
		for h in [.5,1.1]:
			box(x,y+h,z+side*d*.5,w,.07,.07,GOLD)
			box(x+side*w*.5,y+h,z,.07,.07,d,GOLD)
		for n in 7:
			box(x+w*(n/6.0-.5),y+.55,z+side*d*.5,.07,1.1,.07,GOLD)
			box(x+side*w*.5,y+.55,z+d*(n/6.0-.5),.07,1.1,.07,GOLD)

func furnace() -> void:
	box(-19,1,-52,13,2,13,C,true,Shaper.CONCRETE)
	drum(-19,-52,2,7,4,IRON,5.4)
	drum(-19,-52,9,15,5.4,RUST,3)
	drum(-19,-52,24,4,3,IRON,1.4)
	for k in 15:
		drum(-19,-52,9+k, .19,5.54-.16*k,IRON)
	for x in [-25,-13]:
		for z in [-58,-46]:
			box(x,16,z,.51,32,.51,BLUE,true)
			for j in 6:
				pipe(Vector3(x,5*j,z),Vector3(x,5*j+5,-104-z),.12,AL)
	for y in [6,13,21,28,32]: deck(-19,-52,y,13,13)
	for x in [-23,-15]:
		pipe(Vector3(-19,26,-52),Vector3(x,35,-52),.91,AL)
		pipe(Vector3(x,35,-52),Vector3(-19,37,-52),.91,AL)
	pipe(Vector3(-19,37,-52),Vector3(-6,18,-63),1.2,IRON)
	for i in 3:
		var x := -28+i*6
		drum(x,-65,0,23,2.55,AL)
		drum(x,-65,23,2,2.55,IRON,.9)
		for j in 9: drum(x,-65,2+j*2.4,.16,2.64,RUST)
		pipe(Vector3(x,24,-65),Vector3(x,24,-59),.65,IRON)
	for x in [-34,0,34]:
		drum(x,-72,0,32,2,IRON,1.22)
		for i in 6: drum(x,-72,32+2*i,2,1.22,Color("c54733") if i%2 else Color("e6dfcb"))
		deck(x,-72,31,4,4)
	for i in 3:
		var x := -34.0+4.1*i
		box(x,.7,-43,3.9,1.35,6,IRON,true)
		drum(x,-43,1.4,2.6,2,[RUST,INK,AL][i],.22)
		mill._word(["铁矿石","焦炭","石灰石"][i],Vector3(x,1,-39.95),.39)
	for dx in [-.9,0,.9]:
		pipe(Vector3(-32+dx,3,-46),Vector3(-19+dx,30,-52),.68,INK if dx==0 else GOLD)
	for i in 10:
		pipe(Vector3(-32+1.3*i,0,-46-.6*i),Vector3(-32+1.3*i,3+2.7*i,-46-.6*i),.16,IRON)

func hall() -> void:
	for i in 7:
		var x := -11+i*8
		for z in [-60,-40]:
			box(x,8,z,.55,16,.65,BLUE,true)
			box(x,.8,z,.96,1.6,1,C,true)
			for j in 4: box(x,.45+j*.28,z+.51,.94,.14,.04,GOLD)
			pipe(Vector3(x,11,z),Vector3(x,15,-50),.25,IRON)
		box(x,15,-50,.35,.45,21,IRON)
		box(x,14.6,-50,.32,.1,9,Color("fff1c9"),false,Shaper.GLOW)
	box(13,16,-50,50,.48,22,BLUE,true,Shaper.CORRUGATED)
	box(13,15.3,-39.15,50,1.6,.25,BLUE)
	box(13,14.42,-39.15,50,.16,.28,GOLD)
	box(13,7.8,-60,48,15,.28,AL,true,Shaper.CORRUGATED)
	for y in [5,9,12]:
		box(13,y,-59.78,48,1.7,.1,BLUE)
		for i in 60: box(-10.5+i*.8,y,-59.69,.055,1.7,.1,IRON)
	for z in [-43,-54]:
		box(13,11,z,48,.6,.55,GOLD)
		for x in range(-10,37,4): box(x,5.5,z,.26,11,.26,IRON,true)
	mill._word("枕 钢 冶 金 联 合 厂     /     炼 钢 · 连 铸 · 热 轧",Vector3(13,15.32,-38.98),1.03)
	box(-6,1,-47,8,2,8,IRON,true)
	drum(-6,-47,2,2,1.7,RUST,3.28)
	drum(-6,-47,4,4,3.28,IRON)
	drum(-6,-47,8,2,3.28,AL,1.65)
	for y in [4,5,7,9]: drum(-6,-47,y,.26,3.4 if y<9 else 2.6,GOLD)
	for x in [-10,-2]:
		box(x,3,-47,.9,6,1.7,BLUE,true)
		pipe(Vector3(x,6,-47),Vector3(-6,6,-47),.58,AL)
	box(15,.73,-45,21,1.46,4,IRON,true)
	for j in 35:
		var x := 5+.6*j
		pipe(Vector3(x,1.55,-47),Vector3(x,1.55,-43),.26,AL)
	for x in [10,15,20]:
		for z in [-47,-43]:
			for dx in [-1,1]: box(x+dx,2.53,z,.44,5,.6,BLUE,true)
			box(x,4.92,z,2.7,.52,.72,GOLD)
			for y in [1.5,3.2]: pipe(Vector3(x,y,z-.5),Vector3(x,y,z+.5),.7,IRON)
		pipe(Vector3(x,3.2,-47),Vector3(x,3.2,-43),.72,AL)
	box(30,3.8,-39.65,10,1,.25,INK)
	for x in [28,34]:
		box(x,.48,-46,4,.96,8,IRON,true)
		for j in 5:
			for k in 9-j:
				var dx: float = x+(k+.5*j-4)*.38
				pipe(Vector3(dx,1.15+.33*j,-50),Vector3(dx,1.15+.33*j,-42),.18,AL if x==28 else RUST)
	for x in [7,19,29]:
		drum(x,-69,0,11,4,AL,2.6)
		drum(x,-69,11,3,2.6,AL,3.4)
		drum(x,-69,14,.42,3.55,RUST)
		for i in 18:
			var a := Vector3(cos(i*TAU/18),0,sin(i*TAU/18))
			pipe(Vector3(x,0,-69)+a*4,Vector3(x,11,-69)+a*2.6,.08,IRON)

func yard() -> void:
	# 两股短轨上的料车与东侧成品周转棚，留出中间人行道。
	for x in [-31,-22]:
		for i in 23: box(x,.18,-9-i*.84,3.4,.12,.26,IRON)
		for dx in [-1,1]: box(x+dx,.29,-18,.12,.16,19,AL)
		for z in [-13,-22]:
			for dz in [-2.5,2.5]:
				for dx in [-1,1]: pipe(Vector3(x+dx-.18,.72,z+dz),Vector3(x+dx+.18,.72,z+dz),.44,INK)
			box(x,1.12,z,3.1,.34,7.6,IRON,true)
			box(x,2.06,z,3,1.67,7.4,RUST if x==-31 else BLUE,true,Shaper.CORRUGATED)
			for dx in [-1.52,1.52]:
				for i in 9: box(x+dx,2.06,z-3.6+.9*i,.09,1.7,.1,IRON)
			for i in 3: drum(x,z-2+i*2,2.88,1.1,1.46,Color("63372b") if x==-31 else INK,.3)
	for x in [15,22,29,36]:
		for z in [-11,-23]: box(x,3.15,z,.35,6.2,.35,BLUE,true)
		box(x,6,-17,.3,.4,13,IRON)
	box(25.5,6.37,-17,22,.25,13,AL,true,Shaper.CORRUGATED)
	box(25.5,5.85,-10.54,22,.82,.18,BLUE)
	mill._word("钢 材 周 转 库     02",Vector3(25.5,5.88,-10.42),.54)
	for x in [18,25,32]:
		for z in [-15,-20]:
			box(x,.42,z,5.4,.58,3.4,IRON,true)
			for j in 7: box(x,.77+.16*j,z,5,.14,3,AL if j%2 else IRON,true)
			for dx in [-1.8,1.8]: box(x+dx,1.27,z,.14,1.13,3.04,GOLD)
	# 出铁沟的耐火衬和两侧挡板。
	for dz in [-.48,.48]:
		pipe(Vector3(-19,2.85,-45+dz),Vector3(-7,1.85,-42+dz),.3,IRON)
	for i in 6: box(-19+i*2,1.32-.1*i,-45+i*.5,.36,2.65-.2*i,1.5,IRON,true)
	box(-18.9,3,-45.75,4.7,2,.6,INK)

func entry() -> void:
	box(0,.06,-44,77,.12,72,C,true,Shaper.CONCRETE)
	for z in [-30,-35,-39]:
		box(0,.131,z,74,.02,.14,GOLD)
	for i in 18:
		box(-34+i*4,.134,-32.5,1.8,.02,.12,WHITE)
	for x in [-2,2]: box(x,.132,-19,.12,.02,22,GOLD)
	for i in 13: box(0,.136,-25+i*.46,3.85,.02,.25,WHITE)
	for x in [2.45,9.65]:
		for z in [-12,-17]: box(x,1.85,z,.2,3.7,.2,BLUE,true)
	box(6,1.9,-17,7.4,3.8,.18,AL,true,Shaper.CORRUGATED)
	box(6,3.72,-14.5,7.8,.22,5.8,BLUE,true)
	box(6,3.34,-11.65,7.8,.78,.18,BLUE)
	mill._word("C10   枕钢冶金联合厂  ·  招工处",Vector3(6,3.35,-11.54),.39)
	box(6,.35,-14,.8,.46,.68,IRON,true)
	box(6,.56,-13,2.1,.88,.7,BLUE,true)
	box(6,1,-13,2.2,.08,.8,AL)
	box(3.8,1.4,-13.76,1.4,1.5,.24,INK,true)
	box(8.3,1.13,-14,1.45,2,.7,BLUE,true)
	for x in [7.95,8.65]:
		box(x,1.15,-13.63,.65,1.9,.06,AL)
		for i in 5: box(x,1.74+i*.05,-13.59,.35,.024,.02,INK)
	mill._word("工 服",Vector3(8.3,1.4,-13.57),.21,INK)
	for x in mill.X:
		box(x,.62,-36,1.8,1,.9,BLUE,true)
		box(x,1.6,-36,2.06,1.15,.2,INK,true)
		box(x,2.21,-36,2.51,.45,.2,BLUE)
		box(x,1.29,-35.89,1.6,.12,.025,AL)
		box(x,1.29,-35.875,.512,.14,.025,Color("0ddd78"),false,Shaper.GLOW)
		for j in 6: drum(x-.65+.25*j,-35.7,1.12,.08,.077,GOLD if j==0 else AL)
	for i in 18:
		var x := -35+i*4
		for y in [.7,1.2]: box(x,y,-39,4,.07,.07,GOLD)
		box(x,.68,-39,.09,1.1,.09,GOLD)
	box(0,.64,-39,73,1.2,.13,IRON,true)
	for i in 72: box(-35+i,.86,-38.926,.62,.48,.03,GOLD)
	mill._word("←  01 配料     从西向东操作     07 / 08 成品库  →",Vector3(0,1.67,-38.8),.38)

const WHITE := Color("eceae2")
func build(unit) -> void:
	mill = unit
	entry()
	yard()
	furnace()
	hall()
	mill._done(s,"高炉与热轧跨",1250)
	s = Shaper.quick()
	box(0,11.57,-48.5,2.2,1,12,GOLD)
	for z in [-46,-48]:
		for x in [-1.2,1.2]: box(x,9,z,.085,5,.085,INK)
	drum(0,-47,4,3,1.32,RUST,1.85)
	drum(0,-47,6.8,.24,1.92,IRON)
	mill.ladle = mill._done(s,"钢包天车",340)
	for i in 5:
		s = Shaper.quick()
		match i:
			0: box(-19,3,-45.4,3.5,.58,.22,FIRE)
			1: pipe(Vector3(-19,3,-45),Vector3(-7,2,-42),.32,FIRE)
			2: drum(-6,-47,10,.25,1.68,FIRE)
			3: box(7,2.12,-45,5,.55,1.2,FIRE)
			4: box(15,2.1,-45,11,.5,.75,FIRE)
		var hot = mill._done(s,"热料",220)
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission = FIRE
		mat.emission_energy_multiplier = 2.2
		mat.albedo_color = FIRE
		hot.material_override = mat
		var light := OmniLight3D.new()
		light.position = hot.get_aabb().get_center()+Vector3(0,1,1)
		light.light_color = FIRE
		light.omni_range = 9
		light.light_energy = 4
		hot.add_child(light)
		mill.heat.append(hot)
	s = Shaper.quick()
	for x in [-28,-12,4,20,32]:
		box(x,4,-37,.15,8,.15,IRON,true)
		box(x,8,-36.3,.18,.16,1.5,IRON)
		box(x,7.9,-35.6,.65,.12,.6,WHITE,false,Shaper.GLOW)
		mill._lamp(Vector3(x,7.7,-35.6),13,2.8)
	mill._done(s,"操作廊照明",240)
	mill._lamp(Vector3(6,3,-13),7,2.1)
