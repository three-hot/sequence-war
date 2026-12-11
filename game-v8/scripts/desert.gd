extends Node3D
class_name Desert
## 荒漠 · D1：开阔沙海地图，替换旧城断巷（town.gd）。
##
## 设计取向（2026-10-25 讨论结论）：
## 旧城是"院子迷宫"，玩家视线被 3m 高院墙切碎，比例上角色反而显得巨大。
## 荒漠反过来——**没有围合结构**，明暗与层次全部交给地形起伏：
##   - dune_noise：大尺度沙丘（波长 ~90m），决定地面高差，可走
##   - ridge_noise：中尺度沙脊，给沙丘加走向和阴影线
##   - pebble_noise：碎石与干草分布，只做视觉细节，不挡路
## 可走高度：height_at() 同时供 hero/enemies/相机使用，因此沙丘不是装饰，是真实地形。
##
## 阻挡物：只保留很少的"地标"——残破石柱、巨石、枯树，总数 ≤ 12，
## 目的不是制造迷宫，而是给开阔地一个尺度参照和少数掩体。
##
## 性能：静态地形合并 1 个 ArrayMesh；巨石/枯树各自合并；不逐个提交。

const HALF := 120.0           # 地形覆盖半径：必须远大于镜头可视距离，否则沙面会在地平线处截断成一条硬边
const PLAY_R := 34.0          # 可活动半径
const STEP := 1.6             # 近处网格密度（米/格）
const FAR_STEP := 9.0         # 远处粗网格：45m 外纹理不重要，省掉 3/4 顶点
const NEAR_HALF := 46.0       # 细网格覆盖范围
const SPAWN_CLEAR := 7.0      # 出生点附近强制平坦

var map_seed := 0
var rng := RandomNumberGenerator.new()
var dune_noise := FastNoiseLite.new()
var ridge_noise := FastNoiseLite.new()
var pebble_noise := FastNoiseLite.new()

var spawn_point := Vector3.ZERO
var lantern_count := 0
var brazier_count := 0
var lantern_positions: Array[Vector3] = []
var brazier_positions: Array[Vector3] = []
var lamps: Array[OmniLight3D] = []
var block_nodes: Array[MeshInstance3D] = []
var block_tops: Array[float] = []
var blocks: Array[Rect2] = []          # 兼容 game.gd 的日志输出，荒漠恒为空
## 地标（巨石/石柱/枯树）：圆柱近似，用于碰撞与遮挡
var landmarks: Array[Dictionary] = []

var st: SurfaceTool
var st_prop: SurfaceTool

# 荒漠配色：暖沙为主，阴影偏冷紫，避免和 2D 纸片主角的暖色打架
const C_SAND_LIGHT := Color(0.82, 0.70, 0.48)
const C_SAND_MID := Color(0.72, 0.60, 0.40)
const C_SAND_DARK := Color(0.55, 0.45, 0.31)
const C_SAND_SHADE := Color(0.46, 0.40, 0.36)
const C_ROCK := Color(0.42, 0.36, 0.30)
const C_ROCK_LIGHT := Color(0.56, 0.49, 0.41)
const C_DEAD_WOOD := Color(0.33, 0.27, 0.21)
const C_DRY_GRASS := Color(0.52, 0.47, 0.28)

func build(p_seed: int) -> void:
	map_seed = p_seed
	rng.seed = p_seed

	dune_noise.seed = p_seed
	dune_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	dune_noise.frequency = 0.011
	dune_noise.fractal_octaves = 4
	dune_noise.fractal_gain = 0.48

	ridge_noise.seed = p_seed + 31
	ridge_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	ridge_noise.frequency = 0.028
	ridge_noise.fractal_octaves = 2

	pebble_noise.seed = p_seed + 77
	pebble_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	pebble_noise.frequency = 0.12

	st = MeshKit.begin()
	st_prop = MeshKit.begin()

	_build_ground()
	_place_landmarks()
	_scatter_debris()
	_commit_ground()
	_commit_props()
	_pick_spawn()

	print("DESERT_READY seed=", map_seed, " landmarks=", landmarks.size(),
		" spawn=", spawn_point, " height_range=", _height_range())

