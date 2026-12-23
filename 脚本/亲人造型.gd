extends "res://脚本/人物造型.gd"
## 大人的精细模型：爸妈和爷爷奶奶用。关节位置和旅人一致，所以抱孩子、下蹲、数落这些动作都能共用。
## 穿什么、长什么样由 父母造型.gd 给的 look 决定。面朝 -Z，原点在脚底；φ 是绕身体的角度，0 在正前方，往 +X 转。

func _init(l := {}) -> void:
	super()
	if l: fit(l)

# ───────── 衣服 ─────────

func collar(c: Color, tip := .05, off := .012, open := .012) -> void:
	for side in [-1, 1]:
		var rows := []
		for j in 6:
			var h := j / 5.0
			var line := PackedVector3Array()
			for i in 17:
				var u := i / 16.0
				var near := 1 - (u if side > 0 else 1 - u)  # 1 在前面
				var k := smoothstep(.6, 1.0, near)
				var phi: float = lerpf(open / .06, PI, u) if side > 0 else lerpf(PI, TAU - open / .06, u)
				var low := lerpf(1.369, 1.360, near) - tip * k
				var high := 1.414 - .022 * near
				# 领子中间拱起来，翻下来的边搭在肩上
				line.append(proud(trunk, phi + side * .22 * k * (1 - h), lerpf(low, high, h), lerpf(minf(off + .002, .015), .010, h) + (.005 if off > .01 else .003) * sin(h * PI)))
			rows.append(line)
		sheet(rows, c, CLOTH)

## 圆领、毛衣领口的一圈
func neckline(c: Color, y := 1.372, thick := .009) -> void:
	var ring := []
	for i in 33: ring.append(spot(trunk, PI + i * TAU / 32, y - .014 * maxf(0, -cos(i * TAU / 32)), .004))
	seam(ring, thick, c, CLOTH)

func necktie(c: Color, low := .98) -> void:
	tag(0, 1.352, .034, .032, .02, c.darkened(.12))
	panel(low, 1.34, func(y): return .013 + .015 * smoothstep(1.32, low + .05, y) - .026 * smoothstep(low + .035, low, y), .015, c)
	for i in 5: seam([front(-.02, 1.03 + i * .055, .018), front(.018, 1.055 + i * .055, .018)], .0025, c.lightened(.35))

## 敞开的外套：领口往下到 stop 是翻领
func open_coat(c: Color, y0: float, stop: float, lapel: float, wide := .02, mat := CLOTH) -> void:
	var gap := func(y): return maxf(wide * smoothstep(1.0, .8, y), lerpf(.004, .062, smoothstep(stop, 1.36, y)))
	shell(trunk, y0, 1.386, .016, c, mat, gap)
	for side in [-1, 1]:
		var rows := []
		for y in steps(stop, 1.375, .02):
			var g: float = gap.call(y)
			var u := smoothstep(stop, 1.3, y) * smoothstep(1.42, 1.33, y)
			var a := front(side * g, y, .021)
			var b := front(side * (g + lapel * u + .003), y, .026)
			rows.append(PackedVector3Array([a, a.lerp(b, .5), b]) if side > 0 else PackedVector3Array([b, a.lerp(b, .5), a]))
		sheet(rows, c.lightened(.06), mat)
		seam([front(side * (gap.call(1.3) + lapel * .55), 1.3, .028), front(side * (gap.call(1.315) + lapel + .006), 1.315, .028)], .003, c.darkened(.3))
	collar(c.lightened(.04), .0, .020, .05)

func shirt(c: Color, y0 := .93, placket := true) -> void:
	shell(trunk, y0, 1.39, .006, c, CLOTH)
	collar(c.lightened(.05), .05, .006 if look.top == "西装" else .012)
	if placket:
		panel(y0, 1.36, func(_y): return .013, .009, c.lightened(.04))
		buttons(y0 + .04, 1.33, 6, .011, c.darkened(.45) if c.v > .6 else WHITE)

func belt(c := BLACK) -> void:
	shell(trunk, .915, .943, .011, c, GLOSS)
	tag(0, .929, .042, .032, .016, STEEL if look.wealth < 2 else GOLD, GLOSS)

