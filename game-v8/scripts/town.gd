extends Node3D
class_name Town
## 旧城断巷（GD28）：把 v8 的明亮草地整段换成与 2D 纸片主角同调的夜色拾荒巷。
## 依据 design/GD23/视觉氛围规格-v1.md（近黑底 + 暖灯笼团块 + 冷月光 + 青紫配额 <8%）
## 与 design/GD25/怪物名录.md 房间 1「旧城断巷」。
##
## 生成契约：layout_noise 决定街区存废、ruin_noise 决定残破程度、ground_noise 决定地面微起伏，
## 石板/瓦砾/灯笼/纸钱全部走本局 seed，每次进入都是不同的巷子。
##
## 玩法关系：每座院落是一个实心碰撞体，主角只能走巷道；鬼怪不设碰撞（本来就穿墙），
## 因此不需要寻路，也不会出现"鬼被墙卡住"的死局。
##
## 性能：所有静态结构合并成 1 个 ArrayMesh（1 次 draw call），自发光部件合并成第 2 个，
## 积水第 3 个；灯笼光晕是共享材质的公告板。

const HALF := 38.0
const CELL := 13.5
const PLAY_R := 30.0
const SLAB_STEP := 1.12

var map_seed := 0
var rng := RandomNumberGenerator.new()
var ground_noise := FastNoiseLite.new()
var layout_noise := FastNoiseLite.new()
var ruin_noise := FastNoiseLite.new()
var blocks: Array[Rect2] = []
var spawn_point := Vector3.ZERO
var lantern_count := 0
var brazier_count := 0
var lantern_positions: Array[Vector3] = []
var brazier_positions: Array[Vector3] = []
var lamps: Array[OmniLight3D] = []
var block_nodes: Array[MeshInstance3D] = []
var block_tops: Array[float] = []

var st: SurfaceTool
var st_glow: SurfaceTool
var st_puddle: SurfaceTool

# 夜色巷子的配色。
# 明度不压到 0.1 一线：GD23 的亮度合同是平均 70.9/255、中间调 ≥45%，
# 反照率只给 0.1 时无论怎么加灯都到不了——灯只能照亮它照到的地方，
# 中间调要靠材质本身的漫反射撑起来。底色交给雾与环境光去压暗。
const C_BRICK := Color(0.30, 0.288, 0.268)
const C_PLASTER := Color(0.455, 0.44, 0.412)
const C_PLASTER_WARM := Color(0.50, 0.472, 0.412)
const C_BEAM := Color(0.205, 0.178, 0.148)
const C_TILE := Color(0.185, 0.192, 0.198)
const C_MOSS := Color(0.235, 0.285, 0.212)
const C_LANTERN_SKIN := Color(0.9, 0.2, 0.12)
const C_FIRE := Color(1.0, 0.45, 0.16)

func build(p_seed: int) -> void:
	map_seed = p_seed
	rng.seed = p_seed
	ground_noise.seed = p_seed
	ground_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	ground_noise.frequency = 0.055
	ground_noise.fractal_octaves = 3
	layout_noise.seed = p_seed + 31
	layout_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	layout_noise.frequency = 0.09
	ruin_noise.seed = p_seed + 77
	ruin_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	ruin_noise.frequency = 0.13

	st = MeshKit.begin()
	st_glow = MeshKit.begin()
	st_puddle = MeshKit.begin()

	_layout_blocks()
	_build_under()
	for r in blocks:
		_build_block(r)
		_add_block_collision(r)
	_build_far_wall()
	_build_slabs()
	_build_debris()
	_build_braziers()
	_build_dead_trees()
	_build_puddles()
	_commit_structures()
	_commit_puddles()
	_build_glow_quads()
	_build_light_pools()
	_build_paper_fall()
	_pick_spawn()
	_build_spawn_lights()
	_build_laundry_lines()

## 地面高度：几乎平（石板铺装），只有毫米级排水起伏，保证纸片人脚不穿地。
func height_at(x: float, z: float) -> float:
	return 0.05 + ground_noise.get_noise_2d(x, z) * 0.11

func in_block(x: float, z: float) -> bool:
	for r in blocks:
		if r.has_point(Vector2(x, z)):
			return true
	return false

## 找一块四周都没有院落的空地（校对、出生兜底都用它）。
func open_spot(need: float) -> Vector3:
	var best := Vector3.ZERO
	var best_score := -1.0
	for gz in range(-14, 15):
		for gx in range(-14, 15):
			var x := float(gx) * 1.8
			var z := float(gz) * 1.8
			if in_block(x, z):
				continue
			var ok := true
			for k in 12:
				var a := TAU * float(k) / 12.0
				if in_block(x + cos(a) * need, z + sin(a) * need):
					ok = false
					break
			if not ok:
				continue
			var score := need - Vector2(x, z).length() * 0.02
			if score > best_score:
				best_score = score
				best = Vector3(x, height_at(x, z), z)
	return best

func rng_offset(r: float) -> float:
	return rng.randf_range(-r, r)

## 美术调参钩子：地面亮度倍率可从环境变量扫，默认 1.0。
## 理由同 game.gd 的 _tune —— 亮度合同要能量，就不能靠改代码试。
func _mul(key: String) -> float:
	var v := OS.get_environment(key)
	if v == "":
		return 1.0
	return v.to_float()

