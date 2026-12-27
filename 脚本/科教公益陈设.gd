extends RefCounted
const D := preload("res://脚本/科教公益数据.gd")
const WHITE := Color("e6e7df")
const OAK := Color("bd9668")
const STEEL := Color("a4adb1")
const INK := Color("34434c")
const COLORS := [Color("b95b51"),Color("4d84af"),Color("d8ab50")]
static func b(s: Shaper,c: Vector3,v: Vector3,t: Color,mat := Shaper.PLAIN,solid := false) -> void:
 var a := c-v/2
 var z := c+v/2
 if solid: s.solid_box(a.x,a.y,a.z,z.x,z.y,z.z,mat,t)
 else: s.box(a.x,a.y,a.z,z.x,z.y,z.z,mat,t)
static func tube(s: Shaper,a: Vector3,z: Vector3,r: float,t: Color,mat := Shaper.METAL) -> void:
 s.tube(a,z,r,r,12,mat,t,true)
static func table(s: Shaper,at: Vector3,w: float,d: float,h: float,t: Color) -> void:
 b(s,at+Vector3(0,h-.045,0),Vector3(w,.09,d),t,Shaper.WOOD,true)
 for x in [-1,1]:
  for z in [-1,1]:
   b(s,at+Vector3(x*(w/2-.08),h/2-.04,z*(d/2-.08)),Vector3(.05,h-.08,.05),STEEL,Shaper.METAL)
 b(s,at+Vector3(0,.21,0),Vector3(w-.14,.045,d-.13),t.darkened(.22),Shaper.WOOD)