# ------------------------------------------------------------------ 高度场
## 沙丘基底：两个倍频叠加，再乘一个"沙海边缘抬升"让远处像山脊而不是切断的平面。
func height_at(x: float, z: float) -> float:
	var d := dune_noise.get_noise_2d(x, z)
	var r := ridge_noise.get_noise_2d(x, z)
	var h := d * 4.4 + r * 1.15
	# 越靠外越高：玩家可活动区内平缓，靠近边界时缓缓抬成沙山，
	# 视觉上给出"这片地是有限的"，实际不会把玩家挡住。
	var dist := Vector2(x, z).length()
	if dist > PLAY_R * 0.72:
		var t := clampf((dist - PLAY_R * 0.72) / (HALF - PLAY_R * 0.72), 0.0, 1.0)
		# 抬升要克制：超过 ~2.5m 时，从镜头俯角看过去整片地平线会被沙山封死，
		# 画面顶部就没有天空了（实测第一版抬到 9m，整屏暗部 26%）。
		h += t * t * 2.6
	# 出生点周围强制压平，避免开局就站在陡坡上
	var sp := Vector2(x, z).length()
	if sp < SPAWN_CLEAR:
		var k := smoothstep(0.0, SPAWN_CLEAR, sp)
		h *= k
	return h

func _height_range() -> Vector2:
	var lo := 999.0
	var hi := -999.0
	var n := int(PLAY_R * 2.0 / 2.0)
	for iz in n:
		for ix in n:
			var x := -PLAY_R + ix * 2.0
			var z := -PLAY_R + iz * 2.0
			var h := height_at(x, z)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return Vector2(lo, hi)

## 坡度：用于着色（陡坡露岩、缓坡流沙）和后续玩法（陡坡减速）。
func slope_at(x: float, z: float) -> float:
	var e := 0.7
	var dx := height_at(x + e, z) - height_at(x - e, z)
	var dz := height_at(x, z + e) - height_at(x, z - e)
	return Vector2(dx, dz).length() / (2.0 * e)

# ------------------------------------------------------------------ 地形网格
## 高度查表：网格只算一次高度，避免每个四边形重复采噪声。
## 无缓存时 75×75 个四边形要采 ~4 万次噪声，实测启动会卡到十秒以上。
var _hg: PackedFloat32Array
var _gn := 0

func _grid(x: float, z: float) -> float:
	if _hg.is_empty():
		return height_at(x, z)
	var fx := (x + HALF) / STEP
	var fz := (z + HALF) / STEP
	var ix := clampi(int(floor(fx)), 0, _gn - 1)
	var iz := clampi(int(floor(fz)), 0, _gn - 1)
	return _hg[iz * _gn + ix]

func _build_height_grid() -> void:
	_gn = int(HALF * 2.0 / STEP) + 1
	_hg.resize(_gn * _gn)
	for iz in _gn:
		var z := -HALF + iz * STEP
		for ix in _gn:
			var x := -HALF + ix * STEP
			_hg[iz * _gn + ix] = height_at(x, z)

## 两级网格：中心 NEAR_HALF 内用 STEP 细网格（走位、视觉都靠它），
## 外面用 FAR_STEP 粗网格一路铺到 HALF，让沙面一直延伸到镜头能看到的尽头。
## 只铺细网格的话，60m 处会出现一条"地形到此为止"的硬边，天空和沙面之间没有过渡。
func _build_ground() -> void:
	_build_height_grid()
	# 内圈：从 -NEAR_HALF 到 +NEAR_HALF，细网格
	_emit_ring(NEAR_HALF, STEP, true)
	# 外圈：整张 HALF 见方铺一遍，跳过内圈已有部分
	_emit_ring(HALF, FAR_STEP, false)