func garment() -> void:
	var c: Color = look.color
	var inner: Color = look.inner
	var pants: Color = look.pants
	var dark := c.darkened(.22)
	shell(trunk, .655, .945, .002, pants, CLOTH, Callable(), 28, .018)
	loft([[1.3, .06, .06, 0], [1.36, .06, .06, 0], [1.40, .047 if look.woman else .058, .050 if look.woman else .058, .002], [1.425, .043 if look.woman else .054, .046 if look.woman else .054, .002]], look.skin, SKIN, 16, .03)
	match look.top:
		"衬衫", "短袖衬衫":
			shirt(c)
			belt(Color("4a2f24") if look.wealth else BLACK)
			tag(-.095, 1.19, .07, .075, .01, c.lightened(.06))
			seam([front(-.13, 1.222, .013), front(-.06, 1.222, .013)], .002, dark)
		"制服":
			shirt(c)
			belt()
			for side in [-1, 1]:
				pocket(side * .1, 1.18, .072, .072, .01, c)
				# 肩章顺着肩线斜着
				for k in 3:
					var epaulet := []
					for x in ([.112, .135, .158, .180, .194] if k == 0 else [.150 + k * .016, .158 + k * .016]):
						var y := ridge(x) + (.013 if k == 0 else .0155)
						epaulet.append(PackedVector3Array([Vector3(side * x, y - .006, -.030), Vector3(side * x, y, -.024), Vector3(side * x, y, .024), Vector3(side * x, y - .006, .030)]))
					sheet(epaulet, look.trim if k == 0 else GOLD if look.job == "警察" else STEEL, CLOTH if k == 0 else GLOSS)
			tag(.1, 1.245, .05, .015, .014, STEEL, GLOSS)
			tag(-.1, 1.245, .055, .014, .014, look.trim)
		"夹克", "工装", "皮夹克":
			var mat := GLOSS if look.top == "皮夹克" else CLOTH
			shell(trunk, .93, 1.385, .005, inner, CLOTH)
			if look.top == "工装": collar(inner.lightened(.05), .03, .006)
			else: neckline(inner.darkened(.12), 1.378, .006)
			open_coat(c, .8, 1.24, .034, .004, mat)
			hem(.79, .021, dark, .04)
			seam([front(0, .8, .026), front(0, .95, .025), front(0, 1.1, .025), front(0, 1.235, .025)], .0045, STEEL, GLOSS)
			if look.top == "工装":
				for side in [-1, 1]:
					pocket(side * .11, 1.17, .08, .082, .018, c)
					pocket(side * .11, .91, .1, .1, .018, c)
			else:
				for side in [-1, 1]:
					seam([front(side * .085, .87, .022), front(side * .135, .97, .02)], .006, dark, mat)
					seam([front(side * .02, 1.215, .02), front(side * .12, 1.225, .019), front(side * .18, 1.21, .019)], .003, dark, mat)
			tag(0, 1.21, .3, .008, .019, dark, CLOTH, true)
		"西装":
			shirt(inner, .93)
			belt()
			open_coat(c, .75, 1.07, .042, .035)
			buttons(1.0, 1.055, 2, .023, c.darkened(.4), .012)
			for side in [-1, 1]:
				tag(side * .115, .905, .1, .035, .021, c.lightened(.05))
			tag(-.105, 1.2, .065, .013, .02, c.lightened(.08))
			if look.temper == 3: tag(-.105, 1.214, .045, .022, .021, WHITE)
		"圆领":
			shell(trunk, .82, 1.385, .009, c, CLOTH)
			hem(.812, .012, dark)
			neckline(dark)
		"毛衣":
			shell(trunk, .84, 1.385, .013, c, CLOTH)
			hem(.822, .017, dark, .04)
			neckline(dark, 1.374, .013)
			for x in [-.1, -.035, .035, .1]:  # 麻花针
				for i in 13: ell(front(x + .007 * (i % 2 * 2 - 1), .885 + i * .031, .013), Vector3(.012, .02, .006), 8, 5, CLOTH, c.lightened(.07))
		"开衫":
			shell(trunk, .84, 1.385, .006, inner, CLOTH)
			hem(.832, .009, inner.darkened(.12))
			neckline(inner.darkened(.12))
			var gap := func(y): return .02 + .034 * smoothstep(1.02, 1.34, y) + .03 * smoothstep(.98, .78, y)
			shell(trunk, .77, 1.38, .016, c, CLOTH, gap)
			for side in [-1, 1]:
				var edge := []
				for y in steps(.77, 1.36, .035): edge.append(front(side * (gap.call(y) + .004), y, .019))
				seam(edge, .008, dark, CLOTH)
				tag(side * .115, .87, .08, .075, .02, c.lightened(.06))
			buttons(.93, 1.1, 3, .024, WHITE, .035)
		"翻领衫":
			shell(trunk, .83, 1.385, .009, c, CLOTH)
			hem(.822, .012, dark)
			collar(look.trim, .034, .016)
			panel(1.24, 1.36, func(_y): return .014, .013, look.trim)
			buttons(1.26, 1.33, 3, .016, WHITE)
			tag(-.1, 1.21, .036, .026, .013, look.trim)
		"卫衣":
			shell(trunk, .84, 1.385, .015, c, CLOTH)
			hem(.82, .02, dark, .04)
			panel(.865, .99, func(y): return .115 - .04 * smoothstep(.9, .99, y), .02, c.darkened(.09))
			for side in [-1, 1]:
				seam([front(side * .04, 1.352, .024), front(side * .043, 1.29, .021), front(side * .038, 1.215, .02)], .0042, WHITE, CLOTH)
			form([[1.33, .11, .1, .03], [1.36, .135, .12, .04], [1.4, .125, .115, .045], [1.41, .085, .075, .03]], dark, 24)
		"大褂":
			shell(trunk, .9, 1.385, .006, inner, CLOTH)
			collar(inner.lightened(.06), .036, .006)
			var tails := [[.5, .235, .19, 0], [.62, .222, .175, 0], [.76, .205, .15, 0], [.86, .198 * look.build, .14 * look.build + look.belly * .5, -look.belly * .5]]
			shell(tails, .5, .86, .002, c, CLOTH, func(y): return .012 + .05 * smoothstep(.8, .5, y))
			open_coat(c, .84, 1.13, .04, .008)
			buttons(.88, 1.1, 4, .022, c.darkened(.25), .016)
			for side in [-1, 1]: pocket(side * .12, .885, .095, .1, .02, c)
			pocket(-.1, 1.17, .066, .066, .02, c)
			seam([front(-.115, 1.17, .028), front(-.115, 1.225, .028)], .004, Color("2c4f9a"), GLOSS)
			seam([front(-.1, 1.17, .028), front(-.1, 1.22, .028)], .004, Color("b83a34"), GLOSS)
		"刷手服":
			shell(trunk, .79, 1.375, .012, c, CLOTH)
			hem(.782, .015, dark)
			panel(1.26, 1.385, func(y): return .004 + .046 * smoothstep(1.26, 1.37, y), .0175, look.skin, SKIN)
			for side in [-1, 1]:
				seam([front(0, 1.255, .018), front(side * .028, 1.31, .019), front(side * .05, 1.37, .019), spot(trunk, side * 1.6, 1.392, .012)], .007, look.trim, CLOTH)
				pocket(side * .1, .87, .085, .085, .014, c)
			pocket(-.095, 1.17, .064, .064, .013, c)
		"棉马甲":
			shell(trunk, .84, 1.385, .008, inner, CLOTH)
			collar(inner.darkened(.1), .02, .016)
			var puff := trunk.duplicate(true)
			shell(puff, .8, 1.33, .022, c, CLOTH, func(_y): return .012)
			for i in 6:
				var ring := []
				for k in 25: ring.append(spot(puff, lerpf(.08, TAU - .08, k / 24.0), .835 + i * .092, .022))
				seam(ring, .008, c.darkened(.1), CLOTH)
			for side in [-1, 1]: tag(side * .115, .91, .07, .07, .029, c.lightened(.06))
		"棉袄":  # 对襟盘扣
			shell(trunk, .78, 1.385, .018, c, CLOTH)
			hem(.77, .023, dark)
			form([[1.36, .1, .09, 0], [1.375, .085, .083, 0], [1.415, .073, .074, 0], [1.42, .06, .06, 0]], dark, 20)
			seam([front(0, .79, .02), front(0, 1.0, .02), front(0, 1.2, .02), front(0, 1.35, .02)], .004, dark)
			for i in 5:
				var y := .86 + i * .11
				seam([front(-.045, y, .021), front(.045, y, .021)], .0045, look.trim, CLOTH)
				ell(front(0, y, .024), Vector3(.009, .009, .007), 8, 5, CLOTH, look.trim)
		"连衣裙":
			shell(trunk, .72, 1.36, .008, c, CLOTH)
			panel(1.28, 1.385, func(y): return .02 + .04 * smoothstep(1.28, 1.37, y), .0125, look.skin, SKIN)
			for side in [-1, 1]: seam([front(0, 1.275, .012), front(side * .024, 1.285, .012), front(side * .055, 1.345, .011), spot(trunk, side * 1.6, 1.38, .01)], .006, look.trim, CLOTH)
			shell(trunk, .955, .985, .013, look.trim, CLOTH)
			ell(front(-.08, .968, .016), Vector3(.028, .018, .01), 10, 6, CLOTH, look.trim.darkened(.1))
			if look.temper == 0:
				for i in 34: ell(spot(trunk, i * 2.4, .76 + fmod(i * .137, .5), .009), Vector3(.009, .009, .004), 7, 4, CLOTH, look.trim.lightened(.2))
	for g in look.gear: _wear(g)
	if look.wealth == 0 and look.top in ["工装", "夹克", "圆领"]:  # 补过的衣裳
		tag(.12, .985, .055, .05, .022, c.lerp(Color("8a8577"), .4))
		for i in 4: seam([front(.092, .97 + i * .011, .025), front(.099, .97 + i * .011, .025)], .0015, WHITE)