static func building(id: int,inside: bool) -> Node3D:
 var s := Shaper.quick(2011+id)
 var tint := Color(D.row(id)[4])
 if not inside:
  b(s,Vector3(0,-.04,-1.6),Vector3(8.5,.14,8.1),Color("b8b6ab"),Shaper.CONCRETE,true)
  b(s,Vector3(0,3.04,-1.7),Vector3(8.5,.18,8.3),tint.darkened(.34),Shaper.METAL,true)
  for x in [-4.13,4.13]:
   b(s,Vector3(x,1.5,-1.7),Vector3(.18,3,7.7),WHITE,Shaper.PLASTER,true)
   b(s,Vector3(x,1.07,-.45),Vector3(.195,1.9,2.0),tint.lightened(.6),Shaper.PAINT)
  b(s,Vector3(0,1.5,-5.57),Vector3(8.3,3,.18),WHITE,Shaper.PLASTER,true)
  for x in [-2.95,2.95]:
   b(s,Vector3(x,1.5,2.15),Vector3(2.3,3,.18),tint.lightened(.55),Shaper.PLASTER,true)
   b(s,Vector3(x,1.7,2.256),Vector3(1.7,1.0,.025),Color("6a8990"),Shaper.GLOSS)
   for a in [-.85,0,.85]: b(s,Vector3(x+a,1.7,2.28),Vector3(.04,1.06,.04),WHITE,Shaper.METAL)
  b(s,Vector3(0,2.7,2.22),Vector3(3.7,.55,.24),tint,Shaper.PAINT,true)
  b(s,Vector3(0,2.99,2.62),Vector3(4.4,.1,1.2),tint,Shaper.METAL)
  for x in [-3.4,0,3.4]:
   b(s,Vector3(x,2.91,-1.8),Vector3(1.25,.055,.15),WHITE,Shaper.GLOW)
  for k in 7: b(s,Vector3(-3.86+k*1.2,.045,-1.6),Vector3(.012,.003,7.6),Color("aaa89b"))
 # Compact free-standing furnishings, front always open for walkway.
 table(s,D.STEPS[0],1.2,.7,.78,tint.lightened(.48))
 table(s,D.STEPS[1],1.25,.75,.8,WHITE if id==0 or (id>=7 and id!=8) else OAK)
 for j in 3:
  var p: Vector3 = D.STEPS[j+2]
  b(s,p+Vector3(0,.6,0),Vector3(1.18,1.2,.48),tint.darkened(.18),Shaper.WOOD,true)
  b(s,p+Vector3(0,.86,.01),Vector3(1.06,.055,.52),OAK,Shaper.WOOD)
  b(s,p+Vector3(0,1.22,0),Vector3(1.2,.085,.54),tint.lightened(.32),Shaper.WOOD)
  b(s,p+Vector3(0,.87,.27),Vector3(1.0,.06,.035),COLORS[j])
  if id==4:
   for k in 6: b(s,p+Vector3(-.46+k*.155,.42,0),Vector3(.13,.34,.36),COLORS[k%3],Shaper.PLAIN)
   # Upper return compartment: book ends, shelf side panels, class sticker.
   for x in [-.55,.55]: b(s,p+Vector3(x,1.43,0),Vector3(.075,.42,.48),OAK,Shaper.WOOD)
   b(s,p+Vector3(0,1.65,0),Vector3(1.16,.045,.49),OAK,Shaper.WOOD)
   for k in 3: b(s,p+Vector3(-.40+k*.15,1.43,-.10),Vector3(.13,.33,.31),COLORS[(k+j)%3],Shaper.CLOTH)
  elif id==3:
   # The actual model sockets are colored profiles, not abstract text buttons.
   s.tube(p+Vector3(0,1.263,0),p+Vector3(0,1.278,0),.14,.14,[3,24,4][j],Shaper.METAL,STEEL,true)
   s.tube(p+Vector3(0,1.279,0),p+Vector3(0,1.284,0),.106,.106,[3,24,4][j],Shaper.PLAIN,INK,true)
  elif id==8:
   for x in 6:
    for z in 4:
     b(s,p+Vector3((x-2.5)*.14,1.269,(z-1.5)*.12),Vector3(.14,.008,.12),OAK.darkened(.36) if (x+z)%2 else OAK.lightened(.23))
   for k in 3:
    s.tube(p+Vector3(-.35+k*.14,1.275,-.17),p+Vector3(-.35+k*.14,1.31,-.17),.040,.04,12,Shaper.WOOD,INK if k%2 else WHITE,true)
  else:
   b(s,p+Vector3(0,.45,.25),Vector3(.85,.5,.04),tint.lightened(.55),Shaper.PAINT)
   for k in [-1,1]: b(s,p+Vector3(k*.3,.44,.283),Vector3(.15,.026,.04),STEEL,Shaper.METAL)
  if id==2:
   # open toy bin, low front face so the placed block remains visible.
   for x in [-.48,.48]: b(s,p+Vector3(x,1.39,0),Vector3(.06,.26,.47),COLORS[j],Shaper.WOOD)
   b(s,p+Vector3(0,1.39,-.21),Vector3(.98,.26,.06),COLORS[j],Shaper.WOOD)
  if id==9:
   b(s,p+Vector3(0,1.30,-.06),Vector3(.40,.07,.32),WHITE,Shaper.WOOD)
   b(s,p+Vector3(0,1.42,-.22),Vector3(.40,.22,.035),COLORS[j])
 # Clerk desk and clothing cabinet (outside the transit aisle).
 table(s,Vector3(-3.28,0,.7),1.1,.63,.73,OAK)
 b(s,Vector3(3.6,.94,.8),Vector3(.62,1.88,.62),tint.darkened(.1),Shaper.METAL,true)
 for k in 5: b(s,Vector3(3.6,1.61-k*.07,1.12),Vector3(.35,.024,.03),INK)
 b(s,Vector3(3.77,.91,1.15),Vector3(.07,.19,.04),STEEL,Shaper.CHROME)
 return s.build("场所和固定陈设")
static func sample(id: int,n: int) -> Node3D:
 var s := Shaper.quick(77+id)
 var tint: Color = COLORS[n]
 match id:
  0: # sample jar only; food-safe fictional teaching item
   b(s,Vector3(0,.065,0),Vector3(.25,.13,.22),Color("d6d7c0"),Shaper.GLOSS)
   for k in 4: s.ell(Vector3((k-1.5)*.047,.115,.01*sin(k)),Vector3(.036,.035,.043),10,6,Shaper.PLAIN,Color("79994c").lerp(tint,.25))
   b(s,Vector3(0,.145,0),Vector3(.27,.025,.24),tint,Shaper.PAINT)
  2: # three distinct toys
   if n==0: b(s,Vector3(0,.085,0),Vector3(.18,.17,.18),tint,Shaper.WOOD)
   elif n==1: tube(s,Vector3.ZERO,Vector3(0,.16,0),.085,tint,Shaper.WOOD)
   else: s.tube(Vector3.ZERO,Vector3(0,.17,0),.09,.09,3,Shaper.WOOD,tint,true)
  3:
   s.tube(Vector3.ZERO,Vector3(0,.095,0),.115,.115,[3,24,4][n],Shaper.PAINT,tint,true)
   tube(s,Vector3(0,.095,0),Vector3(0,.15,0),.035,STEEL)
  4:
   b(s,Vector3(0,.024,0),Vector3(.23,.048,.31),tint,Shaper.CLOTH)
   b(s,Vector3(0,.024,.006),Vector3(.216,.035,.29),WHITE)
   b(s,Vector3(0,.049,0),Vector3(.23,.008,.31),tint,Shaper.CLOTH)
   for k in 3: b(s,Vector3(-.005,.055,-.08+k*.025),Vector3(.15,.004,.006),WHITE)
  8:
   s.tube(Vector3.ZERO,Vector3(0,.035,0),.076,.076,24,Shaper.WOOD,[INK,WHITE,OAK][n],true)
  _:
   b(s,Vector3(0,.016,0),Vector3(.24,.032,.32),tint,Shaper.WOOD)
   b(s,Vector3(0,.034,0),Vector3(.21,.004,.27),WHITE)
   for k in 6: b(s,Vector3(0,.038,-.09+k*.034),Vector3(.16,.002,.007),INK.lightened(.4))
 return s.build(D.row(id)[7])
