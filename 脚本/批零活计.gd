extends "res://脚本/活计.gd"
## 每单三处实物，路线用台面编号。对准实物按住，松手或转头就停。
const Career:=preload("res://脚本/店员职业.gd")
const ORDERS := {
	1:[
		["卸车验货","菜筐 番茄 秤","卸一筐菜 挑出磕伤的番茄 过磅登记","012"],
		["批发配送","菜筐 番茄 收银","卸车 抽样看货 按斤喊价","012"]],
	2:[
		["开摊","菜筐 黄瓜 喷壶","搬出菜筐 摆好黄瓜 洒水保鲜","012"],
		["称菜","番茄 土豆 秤","挑两份番茄 挑一份土豆 上秤打包","012"],
		["收摊","菜筐 扫帚 收银","收掉空筐 扫走菜叶 清点钱箱","012"]],
	3:[
		["夜间补货","牛奶 价签 扫码器","码齐牛奶 换上新价签 扫码核价","012"],
		["收银","饮料 扫码器 收银","取下饮料 扫条码 收款找零","012"]],
	4:[
		["试衣","衣服 鞋 收银","叠好上衣 找出客人要的鞋码 包好交货","102"],
		["贴膜","手机 镜片 文具","擦净手机 对齐保护膜 刮走气泡","012"],
		["配镜","镜片 裁尺 收银","磨好镜片 量镜框 装盒交货","102"],
		["首饰","珠宝 秤 收银","挑出手镯 称重 包好交货","012"]],
	5:[
		["理书","书 文具 价签","按书脊排齐 补文具 换价签","012"],
		["包花","花束 文具 收银","拢好花束 裁纸扎带 递给客人","012"],
		["泡茶","茶叶 茶盏 喷壶","投茶 分杯 冲水","021"],
		["洗猫","猫 喷壶 文具","抱上洗台 冲掉泡沫 梳干毛","012"],
		["洗狗","狗 喷壶 文具","抱上洗台 冲掉泡沫 梳干毛","012"]],
	6:[
		["迎宾","广播 衣服 账本","播报楼层 摆好橱窗 按导览图指路","210"],
		["闭店巡场","广播 账本 钥匙","播报闭店 登记巡查 锁好展柜","021"]],
	7:[
		["配方核对","处方 药盒 扫码器","读演练方签 按色标取样盒 复核标号","012"],
		["发药","处方 药盒 收银","核对虚构编号 封样袋 交给核验员","012"]],
	8:[
		["配钥匙","钥匙 裁尺 镜片","夹紧钥匙坯 比对长度 打磨毛刺","102"],
		["量裁","裁尺 文具 收银","量木料 依线裁切 捆扎交付","012"],
		["加油","油枪 扫码器 账本","提枪加油 查油罐读数 登记交班","102"]],
	9:[
		["出摊","果串 价签 收银","支摊摆串 挂牌吆喝 收钱","012"],
		["夜宵","茶盏 果串 收银","倒杯热茶 烤好果串 收钱","102"]]}
var spec: Array
var index := 0
var elapsed := 0.0
var loaded := false
var owner_sale := false
var choice := 0
var variant := 0
var driven := false
var restock_held:=false

func setup(id: int,n: int,day: int,own: bool) -> void:
	spec = ORDERS[id][n%ORDERS[id].size()]
	title = spec[0]
	owner_sale = own
	variant = (day+n)%3
	minutes = 0.65 if title!="批发配送" else 3.0
	brief = title+" · "+step()

func target() -> int: return int(spec[3][index])
func objects() -> PackedStringArray: return spec[1].split(" ")
func verb(i: int) -> String: return spec[2].split(" ")[i]
func step() -> String:
	if loaded: return "骑蓝三轮送到东篱便民菜市场，停稳下车，在车尾卸货"
	if choice>0: return "核对台上标牌 · "+request()
	if title in ["卸车验货","批发配送"] and index==0: return "去左边货车车尾卸菜"
	if title=="收摊" and index==1: return "拿扫帚扫掉柜台右面的落叶"
	if title=="加油" and index<2: return "左泵核对余量" if index==0 else "到右泵提枪加油"
	if title=="闭店巡场" and index>0: return "到左边巡场桩落锁" if index==1 else "到右边巡场桩签字"
	return "%s → %s"%[objects()[target()],verb(target())]

