extends RefCounted
## 爸妈长什么样、穿什么：职业定行头，家境定衣料、鞋和首饰，性子定发型、表情和站姿，年纪定白发和皱纹。
## 全从人生档案里推出来，不另外存档，同一个孩子的爸妈每次见都是一个样。模型在 亲人造型.gd。
const Story := preload("res://脚本/人生档案.gd")
const Place := preload("res://脚本/落户.gd")
const WHITE := "eeece4"

## 职业 -> [上衣, 颜色, 里面, 裤子, 鞋, 帽子, 点缀色, 随身的东西]。点缀色也是围裙、背心、滚边的颜色
const DAD := {
	"自由探索": ["夹克","385571","e9e4d8","39404c","运动鞋","","385571",""],
	"公交司机": ["制服","a9c3d8","","2a3346","皮鞋","司机帽 2f4a6b","2f4a6b","领带 钥匙"],
	"工厂工人": ["工装","3f5f86","c9c6bb","34455c","工靴","","3f5f86","胸牌 手套"],
	"开出租的": ["翻领衫","d9a93a","","39404a","运动鞋","","5b4a2a","钥匙 手表"],
	"电工": ["工装","d8772e","50565e","3b4656","工靴","安全帽 e9e6da","e8b52c","工具腰带"],
	"保安队长": ["制服","4a5668","","252a35","皮鞋","保安帽 2c3444","20252f","对讲机 领带"],
	"超市理货员": ["圆领","d9d4c6","","48505c","运动鞋","","b8352f","围裙 胸牌"],
	"建筑工人": ["圆领","5f6d74","","6a6553","胶鞋","安全帽 e8b52c","ee6c22","反光背心 手套"],
	"外卖骑手": ["夹克","efb51d","2f3238","2b2f38","运动鞋","头盔 efb51d","2b2f38",""],
	"装修师傅": ["工装","8d8f86","b9b4a4","5a5c58","胶鞋","","c9a24a","工具腰带 毛巾"],
	"搬家师傅": ["圆领","33689a","","4a4d45","胶鞋","棒球帽 33689a","d8772e","毛巾 手套"],
	"货车司机": ["棉马甲","46553f","a13f38","3d4352","工靴","","46553f","钥匙"],
	"开小饭馆的": ["衬衫","ece9e0","","33363d","布鞋","厨师帽 f2efe8","ece9e0","围裙 毛巾"],
	"开小卖部的": ["开衫","6d5a48","cfc9b4","464a50","布鞋","","6d5a48","腰包"],
	"卖羊肉的": ["圆领","7d3a34","","363a40","雨靴","","2f5d56","皮围裙 袖套"],
	"开修车铺的": ["工装","2f4660","8a8d8c","2b3a4c","工靴","棒球帽 a8322c","a8322c","毛巾"],
	"开五金店的": ["夹克","5d6b52","b7ae98","43464a","运动鞋","","5d6b52","腰包 软尺"],
	"公务员": ["夹克","2b3a55","e6e8ea","2a2d36","皮鞋","","2b3a55","胸牌"],
	"中学老师": ["毛衣","6b7f6a","","51493f","皮鞋","","6b7f6a","眼镜 钢笔"],
	"事业单位职员": ["短袖衬衫","c4d4df","","3a3f4b","皮鞋","","c4d4df","工牌"],
	"警察": ["制服","86a9cc","","1f2a40","皮鞋","警帽 1f2d49","1f2d49","领带 对讲机"],
	"工程师": ["衬衫","8fa9c4","","42464f","皮鞋","安全帽 f2efe8","8fa9c4","工牌 钢笔"],
	"医生": ["大褂","f1f2ef","9fc0d6","39404d","皮鞋","","9fc0d6","听诊器 胸牌"],
	"大学老师": ["西装","7a6248","d9d2c0","4a4238","皮鞋","","7a6248","眼镜"],
	"程序员": ["卫衣","5a5f73","","3f536e","运动鞋","","4fa3a5","眼镜 工牌"],
	"在外地工地干活": ["工装","5c6650","8c8576","5b5a4a","胶鞋","安全帽 d8772e","5c6650","毛巾"],
	"在外地跑运输": ["皮夹克","5a3d2c","6f7478","3a4250","工靴","","5a3d2c","钥匙"],
	"在外地煤矿上班": ["工装","2f3f5a","6a6a68","2d3a50","雨靴","矿帽 c23a2c","2f3f5a","毛巾"],
	"下岗后开出租": ["夹克","6a7480","b58a4a","3b414b","胶鞋","毛线帽 4b4f57","6a7480","钥匙"],
	"下岗后当保安": ["制服","6d7c8c","","2e3542","胶鞋","保安帽 3a4456","2e3542","对讲机"],
	"下岗后跑运输": ["棉马甲","51607a","8a8478","4b4a42","胶鞋","棒球帽 5b5f4a","51607a","毛巾"],
	"建材公司老板": ["西装","3b4358","e9e4da","2d3242","皮鞋","","3b4358","金链 手表"],
	"开连锁饭店的": ["西装","6b2f3a","efe7d8","2b2a30","皮鞋","","6b2f3a","领结 手表"],
	"做煤炭生意的": ["皮夹克","2a2422","8f6d3a","26272d","皮鞋","","2a2422","金链 手表"],
	"开车行的": ["翻领衫","1f4f7a","","d8d0be","运动鞋","","e9e4da","金链 手表 钥匙"]}