func _wear(g: String) -> void:
	var t: Color = look.trim
	match g:
		"围裙", "皮围裙":
			var mat := GLOSS if g == "皮围裙" else CLOTH
			panel(1.02, 1.27, func(y): return .115 - .035 * smoothstep(1.1, 1.27, y), .028, t, mat)
			var skirt := [[.52, .2, .165, -.02], [.7, .2, .15, -.01], [.86, .2, .14 + look.belly, -.005], [1.03, .195, .128 + look.belly, -.002]]
			panel(.52, 1.03, func(_y): return .155, .012, t, mat, false, skirt)
			for side in [-1, 1]:
				seam([front(side * .075, 1.262, .03), front(side * .072, 1.33, .026), spot(trunk, side * 1.5, 1.385, .02), spot(trunk, PI, 1.39, .02)], .008, t.darkened(.2), CLOTH)
			var tie := []
			for i in 15: tie.append(spot(trunk, lerpf(.95, TAU - .95, i / 14.0), 1.0, .025))
			seam(tie, .008, t.darkened(.2), CLOTH)
			for side in [-1, 1]: ell(spot(trunk, PI + side * .16, .995, .03), Vector3(.03, .018, .012), 10, 6, CLOTH, t.darkened(.2))
			tag(0, .845, .17, .1, .017, t.darkened(.1), mat, false, skirt)
		"反光背心":
			shell(trunk, .82, 1.36, .027, t, CLOTH, func(y): return .006 + .06 * smoothstep(1.12, 1.35, y))
			for y in [.9, 1.05]:
				shell(trunk, y, y + .042, .03, Color("dfe4e2"), GLOSS, func(_y): return .008)
			for side in [-1, 1]:
				for back in [false, true]: strap(side * .115, .03, 1.09, 1.33, .03, Color("dfe4e2"), GLOSS, back)
		"工牌":
			for side in [-1, 1]: seam([spot(trunk, side * 1.4, 1.378, .02), front(side * .07, 1.29, .032), front(side * .03, 1.18, .032), front(0, 1.12, .032)], .004, look.accent, CLOTH)
			tag(0, 1.075, .062, .085, .034, WHITE, GLOSS)
			tag(-.012, 1.085, .026, .034, .037, look.accent.lightened(.3))
			tag(0, 1.05, .046, .006, .037, INK)
		"胸牌":
			tag(.095, 1.225, .062, .024, .03, GOLD if look.wealth else WHITE, GLOSS)
			tag(.095, 1.225, .044, .006, .033, INK)
		"听诊器":
			for side in [-1, 1]: seam([spot(trunk, side * 2.4, 1.392, .024), spot(trunk, side * 1.5, 1.382, .026), front(side * .075, 1.29, .034), front(side * .04, 1.17, .034), front(0, 1.12, .034)], .0055, Color("2d3d52"), GLOSS)
			seam([front(0, 1.12, .034), front(.03, 1.05, .034), front(.07, 1.02, .034)], .0055, Color("2d3d52"), GLOSS)
			ell(front(.078, 1.012, .036), Vector3(.02, .02, .008), 14, 6, CHROME, STEEL)
		"领带": necktie(look.trim if look.top == "制服" else look.accent)
		"领结":
			for side in [-1, 1]: ell(front(side * .022, 1.355, .024), Vector3(.02, .014, .009), 10, 6, CLOTH, look.accent)
			ell(front(0, 1.355, .028), Vector3(.008, .009, .008), 8, 5, CLOTH, look.accent.darkened(.2))
		"丝巾":
			var ring := []
			for i in 21: ring.append(spot(trunk, PI + i * TAU / 20, 1.388 + .012 * cos(i * TAU / 20), .012))
			seam(ring, .014, look.accent, CLOTH)
			for side in [-1, 1]: lock_cloth([front(0, 1.365, .024), front(side * .035, 1.325, .032), front(side * .05, 1.28, .03)], look.accent.lightened(.08))
			ell(front(0, 1.368, .026), Vector3(.017, .016, .013), 10, 6, CLOTH, look.accent.darkened(.12))
		"毛巾":
			for side in [-1, 1]:
				strap(side * .088, .05, 1.1, 1.345, .034, WHITE)
				for k in 2: strap(side * .088, .051, 1.115 + k * .022, 1.123 + k * .022, .0355, Color("5a8fc0"))
			shell(trunk, 1.335, 1.4, .03, WHITE, CLOTH, func(_y): return .066)
		"软尺":
			for side in [-1, 1]:
				seam([spot(trunk, PI, 1.392, .02), spot(trunk, side * 1.6, 1.38, .026), front(side * .078, 1.28, .034), front(side * .075, 1.15, .032), front(side * .08, 1.02 + side * .04, .032)], .0065, Color("efcf45"), GLOSS)
		"腰包":
			shell(trunk, .9, .925, .026, BLACK, CLOTH)
			ell(front(.03, .895, .045), Vector3(.095, .052, .036), 16, 9, CLOTH, look.accent.darkened(.45))
			seam([front(-.05, .915, .074), front(.03, .92, .083), front(.11, .915, .07)], .003, STEEL, GLOSS)
		"工具腰带":
			shell(trunk, .895, .93, .026, Color("6d4a2c"), GLOSS)
			for side in [-1, 1]: ell(spot(trunk, side * 1.15, .865, .035), Vector3(.034, .06, .045), 12, 8, GLOSS, Color("7d5836"))
			tube(spot(trunk, 1.15, .88, .045), spot(trunk, 1.15, .98, .045), .011, .011, 8, GLOSS, Color("d84a2c"), true)
			tube(spot(trunk, 1.4, .88, .045), spot(trunk, 1.4, .965, .045), .008, .008, 8, METAL, STEEL, true)
			tube(spot(trunk, -1.15, .88, .045), spot(trunk, -1.15, .975, .045), .01, .01, 8, GLOSS, Color("e8b52c"), true)
		"对讲机":
			var at := front(-.13, 1.17, .034)
			box(at.x - .018, at.y - .04, at.z - .012, at.x + .018, at.y + .035, at.z + .012, GLOSS, BLACK)
			tube(at + Vector3(.01, .035, 0), at + Vector3(.01, .085, 0), .004, .003, 6, GLOSS, BLACK, true)
		"钥匙":
			ell(spot(trunk, -.95, .915, .024), Vector3(.012, .012, .006), 10, 5, CHROME, STEEL)
			for i in 4: tube(spot(trunk, -.95, .91, .028), spot(trunk, -1.0 + i * .05, .855, .03), .003, .005, 5, GLOSS, GOLD if i % 2 else STEEL, true)
		"梳剪":
			box(-.115, .86, -.205, -.095, .955, -.195, GLOSS, BLACK)
			for side in [-1, 1]:
				tube(Vector3(-.065, .87, -.2), Vector3(-.065 + side * .012, .95, -.2), .003, .003, 5, CHROME, STEEL)
				ell(Vector3(-.065 + side * .014, .962, -.2), Vector3(.009, .012, .004), 10, 5, GLOSS, Color("c23a30"))
		"金链":
			for i in 19:
				var x := (i - 9) * .0085
				ell(front(x, 1.27 + x * x * 13, .024), Vector3(.0075, .0075, .006), 8, 5, METAL, GOLD)
		"项链":
			for i in 21:
				var x := (i - 10) * .0062
				ell(front(x, 1.318 + x * x * 13, .014), Vector3.ONE * .0048, 8, 5, GLOSS, Color("f3ead8") if look.wealth == 2 else STEEL)
		"胸花":
			for i in 6: ell(front(-.115 + .011 * cos(i * TAU / 6), 1.245 + .011 * sin(i * TAU / 6), .03), Vector3(.009, .009, .006), 8, 5, CLOTH, look.accent.lightened(.15))
			ell(front(-.115, 1.245, .036), Vector3(.006, .006, .005), 8, 5, CLOTH, GOLD)
		"钢笔":
			for k in 2: seam([front(-.115 + k * .016, 1.185, .026), front(-.115 + k * .016, 1.235, .026)], .0038, [Color("1d2d55"), GOLD][k], GLOSS)
		"老花镜":  # 挂在胸口
			for side in [-1, 1]: seam([front(side * .062, 1.35, .02), front(side * .04, 1.22, .024)], .0022, GOLD, GLOSS)
			for side in [-1, 1]:
				var rim := []
				for i in 13: rim.append(front(side * .03 + .022 * cos(i * TAU / 12), 1.195 + .017 * sin(i * TAU / 12), .028))
				seam(rim, .0025, GOLD, GLOSS)
		"围巾":
			loft([[1.335, .13, .12, 0], [1.36, .128, .12, 0], [1.39, .105, .105, 0], [1.415, .072, .074, 0]], look.accent, CLOTH, 24, .012)
			panel(1.08, 1.35, func(_y): return .036, .032, look.accent.darkened(.08))
			for i in 7: tube(front((i - 3) * .011, 1.085, .034), front((i - 3) * .011, 1.05, .036), .004, .003, 5, CLOTH, look.accent)