# ------------------------------------------------------------------ 布局
## 5×5 街区网格 + 噪声存废 + 尺寸抖动 = 每次不同的巷网。
## 中心格固定留一座小神龛，当作出生点的地标（否则新手开局分不清方向）。
func _layout_blocks() -> void:
	for gx in range(-2, 3):
		for gz in range(-2, 3):
			var cx := float(gx) * CELL
			var cz := float(gz) * CELL
			if Vector2(cx, cz).length() > PLAY_R:
				continue
			if gx == 0 and gz == 0:
				blocks.append(Rect2(-2.6, -2.6, 5.2, 5.2))
				continue
			var n: float = layout_noise.get_noise_2d(cx * 0.5, cz * 0.5)
			if n < -0.26:
				continue   # 这一格塌成空地，巷子在这里变宽
			var w := CELL - rng.randf_range(3.0, 4.2)
			var d := CELL - rng.randf_range(3.0, 4.2)
			if n > 0.34:
				w *= 0.62   # 残屋：只留半截院落
				d *= 0.62
			var px := cx - w * 0.5 + rng.randf_range(-0.35, 0.35)
			var pz := cz - d * 0.5 + rng.randf_range(-0.35, 0.35)
			blocks.append(Rect2(px, pz, w, d))

# ------------------------------------------------------------------ 地面
func _build_under() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF * 2.4, HALF * 2.4)
	mi.mesh = pm
	mi.material_override = _flat(Color(0.115, 0.105, 0.090))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_slabs() -> void:
	var slab := BoxMesh.new()
	slab.size = Vector3(1.07, 0.13, 1.07)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = slab
	var ts: Array[Transform3D] = []
	var cs: Array[Color] = []
	var n := int(HALF * 2.0 / SLAB_STEP)
	for iz in n:
		for ix in n:
			var x := -HALF + ix * SLAB_STEP + rng.randf_range(-0.05, 0.05)
			var z := -HALF + iz * SLAB_STEP + rng.randf_range(-0.05, 0.05)
			if in_block(x, z):
				continue
			if rng.randf() < 0.045:
				# 缺一块石板：补一层暗泥 + 几粒碎石，读作"积泥的凹坑"而不是画面破洞
				var hy: float = height_at(x, z)
				MeshKit.box(st, Vector3(x, hy - 0.04, z), Vector3(1.05, 0.06, 1.05), Color(0.082, 0.078, 0.070))
				continue
			var h: float = height_at(x, z)
			var s := rng.randf_range(0.88, 1.0)
			var basis := Basis(Vector3.UP, rng.randf_range(-0.035, 0.035)).scaled(Vector3(s, 1.0, s))
			ts.append(Transform3D(basis, Vector3(x, h - 0.055, z)))
			var t: float = ruin_noise.get_noise_2d(x * 0.55, z * 0.55) * 0.5 + 0.5
			var sm := _mul("SLAB_MUL")
			var c := Color(0.150 * sm, 0.146 * sm, 0.138 * sm).lerp(
				Color(0.222 * sm, 0.208 * sm, 0.186 * sm), t)
			if rng.randf() < 0.05:
				c = c.lerp(C_MOSS, 0.22)
			cs.append(c)
	mm.instance_count = ts.size()
	for i in ts.size():
		mm.set_instance_transform(i, ts[i])
		mm.set_instance_color(i, cs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = MeshKit.vc_material()
	add_child(mmi)

## 积水：明度比石板更低、粗糙度更低，靠冷月光反出一线青白（蓝配额 10.9%）。
func _build_puddles() -> void:
	var tries := 0
	var made := 0
	while made < 24 and tries < 200:
		tries += 1
		var px := rng.randf_range(-26.0, 26.0)
		var pz := rng.randf_range(-26.0, 26.0)
		if in_block(px, pz):
			continue
		var w := rng.randf_range(1.1, 2.6)
		var d := w * rng.randf_range(0.55, 1.0)
		var y: float = height_at(px, pz) + 0.032
		var a := rng.randf() * TAU
		var c1 := Vector3(cos(a), 0, sin(a))
		var c2 := Vector3(-sin(a), 0, cos(a))
		var p0 := Vector3(px, y, pz)
		MeshKit.sheet(st_puddle,
			p0 - c1 * w * 0.5 - c2 * d * 0.5, p0 + c1 * w * 0.5 - c2 * d * 0.5,
			p0 + c1 * w * 0.5 + c2 * d * 0.5, p0 - c1 * w * 0.5 + c2 * d * 0.5,
			Color(0.3, 0.42, 0.55, 0.5))
		made += 1

func _commit_puddles() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.commit(st_puddle)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.05, 0.075, 0.1, 0.55)
	m.roughness = 0.06
	m.metallic = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------------ 残屋
## 一面墙拆成若干段，每段高度独立：低段是残垣，高段还立着 —— 断口天然不规则。
func _build_block(r: Rect2) -> void:
	# 每座院落单独提交成一个 mesh：只有这样才能做遮挡淡出。
	# 如果全部合并，镜头贴墙时整块屋顶会把画面压成纯黑（实测出现过整屏黑）。
	var bst := MeshKit.begin()
	var keep := st
	st = bst
	_build_block_geo(r)
	st = keep
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.commit(bst)
	mi.material_override = MeshKit.vc_material()
	add_child(mi)
	block_nodes.append(mi)