const MOM := {
	"自由探索": ["开衫","ab5851","f3e8d9","374960","运动鞋","","ab5851",""],
	"超市收银员": ["翻领衫","c0392f","","343a46","运动鞋","","f0d9a0","胸牌"],
	"会计": ["开衫","8a7fa0","ece7dc","3b3f4c","皮鞋","","8a7fa0","眼镜 钢笔"],
	"护工": ["刷手服","d99aa6","","e3dcd6","运动鞋","","f1e4e2","胸牌 手表"],
	"商场导购": ["西装 裙","3a3f58","f0ece6","3a3f58","高跟鞋","","3a3f58","丝巾 胸牌"],
	"社区网格员": ["棉马甲","c5403a","5d6a7c","3a4150","运动鞋","","c5403a","红袖章 工牌"],
	"药店店员": ["大褂","f1f2ef","8fc0a4","4d5b56","运动鞋","","8fc0a4","胸牌"],
	"保洁员": ["工装","4f8f98","d8d4c8","3e5f68","胶鞋","头巾 4f8f98","e0b83c","袖套 手套"],
	"饭店服务员": ["棉袄","a8322f","","26262c","布鞋","","e2b354","半围裙 胸牌"],
	"菜市场摊贩": ["圆领","7a5c74","","454b45","雨靴","","4c7d4a","围裙 袖套 腰包"],
	"家政阿姨": ["圆领","9fb7a4","","5b5f66","布鞋","","d9826a","围裙"],
	"快递分拣员": ["圆领","4a4f5c","","3a3f49","运动鞋","棒球帽 e07b2a","e07b2a","反光背心 手套"],
	"在自家店里帮忙": ["毛衣","c98a5a","","4d5563","布鞋","","6d7f96","围裙"],
	"开早点摊的": ["衬衫","dfe3e0","","4b4f58","布鞋","头巾 c25b4a","c25b4a","围裙 袖套"],
	"开服装店的": ["连衣裙 裙","3f7f86","","3f7f86","高跟鞋","","e9d9b8","软尺 耳环"],
	"开理发店的": ["圆领","2c2b33","","2c2b33","运动鞋","","6b4a7a","围裙 梳剪 耳环"],
	"小学老师": ["开衫 裙","d9b04f","f3efe4","5f7387","皮鞋","","d9b04f","钢笔"],
	"护士": ["刷手服","a9cfe0","","f0f1ee","运动鞋","护士帽 f2efe8","f2f4f2","胸牌 手表"],
	"公务员": ["西装","4b4f5e","eceae4","3a3d49","皮鞋","","4b4f5e","胸牌"],
	"银行职员": ["西装 裙","27406b","f2f0ea","27406b","高跟鞋","","27406b","丝巾 工牌"],
	"医生": ["大褂","f1f2ef","b9a2c4","45455a","皮鞋","","b9a2c4","听诊器 胸牌"],
	"工程师": ["衬衫","a3b7a8","","414955","运动鞋","安全帽 f2efe8","a3b7a8","工牌 钢笔"],
	"大学老师": ["毛衣 裙","8c4a4f","","4a4440","皮鞋","","8c4a4f","眼镜 项链"],
	"律师": ["西装","26272e","f2f0ea","26272e","高跟鞋","","26272e","项链 手表"],
	"在外地工厂上班": ["工装","6f93b5","e4dfd4","4a5f78","布鞋","头巾 6f93b5","6f93b5","胸牌"],
	"在外地饭店打工": ["棉袄","4f6f58","","2f3338","布鞋","","d8b36a","围裙"],
	"在外地做家政": ["棉马甲","a5688a","d7cfc2","4f5058","运动鞋","","a5688a","袖套"],
	"下岗后摆早点摊": ["棉袄","5d6f8c","","44474c","布鞋","头巾 e6e0d2","ddd6c6","围裙 袖套"],
	"下岗后做钟点工": ["圆领","8a8fa8","","50545c","胶鞋","头巾 7c6a94","7f9a7a","围裙 手套"],
	"下岗后当收银员": ["棉马甲","3f7a6a","c9b8a0","464b55","布鞋","","3f7a6a","胸牌 袖套"],
	"自家公司的会计": ["西装 裙","8f6f86","f3ece4","4a3f4c","高跟鞋","","8f6f86","眼镜 项链 手镯"],
	"在家照顾你": ["开衫","d8a7a0","f4ece0","8a7f86","拖鞋","","d8a7a0","手镯"],
	"开美容院的": ["连衣裙 裙","a83f5f","","a83f5f","高跟鞋","","f0d6c8","项链 耳环 手镯"]}
