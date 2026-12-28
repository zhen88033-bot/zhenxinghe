extends SceneTree
const Book:=preload("res://脚本/行业账.gd")
const Rank:=preload("res://脚本/岗位资历.gd")
const H:=preload("res://脚本/餐旅营业账.gd")
const O:=preload("res://脚本/居民服务订单账.gd")
const ILM:=preload("res://脚本/ILM服务账.gd")
const JKN:=preload("res://脚本/服务预约账.gd")
class Life:
	var data:Dictionary={"cash":100,"trade":{"work":{}}}
var pass_n:=0
var fail_n:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	print("PASS " if ok else "FAIL ",msg)
	if ok:pass_n+=1
	else:fail_n+=1
func run()->void:
	var life:=Life.new()
	check(Book.valid(life.data.trade),"old trade save")
	var row:=Book.row(life,"真实单位",true);row.on=true
	for d in range(100,103):
		for i in 3:Rank.completed(row,d)
	check(Rank.request(row),"actual service qualification eligible")
	Rank.completed(row,103,Rank.next_assessment(row));check(Rank.certify(row),"qualification actual assessment")
	var order:=O.reserve(life,"实际理发店",9,100,true)
	check(O.settle(life,"实际理发店",order,"完成"),"O NPC actual service recorded in independent business ledger")
	O.wage(life,"实际理发店",23)
	check(O.read(life,"实际理发店").paid_wages==23 and life.data.cash==100,"wage cost not extra player cash")
	var job:=ILM.begin(life,"实际办公室","程序员")
	check(ILM.reject(life,"实际办公室",job) and ILM.close(life,"实际办公室",job,103,true),"ILM order rejected then actual recheck completed")
	var q:=JKN.offer(row,103,10,8,2,3)
	check(not q.pending.is_empty() and JKN.finish(row,q.pending[0].id,"npc"),"JKN queue closed by NPC handoff")
	var h:=H.row(life,"实际早餐铺",5,true)
	var ticket:Dictionary={"price":12,"served":true}
	check(H.use(h) and H.paid(h,ticket) and H.completed(h,ticket,false),"H actual served order consumes stock and records sale")
	H.wage(h,5)
	check(h.stock==7 and h.sales==12 and h.wages==5 and H.profit(h)==7,"H service expense and wage ledger")
	var restored:Dictionary=bytes_to_var(var_to_bytes(life.data.trade))
	check(Book.valid(restored),"combined service-industry save loads")
	var bad:=restored.duplicate(true);bad.hospitality["实际早餐铺"].stock=17
	check(not Book.valid(bad),"invalid H inventory rejected")
	bad=restored.duplicate(true);bad.service_orders["实际理发店"].gross=-1
	check(not Book.valid(bad),"invalid O economics rejected")
	bad=restored.duplicate(true);bad.ilm_service["实际办公室"].next=-2
	check(not Book.valid(bad),"invalid ILM data rejected")
	bad=restored.duplicate(true);bad.work["真实单位"].jkn_faults=[true,7,false]
	check(not Book.valid(bad),"invalid JKN fault data rejected")
	bad=restored.duplicate(true);bad.work["真实单位"].qualification.proof=9
	check(not Book.valid(bad),"invalid qualification rejected")
	check(life.data.cash==100 and restored.work["真实单位"].owed==0,"NPC and grade bookkeeping never mint player pay")
	print("SERVICE SAVE ",pass_n," pass / ",fail_n," fail")
	quit(0 if fail_n==0 else 1)