## 镜头到主角的连线穿过院墙时，把这院子淡掉。
## 淡出而不是隐藏：保留"这里有一栋房子"的信息，但不再挡住巷子。
## 必须逐个院子做 3D 遮挡判定：只判 xz 会把"镜头在屋顶上方、墙根本不挡人"的院子
## 也淡掉，结果画面里出现一整块半透明的暗墙（实测占了三分之一屏）。
func _tick_occlude(cam_pos: Vector3, hero_pos: Vector3) -> void:
	var focus := hero_pos + Vector3(0, 1.0, 0)
	var a := Vector2(cam_pos.x, cam_pos.z)
	var b := Vector2(focus.x, focus.z)
	for i in block_nodes.size():
		if i >= blocks.size():
			break
		var mi := block_nodes[i]
		if not is_instance_valid(mi):
			continue
		var m := mi.material_override as StandardMaterial3D
		if m == null:
			continue
		var blocked := false
		var t := seg_rect_entry(a, b, blocks[i].grow(0.25))
		if t >= 0.0 and t <= 1.0:
			var y := lerpf(cam_pos.y, focus.y, t)
			var top: float = block_tops[i] if i < block_tops.size() else 5.0
			blocked = y < top + 0.25
		# 淡出下限不能太低：0.06 等于在墙上挖个洞露出背后的空处，画面会出现整块纯黑。
		# 0.42 读作"墙被灯光穿透"，仍然挡不住主角，但保住了巷子的立体感。
		var target := 0.42 if blocked else 1.0
		var cur := m.albedo_color.a
		var next := lerpf(cur, target, 0.18)
		m.albedo_color.a = next
		if next < 0.985:
			if m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				m.albedo_color.a = 1.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## 线段进入矩形的参数 t（无交返回 -1）。Liang-Barsky。
func seg_rect_entry(a: Vector2, b: Vector2, r: Rect2) -> float:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for axis in 2:
		var p: float = d.x if axis == 0 else d.y
		var q: float = a.x - r.position.x if axis == 0 else a.y - r.position.y
		var ext: float = r.size.x if axis == 0 else r.size.y
		if absf(p) < 0.00001:
			if q < 0.0 or q > ext:
				return -1.0
			continue
		var ta: float = -q / p
		var tb: float = (ext - q) / p
		if ta > tb:
			var tmp := ta
			ta = tb
			tb = tmp
		t0 = maxf(t0, ta)
		t1 = minf(t1, tb)
		if t0 > t1:
			return -1.0
	return t0

## 镜头避让：把镜头沿"主角→理想机位"这条臂往回缩，直到视线不再穿墙。
## 这是第三人称在窄巷里的标准做法；比让墙变透明更干净，也不会露出建筑内部。
## 镜头避让。
## 走过的弯路：先按"视线是否被墙挡住"抬镜头，结果窄巷里每走两步就抬一次，
## 最后抬成一张俯视地图（实测截图里整张图从高处往下拍，巷子的立体感全没了）。
## 第三人称在窄巷里最怕的不是穿墙，是机位一直在变。
## 现在只回答一个问题：机位本身会不会陷进建筑体？会就往上抬一点，否则一律保持固定。
## 挡在视线中间的院墙交给 _tick_occlude 淡出处理，构图因此是稳的。
func resolve_camera(want: Vector3, hero_pos: Vector3) -> Vector3:
	for i in 8:
		var c := want + Vector3(0, 2.2 * float(i), 0)
		if not point_in_block(c):
			return c
	return want + Vector3(0, 17.6, 0)

## 这个点是否落在某座院落的实体里（在其平面范围内、且低于该院墙顶）。
func point_in_block(p: Vector3) -> bool:
	for i in blocks.size():
		if not blocks[i].has_point(Vector2(p.x, p.z)):
			continue
		var top: float = block_tops[i] if i < block_tops.size() else 5.0
		if p.y < top:
			return true
	return false