## 男女一个样的制服。爸妈不干的行当只写在这儿，上面两张表要和 人生档案.gd 里的职业一一对应
const UNIFORMS := {
	"餐饮工服": ["工装","eeeee7","dfe6e1","3f4851","布鞋","棒球帽 e9e6da","8f4638","围裙 胸牌"],
	"宾馆工服": ["西装","374c62","f4f2e8","293440","皮鞋","","d4b86e","胸牌"],
	"警察": DAD["警察"],
	"银行柜员": ["西装","27406b","f2f0ea","283344","皮鞋","","27406b","工牌"],
	"商务外勤": ["西装","334958","eeeee1","293745","皮鞋","","334958","工牌"],
	"公共保安": DAD["保安队长"],
	"单车维护": ["工装","3c857b","d8d4c7","374d4c","工靴","棒球帽 3c857b","e5ba65","胸牌 手套"],
	"便利店店员": ["棉马甲","2f8f8a","eceade","3a4150","运动鞋","","f0c24b","胸牌"],
	"办公室职员": ["衬衫","bdd0da","f1f0e9","344155","皮鞋","","476b82","工牌 钢笔"],
	"游乐场务员": ["翻领衫","287c7e","","3a4150","运动鞋","棒球帽 287c7e","f2bf54","胸牌"],
	"志愿服务员": ["棉马甲","bc4541","e8e3da","3a4150","运动鞋","棒球帽 bc4541","ead3ab","胸牌"],
	"剧场助理": ["圆领","26282e","","26282e","运动鞋","","c9a24a","工牌 对讲机"],
	"车间白衣": ["工装","eef0ee","dfe6ea","e6e9e8","胶鞋","棒球帽 f4f5f3","4f86b8","胸牌 手套"],
	"车间蓝衣": ["工装","3f6390","c9c6bb","34455c","工靴","棒球帽 34506f","e8d23a","胸牌 手套"],
	"车间安全帽": ["工装","6b7a80","c9c6bb","434c55","工靴","安全帽 e8b52c","ee6c22","反光背心 手套"],
	"防静电服": ["工装","8fb3d6","eef2f6","7fa2c6","运动鞋","棒球帽 9dbddc","2f5fa8","胸牌"],
	"电厂工": ["工装","4f6b86","c9c6bb","37485a","工靴","安全帽 f2efe8","e8b52c","胸牌 手套"],
	"电力工": ["工装","2f7a6a","c9c6bb","2a3f45","工靴","安全帽 e8b52c","e8d23a","反光条 手套"],
	"水务工": ["工装","2f7fb0","c9c6bb","2f4152","雨靴","安全帽 f2efe8","e8d23a","反光条 手套"],
	"热力工": ["工装","9a4a35","c9c6bb","3f3b3c","工靴","安全帽 c8352a","e8d23a","胸牌 手套"],
	"燃气工": ["工装","d9a52e","c9c6bb","3a4150","运动鞋","棒球帽 d9a52e","2f5fa8","胸牌 手套"],
	"煤场工": ["工装","3a4a5a","c9c6bb","2f3a46","工靴","安全帽 e9e6da","e8b52c","反光背心 手套"],
	"石料场工": ["工装","4f6478","c9c6bb","3c4656","工靴","安全帽 e8b52c","ee6c22","反光背心 手套"],
	"物业维护服": ["工装","536d82","d1d8df","3a4148","工靴","","bfae65","胸牌 工具腰带"],
	"园林服": ["工装","527b50","d2d9b5","3b5240","胶鞋","棒球帽 597950","f1bc44","围裙 手套"],
	"环卫工": ["工装","d4551a","c9c6bb","bf4a14","胶鞋","棒球帽 d4551a","eef04a","反光条 对讲机"],
	"交警": ["制服","86a9cc","","1f2a40","皮鞋","警帽 eef0ec","bfd02a","反光背心 对讲机"],
	"物流员": ["夹克","e07b2a","2f3238","2b3346","运动鞋","棒球帽 e07b2a","e8d23a","反光背心 手套"],
	"美发工服": ["圆领","413d47","","30343a","运动鞋","","8c5e80","围裙 胸牌"],
	"洗衣工服": ["翻领衫","5e8594","","364454","运动鞋","","d5d5ce","围裙 胸牌"],
	"汽修工服": ["工装","3c596d","c5c0ab","354450","工靴","","d39a45","工具腰带 胸牌"],
	"农工": ["工装","5c7a56","c9c6bb","4a5240","雨靴","","5c7a56","围裙 袖套"],
	"教学助理": ["衬衫","e7e9df","","425368","皮鞋","","759aae","工牌 钢笔"],
	"护理助理": ["刷手服","a9cfe0","","f0f1ee","运动鞋","","a9cfe0","工牌 手表"],
	"消防员": ["工装","d2591f","","b84c1a","工靴","头盔 c4231c","e8d23a","反光条 手套"]}
