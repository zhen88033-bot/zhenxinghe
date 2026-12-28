extends SceneTree
const Book := preload("res://脚本/服务预约账.gd")
var fails:=0
func check(ok:bool,label:String)->void:
	print("通过 " if ok else "失败 ",label)
	if not ok: fails+=1
func _initialize()->void:
	if not OS.has_environment("DREAM_TEST"): quit(2); return
	var row: Dictionary={}
	check(Book.valid(row),"老存档")
	var a:=Book.offer(row,20000,11.0,9,2,6)
	var first:=Book.peek(row)
	check(a.pending.size()==1 and first.id==480011,"真实当前时段单号")
	Book.offer(row,20000,11.5,9,2,6)
	Book.offer(row,20000,10,9,2,6)
	check(a.pending.size()==1,"刷新和时间回拨不重派")
	check(Book.finish(row,first.id,"npc"),"NPC完成单号")
	check(not Book.finish(row,first.id,"player") and a.npc==1 and a.player==0,"双方不能重复完成同单")
	for h in [13,15,17,19,21]: Book.offer(row,20000,h,9,2,6)
	check(a.pending.size()==4 and a.missed==1,"队列有界")
	var second:=Book.peek(row)
	check(Book.finish(row,second.id,"player") and a.player==1 and a.npc==1,"独立玩家业务统计")
	row.jkn_faults=[true,false,true]
	var restored: Dictionary=bytes_to_var(var_to_bytes(row))
	check(Book.valid(restored) and restored.jkn_faults==[true,false,true],"维护状态与预约存档")
	restored.jkn_service.pending.append(restored.jkn_service.pending[0])
	check(not Book.valid(restored),"重复预约拒绝")
	restored=bytes_to_var(var_to_bytes(row))
	restored.jkn_faults=[true,false,9]
	check(not Book.valid(restored),"错误设施状态拒绝")
	print("服务预约账失败数 ",fails)
	quit(1 if fails else 0)