func _build_block_geo(r: Rect2) -> void:
	var cx := r.position.x + r.size.x * 0.5
	var cz := r.position.y + r.size.y * 0.5
	var ruin: float = ruin_noise.get_noise_2d(cx, cz) * 0.5 + 0.5
	var base := 1.9
	var top := lerpf(4.5, 7.0, ruin)
	# 屋顶高度登记给镜头避让用（blocks 与 block_tops 同序）
	block_tops.append(top + 0.3)
	var wall_c := C_PLASTER.lerp(C_PLASTER_WARM, rng.randf())
	var is_shrine := r.size.x < 6.0 and absf(cx) < 0.6 and absf(cz) < 0.6

	_wall(Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), base, top, wall_c, ruin)
	_wall(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), base, top, wall_c, ruin)
	_wall(Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), base, top, wall_c, ruin)
	_wall(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), base, top, wall_c, ruin)

	# 四角立柱：把断墙收出一个"院墙"的轮廓
	for c in [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y),
			Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)]:
		var cc: Vector2 = c
		MeshKit.box(st, Vector3(cc.x, height_at(cc.x, cc.y) + top * 0.55, cc.y),
			Vector3(0.5, top * 1.1 + 0.3, 0.5), wall_c.lerp(C_BRICK, 0.45))

	# 封死的大门：钉死的木板门，而不是"黑洞洞的门口"。
	# 玩家看见门就知道进不去，不会以为是可探索入口。
	var dw := minf(r.size.x, r.size.y) * 0.42
	var door_pos := Vector3.ZERO
	var door_rot := 0.0
	var door_side := rng.randi() % 4
	match door_side:
		0:
			door_pos = Vector3(cx, 0, r.position.y)
		1:
			door_pos = Vector3(cx, 0, r.end.y)
		2:
			door_pos = Vector3(r.position.x, 0, cz)
			door_rot = PI * 0.5
		_:
			door_pos = Vector3(r.end.x, 0, cz)
			door_rot = PI * 0.5
	door_pos.y = height_at(door_pos.x, door_pos.z)
	var db := Basis(Vector3.UP, door_rot)
	MeshKit.box(st, door_pos + Vector3(0, 0.95, 0), Vector3(dw * 1.2, 1.9, 0.12), Color(0.152, 0.138, 0.118), db)
	for k in 3:
		MeshKit.box(st, door_pos + Vector3(0, 0.42 + k * 0.5, 0), Vector3(dw * 1.15, 0.15, 0.17),
			C_BEAM.lerp(C_PLASTER, 0.3), db)
	# 封条：画面里唯一的亮红小点，也是"这户人家被镇过"的叙事
	if rng.randf() < 0.5:
		MeshKit.box(st_glow, door_pos + Vector3(0, 1.32, 0), Vector3(0.24, 0.32, 0.05),
			Color(0.55, 0.1, 0.07), db)

	# 屋架：几根挑出来的焦木，剪影破掉方盒子的呆板
	for k in rng.randi_range(2, 5):
		var along_x := rng.randf() < 0.5
		var pos := Vector3(cx + rng.randf_range(-r.size.x * 0.4, r.size.x * 0.4), top + rng.randf_range(0.1, 0.5),
			cz + rng.randf_range(-r.size.y * 0.4, r.size.y * 0.4))
		var ln := rng.randf_range(0.8, 2.0)
		var bs := Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)) * Basis(Vector3.BACK, rng.randf_range(-0.22, 0.22))
		MeshKit.box(st, pos, Vector3(ln, 0.11, 0.11) if along_x else Vector3(0.11, 0.11, ln), C_BEAM, bs)

	# 院内地面：不填的话，45° 俯视会直接看进黑院子，像画面破了个洞
	MeshKit.box(st, Vector3(cx, height_at(cx, cz) + 0.02, cz),
		Vector3(r.size.x - 0.5, 0.05, r.size.y - 0.5), Color(0.1, 0.1, 0.105))

	# 屋顶：残存度高的院子还盖着，塌掉的就露着院子。
	# 这一步同时解决两个问题——画面里不再有黑洞，巷子有了中式屋顶的剪影。
	if ruin > 0.48:
		var rw := r.size.x * 1.04
		var rd := r.size.y * 1.04
		MeshKit.box(st, Vector3(cx, top + 0.12, cz), Vector3(rw, 0.18, rd), C_TILE)
		MeshKit.box(st, Vector3(cx, top + 0.24, cz), Vector3(rw * 0.98, 0.1, 0.34), C_TILE.darkened(0.4))
		MeshKit.box(st, Vector3(cx, top + 0.24, cz), Vector3(0.34, 0.1, rd * 0.98), C_TILE.darkened(0.4))
		# 檐口压边：比墙面深一档，让屋顶"压"在墙上而不是浮着
		MeshKit.box(st, Vector3(cx, top + 0.03, cz), Vector3(rw + 0.06, 0.09, rd + 0.06), C_TILE.darkened(0.25))
	else:
		# 塌顶：只留几片残瓦挂在墙上
		for k in rng.randi_range(1, 3):
			MeshKit.box(st, Vector3(cx + rng_offset(r.size.x * 0.35), top + 0.06, cz + rng_offset(r.size.y * 0.35)),
				Vector3(rng.randf_range(0.8, 1.6), 0.1, rng.randf_range(0.6, 1.2)), C_TILE,
				Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)))

	# 灯笼：挂在朝巷道的外墙，是这张图唯一的大面积暖源
	var want := 2 if not is_shrine else 3
	for k in want:
		var lp := Vector3.ZERO
		match rng.randi() % 4:
			0:
				lp = Vector3(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), 0, r.position.y - 0.4)
			1:
				lp = Vector3(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), 0, r.end.y + 0.4)
			2:
				lp = Vector3(r.position.x - 0.4, 0, rng.randf_range(r.position.y + 1.0, r.end.y - 1.0))
			_:
				lp = Vector3(r.end.x + 0.4, 0, rng.randf_range(r.position.y + 1.0, r.end.y - 1.0))
		lp.y = height_at(lp.x, lp.z)
		_lantern(lp)

## 整块院落实心：主角进不去，也就不需要"能走的门"。
func _add_block_collision(r: Rect2) -> void:
	var cx := r.position.x + r.size.x * 0.5
	var cz := r.position.y + r.size.y * 0.5
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(r.size.x, 4.0, r.size.y)
	cs.shape = bs
	cs.position = Vector3(0, 2.0, 0)
	sb.add_child(cs)
	sb.position = Vector3(cx, height_at(cx, cz), cz)
	add_child(sb)