# ───────── 胳膊、腿、鞋 ─────────

func _unit(rows: Array, w: float) -> Array: return rows.map(func(r): return [r[0], r[1] / w, r[1] / w, 0])

## 半截或整截袖子。局部 Y 正方向指向手腕
func arm(lower: bool) -> void:
	var c: Color = look.sleeve
	var b: float = look.build * (.88 if look.woman else 1.0)
	var fat := func(rows: Array) -> Array: return rows.map(func(r): return [r[0], r[1] * b])
	var w := LOWER if lower else UPPER
	if not lower:
		var bare: bool = look.sleeves == "短"
		if bare: loft(_unit(fat.call([[0, .054], [.2, .053], [.3775, .049], [.45, .042], [.5, .022], [.51, .001]]), w), look.skin, SKIN, 18, .05)
		wear = 2
		loft(_unit(fat.call([[-.49, .001], [-.482, .024], [-.455, .043], [-.41, .057], [-.35, .063], [-.2, .063], [.05, .063], [.16, .068]] if bare else
			[[-.49, .001], [-.482, .024], [-.455, .043], [-.41, .057], [-.35, .062], [-.2, .062], [.1, .058], [.3775, .054], [.46, .046], [.51, .024], [.52, .001]]), w), c, CLOTH, 20, .035)
		wear = 0
		if bare: loft(_unit(fat.call([[.13, .067], [.17, .068]]), w), c.darkened(.2), CLOTH, 20, .02)
		if "红袖章" in look.gear:
			loft(_unit([[-.18, .074 * b], [.14, .07 * b]], w), Color("cc2f28"), CLOTH, 20, .08)
			for y in [-.18, .12]: loft(_unit([[y, .076 * b], [y + .03, .076 * b]], w), GOLD, CLOTH, 20, .03)
		return
	loft(_unit(fat.call([[-.52, .001], [-.51, .022], [-.45, .042], [-.36, .05], [-.1, .048], [.2, .04], [.42, .034], [.5, .033]]), w), look.skin, SKIN, 18, .05)
	if look.sleeves == "长":
		wear = 3
		loft(_unit(fat.call([[-.525, .001], [-.515, .025], [-.46, .047], [-.36, .055], [-.1, .053], [.12, .048], [.3, .0465], [.4, .046]]), w), c, CLOTH, 20, .035)
		wear = 0
		loft(_unit(fat.call([[.29, .049], [.4, .047]]), w), look.cuff, CLOTH, 20, .05)
		if "袖套" in look.gear:
			loft(_unit(fat.call([[-.42, .054], [-.38, .063], [-.1, .064], [.25, .058], [.36, .051]]), w), look.trim.darkened(.1), CLOTH, 20, .04)
			for y in [-.43, .34]: loft(_unit(fat.call([[y, .056], [y + .035, .056]]), w), look.trim.darkened(.35), CLOTH, 20, .03)
	elif look.sleeves == "挽":
		loft(_unit(fat.call([[-.525, .001], [-.515, .025], [-.46, .048], [-.36, .056], [-.2, .056]]), w), c, CLOTH, 20, .04)
		loft(_unit(fat.call([[-.23, .059], [-.17, .061], [-.12, .059]]), w), look.cuff, CLOTH, 20, .03)

