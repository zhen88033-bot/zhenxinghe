extends Node3D
## 窗边拖到地的一幅帘子。后头正好站得下一个小娃娃：钻进去，布就在你身前鼓起来，外头的人看不见你；一动，布也跟着晃。
## 三岁以前才挂。挂在哪扇窗边是量出来的：帘子后头得真站得下人，还走得过去。归 学步.gd 管。
const Shapes := preload("res://工具/家居造型.gd")
const WIDE := .74            ## 帘子多宽
const DEEP := .46            ## 离窗户这面墙多近算钻到了后头
const ROWS := 9
const COLS := 34
const REST := .10            ## 平时垂着时离墙多远

var player: Player
var home: Node3D
var top := 2.2
var spot := Vector3.ZERO     # 藏的地方（家里坐标）
var stir := 0.0              # 布还在晃几成
var behind := false
var _cloth := MeshInstance3D.new()
var _puff := 0.0
var _at := 0.0               # 你在帘子后头的哪儿（离中线）
var _out := 0.0              # 身子把布顶出去多远
var _drawn := Vector4.INF
var _wave := 0.0
var _last := Vector3.ZERO

func setup(room: Node3D, who: Player, x: float, high: float) -> void:
	home = room
	player = who
	name = "落地帘"
	top = high
	position = Vector3(x, 0, 0)
	spot = Vector3(x, 0, .24)
	add_child(_cloth)
	_cloth.visibility_range_end = 30
	var s := Shaper.quick()
	s.tube(Vector3(-WIDE / 2 - .06, top + .02, REST), Vector3(WIDE / 2 + .06, top + .02, REST), .013, .013, 10, Shaper.METAL, Color("d5ab64"), true)
	for k in 7: s.tube(Vector3(lerpf(-WIDE / 2 + .03, WIDE / 2 - .03, k / 6.0), top + .02, REST - .012), Vector3(lerpf(-WIDE / 2 + .03, WIDE / 2 - .03, k / 6.0), top + .02, REST + .012), .021, .021, 10, Shaper.METAL, Color("c39a55"))
	var rod := MeshInstance3D.new()
	rod.mesh = s.mesh()
	rod.visibility_range_end = 30
	add_child(rod)
	_draw()

## 每扇窗边挨个试：靠墙那一条站得下、往屋里走得出来，敞亮的先挑。返回 [哪儿, 多高]，哪儿都不行就是空的
static func find(room: Node3D, who: Player) -> Array:
	var body := CapsuleShape3D.new()
	body.radius = .16
	body.height = .82
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	q.exclude = [who.get_rid()]
	var space := who.get_world_3d().direct_space_state
	var fits := func(x: float, z: float) -> bool:
		q.transform = Transform3D(Basis.IDENTITY, room.to_global(Vector3(x, .5, z)))
		return space.intersect_shape(q, 1).is_empty()
	var base: float = room.Place.GROUND + (room.plan.home.floor - 1) * room.block.fh
	var best := []
	var least := INF
	for hole in room.block.holes_back:
		if hole[2] - base > 2.3: continue   # 别墅楼上的窗
		var x: float = hole[0] - .5
		while x <= hole[1] + .5:
			var fine: bool = x > room.plan.x0 + .3 and x < room.plan.x1 - .3
			for z: float in [.24, .36, .48, .6]: fine = fine and fits.call(x, z)
			if fine:
				var from: Vector3 = room.floor_near(Vector3(x, 0, .6))
				var gap := Vector2(from.x - x, from.z - .6).length()
				# 最后一截大人格子铺不到，身子窄的走得过去才算
				for k in 6: fine = fine and fits.call(lerpf(x, from.x, k / 5.0), lerpf(.6, from.z, k / 5.0))
				# 客厅窗户两头的角上摆着花几、小柜，钻进去得挤过它们，别处有就不用那儿；灶台边上大人会来抱走
				var stove: Vector3 = room.spots["灶台"].look
				var cost := gap * 2 + (2.0 if absf(x) < room.block.h else 0.0) + (1.5 if Vector2(stove.x - x, stove.z - .3).length() < 1.4 else 0.0) + absf(absf(x - (hole[0] + hole[1]) / 2) - (hole[1] - hole[0]) / 2) * .5
				if fine and cost < least:
					least = cost
					best = [x, minf(hole[3] - base + .05, 2.5)]
			x += .06
	return best

func tick(dt: float) -> void:
	var you := to_local(player.global_position)
	var was_behind := behind
	behind = absf(you.x) < WIDE / 2 - .06 and you.z > -.05 and you.z < DEEP and absf(you.y) < .5 and not player.held
	if behind != was_behind: Foley.play(self, Foley.CLOTH, -14.0, 1.18)
	var moved := _last.distance_to(you) / maxf(dt, .001) if behind else 0.0
	_last = you
	stir = move_toward(stir, 1.0 if moved > .12 else 0.0, dt * (6.0 if moved > .12 else .7))
	_wave += dt * 7.0
	if behind:
		_at = lerpf(_at, you.x, 1 - exp(-dt * 14))
		_out = lerpf(_out, you.z + .2 - REST, 1 - exp(-dt * 14))
	_puff = move_toward(_puff, 1.0 if behind else 0.0, dt * 3.5)
	var now := Vector4(_at, _out, _puff, stir * sin(_wave) if stir > .02 else 0.0)
	if now.distance_to(_drawn) > .012: _draw(now)

## 布面在 x、离地 y 处往屋里鼓多少
func _swell(x: float, y: float) -> float:
	var high: float = maxf(player.eye().y - player.global_position.y, .3) + .12
	var side := exp(-pow((x - _at) / .2, 2.0))
	var up := 1.0 - smoothstep(high, high + .75, y)
	return (_out * side * up + .012 * sin(_wave + x * 9.0 + y * 3.0) * stir) * _puff

func _draw(state := Vector4.ZERO) -> void:
	_drawn = state
	var s := Shaper.quick(5)
	var tint: Color = home.fabric.lightened(.1)
	var grid := []
	for r in ROWS + 1:
		var y := lerpf(.025, top + .015, float(r) / ROWS)
		var row := PackedVector3Array()
		for c in COLS + 1:
			var u := float(c) / COLS
			var x := lerpf(-WIDE / 2, WIDE / 2, u)
			var fold := .026 * lerpf(1.0, .62, float(r) / ROWS) * (.8 + .2 * sin(u * 23.0)) * sin(u * 7 * TAU)
			row.append(Vector3(x, y, REST + fold * (1.0 - .55 * minf(_swell(x, y) * 5.0, 1.0)) + _swell(x, y)))
		grid.append(row)
	var normal := func(r: int, c: int) -> Vector3:
		var a: Vector3 = grid[r][mini(c + 1, COLS)] - grid[r][maxi(c - 1, 0)]
		var b: Vector3 = grid[mini(r + 1, ROWS)][c] - grid[maxi(r - 1, 0)][c]
		return a.cross(b).normalized()
	for r in ROWS:
		for c in COLS:
			var hem := r == 0
			s.patch(grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c], normal.call(r, c), normal.call(r, c + 1), normal.call(r + 1, c + 1), normal.call(r + 1, c), tint.darkened(.12) if hem else tint, Shaper.CLOTH)
	_cloth.mesh = s.mesh()