func _wall(p0: Vector2, p1: Vector2, base: float, top: float, col: Color, ruin: float) -> void:
	var from := p0
	var dir := p1 - p0
	var total := dir.length()
	if total < 0.5:
		return
	dir = dir / total
	var seg := rng.randi_range(2, 4)
	var step := total / float(seg)
	for i in seg:
		var mid := from + dir * (step * (float(i) + 0.5))
		var h := top
		var rr := rng.randf()
		if rr < 0.3 - ruin * 0.16:
			h = base                                   # 塌到底，只剩墙基
		elif rr < 0.55 - ruin * 0.2:
			h = lerpf(base, top, rng.randf_range(0.35, 0.7))   # 半截
		var c := col.lerp(C_BRICK, rng.randf_range(0.0, 0.55))
		if rng.randf() < 0.16:
			c = c.lerp(C_MOSS, 0.45)
		var thickness := 0.42
		var along_x := absf(dir.x) > 0.5
		var size := Vector3(step * 0.98, h, thickness) if along_x else Vector3(thickness, h, step * 0.98)
		var y: float = height_at(mid.x, mid.y)
		# 砖缝分层：整段墙拆成若干层薄砖，层间留一道暗缝。
		# 平面着色下这是唯一不靠贴图也能让人读出"砖墙"的办法，
		# 也是 45° 俯视斜光里唯一会出现水平线的地方（否则就是一整块蓝板）。
		var courses := maxi(2, int(round(h / 0.34)))
		var ch := h / float(courses)
		for ci in courses:
			var cy: float = y + ch * (float(ci) + 0.5)
			var cc: Color = c.darkened(0.06) if ci % 2 == 1 else c
			if ci == 0:
				cc = c.darkened(0.34)   # 墙脚返潮，比上面深一档
			MeshKit.box(st, Vector3(mid.x, cy, mid.y), Vector3(size.x, ch * 0.94, size.z), cc)
		# 勒脚：外凸一圈，让墙根不像是插在石板里
		MeshKit.box(st, Vector3(mid.x, y + 0.16, mid.y),
			Vector3(size.x + 0.05, 0.32, size.z + 0.07), c.darkened(0.42))

		# 墙头瓦：中式院墙最省的一条"认得出是中国"的剪影
		if h > base + 0.3:
			var cap := Vector3(step * 1.0, 0.11, thickness + 0.26) if along_x else Vector3(thickness + 0.26, 0.11, step * 1.0)
			MeshKit.box(st, Vector3(mid.x, y + h + 0.04, mid.y), cap, C_TILE)
			# 瓦垄：两道细棱，斜光下能看出是瓦不是水泥
			for w in 2:
				var off := -step * 0.22 + w * step * 0.44
				var rp := Vector3(mid.x + off, y + h + 0.1, mid.y) if along_x else Vector3(mid.x, y + h + 0.1, mid.y + off)
				var rs := Vector3(0.06, 0.05, thickness + 0.3) if along_x else Vector3(thickness + 0.3, 0.05, 0.06)
				MeshKit.box(st, rp, rs, C_TILE.darkened(0.35))

		# 屋檐：两侧各挑出一条深色薄檐。
		# 从 45° 俯视看，这条檐是"中式巷子"最省的一个符号，比任何贴图都直接。
		if h > 2.5:
			var ev := 0.46
			var ey := y + h - 0.12
			if along_x:
				MeshKit.box(st, Vector3(mid.x, ey, mid.y - ev * 0.5), Vector3(step * 1.02, 0.07, ev), C_TILE)
				MeshKit.box(st, Vector3(mid.x, ey, mid.y + ev * 0.5), Vector3(step * 1.02, 0.07, ev), C_TILE)
			else:
				MeshKit.box(st, Vector3(mid.x - ev * 0.5, ey, mid.y), Vector3(ev, 0.07, step * 1.02), C_TILE)
				MeshKit.box(st, Vector3(mid.x + ev * 0.5, ey, mid.y), Vector3(ev, 0.07, step * 1.02), C_TILE)

		# 窗洞：暗盒 + 木格栅，让墙面有尺度参照（不然就是一堵蓝墙）
		if h > 2.0 and rng.randf() < 0.42:
			var wy := y + h * 0.58
			var ww := 0.72
			var wh := 0.86
			var np := Vector3(mid.x, wy, mid.y) if along_x else Vector3(mid.x, wy, mid.y)
			var ns := Vector3(ww, wh, thickness * 1.06) if along_x else Vector3(thickness * 1.06, wh, ww)
			MeshKit.box(st, np, ns, Color(0.018, 0.018, 0.022))
			for g in 3:
				var gx := -ww * 0.36 + g * ww * 0.36
				var bp := Vector3(mid.x + gx, wy, mid.y) if along_x else Vector3(mid.x, wy, mid.y + gx)
				var bs := Vector3(0.045, wh * 0.96, thickness * 1.1) if along_x else Vector3(thickness * 1.1, wh * 0.96, 0.045)
				MeshKit.box(st, bp, bs, C_BEAM)
			for g in 2:
				var gy := wy - wh * 0.24 + g * wh * 0.48
				var hp := Vector3(mid.x, gy, mid.y)
				var hs := Vector3(ww, 0.045, thickness * 1.1) if along_x else Vector3(thickness * 1.1, 0.045, ww)
				MeshKit.box(st, hp, hs, C_BEAM)

		# 斑驳：几片掉灰的墙皮，颜色差一点点就够，不用贴图
		for k in rng.randi_range(0, 2):
			var pp := Vector3(mid.x + rng_offset(step * 0.3), y + rng_offset(h * 0.3) + h * 0.5, mid.y) if along_x else Vector3(mid.x, y + rng_offset(h * 0.3) + h * 0.5, mid.y + rng_offset(step * 0.3))
			var ps := Vector3(rng.randf_range(0.2, 0.5), rng.randf_range(0.25, 0.6), thickness * 1.04) if along_x else Vector3(thickness * 1.04, rng.randf_range(0.25, 0.6), rng.randf_range(0.2, 0.5))
			MeshKit.box(st, pp, ps, c.lerp(Color(0.42, 0.4, 0.35), rng.randf_range(0.2, 0.55)))

# ------------------------------------------------------------------ 灯笼
func _lantern(base: Vector3) -> void:
	lantern_count += 1
	var y := base.y + 2.0
	lantern_positions.append(Vector3(base.x, y, base.z))
	MeshKit.box(st, Vector3(base.x, y + 0.42, base.z), Vector3(0.03, 0.85, 0.03), Color(0.04, 0.036, 0.032))
	# 灯身（自发光合并网格）
	MeshKit.cyl(st_glow, Vector3(base.x, y - 0.15, base.z), 0.17, 0.17, 0.3, 10, C_LANTERN_SKIN)
	MeshKit.cyl(st, Vector3(base.x, y - 0.2, base.z), 0.075, 0.1, 0.055, 8, Color(0.04, 0.032, 0.026))
	MeshKit.cyl(st, Vector3(base.x, y + 0.145, base.z), 0.1, 0.075, 0.055, 8, Color(0.04, 0.032, 0.026))
	# 流苏
	MeshKit.box(st, Vector3(base.x, y - 0.26, base.z), Vector3(0.03, 0.16, 0.03), Color(0.35, 0.08, 0.06))

