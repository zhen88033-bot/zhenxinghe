extends SceneTree
const L:=preload("res://脚本/校园约定账.gd")
var pass_n:=0
var fail_n:=0
func _initialize():run.call_deferred()
func check(ok:bool,n:String):
	print("PASS " if ok else "FAIL ",n)
	if ok:pass_n+=1
	else:fail_n+=1
func run():
	var s:Dictionary={"seed":42,"born":10000};var npc:Dictionary={"id":"实际同学-1","name":"林安"};var info:Dictionary={"k":8}
	var t:=L.at(20000,16.0)
	check(L.valid(s) and L.data(s).is_empty(),"旧档缺字段不造任务")
	var refused:=s.duplicate(true)
	check(L.decline(refused) and L.data(refused).is_empty() and L.valid(refused),"明确拒绝不创建约定")
	check(not L.accept(refused,npc,info,t),"拒绝无重复邀约")
	check(L.accept(s,npc,info,t) and L.valid(s),"接受才创建唯一约定")
	check(s.campus_promise.due==L.at(20000,17.0) and not L.accept(s,npc,info,t),"原截止17点且不能二次领取任务")
	check(not L.hand_over(s,npc.id,t+5),"没有实物不能交付")
	check(L.pickup(s) and not L.pickup(s) and L.valid(s),"同一手册只拿一次")
	check(not L.hand_over(s,"另一个同名同学",t+10),"不是原收件人不能交")
	check(L.put_back(s) and L.pickup(s),"放回登记处并可重新领取")
	var late:=s.duplicate(true);var change:=s.duplicate(true)
	check(L.hand_over(s,npc.id,t+30) and s.campus_promise.state==L.HONORED and L.valid(s),"真实交付产生守约")
	check(not L.expire(s,t+65) and not L.hand_over(s,npc.id,t+70),"守约之后不能失约或再次交付")
	check(L.reschedule(change,t+15,20001) and not L.reschedule(change,t+20,20002),"期限前同学改约一次")
	check(not L.expire(change,L.at(20000,22)) and change.campus_promise.state==L.ACCEPTED,"改约原期限不失约")
	check(L.hand_over(change,npc.id,L.at(20001,7.8)) and change.campus_promise.state==L.HONORED and L.valid(change),"新期限前归还守约")
	check(L.expire(late,L.at(20000,17.1)) and late.campus_promise.state==L.MISSED and L.valid(late),"超期后只结失约一次")
	check(not L.expire(late,L.at(20005,12)) and not L.reschedule(late,L.at(20001,7),20002),"失约终态不改约不重复")
	check(L.hand_over(late,npc.id,L.at(20001,7.7)) and late.campus_promise.state==L.MISSED and L.valid(late),"迟到补交不抹去实际失约")
	check(L.apologize(late,npc.id) and not L.apologize(late,npc.id) and L.valid(late),"补交后道歉一次")
	var bad:=late.duplicate(true);bad.campus_promise.result_at=0
	check(not L.valid(bad),"损坏终态拒绝")
	var saved:Dictionary=bytes_to_var(var_to_bytes(late));check(saved==late and L.valid(saved),"实际序列化后状态与物件一致")
	print("CAMPUS PROMISE LEDGER ",pass_n," passed / ",fail_n," failed")
	quit(1 if fail_n else 0)