func palm(side: int) -> void:
	push(Transform3D(Basis.from_scale(Vector3.ONE * (.82 if look.woman else .94)), Vector3(0, .004, 0)))
	hand(side, look.skin if not "手套" in look.gear else Color("d8d2c0"))
	pop()
	if side < 0 and "手表" in look.gear:
		tube(Vector3(0, .042, 0), Vector3(0, .062, 0), .038, .04, 16, GLOSS, Color("4a3426") if look.wealth < 2 else GOLD)
		tube(Vector3(-.036, .052, 0), Vector3(-.044, .052, 0), .015, .014, 14, GLOSS, GOLD if look.wealth == 2 else STEEL, true)
		tube(Vector3(-.0445, .052, 0), Vector3(-.0452, .052, 0), .011, .011, 14, GLOSS, WHITE, true)
	if side > 0 and "手镯" in look.gear:
		tube(Vector3(0, .046, 0), Vector3(0, .056, 0), .039, .04, 18, GLOSS, Color("6fae86") if look.wealth < 2 else GOLD)

func thigh() -> void:
	var b: float = lerpf(1, look.build, .7)
	var c: Color = look.pants
	var hip: float = at_y(trunk, .82).x - .109  # 大腿根不能比胯还宽，不然会戳出衣摆
	if look.legs == "裙":
		c = look.skin.lerp(Color("5a4742"), .28)  # 丝袜
		loft([[-.46, .03, .034, 0], [-.42, .05, .053, 0], [-.3, .062, .066, 0], [.02, minf(.078, hip), .085, 0]], c, SKIN, 18, .05)
		return
	wear = 6
	loft([[-.468, .012, .014, 0], [-.45, .044 * b, .048 * b, 0], [-.4, .062 * b, .066 * b, 0], [-.3, .067 * b, .074 * b, -.002], [-.12, minf(.084 * b, hip + .003), .093 * b, -.002], [-.02, hip, .098 * b, 0], [.03, hip * .82, .082 * b, 0], [.07, hip * .45, .046 * b, 0]], c, CLOTH, 22, .03)
	wear = 0
	if look.knees != "":
		var leg := [[-.45, .06 * b, .066 * b, 0], [-.3, .069 * b, .075 * b, 0], [-.2, .076 * b, .084 * b, 0]]
		tag(0, -.345, .072, .09, .005, c.lerp(Color("9a927e"), .45) if look.knees == "补丁" else BLACK, CLOTH if look.knees == "补丁" else GLOSS, false, leg)