func _emit_ring(outer: float, step: float, near_pass: bool) -> void:
	# 按"从 -outer 铺到 +outer"的整格数来算，而不是 ((outer-inner)/step)。
	# 后者会漏掉一半以上的格子：inner=0 时算出来只有 29 格，
	# 实际只从 -46 铺到 0.4，整张图只剩左边一条，其余全是透出的白底。
	var n := int(ceil(outer * 2.0 / step))
	for iz in n:
		for ix in n:
			var x0 := -outer + ix * step
			var z0 := -outer + iz * step
			var x1 := x0 + step
			var z1 := z0 + step
			if not near_pass:
				# 外圈铺满整张图，但内圈已有细网格，跳过
				var cx := (x0 + x1) * 0.5
				var cz := (z0 + z1) * 0.5
				if absf(cx) < NEAR_HALF and absf(cz) < NEAR_HALF:
					continue
			var h00 := height_at(x0, z0)
			var h10 := height_at(x1, z0)
			var h11 := height_at(x1, z1)
			var h01 := height_at(x0, z1)
			var p0 := Vector3(x0, h00, z0)
			var p1 := Vector3(x1, h10, z0)
			var p2 := Vector3(x1, h11, z1)
			var p3 := Vector3(x0, h01, z1)
			var hc := (h00 + h10 + h11 + h01) * 0.25
			var smid := sqrt(pow(h10 - h00, 2.0) + pow(h01 - h00, 2.0)) / step
			var c := _sand_color(x0 + step * 0.5, z0 + step * 0.5, hc, smid)
			MeshKit.sheet(st, p0, p1, p2, p3, c)

## 沙色三档随高度与坡度过渡，陡坡压暗并掺岩色：沙丘的"明暗面"靠这个立起来。
func _sand_color(x: float, z: float, h: float, s: float) -> Color:
	var t := clampf((h + 3.0) / 9.0, 0.0, 1.0)
	var c := C_SAND_DARK.lerp(C_SAND_MID, smoothstep(0.0, 0.55, t))
	c = c.lerp(C_SAND_LIGHT, smoothstep(0.5, 1.0, t))
	# 干河床/碎石带：低洼且 pebble 噪声高的地方颜色偏灰
	var p := pebble_noise.get_noise_2d(x * 2.2, z * 2.2)
	if p > 0.22 and h < 0.6:
		c = c.lerp(C_SAND_SHADE, clampf((p - 0.22) * 2.2, 0.0, 0.5))
	# 陡坡露岩
	c = c.lerp(C_ROCK, clampf((s - 0.6) * 0.75, 0.0, 0.5))
	# 极细的斑驳：避免大块纯色显得像塑料
	var j := pebble_noise.get_noise_2d(x * 9.0, z * 9.0) * 0.035
	return Color(clampf(c.r + j, 0.0, 1.0), clampf(c.g + j, 0.0, 1.0), clampf(c.b + j, 0.0, 1.0))

func _commit_ground() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.commit(st)
	mi.material_override = MeshKit.vc_material()
	add_child(mi)