const ELDERS := [["棉袄","4a5568","","3b3f47","布鞋","毛线帽 5a5f68","2f3744","老花镜"], ["棉袄","7a4a5c","","45424a","布鞋","","c9a15a","手镯"]]
const HAIR_DAD := [["碎发","寸头"], ["寸头","背头"], ["偏分","碎发"], ["偏分","背头"]]
const HAIR_MOM := [["麻花辫","长直发","马尾"], ["卷发","大波浪","短发"], ["波波头","长直发","低髻"], ["低髻","丸子头","短发"]]
## 晒太阳、出力气的活
const OUTDOOR := ["建筑","工地","搬家","装修","外卖","货车","运输","煤矿","电工","菜市场","早点","修车","保洁"]
const ROUGH := ["建筑","工地","搬家","装修","煤矿","修车","卖羊肉"]

## 档案里这家的爸爸(0)、妈妈(1)、爷爷(2)、奶奶(3) 现在的样子
static func of(st: Dictionary, who: int, age := 0.0, bare := false) -> Dictionary:
	var years := int(age / 3) * 3  # 三年变一回样，不用天天重做模型
	var l := _of(st, who, years)
	if bare: l.hat = ""  # 抱孩子、进产房时摘了帽子
	return l

static func _of(st: Dictionary, who: int, years: int) -> Dictionary:
	if who >= 2: return look(who, "", mini(st.wealth, 1), Place.traits_of(st)[who - 2], st.kin[who - 2] + 27 + years, st.seed)
	return look(who, st.fjob if who == 0 else st.mjob, st.wealth, Place.traits_of(st)[who], st.kin[who] + years, st.seed)