## 站着时裙子是整幅的，挂在身上；蹲下时换成跟着两条大腿走的两片
func skirt(split: bool) -> void:
	var c: Color = look.skirt
	var rows := [[-.37, .09, .1, 0], [-.3, .093, .104, 0], [-.12, .1, .114, 0], [.03, .095, .12, 0]]
	if not split:
		var hip := at_y(trunk, .8)
		rows = [[.44, hip.x * 1.2, hip.y * 1.36, 0], [.56, hip.x * 1.13, hip.y * 1.24, 0], [.7, hip.x * 1.05, hip.y * 1.1, 0]]
		for y in [.8, .88, .96]:
			var q := at_y(trunk, y)
			rows.append([y, q.x + .005, q.y + .005, q.z])
	var out := []
	for y in steps(rows[0][0], rows[-1][0], .03):
		var line := PackedVector3Array()
		for i in 60: line.append(spot(rows, i * TAU / 60, y, 0.0 if split else .006 * sin(i * TAU / 60 * 15) * smoothstep(.74, .46, y)))
		out.append(line)
	sheet(out, c, CLOTH, true)
	shell(rows, rows[0][0], rows[0][0] + .02, .002 if split else .008, c.darkened(.18), CLOTH)

func calf() -> void:
	var c: Color = look.pants
	if look.legs == "裙":
		loft([[-.33, .036, .04, .002], [-.25, .04, .045, .006], [-.13, .053, .06, .012], [0, .051, .054, 0], [.05, .02, .02, 0]], look.skin.lerp(Color("5a4742"), .28), SKIN, 18, .03)
		return
	var wide: float = {"直筒": .062, "收腿": .05, "阔腿": .086}[look.legs]
	wear = 7
	loft([[-.335, wide * .97, wide * 1.10, -.004], [-.318, wide * 1.03, wide * 1.15, -.004], [-.296, wide * .97, wide * 1.07, -.001], [-.274, wide * 1.0, wide * 1.10, 0], [-.14, lerpf(.060, wide, .5), .071, .006], [-.03, .061, .067, .001], [.02, .058, .062, 0], [.06, .014, .016, 0]], c, CLOTH, 22, .015)
	wear = 0
	if look.legs == "收腿": loft([[-.325, .052, .058, 0], [-.29, .053, .059, 0]], c.darkened(.2), CLOTH, 20, .02)
	elif look.wealth and look.top in ["西装", "衬衫", "制服"]: seam([Vector3(0, -.32, -wide * 1.12 - .004), Vector3(0, -.15, -.071), Vector3(0, 0, -.067)], .0025, c.lightened(.1))

