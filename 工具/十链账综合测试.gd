extends SceneTree
## 全部十条链的独立账验收；此测试夹具只验证数量和阶段，不代替各场景真实动作与车辆实测。
const S:=preload("res://脚本/供货链账.gd")
class Life:
	var data:Dictionary={}
var passed:=0
var failed:=0
var now:=1
func _initialize()->void: run.call_deferred()
func check(ok:bool,what:String)->void:
	if ok: passed+=1;print("PASS ",what)
	else: failed+=1;printerr("FAIL ",what)
func transfer(life,leg_id:String,qty:int)->void:
	var leg:Array=S.LEGS[leg_id]
	var from_stock:=S.available(life,leg[0],leg[2])
	var to_stock:=S.available(life,leg[1],leg[2])
	var id:=S.reserve(life,leg_id,qty,"audit.reserve."+leg_id,now)
	check(id>0 and S.available(life,leg[0],leg[2])==from_stock-qty,leg_id+" reserve source exact")
	check(not S.accept(life,id,leg[1],now) and S.available(life,leg[1],leg[2])==to_stock,leg_id+" cannot credit before loading")
	check(S.loaded(life,id) and S.depart(life,id,now,now+2),leg_id+" load before dispatch")
	check(not S.arrive(life,id,leg[1],now) and S.available(life,leg[1],leg[2])==to_stock,leg_id+" no early delivery")
	now+=2
	check(S.arrive(life,id,leg[1],now) and S.available(life,leg[1],leg[2])==to_stock,leg_id+" arrival not acceptance")
	check(S.accept(life,id,leg[1],now) and S.available(life,leg[1],leg[2])==to_stock+qty,leg_id+" actual acceptance")
	check(not S.accept(life,id,leg[1],now),leg_id+" no duplicate")
	if leg[6]:
		check(S.claim(life,id,leg[1])==qty and S.claim(life,id,leg[1])==0,leg_id+" one legacy receipt")
func run()->void:
	var life:=Life.new()
	# 每种生产原料由显式独立夹具记录。转化值均与工厂玩法批次单位一致。
	var inputs:=[24,4,2,3,48,10,2,2,2,2,1,1]
	var outputs:=[2,4,2,3,2,10,2,2,2,2,1,1]
	var seen:Dictionary={}
	for i in S.CHAINS.size():
		var chain:Array=S.CHAINS[i]
		var first:Array=S.LEGS[chain[0]]
		var qty:int=inputs[i]
		check(S.deposit(life,first[0],first[2],qty,"audit.production."+str(i),now),S.LABELS[i]+" unique production")
		for j in chain.size():
			var leg_id:String=chain[j]
			var leg:Array=S.LEGS[leg_id]
			check(not seen.has(leg_id),leg_id+" distinct leg")
			seen[leg_id]=true
			if j>0:
				var previous:Array=S.LEGS[chain[j-1]]
				check(previous[1]==leg[0],leg_id+" connects previous destination")
				if previous[2]!=leg[2]:
					check(S.convert(life,leg[0],previous[2],qty,leg[2],outputs[i],"audit.conversion."+str(i),now),leg_id+" consumes real incoming raw material")
					qty=outputs[i]
			transfer(life,leg_id,qty)
		var last:Array=S.LEGS[chain.back()]
		check(S.available(life,last[1],last[2])==qty,S.LABELS[i]+" terminal has supply")
		check(S.consume(life,last[1],last[2],qty,"audit.consume."+str(i),now) and S.available(life,last[1],last[2])==0,S.LABELS[i]+" terminal use debits")
		check(int(S.totals(life,last[1],last[2]).used)==qty,S.LABELS[i]+" consumption persisted")
		check(not S.consume(life,last[1],last[2],1,"audit.no-stock."+str(i),now),S.LABELS[i]+" empty terminal cannot consume")
	check(seen.size()==S.LEGS.size(),"all configured legs exercised")
	check(S.data(life,false).stock.is_empty(),"all finite inputs/outputs reconciled")
	check(S.valid(S.data(life,false).duplicate(true)),"ten chain combined save valid")
	var real_life=preload("res://脚本/生存.gd").new()
	real_life.data.trade=life.data.trade.duplicate(true)
	real_life.data.trade.railway={"origin":0,"track":0,"fare":16,"state":"paid"}
	real_life.data.trade.airport={"state":1,"service":1,"seat":-1,"paid":28,"completed":0}
	real_life.data.trade.factory_supply={"c2":{"raw":4,"wip":1,"passed":1,"boxes":2,"stack":1,"real":{"wip":1,"passed":1,"boxes":1,"stack":1},"bays":[false,true,false],"bay_real":[0,8,0]}}
	var serialized:Dictionary=preload("res://脚本/旧地名.gd").fix(bytes_to_var(var_to_bytes(real_life.data)))
	check(real_life.valid(serialized),"real life serializer preserves all configured chains and both passenger ticket records")
	real_life.restore({"life":serialized})
	check(real_life.data.trade.supply==life.data.trade.supply,"restored cargo quantities, integer shipment IDs and events unchanged")
	var tampered:=serialized.duplicate(true)
	tampered.trade.supply.ships[1].qty=-100
	check(not real_life.valid(tampered),"real game save rejects corrupt quantity")
	tampered=serialized.duplicate(true)
	tampered.trade.factory_supply.c2.real.stack=9
	check(not real_life.valid(tampered),"real game save rejects corrupted in-process inventory")
	print("十链账综合专项：",passed," passed, ",failed," failed")
	quit(0 if failed==0 else 1)
