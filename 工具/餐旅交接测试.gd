extends SceneTree
## 单间实际3D物件、真实员工角色和交接状态，轻量不加载整城。
const Service:=preload("res://脚本/餐旅客流.gd")
const Job:=preload("res://脚本/餐旅活计.gd")
const B:=preload("res://脚本/餐旅营业账.gd")
class Visitor extends Node3D:
	var life:Dictionary={"data":{"trade":{}}}
class Venue extends Node3D:
	var kind:=7
	var venue_title:="真实交接餐厅"
	var player:Node3D
	var room:Node3D
	var world:Dictionary={day_night={date=20000,hour=12}}
	var post:Dictionary={duty=false,trying=false}
	var positions:Dictionary={door=Vector3(0,0,.7),boss=Vector3(-.78,1,-6.62),pick=Vector3(1.3,1,-4.6),prep=Vector3(1.3,1,-3.6),cook=Vector3(1.3,1,-2.6),serve=Vector3(-1.3,.8,-2.1),clean=Vector3(-1.3,.8,-3.1),cash=Vector3(0,1,-6)}
var failed:=0
var total:=0
func check(b:bool,s:String):
	total+=1;print(s," ",b)
	if not b:failed+=1
func _initialize():run.call_deferred()
func run():
	var u:=Venue.new();u.name="交接实物轻测";root.add_child(u)
	u.room=Node3D.new();u.add_child(u.room)
	u.player=Visitor.new();u.add_child(u.player);u.player.position=Vector3(4,0,0)
	var s:=Service.new();u.room.add_child(s);s.setup(u)
	check(s.make_ticket(),"顾客与实际订单实体")
	var t:=s.claim_player()
	var item:=Job._model("生肉");u.room.add_child(item);item.position=u.positions.pick
	var once:int=s.ledger.stock
	check(s.step_done(t,t.rows[0],0) and s.ledger.stock==once-1,"首取料一次")
	check(s.handed(t,item) and s.station_prop==item and item.get_parent()==s,"同一物件放回工作台")
	check(t.recover and t.stage==1,"保留已完成工序")
	s.npc_claim()
	check(s.station_prop==item and is_instance_valid(s.worker),"同事接单不重造物件")
	var carried:=false
	for i in 350:
		s.npc_tick(.2)
		if is_instance_valid(item) and s.held==item and item.get_parent()==s.worker:carried=true
		if s.ledger.npc_done>0:break
	check(carried,"实际角色走动并持同一物件")
	check(s.ledger.npc_done==1 and s.ledger.stock==once-1,"实际交付且未二次扣料")
	check(s.ledger.sales==int(t.price) and B.valid(B.data(u.player.life,false)),"实际付款一次，存档守恒")
	print("H physical handoff ",total," assertions failures ",failed)
	u.queue_free();await process_frame
	quit(1 if failed else 0)
