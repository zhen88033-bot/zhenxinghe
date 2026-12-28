extends SceneTree
const Story:=preload("res://脚本/人生档案.gd")
const F:=preload("res://脚本/人生家庭账.gd")
var total:=0;var failures:=0
func check(b:bool,s:String):
	total+=1;print(s," ",b)
	if not b:failures+=1
func _initialize():run.call_deferred()
func run():
	var s:=Story.born(311,18000)
	var d:=18000+40*365;s.kin_alive=[true,true]
	var cash:Dictionary={cash=250,food=2,water=3}
	check(Story.valid(s) and F.estate(s)==0,"旧档和空备用金")
	check(F.transfer(s,cash,d,50) and cash.cash==200 and F.estate(s)==50,"实际现金存入")
	check(not F.transfer(s,cash,d,500) and F.estate(s)==50,"现金不足不造钱")
	check(F.transfer(s,cash,d,-50) and cash.cash==250 and F.estate(s)==0,"取回守恒")
	cash.purse=70;cash.cash=999999999
	check(F.transfer(s,cash,d,50) and cash.purse==20 and cash.cash==999999999 and F.estate(s)==50,"无限钱模式只动真实余额")
	check(not F.transfer(s,cash,d,50),"模拟无限钱不可转入真实资金")
	check(F.provide_parent(s,cash,0,d,"food") and cash.food==1,"真实餐份照料父亲")
	check(not F.provide_parent(s,cash,0,d,"water") and cash.water==3,"同一亲人每天一次")
	check(F.provide_parent(s,cash,1,d,"water") and cash.water==2,"另一位亲人独立")
	s.kin_alive[0]=false
	check(not F.provide_parent(s,cash,0,d+1,"food") and cash.food==1,"不对亡者伪造照料")
	F.ensure(s,d);s.kids=1
	var f:=F.ensure(s,d);f.children[0].born=d-10*365
	check(F.child_activity(s,0,d) and not F.child_activity(s,0,d),"实体亲子活动每天一次")
	check(F.outing(s,d) and not F.outing(s,d),"完成真实同行记录每日一次")
	check(F.companion(s,0,d).is_empty(),"未成年人不生成伴侣")
	var later:=d+20*365
	var q:=F.companion(s,0,later)
	check(not q.is_empty() and q.visits==0 and not q.married,"成年孩子朋友初始非配偶")
	check(F.companion_seen(s,0,later) and not F.companion_seen(s,0,later+1),"两人实见有间隔，非重复刷")
	check(F.companion_seen(s,0,later+7) and not F.ready_union(s,0,later+8),"实际相识后独立未来决定")
	check(F.ready_union(s,0,q.decision) and F.record_union(s,0,q.decision),"确定后登记模拟伴侣")
	check(F.grand_arrival(s,0,q.due-1,true).is_empty() and F.grand_arrival(s,0,q.due,false).is_empty(),"不提前生、不无配偶造孩")
	var g:=F.grand_arrival(s,0,q.due,true)
	check(not g.is_empty() and g.born==q.due and g.source=="人生模拟" and g.days==0,"离屏出生来源真实标注，未计玩家亲历")
	check(F.grand_arrival(s,0,q.due+1,true).is_empty(),"出生只有一回")
	check(F.grand_activity(s,0,q.due+1) and not F.grand_activity(s,0,q.due+1) and g.days==1,"亲自陪孙辈实际一次")
	check(Story.valid(s),"新家庭可存档")
	var older:=Story.born(99,18000);older.kids=1
	var od:=18000+80*365;var of:=F.ensure(older,od);of.children[0].born=od-52*365
	var oq:=F.companion(older,0,od);F.companion_seen(older,0,od);F.companion_seen(older,0,od+7)
	check(F.record_union(older,0,oq.decision) and oq.married and oq.due==-1 and F.grand_arrival(older,0,oq.decision+900,true).is_empty() and Story.valid(older),"年长NPC可结伴但不生成高龄生育")
	var corrupt:Dictionary=s.duplicate(true);corrupt.family_play.adult.reserve=51
	check(not Story.valid(corrupt),"拒绝凭空备用金")
	corrupt=s.duplicate(true);corrupt.family_play.adult.grandchildren[0].source="实际身份"
	check(not Story.valid(corrupt),"拒绝虚构玩家亲历出生")
	corrupt=s.duplicate(true);corrupt.family_play.adult.households["0"].born_child=false
	check(not Story.valid(corrupt),"拒绝无来源孙辈")
	s.alive=false
	var successor:=Story.inherit_child(s,0,q.due+365)
	check(F.inherit_household(s,successor,0,q.due+365) and successor.married and successor.partner==q.name and successor.kids==1,"继承独立子女已经建立的真实家庭")
	check(successor.family_play.children[0].seed==g.seed and successor.family_play.children[0].born==g.born and successor.family_play.children[0].last==-1,"孙辈同一身份承接，不复制旧亲历")
	check(successor.family_play.partner_npc_id=="life:%d:%d"%[q.seed,q.born] and F.estate(successor)==0 and Story.valid(successor),"配偶稳定ID，备用金仅由原继承现金池单独分割")
	print("ADULT FAMILY ",total," assertions, failures ",failures);quit(1 if failures else 0)