func _commit_structures() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.commit(st)
	mi.material_override = MeshKit.vc_material()
	add_child(mi)

	var mg := MeshInstance3D.new()
	mg.mesh = MeshKit.commit(st_glow)
	var gm := MeshKit.vc_material()
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.36, 0.13)
	gm.emission_energy_multiplier = 1.15
	gm.albedo_color = Color(1, 1, 1, 1)
	mg.material_override = gm
	mg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mg)

## 光晕 + 点光源：兼容渲染器没有 glow 后处理，加法混合公告板是最可靠也最便宜的做法。
## 点光源只保留最近的 N 盏（见 _tick_lights），因为兼容渲染器每物体光照上限是 8 盏。
func _build_glow_quads() -> void:
	var tex := _glow_tex()
	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lantern_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lantern_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lantern_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	lantern_mat.albedo_texture = tex
	lantern_mat.albedo_color = Color(1.0, 0.48, 0.2, 0.4)
	lantern_mat.disable_receive_shadows = true

	for p in lantern_positions:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.9, 2.9)
		q.mesh = qm
		q.material_override = lantern_mat
		q.position = p
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
		var lt := OmniLight3D.new()
		lt.light_color = Color(1.0, 0.68, 0.40)
		lt.light_energy = 2.4
		lt.omni_range = 12.0
		lt.omni_attenuation = 1.15
		lt.shadow_enabled = false
		lt.position = p
		lt.set_meta("is_lamp", true)
		add_child(lt)
		lamps.append(lt)

	var fire_mat := lantern_mat.duplicate() as StandardMaterial3D
	fire_mat.albedo_color = Color(1.0, 0.5, 0.18, 0.36)
	for p in brazier_positions:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.8, 2.8)
		q.mesh = qm
		q.material_override = fire_mat
		q.position = p
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
		var lt := OmniLight3D.new()
		lt.light_color = Color(1.0, 0.52, 0.22)
		lt.light_energy = 3.0
		lt.omni_range = 8.5
		lt.omni_attenuation = 1.25
		lt.shadow_enabled = false
		lt.position = p
		add_child(lt)
		lamps.append(lt)

## 地上的暖光池：灯笼照到石板上的那一圈光。
## 为什么不用真实点光源硬照：兼容渲染器每物体最多 8 盏灯，一块石板同时被 3 盏灯照
## 就要吃掉 1/3 预算；而"地上一团暖光"本身是 GD23 明确要求的画面结构
## （暖色相 58.4%、32×18 栅格中部两竖列暖光团块），用一张加法混合的贴片最稳也最省。
## 全部灯光池合并进 1 个 ArrayMesh = 1 次 draw call。
func _build_light_pools() -> void:
	var pst := MeshKit.begin()
	var centers: Array[Vector3] = []
	for p in lantern_positions:
		centers.append(Vector3(p.x, 0, p.z))
	for p in brazier_positions:
		centers.append(Vector3(p.x, 0, p.z))
	# 每个池子按半径切 5 圈：alpha 走 (1-r/R)^1.8 的平滑衰减。
	# 早前只切 3 圈、中心强度给到 0.8，结果是地上一块边缘能看出来的亮盘子。
	const POOL_R := 3.75
	const POOL_A := 0.62
	var bands := 5
	for c in centers:
		var y: float = height_at(c.x, c.z) + 0.052
		var steps := 22
		for bi in bands:
			var r0 := POOL_R * float(bi) / float(bands)
			var r1 := POOL_R * float(bi + 1) / float(bands)
			var a0 := POOL_A * pow(1.0 - r0 / POOL_R, 1.8)
			var a1 := POOL_A * pow(1.0 - r1 / POOL_R, 1.8)
			for i in steps:
				var t0 := TAU * float(i) / float(steps)
				var t1 := TAU * float(i + 1) / float(steps)
				var p00 := Vector3(c.x + cos(t0) * r0, y, c.z + sin(t0) * r0)
				var p01 := Vector3(c.x + cos(t1) * r0, y, c.z + sin(t1) * r0)
				var p10 := Vector3(c.x + cos(t0) * r1, y, c.z + sin(t0) * r1)
				var p11 := Vector3(c.x + cos(t1) * r1, y, c.z + sin(t1) * r1)
				var ca := Color(1.0, 0.64, 0.32, a0)
				var cb := Color(1.0, 0.64, 0.32, a1)
				MeshKit.tri(pst, p00, ca, p01, ca, p11, cb)
				MeshKit.tri(pst, p00, ca, p11, cb, p10, cb)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.commit(pst)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## 只点亮离主角最近的 10 盏：远处的灯笼已经是雾里的一团光晕，不需要真实照明。
func _tick_lights(hero_pos: Vector3) -> void:
	if lamps.is_empty():
		return
	for l in lamps:
		l.visible = false
	var order: Array = []
	for l in lamps:
		order.append([l.global_position.distance_squared_to(hero_pos), l])
	order.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(10, order.size()):
		var l: OmniLight3D = order[i][1]
		l.visible = true

func _glow_tex() -> ImageTexture:
	var size := 96
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size / 2.0, size / 2.0)
	for y in size:
		for x in size:
			var d := Vector2(x, y).distance_to(c) / (size / 2.0)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * a))
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------------ 远景
## 外圈黑墙：把世界边界藏进夜色里，玩家看到的只有越来越黑，不是空白天空。
func _build_far_wall() -> void:
	var ring := 14
	for i in ring:
		var a := TAU * float(i) / float(ring) + rng.randf_range(-0.05, 0.05)
		var d := rng.randf_range(29.5, 33.0)
		var h := rng.randf_range(5.0, 9.5)
		var w := rng.randf_range(6.0, 11.0)
		MeshKit.box(st, Vector3(cos(a) * d, h * 0.5 - 0.5, sin(a) * d),
			Vector3(w, h, rng.randf_range(3.0, 6.0)), Color(0.175, 0.182, 0.196), Basis(Vector3.UP, -a))