func request() -> String:
	match title:
		"试衣": return "鞋码 %d"%(37+variant)
		"配方核对": return "方签 %s"%["蓝","红","绿"][variant]
		"批发配送": return "挂牌价 %d 元/斤"%(3+variant)
		"量裁": return "裁到 %d 厘米"%(30+variant*10)
		"夜间补货": return "新价 ¥%d"%(5+variant)
	return ""

func options() -> Array:
	match title:
		"试衣": return ["37","38","39"]
		"配方核对": return ["蓝","红","绿"]
		"批发配送": return ["3 元","4 元","5 元"]
		"量裁": return ["30 cm","40 cm","50 cm"]
		"夜间补货": return ["¥5","¥6","¥7"]
	return []

func begin() -> void:
	post.unit.set_field(title)
	post.unit.display(objects())
	refresh()

func refresh() -> void:
	if title=="试衣" and index==0 or title in ["配方核对","夜间补货","量裁"] and index==1 or title=="批发配送" and index==2:
		choice = 1
		post.unit.choices(options())
	post.unit.board.text = step()

func use(i: int) -> void:
	var u = post.unit
	if loaded: return post.say(step())
	if choice:
		if i!=variant: return post.say("对不上，再看看 · "+request())
		choice = 0
		u.display(objects())
		u.board.text = step()
		return
	if i!=target(): return post.say("先"+step())
	if u.wet(): return post.say("下雨了，先把顶上的雨篷拉开")
	u._held = handle()

func handle() -> Node3D:
	var u = post.unit
	return u.truck_spot if u.id==1 and index==0 else u.field.get(target(),u.spots[target()])

func tick(dt: float) -> void:
	var u = post.unit
	if loaded:
		if post.player.riding==u.trike: driven = true
		if u.chain_truck:u.chain_truck.tick_player()
		return
	if choice or not u.holding(handle()):
		if elapsed>0:
			elapsed = 0
			u.board.text = step()
			u.items[target()].position.y = 0.97
		return
	elapsed += dt
	var duration := 0.85 if title!="加油" else 1.6
	u.items[target()].position.y = 0.97+sin(elapsed/duration*PI)*0.095
	u.board.text = "%s   %d%%"%[verb(target()),mini(100,int(elapsed/duration*100))]
	if elapsed>=duration: complete()

func complete() -> void:
	var u = post.unit
	u._held = null
	elapsed = 0
	u.items[target()].position.y = 0.97
	u.items[target()].hide()
	if u.field.has(target()):
		var station = u.field[target()]
		station.collision_layer = 0
		station.get_parent().hide()
	if index==0 and title in ["卸车验货","批发配送","开摊","夜间补货"]:
		u.pick_up()
		if title=="夜间补货":restock_held=not u.carry.held.is_empty()
	if index==1:
		if title=="夜间补货":restock_held=restock_held and not u.carry.held.is_empty()
		u.put_down()
	if index<2:
		index += 1
		refresh()
		return
	if title=="批发配送":
		if not u.dispatch():
			u.items[target()].show()
			refresh()
			return
		loaded = true
		u.board.text = "东篱便民菜市场 · 车尾卸货"
		post.say(step(),7)
		return
	if owner_sale:
		if not u.sell(1,title in ["称菜","收银","试衣","贴膜","配镜","首饰","包花","泡茶","洗猫","洗狗","配钥匙","量裁","加油","夜宵"]):return
		post._put_down()
	else:
		if not u.chain_service(title):
			post._put_down()
			return
		if u.id==3:
			if title=="夜间补货" and restock_held and u.career_restock():Career.job(u,"理货","实际盘货及补订")
			if title=="收银":Career.job(u,"收银","实物收银")
		finish()

func where() -> Vector3:
	return post.unit.trike.global_position if loaded else super()

func clear() -> void:
	post.unit.clear_order()
