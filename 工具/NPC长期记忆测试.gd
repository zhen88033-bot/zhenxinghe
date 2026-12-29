extends SceneTree
const Book:=preload("res://脚本/NPC人生账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Survival:=preload("res://脚本/生存.gd")
var failures:=0
var passes:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	print("PASS " if ok else "FAIL ",msg)
	if ok:passes+=1
	else:failures+=1
func run():
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	var life:=Survival.new()
	var p:=Npc.ensure(life,"classmate:stable-01",{"name":"林安","age":16,"job":"学生","autonomy":true,"school_active":true},20000)
	var who:=Npc.player_id(life)
	Book.relation_player(p,who,"同学",20000)
	check(Book.interaction(p,who,20000,"帮助","高中 · 帮他找回实训笔记","school-help-01"),"初次帮助记录")
	for i in range(1,33):Book.interaction(p,who,20000+i,"问候","校园 · 问候","wave-%d"%i)
	check(Book.impression(p,who).memory.size()==32 and not Book.impression(p,who).memory.any(func(m):return m.id=="school-help-01"),"最近32条滚动淘汰")
	var saved:Dictionary=bytes_to_var(var_to_bytes(life.data))
	check(Survival.valid(saved),"存档校验")
	life.restore({"life":saved});p=Npc.get_(life,"classmate:stable-01")
	var before:=p.duplicate(true)
	check(not Book.interaction(p,who,20000,"帮助","高中 · 重复回调","school-help-01"),"读档重放旧帮助不得加分")
	check(p==before,"重复提交不改变熟悉度信任好感情绪等任何档案字段")
	check(not Book.interaction(p,who,20033,"帮助","高中 · 延迟回调","school-help-01"),"另一天重放同一帮助编号不得加分")
	check(p==before,"跨日重放仍不变")
	check(Book.key_memories(p,who).size()==1 and Book.reunion_memory(p,who,23000).id=="school-help-01","跨八年仍能读取淘汰的关键往事")
	var task:="handbook-task-01"
	check(Book.interaction(p,who,20033,"帮助","教室 · 归还约定手册","callback-one",task),"显式任务原编号首次结算")
	# 相同任务不同回调、结果、日期都不能二次结算，包括相反的失约结果。
	var settled:=p.duplicate(true)
	check(not Book.interaction(p,who,20034,"失约","教室 · 重复到期","callback-two",task) and p==settled,"原任务守约和失约互斥")
	check(not Book.interaction(p,who,20035,"帮助","教室 · 重放","callback-three",task) and p==settled,"新回调也不能重复同一任务")
	check(Book.interaction(p,who,20033,"帮助","教室 · 另一件任务","callback-four","handbook-task-02"),"当日不同真实任务分别结算")
	check(Book.interaction(p,who,20033,"问候","教室 · 问候","hello-1"),"普通当日第一次")
	check(not Book.interaction(p,who,20033,"问候","另一地点 · 问候","hello-2"),"普通当日同类型仍去重")
	for i in range(1,34):Book.interaction(p,who,20033+i,"问候","校园 · 问候","later-%d"%i)
	life.restore({"life":bytes_to_var(var_to_bytes(life.data))});p=Npc.get_(life,"classmate:stable-01")
	var old:=p.duplicate(true)
	check(not Book.interaction(p,who,20080,"帮助","重新交付","callback-five",task) and p==old,"读档与再次淘汰后原任务仍不能重放")
	check(Book.impression(p,"another-life").outcomes.is_empty(),"新人生不会继承先前私有往事")
	var peer:=Npc.ensure(life,"classmate:stable-02",{"name":"林安","age":16,"job":"学生","autonomy":true},20000)
	check(Book.interaction(peer,who,20080,"帮助","不同同名人","callback-one",task),"同名NPC拥有独立任务记录")
	check(Book.interaction(p,"another-life",20080,"帮助","另一人生","callback-one",task),"另一人生任务隔离")
	var legacy:=Survival.new()
	var lp:=Npc.ensure(legacy,"legacy-01",{"name":"旧同学","age":16,"job":"学生"},20000)
	var lw:=Npc.player_id(legacy)
	Book.interaction(lp,lw,20000,"帮助","旧档真实存在的帮助","legacy-help")
	Book.interaction(lp,lw,20001,"问候","旧档普通问候","old-wave")
	lp.players[lw].erase("outcomes");lp.players[lw].erase("day_events")
	var oldsave:=legacy.data.duplicate(true)
	check(Survival.valid(oldsave),"旧版无新增字段存档仍有效")
	legacy.restore({"life":oldsave});lp=Npc.get_(legacy,"legacy-01")
	check(Book.key_memories(lp,lw).size()==1 and Book.key_memories(lp,lw)[0].id=="legacy-help","旧档只迁移真实仍有记录的帮助")
	check(not Book.interaction(lp,lw,20002,"帮助","重放旧事件","legacy-help"),"迁移的旧编号去重")
	check(Survival.valid(legacy.data) and Survival.valid(oldsave) and not oldsave.npc_lives.people["legacy-01"].players[lw].has("outcomes"),"旧档原样不改变，新档有效")
	# 把旧版真实字段样本与迁移后样本写入隔离 user://，重新打开读取。
	var path_old:="user://NPC01-legacy.save"
	var path_new:="user://NPC01-migrated.save"
	var file:=FileAccess.open(path_old,FileAccess.WRITE)
	check(file!=null,"隔离目录旧档样本写入")
	if file:
		file.store_var(oldsave);file.close()
	file=FileAccess.open(path_new,FileAccess.WRITE)
	check(file!=null,"隔离目录新版样本写入")
	if file:
		file.store_var(legacy.data);file.close()
	var stored_old:=FileAccess.open(path_old,FileAccess.READ)
	var stored_new:=FileAccess.open(path_new,FileAccess.READ)
	if stored_old and stored_new:
		var raw_old:Variant=stored_old.get_var();var raw_new:Variant=stored_new.get_var()
		check(raw_old==oldsave and raw_new==legacy.data and Survival.valid(raw_old) and Survival.valid(raw_new),"磁盘重读新旧档内容和校验均一致")
	else:check(false,"磁盘新旧档读取")
	var bridge:=Npc.ensure(life,"bridge-npc",{"name":"接入层","age":20},20000)
	check(Npc.encounter(life,bridge,20080,"学校","交还习题","同学","帮助","bridge-1"),"实际接入层透传稳定任务")
	check(Npc.encounter(life,bridge,20080,"学校","交还另一本","同学","帮助","bridge-2"),"同一地点同时的另一个真实任务不冲突")
	var bridge_before:=bridge.duplicate(true)
	check(not Npc.encounter(life,bridge,20081,"广场","重复交还","同学","帮助","bridge-1") and bridge==bridge_before,"接入层跨日跨地点重复仍不生效")
	var malformed:=legacy.data.duplicate(true)
	malformed.npc_lives.people["legacy-01"].players[lw].outcomes["legacy-help"].event="不存在"
	check(not Survival.valid(malformed),"损坏的关键往事明确拒绝")
	malformed=legacy.data.duplicate(true)
	malformed.npc_lives.people["legacy-01"].players[lw].outcomes={}
	check(not Survival.valid(malformed),"已有终态被意外删除拒绝")
	var cap:=Book.create("cap",{"name":"容量测试","age":18},20000)
	for i in Book.MAX_OUTCOMES:
		Book.interaction(cap,"player",20000,"帮助","任务","cb-%d"%i,"task-%d"%i)
	var capped:=cap.duplicate(true)
	check(Book.key_memories(cap,"player").size()==Book.MAX_OUTCOMES and not Book.interaction(cap,"player",20001,"帮助","越界","over","over") and cap==capped,"容量保护不丢旧任务、不再加分")
	check(not Book.interaction(cap,"player",20001,"帮助","最旧回放","new-cb","task-0") and cap==capped,"容量满仍拒绝最早任务重放")
	check(Book.interaction(cap,"player",20001,"问候","日常","wave"),"容量保护不妨碍普通交谈")
	check(Survival.valid(life.data),"主存档双人生、同名人物有效")
	Book.advance(Npc.book(life),23000)
	p=Npc.get_(life,"classmate:stable-01")
	check(Book.key_memories(p,who).any(func(m):return m.get("task","")==task),"跨年推进不改变任务终态")
	print("NPC-01 REPRO ",passes," passed / ",failures," failed")
	quit(1 if failures else 0)
