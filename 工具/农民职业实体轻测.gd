extends SceneTree
## 真实Player、农场手与筐、私田网格模型、场部磅秤/经营牌、原农场岗位；不生成整城。
const B:=preload("res://脚本/农场账.gd")
const Biz:=preload("res://脚本/农场经营账.gd")
const P:=preload("res://脚本/代表职业账.gd")
const Farm:=preload("res://脚本/农场.gd")
const Field:=preload("res://脚本/田.gd")
const Area:=preload("res://脚本/农活.gd")
const Office:=preload("res://脚本/农场场部.gd")
const Hire:=preload("res://脚本/农场招工.gd")
const Green:=preload("res://脚本/大棚.gd")
const Story:=preload("res://脚本/人生档案.gd")
class MiniTravel extends Travel:
	func _ready()->void:pass
	func _physics_process(_dt:float)->void:pass
	func _process(_dt:float)->void:pass
class Hud extends Node:
	var lines=[]
	func say(s,_sec:=3.5):lines.append(s)
var n:=0
var bad:=0
var f
var p:Player
var owner
var patch
var office
var day:DayNight
var world:MiniTravel
var base_scene:Node3D
func ck(v:bool,msg:String)->void:
	print("通过 " if v else "失败 ",msg);n+=1
	if not v:bad+=1
func _initialize()->void:run.call_deferred()
func setup()->void:
	base_scene=Node3D.new()
	root.add_child(base_scene);current_scene=base_scene
	p=preload("res://场景/玩家.tscn").instantiate();base_scene.add_child(p);p.set_physics_process(false)
	p.life.data.enabled=true;p.life.data.cash=1000
	p.life.data.story=Story.born(13,13000);p.life.data.story.track="待业"
	world=MiniTravel.new();world.player=p;base_scene.add_child(world)
	day=DayNight.new();day.date=20600;day.hour=10;day.running=false;world.day_night=day
	var hud:=Hud.new();base_scene.add_child(hud)
	f=Farm.new();base_scene.add_child(f);f.set_physics_process(false);f.player=p;f.world=world;f.day=day;f.hud=hud;f._season=1
	f._down.farm=f;f.add_child(f._down)
	owner=Area.new();owner.name="测试露地";owner.farm=f;owner.player=p;f.add_child(owner)
	patch=Field.new();owner.add_child(patch);patch.setup(owner,"地",false)
	office=Office.new();office.name="场部";office.position=Vector3(24,0,0);office.farm=f;office.player=p;f.add_child(office)
	f.areas["场部"]=office;office.build();office.staff()
	# 实际岗位Person模型在主场景由线程延迟出现；此夹具提供一个已在岗可交接的人体节点。
	office.boss.actor=Node3D.new();office.add_child(office.boss.actor)
func sign_lease()->void:
	p.global_position=patch.to_global(patch._paper.position+Vector3(-.8,0,0))
	patch._lease()
	if f._press.is_empty():return
	p.target=f._press.spot;p.touch_keys[KEY_E]=1.0
	f._tick_press(1.1)
	p.touch_keys.clear()
func irrigate()->void:
	p.global_position=patch.to_global(Vector3(-.7,.1,-1.4))
	patch._valve();patch.tick(15.0);patch.shut()
func batch(crop:int,qty:int,fertilize_once:=false)->Dictionary:
	f.take_tool("锄头")
	for i in qty:
		p.global_position=patch.to_global(patch.middle(i)+Vector3(0,0,.4));patch._till(i)
	f.clear()
	p.global_position=office.to_global(Vector3(-9.5,.1,.1));office._seed(crop)
	for i in qty:
		p.global_position=patch.to_global(patch.middle(i)+Vector3(0,0,.4));patch._plant(i)
	f.clear()
	irrigate()
	if fertilize_once:
		var cash:int=p.life.data.cash
		var left:=Biz.fertilizer_stock(f.book(),day.date)
		p.global_position=office.to_global(Vector3(-5.0,.1,1.1))
		office._fert_buy()
		ck(f.holds("肥料") and f.hand.n==Biz.FERT_USES and p.life.data.cash==cash-Biz.FERT_COST and Biz.fertilizer_stock(f.book(),day.date)==left-1,"场部限量真实肥料袋，实际付款扣一袋")
		var old:float=patch.cells()[2]
		p.global_position=patch.to_global(patch.middle(0)+Vector3(0,0,.4));patch._fertilize(0)
		ck(f.hand.n==Biz.FERT_USES-1 and patch.cells()[2]>old and patch.cells()[2]<1 and Biz.fertilized(f.book(),"地",0),"本人湿润未熟格真实施肥，消耗一次并有限生长")
		var grown:float=patch.cells()[2]
		patch._fertilize(0)
		ck(f.hand.n==Biz.FERT_USES-1 and patch.cells()[2]==grown,"同一株重复按不耗肥、不加成长")
		ck(Biz.view(f.book()).fertilizer==Biz.FERT_COST and P.row(p.life,"农民").counts.get("养护",0)>qty,"真实肥料投入与独立养护凭证")
		f.clear()
	var remaining:float=B.CROPS[crop][2]
	while remaining>0:
		var h:=minf(24.0,remaining)
		patch.book()[1]=B.grow(patch.cells(),h,1.0)
		day.date+=1;remaining-=h
		if remaining>0:irrigate()
	p.global_position=patch.to_global(Vector3(.3,.1,.2))
	f.new_basket()
	var q:Dictionary=f.hand.q
	if B.CROPS[crop][0]=="土豆":
		f.put_down();f.take_tool("锄头")
	for i in qty:
		p.global_position=patch.to_global(patch.middle(i)+Vector3(0,0,.4));patch._reap(i)
	if f.holds("锄头"):
		f.clear();f.lift(q)
	return q