# ------------------------------------------------------------------ 地标（少量阻挡物）
## 规则：总数 ≤12，两两间距 ≥13m，避开出生点 9m。
## 不用柏林噪声布点——噪声会让"有没有石头"变成随机感；
## 这里要的是稀疏、可预测、每块都值得绕一下的路标。
func _place_landmarks() -> void:
	var tries := 0
	while landmarks.size() < 11 and tries < 400:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(11.0, PLAY_R - 4.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var ok := true
		for lm in landmarks:
			if Vector2(x - lm.pos.x, z - lm.pos.z).length() < 13.0:
				ok = false
				break
		if not ok:
			continue
		var kind := rng.randi_range(0, 2)
		if landmarks.size() < 3:
			kind = 0    # 前三个固定是石柱/巨石，保证尺度参照
		_make_landmark(Vector3(x, height_at(x, z), z), kind)

func _make_landmark(p: Vector3, kind: int) -> void:
	match kind:
		0: _stone_pillar(p)
		1: _boulder(p)
		2: _dead_tree(p)

## 残破石柱：3~4 段叠起来，越往上越细、并偏一点，像风蚀过的句号。
func _stone_pillar(p: Vector3) -> void:
	var h := rng.randf_range(2.4, 4.6)
	var r := rng.randf_range(0.42, 0.68)
	var segs := rng.randi_range(3, 4)
	var y := p.y
	var off := Vector3.ZERO
	var sh := h / float(segs)
	for i in segs:
		off.x += rng.randf_range(-0.06, 0.06)
		off.z += rng.randf_range(-0.06, 0.06)
		var rr := r * (1.0 - 0.13 * float(i))
		var col := C_ROCK_LIGHT.lerp(C_ROCK, rng.randf_range(0.2, 0.7))
		MeshKit.cyl(st_prop, p + off + Vector3(0, y - p.y, 0), rr, rr * 0.93, sh, 8, col)
		y += sh
	# 倒伏的一截
	if rng.randf() < 0.6:
		var d := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		var bp := p + d * rng.randf_range(0.9, 1.7)
		bp.y = height_at(bp.x, bp.z)
		var bas := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
		MeshKit.box(st_prop, bp + Vector3(0, r * 0.8, 0), Vector3(r * 2.0, h * 0.42, r * 1.8), C_ROCK, bas)
	_register(p, Vector2(r, 0.55), h)

## 巨石：主块 + 2~3 块碎石堆在脚边，形状靠缩放拉歪。
func _boulder(p: Vector3) -> void:
	var s := rng.randf_range(1.5, 2.6)
	var col := C_ROCK.lerp(C_ROCK_LIGHT, rng.randf_range(0.1, 0.6))
	MeshKit.sphere(st_prop, p + Vector3(0, s * 0.62, 0), s, 9, 6, col, rng.randf_range(0.72, 0.95))
	for i in rng.randi_range(2, 4):
		var a := rng.randf() * TAU
		var d := s * rng.randf_range(0.9, 1.5)
		var bp := p + Vector3(cos(a) * d, 0, sin(a) * d)
		bp.y = height_at(bp.x, bp.z)
		var ss := s * rng.randf_range(0.22, 0.42)
		MeshKit.sphere(st_prop, bp + Vector3(0, ss * 0.6, 0), ss, 7, 5, C_ROCK.lerp(C_ROCK_LIGHT, 0.35))
	_register(p, Vector2(s * 0.95, 0.7), s * 1.2)

## 枯树：主干 + 2~3 根斜枝，枝条往上收，远看是沙海里的路标。
func _dead_tree(p: Vector3) -> void:
	var h := rng.randf_range(2.6, 4.2)
	var th := rng.randf_range(0.10, 0.17)
	MeshKit.cyl(st_prop, p, th, th * 0.55, h, 6, C_DEAD_WOOD, Basis(Vector3.UP, rng.randf() * TAU))
	var branches := rng.randi_range(2, 3)
	for i in branches:
		var a := rng.randf() * TAU
		var y0 := h * rng.randf_range(0.45, 0.8)
		var dirv := Vector3(cos(a), 0, sin(a))
		var len := rng.randf_range(0.8, 1.7)
		var tilt := rng.randf_range(0.5, 0.95)
		var bp := p + Vector3(0, y0, 0)
		var tip := bp + (dirv * cos(tilt) + Vector3.UP * sin(tilt)) * len
		var mid := (bp + tip) * 0.5
		var rot := Basis.looking_at((tip - bp).normalized(), Vector3.UP)
		# 用细圆柱近似斜枝：绕 X 倒下再旋转到目标方向
		MeshKit.cyl(st_prop, bp, th * 0.5, th * 0.22, len, 5, C_DEAD_WOOD,
			Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -tilt))
	_register(p, Vector2(th * 1.6, 0.45), h)

## 统一登记：碰撞半径 + 高度（供镜头避让和后续寻路用）
func _register(p: Vector3, size: Vector2, height: float) -> void:
	landmarks.append({"pos": p, "radius": size.x, "height": height,
		"top": p.y + height, "depth": size.y})

