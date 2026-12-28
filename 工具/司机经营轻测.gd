extends SceneTree
const M:=preload("res://脚本/司机经营.gd")
const Ledger:=preload("res://脚本/司机经营账.gd")
const Progress:=preload("res://脚本/代表职业账.gd")
const Old:=preload("res://脚本/物流账.gd")
var failed:=0
class Yard extends Node3D:
	var world:Travel
	var player:Player
	var depot:Node3D
	var supply
	var message:=""
	func say(words:String,_sec:=4.5)->void:message=words
	func _van_words(_t)->String:return ""
	func _van(_t)->void:pass
func check(ok:bool,title:String)->void:
	print("通过 " if ok else "失败 ",title)
	if not ok:failed+=1
func _initialize()->void:run.call_deferred()
func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	var y:=Yard.new();root.add_child(y)
	y.depot=Node3D.new() # recreate main-world detached city during setup
	y.world=Travel.new()
	var p:Player=preload("res://场景/玩家.tscn").instantiate()
	y.add_child(p);p.set_physics_process(false)
	y.player=p;y.world.player=p;y.world.in_city=true
	y.world.day_night=DayNight.new();y.world.day_night.date=10;y.world.day_night.hour=10.5
	p.can_drive=true;p.life.data.enabled=true;p.life.data.cash=10000
	var m:=M.new();m.setup(y);m.set_physics_process(false)
	check(not m.truck.is_node_ready() and m.truck.position==M.VAN,"未进树的真实车型不提前调用park或丢失预设车位")
	y.add_child(y.depot)
	m.set_physics_process(false)
	await physics_frame
	check(m.truck.is_node_ready() and m.truck.initial_transform.origin==M.VAN and m.truck.position.distance_to(M.VAN)<.05,"真实车身就绪后才初始化车位与停驻状态")
	p.global_position=m.desk.global_position+Vector3(0,0,2)
	check(M.DESK.x-1.65>20+1.6 and M.DESK.x-1.65>24.5+2.63 and M.DESK.x+1.65<32,"经营台不侵占原叉车通道、供货看板和围墙")
	check(is_instance_valid(m.truck) and m.truck.get_node("车架/车身").mesh!=null,"实体待售货车与真实车身")
	check(not m.owns() and "待售" in m.truck.prompt(),"未购不能正常驾驶")
	m.truck.use();check(p.riding==null,"实体车门拒绝未购车辆")
	p.global_position+=Vector3(30,0,0);m.confirm();check(not m.owns() and p.life.data.cash==10000,"远程不准购车")
	p.global_position=m.desk.global_position+Vector3(0,0,2);p.life.data.cash=100;m.confirm();check(not m.owns(),"资金不足不获资产")
	p.life.data.cash=10000;var obj:int=m.truck.get_instance_id();m.confirm()
	check(m.owns() and p.life.data.cash==10000-Ledger.PRICE and m.truck.get_instance_id()==obj,"付车款购置同一实车")
	check(m.truck.prompt()=="驾驶自营货车" and Progress.row(p.life,"司机").counts.get("购车",0)==1,"购买独一车辆ID证据")
	m.confirm();check(p.life.data.cash==10000-Ledger.PRICE and m.rank()==0,"不能重复买车或跳级")
	m.truck.fuel=60;m.truck.condition=80
	var cash:int=p.life.data.cash
	m.service();check(p.life.data.cash==cash-44 and m.truck.fuel==100 and m.truck.condition==100,"实际补给/维护费用扣除")
	m.service();check(p.life.data.cash==cash-44,"满状态不重复扣费")
	m.truck.position+=Vector3(90,0,0);m.truck.fuel=50;m.service();check(m.truck.fuel==50,"车辆不在场拒绝维护")
	m.truck.park(m.truck.initial_transform)
	check(p.life.data.fleet.has(m.truck.model),"自营车独立于共享货车的持久车辆账")
	check(Old.valid(p.life.data.logistics),"含车辆资产的旧物流存档验证")
	var invalid:Dictionary=p.life.data.logistics.duplicate(true);invalid.driver.owned=false;invalid.driver.company=true
	check(not Old.valid(invalid),"拒绝无车公司坏档")
	# 测试专用职级前置夹具，仅验证实际负责人门槛，不代替主场景驾驶检查。
	for i in 3:
		Progress.mark(p.life,"司机","装车",11+i,"fixture-load%d"%i)
		Progress.mark(p.life,"司机","真实送达",11+i,"fixture-delivery%d"%i)
	y.world.day_night.date=13;m.confirm();check(m.rank()==1,"真实负责人确认独立车主，不自动升职")
	check(not m.book.company,"独立车主不等于公司")
	m.reset();check(m.truck.visible and m.owns() and m.truck.get_instance_id()==obj,"恢复保留资产实体")
	# 模拟跨代保留真实资产，但新一代个人岗位资历被清空。
	p.life.data.erase("career_development")
	var inherited_cash:int=p.life.data.cash
	m.confirm()
	check(m.rank()==0 and Progress.row(p.life,"司机").counts.get("购车",0)==1 and p.life.data.cash==inherited_cash,"继承车产权核验不扣款且不继承个人资历")
	m.confirm();check(Progress.row(p.life,"司机").counts.get("购车",0)==1,"重复核验同一车辆不刷证据")
	p.life.data.logistics={};m.reset();check(not m.owns() and "待售" in m.truck.prompt(),"新档撤销所有权")
	m.set_physics_process(false);y.world.day_night.free();y.world.free();y.queue_free()
	print("司机经营轻测失败 ",failed)
	quit(1 if failed else 0)