func shoe() -> void:
	at(0, -.11, 0)
	var c: Color = look.shoe_color
	var foot := func(sole: Color, h: float, toe: float, mat: int, lace: bool) -> void:
		loft([[0, .04, .11, -.045], [.003, .05 * toe, .134, -.045], [h, .051 * toe, .136, -.045], [h + .003, .04, .1, -.045]], sole, GLOSS, 26, .006)
		loft([[h, .047 * toe, .13, -.045], [h + .02, .048 * toe, .13, -.045], [h + .042, .045, .112, -.03], [h + .062, .042, .08, -.002], [.105, .04, .056, .018], [.13, .042, .054, .018]], c, mat, 26, .012)
		if lace:
			for i in 4: seam([Vector3(-.018, .058 + i * .009, -.115 + i * .021), Vector3(0, .066 + i * .0095, -.114 + i * .021), Vector3(.018, .058 + i * .009, -.115 + i * .021)], .0032, WHITE if mat == CLOTH else c.darkened(.4))
	match look.shoes:
		"皮鞋":
			foot.call(BLACK, .018, .96, GLOSS, true)
			seam([Vector3(-.043, .045, -.09), Vector3(0, .058, -.118), Vector3(.043, .045, -.09)], .0025, c.darkened(.35))
		"运动鞋":
			foot.call(WHITE, .026, 1.06, CLOTH, true)
			for side in [-1, 1]: seam([Vector3(side * .046, .04, -.05), Vector3(side * .045, .062, -.01), Vector3(side * .044, .045, .03)], .0045, look.accent)
		"胶鞋":  # 解放鞋
			foot.call(Color("3a3029"), .02, 1.05, CLOTH, true)
			loft([[.016, .054, .137, -.045], [.034, .054, .137, -.045]], Color("7c6a45"), GLOSS, 26, .01)
			ell(Vector3(0, .04, -.143), Vector3(.041, .022, .036), 14, 8, GLOSS, Color("6d5c3c"))
		"工靴":
			foot.call(Color("2c2724"), .03, 1.1, GLOSS, true)
			loft([[.085, .049, .062, .012], [.125, .05, .06, .014], [.15, .052, .062, .014]], c, GLOSS, 22, .012)
		"雨靴":
			foot.call(c.darkened(.35), .024, 1.1, GLOSS, false)
			loft([[.08, .049, .06, .012], [.13, .052, .06, .012], [.25, .068, .075, .008], [.262, .07, .078, .008]], c, GLOSS, 22, .02)
		"布鞋":
			loft([[0, .04, .11, -.045], [.003, .05, .134, -.045], [.016, .05, .135, -.045]], WHITE, CLOTH, 26, .006)
			loft([[.014, .047, .13, -.045], [.034, .046, .126, -.043], [.052, .04, .1, -.025], [.058, .036, .088, -.012]], c, CLOTH, 26, .01)
			loft([[.04, .036, .1, -.03], [.066, .036, .07, -.006], [.12, .037, .046, .012]], WHITE, CLOTH, 20, .015)
		"高跟鞋":
			tube(Vector3(0, 0, .062), Vector3(0, .05, .056), .011, .02, 10, GLOSS, c, true)
			loft([[0, .034, .06, -.112], [.012, .04, .072, -.108], [.03, .038, .098, -.06], [.052, .034, .105, -.03]], c, GLOSS, 24, .008)
			loft([[.03, .033, .09, -.04], [.065, .034, .07, -.012], [.12, .036, .042, .008]], look.skin.lerp(Color("5a4742"), .28) if look.legs == "裙" else look.skin, SKIN, 20, .015)
		"拖鞋":
			loft([[0, .045, .12, -.045], [.004, .052, .138, -.045], [.024, .052, .138, -.045], [.027, .02, .05, -.045]], c.darkened(.2), CLOTH, 26, .008)
			loft([[.024, .046, .124, -.045], [.045, .043, .105, -.035], [.075, .036, .065, -.008], [.12, .036, .045, .008]], WHITE, CLOTH, 22, .015)
			ell(Vector3(0, .04, -.112), Vector3(.054, .035, .062), 16, 9, CLOTH, c)
	pop()
