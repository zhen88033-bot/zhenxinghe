extends SceneTree
const P:=preload("res://脚本/代表职业账.gd")
const S:=preload("res://脚本/人生档案.gd")
const Survival:=preload("res://脚本/生存.gd")
class Life:
	var data:Dictionary={}
var good:=0
var bad:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if ok:good+=1
	else:bad+=1
func run()->void:
	var life:=Life.new();var d:=20000
	check(P.valid({}),"old optional save")
	check(P.TRACKS.size()==5 and P.events("农民")!=P.events("教师"),"five different career paths")
	life.data.story=S.born(23,d-16*365)
	check(not P.mark(life,"农民","播种",d,"actual-plot"),"minors cannot be assigned a career")
	life.data.story=S.born(23,d-26*365)
	check(P.mark(life,"农民","播种",d,"plot1"),"actual sowing")
	check(not P.mark(life,"农民","播种",d,"plot1"),"duplicate physical event rejected")
	check(not P.mark(life,"农民","授课",d,"nonsense"),"other career event rejected")
	for i in range(1,3):P.mark(life,"农民","播种",d+i,"plot1")
	for i in 3:
		P.mark(life,"农民","养护",d+2,"plot%d"%i)
	for i in 2:P.mark(life,"农民","收割",d+2,"plot%d"%i)
	check(P.eligible(life,"农民"),"role-specific actual evidence and days")
	check(not P.advance(life,"农民",d+2,false),"menu or simulated event cannot promote")
	check(P.advance(life,"农民",d+2,true) and P.rank_name(life,"农民")=="种植熟手","actual confirmation advances first rank")
	check(P.mark(life,"农民","租地",d+3,"地") and not P.mark(life,"农民","租地",d+4,"地"),"same leased plot not invented twice")
	P.mark(life,"农民","售出",d+4,"actual-sale-1");P.mark(life,"农民","售出",d+4,"actual-sale-2")
	check(P.eligible(life,"农民") and P.advance(life,"农民",d+4,true),"actual lease and true sales advance business")
	check(not P.mark(life,"农民","播种",d-1,"old"),"rewind does not re-award")
	check(P.valid(life.data.career_development),"full representative career ledger valid")
	var corrupted:Dictionary=life.data.career_development.duplicate(true);corrupted.农民.rank=3
	check(not P.valid(corrupted),"fraudulent unearned rank rejected")
	check(not life.data.has("cash"),"career ledger never creates money")
	var save:Dictionary=Survival.INITIAL.duplicate(true);save.story=life.data.story;save.career_development=life.data.career_development
	check(Survival.valid(save),"optional career ledger lives in the real complete save")
	var invalid_save:Dictionary=save.duplicate(true);invalid_save.career_development.农民.rank=99
	check(not Survival.valid(invalid_save),"complete save rejects fake career rank")
	corrupted=life.data.career_development.duplicate(true);corrupted.农民.assets=[]
	check(not P.valid(corrupted),"lease proof must include real unique plot ID")
	# Exercise every role's *different* proof table in isolation; these are bookkeeping fixtures, not scene results.
	for role in ["工人","司机","店员","教师"]:
		var other:=Life.new()
		other.data.story=S.born(41,d-int(30*365.25))
		var track:Dictionary=P.TRACKS[role]
		var today:=d
		for rank in range(1,track.ranks.size()):
			check(not P.eligible(other,role),role+" cannot skip a rank without fresh proof")
			for k in track.needs[rank]:
				var have:int=P.row(other,role).counts.get(k,0)
				for i in range(have,int(track.needs[rank][k])):
					today+=1
					check(P.mark(other,role,k,today,"fixture-%s-%d"%[k,i]),role+" precise proof "+k)
			while P.row(other,role).days<track.days[rank]:
				today+=1
				var normal:String=P.events(role)[0]
				P.mark(other,role,normal,today,"extra-day-%d"%today)
			check(P.eligible(other,role) and not P.advance(other,role,today,false),role+" evidence is not supervisory approval")
			check(P.advance(other,role,today,true) and P.rank_name(other,role)==track.ranks[rank] and P.valid(other.data.career_development),role+" validates career rank "+track.ranks[rank])
		check(not P.eligible(other,role),role+" highest title has no artificial rank")
		check(not other.data.has("cash") and not other.data.has("shops") and not other.data.has("car"),role+" proof book never gives money or assets")
	print("REP CAREER ",good," passed / ",bad," failed")
	quit(bad)