# ------------------------------------------------------------------ 细节散落
## 碎石与干草丛：只出现在玩家可活动区，不参与碰撞。
func _scatter_debris() -> void:
	var count := 340
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (PLAY_R - 1.0)
		var x := cos(a) * r
		var z := sin(a) * r
		if Vector2(x, z).length() < SPAWN_CLEAR * 0.7:
			continue
		var y := height_at(x, z)
		if rng.randf() < 0.62:
			# 碎石
			var s := rng.randf_range(0.06, 0.22)
			MeshKit.box(st_prop, Vector3(x, y + s * 0.35, z), Vector3(s * 2.1, s, s * 1.6),
				C_ROCK.lerp(C_SAND_DARK, rng.randf_range(0.0, 0.6)),
				Basis(Vector3.UP, rng.randf() * TAU))
		else:
			# 干草丛：几根交叉细片
			var col := C_DRY_GRASS.lerp(C_SAND_DARK, rng.randf_range(0.0, 0.5))
			for b in 3:
				var ba := rng.randf() * TAU
				var len := rng.randf_range(0.18, 0.34)
				var tip := Vector3(x, y, z) + Vector3(cos(ba) * len * 0.6, len, sin(ba) * len * 0.6)
				MeshKit.tri(st_prop, Vector3(x, y, z), col, tip, col * 1.08,
					Vector3(x - sin(ba) * 0.05, y, z + cos(ba) * 0.05), col)

func _commit_props() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.commit(st_prop)
	mi.material_override = MeshKit.vc_material()
	add_child(mi)
	block_nodes.append(mi)
	block_tops.append(4.0)

# ------------------------------------------------------------------ 出生点
## 选一处低坡度、离地标 ≥ 8m 的平地。
func _pick_spawn() -> void:
	var best := Vector3.ZERO
	var best_s := 999.0
	for i in 28:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 9.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var s := slope_at(x, z)
		var ok := true
		for lm in landmarks:
			if Vector2(x - lm.pos.x, z - lm.pos.z).length() < 8.0:
				ok = false
				break
		if not ok:
			continue
		if s < best_s:
			best_s = s
			best = Vector3(x, height_at(x, z), z)
	if best == Vector3.ZERO:
		best = Vector3(0, height_at(0, 0), 0)
	spawn_point = best

# ------------------------------------------------------------------ 兼容接口
## 旧 town 的接口：荒漠没有围合墙体，这几个恒为空/直接返回原值。
func open_spot(min_dist: float) -> Vector3:
	var best := Vector3.ZERO
	var best_s := 999.0
	for i in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(min_dist, PLAY_R * 0.6)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = height_at(p.x, p.z)
		var s := slope_at(p.x, p.z)
		var ok := true
		for lm in landmarks:
			if Vector2(p.x - lm.pos.x, p.z - lm.pos.z).length() < lm.radius + min_dist:
				ok = false
				break
		if ok and s < best_s:
			best_s = s
			best = p
	return best if best != Vector3.ZERO else spawn_point

func resolve_camera(want: Vector3, hero_pos: Vector3) -> Vector3:
	# 荒漠无高墙：只需保证镜头不埋进沙里
	var h := height_at(want.x, want.z) + 1.2
	if want.y < h:
		want.y = h
	return want

func point_in_block(p: Vector3) -> bool:
	for lm in landmarks:
		var d := Vector2(p.x - lm.pos.x, p.z - lm.pos.z).length()
		if d < lm.radius and p.y < lm.top:
			return true
	return false

func in_block(x: float, z: float) -> bool:
	for lm in landmarks:
		if Vector2(x - lm.pos.x, z - lm.pos.z).length() < lm.radius:
			return true
	return false

func _tick_lights(p: Vector3) -> void:
	pass

func _tick_occlude(cam_pos: Vector3, hero_pos: Vector3) -> void:
	pass