static func look(who: int, job: String, wealth: int, temper: int, age: int, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, who, "模样"])
	var woman := who % 2 == 1
	var elder := who >= 2
	var table: Dictionary = MOM if woman else DAD
	var row: Array = ELDERS[who - 2] if elder else UNIFORMS.get(job, table.get(job, table["工厂工人" if not woman else "会计"]))
	var gear: Array = Array(row[7].split(" ", false))
	var hat: PackedStringArray = row[5].split(" ", false)
	var top: String = row[0].get_slice(" ", 0)
	var sunny := OUTDOOR.any(func(w): return job.contains(w))
	var rough := ROUGH.any(func(w): return job.contains(w))
	var d := {"who":who, "job":job, "wealth":wealth, "temper":temper, "age":age, "seed":seed_value, "woman":woman, "top":top}
	# 同一个行当，每家的颜色深浅也不完全一样；手头紧的衣服洗得发白，宽裕的颜色正
	var shade := rng.randf_range(-.05, .05)
	var dye := func(hex: String) -> Color:
		var c := Color(hex if hex else WHITE)
		c = c.lightened(shade) if shade > 0 else c.darkened(-shade)
		return c.lerp(Color("a5a196"), .2) if wealth == 0 else (c if wealth == 1 else Color.from_hsv(c.h, minf(1, c.s * 1.12), c.v))
	d.color = dye.call(row[1])
	d.inner = dye.call(row[2])
	d.pants = dye.call(row[3])
	d.trim = dye.call(row[6])
	d.skirt = d.color.darkened(.03) if top == "连衣裙" else d.pants
	d.accent = [Color("d8708a"), Color("d8502f"), Color("3f6fa8"), Color("4a8f86")][temper]
	d.hat = hat[0] if hat else ""
	d.hat_color = Color(hat[1]) if hat else Color.WHITE
	# 身量
	d.build = rng.randf_range(.93, 1.05)
	d.belly = 0.0
	if not woman and (wealth == 2 or job.contains("饭") or job.contains("羊肉") or job.contains("司机") or job.contains("出租")): d.belly = rng.randf_range(.02, .055)
	if rough and not woman: d.build += .06
	if age > 45:
		d.build += .03
		d.belly += .012
	d.height = rng.randf_range(.9, .965) if woman else rng.randf_range(.97, 1.045)
	if elder: d.height -= .04
	d.shoulder = (.188 if woman else .218) * lerpf(1, d.build, .8)
	d.jaw = rng.randf_range(.84, .95) if woman else rng.randf_range(.97, 1.1)
	d.nose = rng.randf_range(.8, 1.0) if woman else rng.randf_range(1.0, 1.3)
	# 肤色、头发
	d.skin = Color("f3c6a2").lerp(Color("dda27c"), rng.randf() * .55 + (0.0 if woman else .12))
	if sunny: d.skin = d.skin.lerp(Color("b2744e"), .42)
	if elder: d.skin = d.skin.lerp(Color("c99473"), .2)
	d.hair = Color(["2b2326", "35261f", "231f25", "3d2c24"][rng.randi_range(0, 3)])
	if woman and wealth == 2 and temper == 1: d.hair = Color("6b4029")  # 烫过染过
	var grey := smoothstep(42, 72, age + (4 if job.begins_with("下岗") or rough else 0))
	d.hair = d.hair.lerp(Color("d3cfc8"), grey * .85)
	d.style = _pick(rng, (HAIR_MOM if woman else HAIR_DAD)[temper])
	if woman and age > 55: d.style = "卷发" if temper < 2 else "短发"
	if not woman and (age > 58 or (wealth == 2 and temper != 2 and age > 36 and rng.randf() < .5)): d.style = "秃顶"
	if d.hat != "" and woman and d.style in ["卷发","丸子头","大波浪","马尾"]: d.style = "低髻"
	d.beard = ""
	if not woman:
		if elder: d.beard = "山羊胡"
		elif rough or (wealth == 0 and temper != 3): d.beard = "胡茬"
		elif job in ["开小饭馆的","开连锁饭店的","做煤炭生意的","卖羊肉的"]: d.beard = "八字胡"
	d.tired = wealth == 0 and not elder
	# 性子留下的小物件
	if temper == 2 and not "眼镜" in gear and not elder and (wealth or rng.randf() < .5): gear.append("眼镜")
	if temper == 0 and woman: gear.append("发卡")
	if temper == 0 and not woman and top in ["西装","夹克","开衫"]: gear.append("胸花")
	if temper == 3 and wealth and top == "西装" and not woman and not "金链" in gear and not "领结" in gear: gear.append("领带")
	if temper == 2 and top == "衬衫" and not "钢笔" in gear and not "围裙" in gear: gear.append("钢笔")
	# 家境留下的
	if wealth == 2:
		if not "手表" in gear: gear.append("手表")
		if woman and not "耳环" in gear: gear.append("耳环")
		if woman and not "项链" in gear and not "丝巾" in gear: gear.append("项链")
	elif wealth == 0:
		gear = gear.filter(func(g): return not g in ["手表","项链","金链","手镯"])
	if "半围裙" in gear: gear[gear.find("半围裙")] = "围裙"
	if "胸牌" in gear and "围裙" in gear: gear.erase("胸牌")
	d.gear = gear
	# 袖子
	d.sleeve = d.inner if top == "棉马甲" else d.color
	d.sleeves = "长"
	if top in ["短袖衬衫","刷手服","翻领衫"] or (top == "圆领" and not "袖套" in gear): d.sleeves = "短"
	elif top == "衬衫" and temper != 3 and not "袖套" in gear or (top == "工装" and temper == 1): d.sleeves = "挽"
	if top == "连衣裙": d.sleeves = "短" if temper == 1 else "长"
	d.cuff = d.inner if top == "西装" else (d.sleeve.darkened(.2) if top != "衬衫" else d.sleeve.lightened(.06))
	# 裤子和鞋
	d.legs = "直筒"
	if row[0].ends_with("裙"): d.legs = "裙"
	elif row[4] in ["雨靴","运动鞋","工靴"] and top != "大褂": d.legs = "收腿"
	elif woman and wealth == 2: d.legs = "阔腿"
	d.knees = ""
	if wealth == 0 and d.legs != "裙" and top in ["工装","圆领","棉马甲","夹克"]: d.knees = "补丁"
	elif "工具腰带" in gear: d.knees = "护膝"
	d.shoes = row[4]
	if wealth == 0 and d.shoes == "皮鞋" : d.shoes = "布鞋"
	if wealth == 2 and d.shoes in ["布鞋","胶鞋"]: d.shoes = "运动鞋"
	match d.shoes:
		"皮鞋": d.shoe_color = Color("2a2322") if temper != 1 else Color("5a3826")
		"运动鞋": d.shoe_color = [Color("e2ddd2"), Color("3a4a66"), Color("6d737c"), Color("dfe3e6")][temper]
		"胶鞋": d.shoe_color = Color("5d6a48")
		"工靴": d.shoe_color = Color("8a6238")
		"雨靴": d.shoe_color = Color("2b3035") if not woman else Color("3f6a5c")
		"布鞋": d.shoe_color = Color("2b2a2e") if not woman else d.accent.darkened(.35)
		"高跟鞋": d.shoe_color = Color("26242a") if temper != 1 else Color("a8322f")
		_: d.shoe_color = d.accent.lightened(.25)
	return d

static func _pick(rng: RandomNumberGenerator, list: Array) -> Variant: return list[rng.randi_range(0, list.size() - 1)]