func sale(q:Dictionary)->void:
	p.global_position=office.to_global(office.SCALE+Vector3(0,.1,.9))
	office._scale_use()
	office._sell()
func review()->void:
	p.global_position=office.to_global(office.BOARD+Vector3(0,.1,.9))
	office._review_spot.use()
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1":quit(2);return
	setup()
	var cash:int=p.life.data.cash
	sign_lease()
	ck(patch.mine() and p.life.data.cash==cash-B.RENT["地"] and Biz.view(f.book()).rent==B.RENT["地"],"真实地头按手印扣一次租金")
	ck(is_instance_valid(office._review_spot) and is_instance_valid(office._contract_spot),"实体有经营板与合同交互")
	var q:=batch(3,10,true)
	ck(not Biz.fertilized(f.book(),"地",0),"收割结束当前肥料周期")
	ck(q.n==10 and q.origins.size()==10 and q.origins.all(func(id):return id>0),"逐格真实作物收割入手中实体筐")
	ck(P.row(p.life,"农民").counts.get("播种",0)==10 and P.row(p.life,"农民").counts.get("养护",0)>=10 and P.row(p.life,"农民").counts.get("收割",0)==10,"播种、实际水经过根系、成熟收割才有证据")
	var expected:=B.price(q)
	var stock:=B.Supply.available(p.life,"farm_veg","veg")
	cash=p.life.data.cash
	sale(q)
	ck(p.life.data.cash==cash+expected and B.Supply.available(p.life,"farm_veg","veg")==stock+10 and f.book().baskets.is_empty(),"真实秤售一次，原现金/源库存只加一次")
	review();ck(P.row(p.life,"农民").rank==1,"当前租地三日实际种植，经营板核验熟手")
	q=batch(3,10);sale(q);review()
	ck(P.row(p.life,"农民").rank==2,"五日两次真实销售，经营板确认承包经营者")
	p.global_position=office.to_global(office.BOARD+Vector3(0,.1,.9))
	office._contract_spot.use()
	var c:Dictionary=Biz.view(f.book()).contract
	ck(not c.is_empty(),"现场签真实供货合同")
	if c.is_empty():quit(1);return
	var i:=Biz.CROPS.find(c.crop)
	q=batch(i,c.qty)
	expected=B.price(q);stock=B.Supply.available(p.life,"farm_veg","veg");cash=p.life.data.cash;var count:int=q.n
	sale(q)
	var b:Dictionary=Biz.view(f.book())
	ck(b.contract.got==b.contract.qty and b.contracts==1 and p.life.data.cash==cash+expected+b.contract.premium and B.Supply.available(p.life,"farm_veg","veg")==stock+count,"合同实体货过秤，累计25%溢价与老供货源只结一次")
	review()
	q=batch(3,10);sale(q);review()
	q=batch(3,10);sale(q);review()
	if P.row(p.life,"农民").rank<3:
		day.date+=1;q=batch(0,2);sale(q);review()
	ck(P.row(p.life,"农民").rank==3,"有效租地、盈利、签单和分日复核晋级经营人")
	# 原正式岗位试工 earned 和原结薪 Cash 是分开的真实入口。
	var section=Green.new();section.name="大棚";section.farm=f;section.player=p;f.add_child(section)
	section.boss=Area.Person.new();section.boss.title="段姨";section.boss.actor=Node3D.new();section.add_child(section.boss.actor)
	var j=Hire.new();j.setup(section,"真实试工测试","大棚工","段姨",{"ask":["a","b","c","d"],"pitch":"实际试工","trial":"做一件"})
	j.post.trying=true
	cash=p.life.data.cash
	var wage:int=j.post.earned("完成实际计件",1.0,1.0)
	var hist:Dictionary=p.life.data.story.career.jobs[String(j.name)]
	ck(j.post.row().owed==wage and hist.pieces==1 and hist.earned==wage and p.life.data.cash==cash,"正式试工实际earned记一次人生职业，尚未支付现金")
	j.post._settle(j.post.row(true))
	j.post._settle(j.post.row(true))
	ck(p.life.data.cash==cash+wage and hist.received==wage,"原岗位结薪一次，职业账不再发钱")
	# 真实续租延长，不新造一块资产。
	var expiry:int=patch.book()[0]
	day.date=expiry-4;cash=p.life.data.cash
	sign_lease()
	ck(patch.book()[0]==expiry+B.TERM and p.life.data.cash==cash-B.RENT["地"] and P.row(p.life,"农民").counts["租地"]==1,"实际续租支付延长旧地契，终身资产证据不重复")
	ck(B.valid(f.book()) and P.valid(p.life.data.career_development),"真实农场经营及代表职业存档通过")
	print("农民职业实体轻测 %d 项，失败 %d"%[n,bad])
	day.free()
	quit(bad)
