extends SceneTree
## 与原餐旅交接轻测一样：使用实际工作台模型/NPC/营业账，隔离、不加载整城；不冒充玩家准星实测。
const Service:=preload("res://脚本/餐旅客流.gd")
const Job:=preload("res://脚本/餐旅活计.gd")
const B:=preload("res://脚本/餐旅营业账.gd")
class Visitor extends Node3D:
	var life:Dictionary={"data":{"trade":{}}}
class Venue extends Node3D:
	var kind:=6
	var venue_title:="咖啡烘焙"
	var player:Node3D
	var room:Node3D
	var world:Dictionary={day_night={date=20000,hour=12}}
	var post:Dictionary={duty=false,trying=false}
	var positions:Dictionary={door=Vector3(0,0,1.6),boss=Vector3(-.78,1.03,-6.62),pick=Vector3(-.30,1.12,-6.92),prep=Vector3(-.65,1.22,-6.92),cook=Vector3(-.57,1.08,-6.82),serve=Vector3(-.85,1.09,-2.1),clean=Vector3(.85,1.09,-2.1)}
var failed:=0
var total:=0
func check(b:bool,title:String)->void:
	total+=1;print("PASS " if b else "FAIL ",title)
	if not b:failed+=1
func _initialize()->void:run.call_deferred()
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1":quit(2);return
	check(Job.dose_options("sugar")==[0,1,2] and Job.dose_options("milk")==[1,2,3],"两种工位剂量选项")
	var unit:=Venue.new();unit.name="饮品配方轻测";root.add_child(unit)
	unit.room=Node3D.new();unit.add_child(unit.room)
	unit.player=Visitor.new();unit.add_child(unit.player);unit.player.position=Vector3(5,0,0)
	var s:=Service.new();unit.room.add_child(s);s.setup(unit)
	check(s.make_ticket(),"实体订单和顾客")
	var q:=s.claim_player()
	check(not q.is_empty() and q.rows[1][3]=="sugar" and q.rows[2][3]=="milk","配方必须经过两次实物计量")
	var stock:int=s.ledger.stock
	check(not s.step_done(q,q.rows[1],1,q.sugar),"不能跳过取料")
	check(s.step_done(q,q.rows[0],0) and s.ledger.stock==stock-1,"原材料只扣一份")
	check(not s.step_done(q,q.rows[1],1) and not s.step_done(q,q.rows[1],1,(q.sugar+1)%3),"缺剂量或错量拒绝，阶段不变")
	check(s.step_done(q,q.rows[1],1,q.sugar) and q.measured_sugar==q.sugar and q.stage==2,"正确糖量留存")
	check(not s.step_done(q,q.rows[1],1,q.sugar) and not s.step_done(q,q.rows[3],2),"重复倒糖及跳过奶量均拒绝")
	var item:=Job._model("空杯");unit.room.add_child(item);item.position=unit.positions.pick
	check(s.handed(q,item) and q.recover_stage==0 and s.station_prop==item and q.stage==2,"真实交接台保留量过糖的同一杯")
	s.npc_claim();var recovered:=false
	for i in 500:
		s.npc_tick(.2)
		if is_instance_valid(item) and s.held==item and item.get_parent()==s.worker:recovered=true
		if s.ledger.npc_done>0:break
	check(recovered,"同事真实走动接杯")
	check(s.ledger.npc_done==1 and q.measured_sugar==q.sugar and q.measured_milk==q.milk,"NPC按原单配奶并走到交付台")
	check(s.ledger.stock==stock-1 and s.ledger.served==1 and s.ledger.sales==q.price,"供料及销售只记一次")
	check(s.ledger.player_done==0 and s.ledger.wages==0,"同事不发玩家计件工资")
	check(not s.finish_ticket(q,false) and B.valid(B.data(unit.player.life,false)),"旧单不得重复完工，营业账有效")
	s.clear_guest()
	check(s.make_ticket() and s.ticket.item!=q.item,"下一张真实订单有不同配方")
	print("BEVERAGE PHYSICAL HANDOFF ",total," assertions, ",failed," failures")
	unit.queue_free();await process_frame
	quit(0 if failed==0 else 1)
