extends RefCounted
## 一人一张有效卡。房费采用 H5 的单间价，客房独立于一楼的 NPC 布草工单。
const PRICE:=46
const ROOMS:=[201,202,301,302]
const Npc:=preload("res://脚本/NPC人生接入.gd")

static func valid(card:Variant)->bool:
	if not card is Dictionary:return false
	if card.is_empty():return true
	if not card.get("site") is Vector3 or not card.site.is_finite():return false
	if not card.get("owner") is String or card.owner.is_empty() or card.owner.length()>120:return false
	if not card.get("room") is int or card.room not in ROOMS:return false
	if not card.get("until") is float or not is_finite(card.until):return false
	for k in ["lamp","curtain","door","bath"]:
		if not card.get(k) is bool:return false
	return true

static func current(life)->Dictionary:
	var c:Dictionary=life.data.get("hotel_card",{})
	return c if not c.is_empty() and c.owner==Npc.player_id(life) else {}

static func issue(life,site:Vector3,room:int,now:float,pay:Callable)->bool:
	if room not in ROOMS or not current(life).is_empty() or not pay.call(PRICE):return false
	life.data.hotel_card={site=site,room=room,owner=Npc.player_id(life),until=now+24.0,lamp=true,curtain=false,door=false,bath=false}
	return true

static func matches(card:Dictionary,site:Vector3,room:int,now:float)->bool:
	return not card.is_empty() and card.site.is_equal_approx(site) and card.room==room and now<card.until

static func checkout(life,site:Vector3)->bool:
	var card:=current(life)
	if card.is_empty() or not card.site.is_equal_approx(site):return false
	life.data.erase("hotel_card")
	return true
