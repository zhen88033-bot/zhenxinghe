extends SceneTree
const B:=preload("res://脚本/童年活动账.gd")
var n:=0
var bad:=0
func check(ok:bool,words:String)->void:
	print("通过 " if ok else "失败 ",words);n+=1
	if not ok:bad+=1
func _initialize()->void:
	var s={"skills":{"数学":20.0,"语文":20.0,"社交":20.0,"手艺":20.0,"理科":20.0}}
	check(B.valid({}) and not s.has("early_play"),"旧档空字段合法")
	var partial:Dictionary={"early_play":{}}
	check(B.record(partial,"感官",20600) and B.read(partial).counts.get("感官",0)==1,"显式空可选账迁移")
	for k in B.KINDS:
		check(B.record(s,k,20600,"球球"),"首次实际事件 "+k)
		check(not B.record(s,k,20600,"球球"),"同日拒绝重复 "+k)
		check(B.record(s,k,20601,"勺勺") and B.record(s,k,20602,"木木"),"第二第三天 "+k)
		check(B.LABEL[k] in B.read(s).interests,"三天形成兴趣 "+k)
	check(B.read(s).words==["球球","勺勺","木木"],"真实词语记录")
	check(B.valid(s.early_play),"持久账验证")
	check(not B.record(s,"拼图",20601),"倒拨时间不重复")
	var r:Dictionary=s.early_play.duplicate(true)
	r.counts["未知"]=5
	check(not B.valid(r),"拒绝未知活动")
	print("童年活动账 %d 项，失败 %d"%[n,bad]);quit(bad)
