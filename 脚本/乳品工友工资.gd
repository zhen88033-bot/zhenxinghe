extends RefCounted
## C1 既有四个实际班组实体身份与同一工作账连接。
## 只有完成真实料、工序及入库的同事才有实际计件收入；不额外补发抽象日工资。
const Lives:=preload("res://脚本/NPC人生接入.gd")
const Book:=preload("res://脚本/NPC人生账.gd")
const Market:=preload("res://脚本/奶链市场.gd")
const NAMES:=["赵海军","王慧","刘博","张敏"]
const ROLES:=["备料","质检","加工","装箱"]
const MAX_DAY:=50
const PAY:={"备料":2,"质检":3,"复核":3,"加工":5,"装箱":3,"入库":2}
static func profile(unit,i:int)->Dictionary:
	if i<0 or i>=NAMES.size() or not unit or unit.info.get("id")!="C1" or not Market.active(unit.player.life):return {}
	var life=unit.player.life
	var day:int=unit.world.day_night.date
	var seed:int=int(unit.info.boss[3])
	var id:="厂工:c1:%d"%i
	var prior:=Lives.get_(life,id)
	if not prior.is_empty() and not prior.has("actual_employment"):
		prior.actual_employment={"day":day,"paid":0,"worked_day":-1000001}
	var meta:={"name":NAMES[i],"sex":"女" if i%2 else "男","age":24+(i*11+seed)%31,
		"job":"乳品"+ROLES[i]+"工","group":"水岸乳品厂一班","appearance_seed":seed+i+1,"income":MAX_DAY}
	var person:=Lives.ensure(life,id,meta,day)
	if person.is_empty():return {}
	if not person.has("actual_employment"):person.actual_employment={"day":day,"paid":0,"worked_day":-1000001}
	return person
static func roster(unit)->void:
	var all:Array=[]
	for i in NAMES.size():
		var person:=profile(unit,i)
		if not person.is_empty():all.append(person.id)
	for i in all.size():
		for j in range(i+1,all.size()):
			Lives.link(unit.player.life,all[i],all[j],"同事",unit.world.day_night.date)
static func worked(unit,i:int,mode:String)->bool:
	if not PAY.has(mode):return false
	var person:=profile(unit,i)
	if person.is_empty() or not person.alive:return false
	var day:int=unit.world.day_night.date
	var a:Dictionary=person.actual_employment
	if day<a.day:return false
	if day>a.day:a.day=day;a.paid=0
	var n:=mini(PAY[mode],mini(MAX_DAY-a.paid,Book.MAX_BALANCE-int(person.savings)))
	if n<=0:return false
	a.paid+=n
	person.savings+=n
	person.earned=mini(Book.MAX_BALANCE,int(person.earned)+n)
	if a.worked_day!=day:
		a.worked_day=day
		person.worked=mini(Book.MAX_BALANCE,int(person.worked)+1)
	Market.external_pay(unit.player.life,"factory",n,"wage")
	return true