# ------------------------------------------------------------------ 瓦砾
func _build_debris() -> void:
	for group in 2:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.16, 0.2) if group == 0 else Vector3(0.5, 0.26, 0.36)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = bm
		var ts: Array[Transform3D] = []
		var cs: Array[Color] = []
		var want := 320 if group == 0 else 90
		var tries := 0
		while ts.size() < want and tries < want * 16:
			tries += 1
			var x := rng.randf_range(-29.0, 29.0)
			var z := rng.randf_range(-29.0, 29.0)
			# 瓦砾集中在墙脚 0.9m 内：废墟的重力方向才是可信的
			var near_wall := false
			for r in blocks:
				var q := Vector2(clampf(x, r.position.x, r.end.x), clampf(z, r.position.y, r.end.y))
				if Vector2(x, z).distance_to(q) < 0.9:
					near_wall = true
					break
			if not near_wall:
				continue
			var h: float = height_at(x, z)
			var s := rng.randf_range(0.6, 1.5)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.55, 1.2), s))
			ts.append(Transform3D(basis, Vector3(x, h + 0.06, z)))
			cs.append(Color(0.16, 0.155, 0.145).lerp(Color(0.29, 0.27, 0.25), rng.randf()))
		mm.instance_count = ts.size()
		for i in ts.size():
			mm.set_instance_transform(i, ts[i])
			mm.set_instance_color(i, cs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = MeshKit.vc_material()
		add_child(mmi)

## 火盆：贴地的暖光池。GD23 要求"中下部最亮、四周全暗"，
## 只靠高处灯笼做不到，必须有地面暖光斑。
func _build_braziers() -> void:
	var spots: Array[Vector2] = []
	var tries := 0
	while spots.size() < 6 and tries < 400:
		tries += 1
		var x := rng.randf_range(-24.0, 24.0)
		var z := rng.randf_range(-24.0, 24.0)
		if in_block(x, z):
			continue
		if Vector2(x, z).length() < 4.5:
			continue
		var ok := true
		for s in spots:
			if Vector2(x, z).distance_to(s) < 9.0:
				ok = false
				break
		if not ok:
			continue
		spots.append(Vector2(x, z))

	for s in spots:
		brazier_count += 1
		var by: float = height_at(s.x, s.y)
		for k in 3:
			var a := TAU * float(k) / 3.0
			MeshKit.box(st, Vector3(s.x + cos(a) * 0.24, by + 0.26, s.y + sin(a) * 0.24),
				Vector3(0.06, 0.52, 0.06), Color(0.128, 0.118, 0.108),
				Basis(Vector3.BACK, cos(a) * 0.18))
		MeshKit.cyl(st, Vector3(s.x, by + 0.44, s.y), 0.2, 0.34, 0.22, 8, Color(0.145, 0.132, 0.118))
		# 炭火不是一个发光的蛋：三团大小不一的火，加一圈暗炭
		MeshKit.sphere(st_glow, Vector3(s.x, by + 0.6, s.y), 0.13, 7, 3, Color(0.9, 0.36, 0.12), 1.5)
		MeshKit.sphere(st_glow, Vector3(s.x + 0.07, by + 0.7, s.y - 0.05), 0.08, 6, 3, Color(1.0, 0.55, 0.2), 1.9)
		MeshKit.sphere(st_glow, Vector3(s.x - 0.08, by + 0.64, s.y + 0.06), 0.06, 6, 3, Color(1.0, 0.62, 0.24), 1.7)
		brazier_positions.append(Vector3(s.x, by + 0.72, s.y))

func _build_dead_trees() -> void:
	var placed := 0
	var tries := 0
	while placed < 6 and tries < 240:
		tries += 1
		var x := rng.randf_range(-26.0, 26.0)
		var z := rng.randf_range(-26.0, 26.0)
		if in_block(x, z) or Vector2(x, z).length() < 5.0:
			continue
		var y: float = height_at(x, z)
		var lean := rng.randf_range(-0.07, 0.07)
		MeshKit.cyl(st, Vector3(x, y, z), 0.17, 0.07, 3.2, 6, Color(0.192, 0.178, 0.158),
			Basis(Vector3.BACK, lean))
		for k in rng.randi_range(3, 5):
			var ang := rng.randf() * TAU
			var hh := rng.randf_range(1.5, 2.9)
			var ln := rng.randf_range(0.9, 1.7)
			MeshKit.cyl(st, Vector3(x + cos(ang) * 0.2, y + hh, z + sin(ang) * 0.2),
				0.06, 0.02, ln, 5, Color(0.192, 0.178, 0.158),
				Basis(Vector3.BACK, cos(ang) * 0.9) * Basis(Vector3.RIGHT, -sin(ang) * 0.9))
		placed += 1

# ------------------------------------------------------------------ 纸钱
## 飘落的纸钱与灰烬：这镇子只烧纸、不住人。
func _build_paper_fall() -> void:
	var tex := _glow_tex()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.13)
	var base_mat := StandardMaterial3D.new()
	base_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	base_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	base_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	base_mat.albedo_texture = tex
	base_mat.disable_receive_shadows = true

	var p := CPUParticles3D.new()
	p.mesh = quad
	var m := base_mat.duplicate() as StandardMaterial3D
	m.albedo_color = Color(0.85, 0.8, 0.68, 0.5)
	p.material_override = m
	p.amount = 80
	p.lifetime = 16.0
	p.preprocess = 16.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(26.0, 0.6, 26.0)
	p.direction = Vector3(0.15, -1.0, 0.1)
	p.spread = 22.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.5
	p.gravity = Vector3(0.3, -0.24, 0.1)
	p.angular_velocity_min = -50.0
	p.angular_velocity_max = 50.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	p.position = Vector3(0, 7.0, 0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)

	var p2 := CPUParticles3D.new()
	p2.mesh = quad
	var m2 := base_mat.duplicate() as StandardMaterial3D
	m2.albedo_color = Color(0.4, 0.38, 0.36, 0.38)
	p2.material_override = m2
	p2.amount = 46
	p2.lifetime = 20.0
	p2.preprocess = 20.0
	p2.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p2.emission_box_extents = Vector3(24.0, 0.5, 24.0)
	p2.direction = Vector3(-0.1, -1.0, 0.05)
	p2.spread = 30.0
	p2.initial_velocity_min = 0.1
	p2.initial_velocity_max = 0.3
	p2.gravity = Vector3(-0.18, -0.14, 0.06)
	p2.scale_amount_min = 0.4
	p2.scale_amount_max = 1.1
	p2.position = Vector3(0, 6.5, 0)
	p2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p2)