static func equipment(id: int) -> Node3D:
 var s := Shaper.quick(107+id)
 match id:
  0:
   b(s,Vector3(0,.09,0),Vector3(.40,.18,.35),WHITE,Shaper.METAL)
   b(s,Vector3(0,.18,.12),Vector3(.25,.12,.08),INK,Shaper.PAINT)
   for i in 3:
    tube(s,Vector3(-.12+i*.12,.18,-.07),Vector3(-.12+i*.12,.34,-.07),.035,COLORS[i],Shaper.GLOSS)
  1:
   tube(s,Vector3.ZERO,Vector3(0,.61,0),.028,STEEL)
   for i in 3:
    var p := Vector3(cos(i*TAU/3)*.19,.6,sin(i*TAU/3)*.19)
    tube(s,Vector3(0,.6,0),p,.015,STEEL)
    s.ell(p,Vector3(.07,.042,.07),10,6,Shaper.METAL,INK)
  2:
   for i in 4:
    b(s,Vector3(-.24+i*.16,.055,-.07),Vector3(.12,.11,.13),COLORS[i%3],Shaper.WOOD)
   b(s,Vector3(0,.14,-.17),Vector3(.5,.28,.045),WHITE,Shaper.WOOD)
  3:
   b(s,Vector3(0,.08,0),Vector3(.56,.16,.35),STEEL,Shaper.METAL)
   for i in 3: s.tube(Vector3(-.18+i*.18,.16,0),Vector3(-.18+i*.18,.19,0),.08,.08,[3,24,4][i],Shaper.PAINT,COLORS[i],true)
  4:
   b(s,Vector3(0,.075,0),Vector3(.32,.15,.26),INK,Shaper.METAL)
   b(s,Vector3(0,.15,.04),Vector3(.25,.008,.16),Color("98c6b8"),Shaper.GLOW)
   b(s,Vector3(0,.26,-.08),Vector3(.26,.23,.06),INK,Shaper.METAL)
   b(s,Vector3(0,.26,-.043),Vector3(.22,.16,.007),Color("6aa899"),Shaper.GLOW)
  6:
   b(s,Vector3(0,.29,-.13),Vector3(.65,.58,.055),Color("335d52"),Shaper.WOOD)
   b(s,Vector3(0,.024,.01),Vector3(.66,.045,.22),OAK,Shaper.WOOD)
   for i in 3: b(s,Vector3(-.19+i*.18,.06,.025),Vector3(.08,.025,.055),WHITE)
  8:
   b(s,Vector3(0,.055,0),Vector3(.56,.11,.56),OAK,Shaper.WOOD)
   for x in 8:
    for z in 8: b(s,Vector3((x-3.5)*.065,.114,(z-3.5)*.065),Vector3(.065,.005,.065),OAK.darkened(.38) if (x+z)%2 else WHITE)
   for i in 4: s.tube(Vector3((i-1.5)*.065,.119,-.16),Vector3((i-1.5)*.065,.154,-.16),.028,.028,12,Shaper.WOOD,INK,true)
  _:
   b(s,Vector3(0,.095,0),Vector3(.54,.19,.38),WHITE,Shaper.METAL)
   b(s,Vector3(0,.23,-.07),Vector3(.46,.24,.08),INK,Shaper.METAL)
   b(s,Vector3(0,.23,-.025),Vector3(.41,.19,.006),Color("82b6b6"),Shaper.GLOW)
   for k in 5: b(s,Vector3(-.18+k*.09,.194,.1),Vector3(.06,.018,.06),STEEL)
 return s.build(D.row(id)[8])
