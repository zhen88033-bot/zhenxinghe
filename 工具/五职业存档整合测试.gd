extends SceneTree
const P:=preload("res://脚本/代表职业账.gd")
const S:=preload("res://脚本/人生档案.gd")
const LifeBook:=preload("res://脚本/生存.gd")
const Farm:=preload("res://脚本/农场账.gd")
const FarmCareer:=preload("res://脚本/农场经营账.gd")
const Logistics:=preload("res://脚本/物流账.gd")
const Driver:=preload("res://脚本/司机经营账.gd")
const Shop:=preload("res://脚本/铺面账.gd")
const Industry:=preload("res://脚本/行业账.gd")
const Teacher:=preload("res://脚本/教师教务账.gd")
class MockLife:
	var data:Dictionary={}
var n:=0
var fails:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	n+=1;print("PASS " if ok else "FAIL ",msg)
	if not ok:fails+=1
func run()->void:
	var day:=20000
	var life:=MockLife.new();life.data=LifeBook.INITIAL.duplicate(true)
	var d:=life.data
	d.story=S.born(19,day-int(28*365.25));d.story.track="工作"
	check(LifeBook.valid(d),"legacy full save without optional job dossiers")
	d.farm=Farm.fresh();FarmCareer.state(d.farm)
	d.logistics=Logistics.fresh();d.logistics.driver=Driver.fresh()
	var store:=Shop.START.duplicate(true);store.site=[1.0,2.0,3.0,0.0];store.stock=3;store.day=day
	d.trade={"retail":{"星华便利夜柜":store}}
	var teacher:=Industry.row(life,"星河小学教学助理",true);teacher.on=true;Teacher.data(teacher,true)
	check(Teacher.record(teacher,"lesson",day,"实际教具示范"),"teacher optional teaching record")
	check(P.mark(life,"教师","备课",day,"教案1") and P.mark(life,"教师","授课",day,"课堂1"),"teacher actual evidence fixture")
	P.mark(life,"农民","播种",day,"地:1")
	P.mark(life,"工人","加工",day,"批次1")
	P.mark(life,"司机","装车",day,"运单1")
	P.mark(life,"店员","理货",day,"箱1")
	check(d.career_development.size()==5 and LifeBook.valid(d),"all five distinct ledgers coexist in actual full game save")
	var save:Dictionary=bytes_to_var(var_to_bytes(d))
	check(save==d and LifeBook.valid(save),"round-trip no loss of assets or progress")
	var bad:=d.duplicate(true);bad.career_development["工人"].rank=3
	check(not LifeBook.valid(bad),"reject fake factory promotion")
	bad=d.duplicate(true);bad.farm["经营"].fert_left=99999
	check(not LifeBook.valid(bad),"reject fake fertilizer inventory")
	bad=d.duplicate(true);bad.logistics.driver.company=true;bad.logistics.driver.owned=false
	check(not LifeBook.valid(bad),"reject logistics company without actual owned vehicle")
	bad=d.duplicate(true);bad.trade.retail["星华便利夜柜"].personal_sales=-1
	check(not LifeBook.valid(bad),"reject corrupt personal store receipts")
	bad=d.duplicate(true);bad.trade.work["星河小学教学助理"].teacher_school.lesson_n=0
	check(not LifeBook.valid(bad),"reject corrupted teaching archive")
	check(LifeBook.valid(d) and not d.logistics.driver.owned and d.trade.retail["星华便利夜柜"].stock==3,"personal evidence does not buy vehicle or mutate stock")
	print("CAREER SAVE ",n-fails," / ",n," passed");quit(fails)