# ------------------------------------------------------------------ 出生点
## 出生点放在中心神龛南侧的巷子里：开局面前是一条巷、背后有灯，不是空地中央。
func _pick_spawn() -> void:
	var cands := [Vector3(0, 0, 6.2), Vector3(0, 0, -6.2), Vector3(6.2, 0, 0), Vector3(-6.2, 0, 0),
		Vector3(4.8, 0, 4.8), Vector3(-4.8, 0, 4.8), Vector3(4.8, 0, -4.8), Vector3(-4.8, 0, -4.8)]
	for c in cands:
		var v: Vector3 = c
		if not in_block(v.x, v.z):
			v.y = height_at(v.x, v.z)
			spawn_point = v
			return
	spawn_point = Vector3(0, height_at(0, 8.0), 8.0)

## 灯杆：不用依附墙体，可以钉在巷子中间的任何位置。
## 出生点四周必放四根，保证"打开游戏第一帧就有暖光"，不靠运气。
func _build_spawn_lights() -> void:
	var sp := spawn_point
	var spots := [
		Vector3(sp.x + 2.6, 0, sp.z + 2.2),
		Vector3(sp.x - 2.8, 0, sp.z + 1.4),
		Vector3(sp.x + 2.2, 0, sp.z - 3.0),
		Vector3(sp.x - 2.4, 0, sp.z - 3.4),
	]
	for p in spots:
		var v: Vector3 = p
		if in_block(v.x, v.z):
			continue
		v.y = height_at(v.x, v.z)
		_lantern_pole(v)

## 晾衣竿：横跨巷子的细杆 + 一两片垂布。
## 作用是补"人住过"的证据，也给 45° 俯视画面加一层横向线，避免全是竖直墙面。
func _build_laundry_lines() -> void:
	var made := 0
	var tries := 0
	while made < 5 and tries < 120:
		tries += 1
		var x := rng.randf_range(-18.0, 18.0)
		var z := rng.randf_range(-18.0, 18.0)
		if in_block(x, z):
			continue
		# 找最近的墙，把竿子搭过去
		var best := Vector2(999, 999)
		var bd := 999.0
		for r in blocks:
			var q := Vector2(clampf(x, r.position.x, r.end.x), clampf(z, r.position.y, r.end.y))
			var dd := Vector2(x, z).distance_to(q)
			if dd < bd:
				bd = dd
				best = q
		if bd > 2.6:
			continue
		var y: float = height_at(x, z) + 3.0
		var dirv := Vector2(best.x - x, best.y - z)
		if dirv.length() < 0.1:
			continue
		dirv = dirv.normalized()
		var ln := bd + 0.9
		var mid := Vector2(x, z) + dirv * ln * 0.5
		var ang := atan2(dirv.x, dirv.y)
		MeshKit.cyl(st, Vector3(mid.x - dirv.x * ln * 0.5, y, mid.y - dirv.y * ln * 0.5), 0.035, 0.03, ln, 5,
			Color(0.16, 0.14, 0.1), Basis(Vector3.UP, -ang) * Basis(Vector3.RIGHT, PI * 0.5))
		# 垂布：两片，一深一浅
		for k in 2:
			var t := 0.3 + k * 0.34
			var p2 := Vector2(mid.x - dirv.x * ln * 0.5 + dirv.x * ln * t, mid.y - dirv.y * ln * 0.5 + dirv.y * ln * t)
			var hh := rng.randf_range(0.5, 0.95)
			var cc: Color = [Color(0.42, 0.4, 0.36), Color(0.22, 0.16, 0.14), Color(0.3, 0.3, 0.33)][rng.randi() % 3]
			MeshKit.box(st, Vector3(p2.x, y - hh * 0.5, p2.y), Vector3(0.42, hh, 0.03), cc, Basis(Vector3.UP, -ang))
		made += 1

func _lantern_pole(base: Vector3) -> void:
	var top := base.y + 2.55
	MeshKit.cyl(st, Vector3(base.x, base.y, base.z), 0.075, 0.055, 2.55, 7, Color(0.14, 0.12, 0.1))
	MeshKit.box(st, Vector3(base.x + 0.28, top - 0.05, base.z), Vector3(0.62, 0.06, 0.06), Color(0.14, 0.12, 0.1))
	_lantern(Vector3(base.x + 0.55, top - 0.62, base.z))

func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
