extends Node3D
## 镇域 · V8 — 3D 低模地图 + 2D 纸片主角（PokéBonk 视觉结构）
## 分工：world 生成 3D 场景；hero 是唯一 2D 纸片；敌人是低模 3D；
## 战斗由刀光/投射物/AoE 表达，不伪造不存在的攻击帧。

const PLAY_LIMIT := 30.0
const BOSS_TIME := 150.0
const FAIL_TIME := 180.0

var map_seed := 0
var spawn_point := Vector3.ZERO
var world_desert: Node3D
const DesertScript := preload("res://scripts/desert.gd")

## 荒漠镜头：比巷战更远、更平，让地平线和远处沙丘进画面。
## 俯角从 42° 降到 ~33°：视野上沿因此接近水平（约 +8°），天空才会露出来。
## 这是"开阔感"的关键——镜头不平，怎么加都像在坑里看沙子。
const CAM_OFFSET := Vector3(0, 6.62, 13.91)
var hero_light: OmniLight3D

var hero: Hero
var cam: Camera3D
var enemies: Array[Enemy] = []
var gems: Array[Node3D] = []
var fx: Array[Dictionary] = []
var bolts: Array[Dictionary] = []

var time := 0.0
var kills := 0
var level := 1
var xp := 0
var xp_need := 6
var wave := 0
var next_wave := 0.0
var boss_spawned := false
var state := "play"

var atk_cd := 0.0
var skill_cd := {"qi": 0.0, "slam": 0.0, "ring": 0.0}
var stats := {
	"power": 1.0,
	"haste": 1.0,
	"range": 1.0,
	"move": 1.0,
	"hp": 1.0,
}

var hud: CanvasLayer
var root_ui: Control
var hp_fill: ColorRect
var xp_fill: ColorRect
var time_label: Label
var kill_label: Label
var lv_label: Label
var skill_panels: Array[Panel] = []
var skill_labels: Array[Label] = []
var boss_bar: Panel
var boss_fill: ColorRect
var card_layer: Control
var over_layer: Control
var over_title: Label
var over_sub: Label
var font: Font
var shot_delay := -1.0
var shot_path := "user://shot.png"
var demo := false
var demo_t := 0.0
var auto_pick_t := 0.35
var enemy_shots: Array[Dictionary] = []
var light_t := 0.15
var fps_sum := 0.0
var fps_n := 0
var fps_warm := 0
var lineup := false

func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_delay = float(a.substr(7))
		elif a.begins_with("--out="):
			shot_path = a.substr(6)
		elif a == "--demo":
			demo = true
		elif a == "--lineup":
			lineup = true
	font = _load_font()
	_build_world()
	_spawn_hero()
	_build_hud()
	if lineup:
		_show_lineup()
	else:
		next_wave = 1.5
	_update_hud()

func _load_font() -> Font:
	var f := load("res://assets/fonts/ui.ttf")
	if f is Font:
		return f
	return ThemeDB.fallback_font

func _capture() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_path)
	print("SHOT_SAVED ", shot_path, " hero=", hero.global_position, " enemies=", enemies.size(), " seed=", map_seed,
		" fps_avg=", snappedf(float(fps_n) / maxf(fps_sum, 0.001), 0.1), " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()

# ---------------------------------------------------------------- world
## 世界构建交给 desert.gd（荒漠开阔地形）；旧的 town.gd 保留但不再挂载，
## 需要回到巷战地图时把 Desert 换回 Town 即可（两者接口一致）。
func _build_world() -> void:
	var fixed_seed := OS.get_environment("SEED")
	map_seed = int(fixed_seed) if fixed_seed != "" else randi() % 999983
	world_desert = DesertScript.new()
	add_child(world_desert)
	world_desert.call("build", map_seed)
	spawn_point = world_desert.get("spawn_point")
	_build_env()
	_build_camera()
	print("ADAPTER ", RenderingServer.get_video_adapter_name(), " | ", RenderingServer.get_video_adapter_vendor())
	print("MAP_READY seed=", map_seed, " landmarks=", world_desert.get("landmarks").size(),
		" spawn=", spawn_point)

func height_at(x: float, z: float) -> float:
	if world_desert == null:
		return 0.0
	return world_desert.call("height_at", x, z)

## 美术调参钩子：环境变量覆盖同名参数，不设就走默认值。
## 存在的理由：GD23 的亮度合同是可用像素统计判定的，靠眼睛调没有收敛点，
## 必须能「改一个数 → 出一张图 → 量一次直方图」地扫。tools/measure.py 是配套的量尺。
func _tune(key: String, def: float) -> float:
	var v := OS.get_environment(key)
	if v == "":
		return def
	return v.to_float()

## 荒漠日间环境：高天光 + 暖阳光 + 远处沙尘雾。
## 和夜色城市的差别不只是颜色：沙漠要"亮得通透"，光比大才有沙丘的明暗面，
## 所以环境光压低、方向光抬高，反差靠太阳而不是靠雾。
## 主角是自发光纸片，环境光太低会让他比场景还亮，因此地板设在 0.75 左右。
func _build_env() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.62, 0.92)
	e.background_energy_multiplier = 0.85   # BG_COLOR 默认被当反照率算，不提能量会暗成灰
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(
		_tune("AMB_R", 0.62), _tune("AMB_G", 0.68), _tune("AMB_B", 0.82))
	e.ambient_light_energy = _tune("AMB_E", 0.72)
	e.ambient_light_sky_contribution = 0.0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	if OS.get_environment("TM") == "linear":
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	elif OS.get_environment("TM") == "filmic":
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = _tune("EXPO", 0.82)
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_light_color = Color(0.86, 0.80, 0.68)   # 沙尘色的雾，不是灰雾
	e.fog_light_energy = 1.0
	e.fog_density = _tune("FOG", 0.0032)
	e.fog_aerial_perspective = 0.85      # 远山被沙尘吃掉，纵深靠这个
	e.fog_sky_affect = 0.0               # 天空不吃雾：否则地平线上方会糊成一条灰带
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.3
	we.environment = e
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -62, 0)
	sun.light_color = Color(1.0, 0.93, 0.78)
	sun.light_energy = _tune("SUN_E", 0.95)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 95.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 46.0
	cam.far = 130.0
	cam.position = spawn_point + CAM_OFFSET
	add_child(cam)
	cam.current = true
	cam.look_at(spawn_point + Vector3(0, 1.0, 0), Vector3.UP)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.92
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m

func _spawn_hero() -> void:
	hero = Hero.new()
	hero.world_limit = PLAY_LIMIT
	add_child(hero)
	var frames: Array[Texture2D] = []
	for i in 8:
		var path := "res://assets/hero/run-%02d.png" % (i + 1)
		var tex := load(path)
		if tex is Texture2D:
			frames.append(tex)
	if frames.size() < 8:
		push_error("hero frames missing: %d" % frames.size())
	hero.setup(frames)
	hero.global_position = spawn_point
	# 随身微光：灯笼之间必然有暗区，光靠环境光会出现"整条巷子全黑"的不可玩段落。
	# 不挂在角色节点下（角色是 2D 纸片，光源跟 3D 位置走更稳）。
	var halo := OmniLight3D.new()
	halo.light_color = Color(1.0, 0.74, 0.48)
	halo.light_energy = 1.15
	halo.omni_range = 7.5
	halo.omni_attenuation = 1.5
	halo.shadow_enabled = false
	halo.position = spawn_point + Vector3(0, 1.6, 0)
	add_child(halo)
	hero_light = halo

## 把主角所在位置的光色算出来交给纸片人贴图染色。
## 这是"场景与人物同一张画"的核心：主角是自发光预渲染片，不会自己变亮变暗，
## 场景里加再多灯也照不到他，永远是贴上去的一块亮片。
## 这里按最近几盏灯的贡献算出暖/冷偏色，再归一化到固定亮度——
## 亮处偏暖（灯笼）、暗处偏冷（月光），总亮度保持不变，主角因此既不吃暗也不抢画面。
func _tick_hero_scene_light() -> void:
	if hero == null or world_desert == null:
		return
	var p := hero.global_position + Vector3(0, 1.0, 0)
	var cool := Color(0.80, 0.83, 0.92)   # 暗巷里的冷底：只差一丝蓝，不要染成紫
	var r := cool.r
	var g := cool.g
	var b := cool.b
	for ln in world_desert.get("lamps"):
		var l: OmniLight3D = ln
		if not l.visible:
			continue
		var d: float = l.global_position.distance_to(p)
		var k := clampf(1.0 - d / maxf(l.omni_range, 0.1), 0.0, 1.0)
		k *= k
		if k <= 0.0:
			continue
		r += l.light_color.r * k * 0.62
		g += l.light_color.g * k * 0.62
		b += l.light_color.b * k * 0.62
	var lum := 0.2126 * r + 0.7152 * g + 0.0722 * b
	if lum < 0.001:
		return
	# 归一化保亮度：只换色相不改明度，否则主角会在暗巷里消失
	var s := 1.06 / lum
	hero.apply_scene_light(Color(minf(r * s, 1.35), minf(g * s, 1.35), minf(b * s, 1.35)))

# ---------------------------------------------------------------- combat
func _process(delta: float) -> void:
	if delta > 0.0 and fps_warm > 90:
		fps_sum += delta
		fps_n += 1
	else:
		fps_warm += 1
	if shot_delay > 0.0:
		shot_delay -= delta
		if shot_delay <= 0.0:
			_capture()
	if demo and hero != null:
		demo_t += delta
		var tgt := _nearest(24.0)
		if tgt != null:
			var to_t := tgt.global_position - hero.global_position
			hero.demo_dir = Vector2(to_t.x, to_t.z).normalized()
		else:
			hero.demo_dir = Vector2(cos(demo_t * 0.5), sin(demo_t * 0.5)) * 0.6
	if state == "levelup" and demo:
		_auto_pick(delta)
	if state != "play":
		return
	hero.global_position.y = height_at(hero.global_position.x, hero.global_position.z)
	time += delta
	_tick_attack(delta)
	_tick_enemies(delta)
	_tick_gems(delta)
	_tick_fx(delta)
	_tick_shots(delta)
	_tick_waves(delta)
	_tick_camera(delta)
	light_t -= delta
	if light_t <= 0.0:
		light_t = 0.25
		if world_desert != null:
			world_desert.call("_tick_lights", hero.global_position)
	if hero_light != null:
		hero_light.global_position = hero.global_position + Vector3(0, 1.6, 0)
	_tick_hero_scene_light()
	if world_desert != null:
		world_desert.call("_tick_occlude", cam.global_position, hero.global_position)
	_update_hud()

	if hero.hp <= 0.0:
		_game_over("败", "行者在旧城断巷倒下")
	elif time >= FAIL_TIME and not boss_spawned:
		_game_over("败", "纸新娘没有出门，灵潮退了")
	elif boss_spawned and enemies.is_empty():
		_win()

## 美术校对用：把名录里 8 种怪一字排开，一帧看完比例、剪影与配色。
## 只由 --lineup 触发，正常游戏不会走到这里。
func _show_lineup() -> void:
	state = "lineup"
	demo = false
	hero.demo_dir = Vector2.ZERO
	var base: Vector3 = world_desert.call("open_spot", 5.5)
	hero.global_position = base
	cam.position = base + Vector3(0, 5.4, 7.6)
	cam.look_at(base + Vector3(0, 1.0, 0), Vector3.UP)
	# 校对专用补光：只在这一条调试分支里加，正常游戏不出现
	for k in 2:
		var lt := OmniLight3D.new()
		lt.light_color = Color(1.0, 0.86, 0.72)
		lt.light_energy = 9.0
		lt.omni_range = 16.0
		lt.omni_attenuation = 1.0
		lt.position = base + Vector3(-2.5 + float(k) * 5.0, 4.2, 2.6)
		add_child(lt)

	var kinds := ["wisp", "paper", "umbrella", "candle", "papersoul", "headless", "embrace", "bride"]
	for i in kinds.size():
		var row := i / 4
		var col := i % 4
		var x := base.x - 2.9 + float(col) * 1.9
		var z := base.z - 2.6 + float(row) * 2.6
		_spawn_enemy_at(kinds[i], 1, Vector3(x, 0, z))
	if shot_delay <= 0.0:
		shot_delay = 1.2

func _auto_pick(delta: float) -> void:
	auto_pick_t -= delta
	if auto_pick_t <= 0.0 and card_layer != null:
		var btns := card_layer.get_children().filter(func(n): return n is Button)
		if btns.size() > 0:
			btns[0].emit_signal("pressed")

func _tick_attack(delta: float) -> void:
	atk_cd = maxf(0.0, atk_cd - delta)
	for k in skill_cd.keys():
		skill_cd[k] = maxf(0.0, float(skill_cd[k]) - delta)

	if Input.is_physical_key_pressed(KEY_SPACE):
		hero.try_dash()
	if atk_cd <= 0.0 and not enemies.is_empty():
		_normal_attack()

	if skill_cd["qi"] <= 0.0:
		_cast_qi()
	if skill_cd["slam"] <= 0.0:
		_cast_slam()
	if skill_cd["ring"] <= 0.0:
		_cast_ring()

func _nearest(max_dist: float, from: Vector3 = Vector3.INF) -> Enemy:
	var origin := from if from != Vector3.INF else hero.global_position
	var best: Enemy = null
	var bd := max_dist
	for e in enemies:
		if e.dead:
			continue
		var d := origin.distance_to(e.global_position)
		if d < bd:
			bd = d
			best = e
	return best

func _normal_attack() -> void:
	atk_cd = hero.atk_interval / float(stats["haste"])
	var reach: float = 2.9 * float(stats["range"])
	var target := _nearest(reach + 0.6)
	if target == null:
		return
	var dir := (target.global_position - hero.global_position)
	dir.y = 0
	dir = dir.normalized()
	hero.attack_pose(0.16)
	_spawn_slash(hero.global_position + Vector3(0, 1.0, 0), dir, reach, deg_to_rad(105), Color(1.0, 0.80, 0.48))
	for e in enemies:
		if e.dead:
			continue
		var to := e.global_position - hero.global_position
		to.y = 0
		if to.length() > reach + e.radius:
			continue
		if dir.angle_to(to.normalized()) <= deg_to_rad(58):
			_damage(e, hero.power * float(stats["power"]), dir)

func _cast_qi() -> void:
	var target := _nearest(16.0)
	if target == null:
		return
	skill_cd["qi"] = 3.4
	var dir := (target.global_position - hero.global_position)
	dir.y = 0
	dir = dir.normalized()
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.5, 1.9)
	mesh.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.72, 0.93, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.92
	mesh.material_override = m
	add_child(mesh)
	mesh.global_position = hero.global_position + Vector3(0, 0.95, 0)
	mesh.rotation.y = atan2(dir.x, dir.z)
	bolts.append({"node": mesh, "dir": dir, "speed": 19.0, "life": 1.05, "dmg": hero.power * 1.5 * float(stats["power"]), "hit": {}})

func _cast_slam() -> void:
	var target := _nearest(4.4 * float(stats["range"]))
	if target == null:
		return
	skill_cd["slam"] = 6.2
	var center := hero.global_position
	var r: float = 3.2 * float(stats["range"])
	_spawn_ring(center, r, Color(0.85, 0.58, 0.26), 0.26)
	hero.attack_pose(0.22)
	for e in enemies:
		if e.dead:
			continue
		if center.distance_to(e.global_position) <= r + e.radius:
			var push := (e.global_position - center)
			push.y = 0
			_damage(e, hero.power * 2.1 * float(stats["power"]), push.normalized())

func _cast_ring() -> void:
	var target := _nearest(9.0)
	if target == null:
		return
	skill_cd["ring"] = 8.6
	var center := hero.global_position
	var r: float = 6.0 * float(stats["range"])
	_spawn_ring(center, r, Color(0.72, 0.88, 1.0), 0.20)
	for i in 8:
		var a := TAU * i / 8.0
		_spawn_bolt_line(center, Vector3(cos(a), 0, sin(a)), r)
	for e in enemies:
		if e.dead:
			continue
		if center.distance_to(e.global_position) <= r + e.radius:
			_damage(e, hero.power * 1.35 * float(stats["power"]), (e.global_position - center).normalized())

func _damage(e: Enemy, amount: float, dir: Vector3) -> void:
	var push := dir * 0.9
	e.global_position += push * 0.35
	if e.take_hit(amount):
		# 断头客：第一次倒下只是跪下，第二次击杀才能提取（名录里唯一需要二次击杀的怪）
		if e.kind == "headless" and not e.revived:
			e.revive_once()
			_spawn_ring(e.global_position, 1.2, Color(0.62, 0.16, 0.13), 0.20)
			return
		e.dead = true
		kills += 1
		_drop_gem(e.global_position, 1 if not e.is_boss else 12)
		if e.is_boss:
			for i in 10:
				_drop_gem(e.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 2)
		e.queue_free()
		enemies.erase(e)

# ---------------------------------------------------------------- fx
func _spawn_slash(center: Vector3, dir: Vector3, radius: float, arc: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	# 斩光不能给到 0.85：曝光拉起来之后它会直接烧成一块纯白，比主角还亮
	mat.albedo_color.a = 0.42
	mat.emission_enabled = true
	mat.emission = color * 0.35
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat)
	var base_ang := atan2(dir.x, dir.z)
	var steps := 22
	for i in steps + 1:
		var t := float(i) / float(steps)
		var a := base_ang - arc * 0.5 + arc * t
		var inner := radius * 0.55
		im.surface_set_uv(Vector2(t, 0))
		im.surface_add_vertex(Vector3(sin(a) * inner, 0, cos(a) * inner))
		im.surface_set_uv(Vector2(t, 1))
		im.surface_add_vertex(Vector3(sin(a) * radius, 0, cos(a) * radius))
	im.surface_end()
	mi.mesh = im
	mi.position = center
	add_child(mi)
	fx.append({"node": mi, "life": 0.22, "max": 0.22, "grow": 1.0, "mat": mat, "kind": "slash",
		"a0": 0.42})

## 环的浓度必须逐次给：早前统一写死 0.85，一个半径 1.2 的杂兵死亡环会变成占半屏的实心红圈。
func _spawn_ring(center: Vector3, radius: float, color: Color, alpha: float = 0.30) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	mat.albedo_color.a = alpha
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat)
	var steps := 40
	for i in steps + 1:
		var a := TAU * float(i) / float(steps)
		im.surface_add_vertex(Vector3(sin(a) * radius * 0.82, 0, cos(a) * radius * 0.82))
		im.surface_add_vertex(Vector3(sin(a) * radius, 0, cos(a) * radius))
	im.surface_end()
	mi.mesh = im
	mi.position = center + Vector3(0, 0.05, 0)
	add_child(mi)
	fx.append({"node": mi, "life": 0.42, "max": 0.42, "grow": 1.42, "mat": mat, "kind": "ring",
		"a0": alpha})

func _spawn_bolt_line(center: Vector3, dir: Vector3, length: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.05, length)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.78, 0.92, 1.0)
	mi.material_override = mat
	mi.position = center + Vector3(0, 0.06, 0) + dir * length * 0.5
	mi.rotation.y = atan2(dir.x, dir.z)
	add_child(mi)
	fx.append({"node": mi, "life": 0.3, "max": 0.3, "grow": 1.0, "mat": mat, "kind": "line"})

func _tick_fx(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for f in fx:
		f["life"] -= delta
		if f["life"] <= 0.0:
			if is_instance_valid(f["node"]):
				f["node"].queue_free()
			continue
		var t: float = f["life"] / f["max"]
		var mat: StandardMaterial3D = f["mat"]
		var a0: float = f.get("a0", 0.85)
		mat.albedo_color.a = pow(t, 0.7) * a0
		if f["kind"] == "ring":
			var s := lerpf(1.0, f["grow"], 1.0 - t)
			f["node"].scale = Vector3(s, 1, s)
		keep.append(f)
	fx = keep

	var bkeep: Array[Dictionary] = []
	for b in bolts:
		b["life"] -= delta
		var node: MeshInstance3D = b["node"]
		if b["life"] <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			continue
		node.position += b["dir"] * b["speed"] * delta
		for e in enemies:
			if e.dead or b["hit"].has(e.get_instance_id()):
				continue
			if node.global_position.distance_to(e.global_position) < 1.2 + e.radius:
				b["hit"][e.get_instance_id()] = true
				_damage(e, b["dmg"], b["dir"])
				if b["hit"].size() >= 3:
					b["life"] = 0.0
		bkeep.append(b)
	bolts = bkeep

# ---------------------------------------------------------------- enemies & waves
## 怪物行为全部走 GD25 名录的差异点，而不是同一坨东西换颜色：
## 纸扎人保持距离撒纸钱、红烛站桩放火、游魂·抱头贴身拖慢、断头客倒地再起。
func _tick_enemies(delta: float) -> void:
	var hero_pos := hero.global_position
	for i in enemies.size():
		var e := enemies[i]
		if e.dead or not is_instance_valid(e):
			continue
		var to := hero_pos - e.global_position
		to.y = 0
		var d := to.length()
		var dir := to.normalized() if d > 0.01 else Vector3.ZERO
		var approach := dir
		# 站位空间：近战怪停在主角外圈，不踩到主角身上。
		# 不做这一步的话 40 只怪会全部叠在主角坐标上，纸片人被彻底埋掉（实测过）。
		var standoff: float = e.radius + 1.05
		if e.stationary:
			approach = Vector3.ZERO
		elif d < standoff:
			approach = -dir * 0.9
		elif e.keep_dist > 0.0 and d < e.keep_dist:
			approach = -dir * 0.55          # 纸扎人退着撒纸钱
		elif e.keep_dist > 0.0 and d < e.keep_dist + 2.5:
			approach = Vector3.ZERO
		# 分离：避免怪潮叠成一坨
		var sep := Vector3.ZERO
		for j in enemies.size():
			if i == j:
				continue
			var o := enemies[j]
			var dv := e.global_position - o.global_position
			dv.y = 0
			var dl := dv.length()
			var want_d: float = (e.radius + o.radius) * 1.45
			if dl < want_d and dl > 0.001:
				sep += dv / dl * (want_d - dl)
		var move := approach * e.speed + sep * 4.0
		e.global_position += move * delta
		e.global_position.x = clampf(e.global_position.x, -PLAY_LIMIT, PLAY_LIMIT)
		e.global_position.z = clampf(e.global_position.z, -PLAY_LIMIT, PLAY_LIMIT)
		e.global_position.y = height_at(e.global_position.x, e.global_position.z)
		e.rotation.y = atan2(to.x, to.z)
		# 贴着镜头的怪会用一个巨大色块糊住画面，直接不画（遮挡优先级让给主角）
		e.visible = e.global_position.distance_squared_to(cam.global_position) > 12.0
		e.tick(delta)

		# 纸扎人·拾魂：远程撒纸钱
		if e.shoot_interval > 0.0:
			e.shoot_t -= delta
			if e.shoot_t <= 0.0 and d < 13.0:
				e.shoot_t = e.shoot_interval
				_enemy_shoot(e)

		# 红烛：原地燃放，靠近就烧
		if e.pulse_cd > 0.0:
			e.pulse_t -= delta
			if e.pulse_t <= 0.0:
				e.pulse_t = e.pulse_cd
				_candle_pulse(e)

		# 游魂·抱头：贴住就不放，持续拖慢
		if e.slow_aura and d < 1.6:
			hero.apply_slow(0.8)
			if e.atk_cd <= 0.0:
				e.atk_cd = 0.85
				hero.take_damage(e.damage * 0.55)

		# 纸新娘：袖中放纸人小队
		if e.is_boss:
			e.summon_t -= delta
			if e.summon_t <= 0.0:
				e.summon_t = 9.5
				for k in 2:
					_spawn_enemy_at("paper", 6, e.global_position + Vector3(randf_range(-2.2, 2.2), 0, randf_range(-2.2, 2.2)))
				_spawn_ring(e.global_position, 1.6, Color(0.7, 0.22, 0.16))

		# 接触伤害
		e.atk_cd = maxf(0.0, e.atk_cd - delta)
		if d < e.radius + 0.65 and e.atk_cd <= 0.0:
			e.atk_cd = 1.45
			if hero.take_damage(e.damage):
				_spawn_ring(hero.global_position, 1.0, Color(0.9, 0.32, 0.26))

## 敌方投射物：纸钱。慢、可躲、看得见，才叫远程威胁。
func _enemy_shoot(e: Enemy) -> void:
	var from := e.global_position + Vector3(0, 1.45, 0)
	var to := hero.global_position + Vector3(0, 0.8, 0)
	var dir := (to - from).normalized()
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = Enemy._blob()
	m.albedo_color = Color(0.86, 0.8, 0.62)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	add_child(mi)
	mi.global_position = from
	enemy_shots.append({"node": mi, "dir": dir, "speed": 7.4, "life": 2.4, "dmg": e.damage * 0.9})

func _tick_shots(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for s in enemy_shots:
		var node: MeshInstance3D = s["node"]
		if not is_instance_valid(node):
			continue
		s["life"] -= delta
		var dir: Vector3 = s["dir"]
		node.global_position += dir * float(s["speed"]) * delta
		node.rotate_y(delta * 6.0)
		if node.global_position.distance_to(hero.global_position + Vector3(0, 0.8, 0)) < 0.62:
			hero.take_damage(float(s["dmg"]))
			_spawn_ring(hero.global_position, 0.7, Color(0.85, 0.5, 0.3))
			node.queue_free()
			continue
		if float(s["life"]) <= 0.0 or node.global_position.y < -0.5:
			node.queue_free()
			continue
		keep.append(s)
	enemy_shots = keep

## 红烛的地面火：只有玩家真的站在烛台边上才烧得到，站着不动就是安全区。
func _candle_pulse(e: Enemy) -> void:
	var d := hero.global_position.distance_to(e.global_position)
	if d > 3.4:
		return
	_spawn_ring(e.global_position, 2.6, Color(0.95, 0.42, 0.16))
	if d < 2.9:
		hero.take_damage(e.damage * 0.6)

func _tick_waves(delta: float) -> void:
	next_wave -= delta
	if time > BOSS_TIME and not boss_spawned:
		_spawn_boss()
		return
	if next_wave <= 0.0 and not boss_spawned:
		wave += 1
		next_wave = 5.4
		var count := 4 + int(round(float(wave) * 1.7))
		for i in count:
			var kind := "paper"
			var r := randf()
			if wave >= 2 and r > 0.6:
				kind = "wisp"
			elif wave >= 3 and r > 0.42:
				kind = "umbrella"
			elif wave >= 4 and r > 0.26:
				kind = "candle"
			_spawn_enemy(kind, wave)
		# 精英：纸扎人（远程）与断头客（近战·二次起身）成对出现
		if wave >= 3 and wave % 2 == 1:
			_spawn_enemy("papersoul" if randf() < 0.55 else "headless", wave)
		if wave >= 6 and wave % 3 == 0:
			_spawn_enemy("embrace", wave)

func _spawn_enemy(kind: String, level: int) -> void:
	if enemies.size() >= 60:
		return
	var a := randf() * TAU
	var dist := randf_range(16.0, 24.0)
	_spawn_enemy_at(kind, level, Vector3(cos(a) * dist, 0, sin(a) * dist))

func _spawn_enemy_at(kind: String, level: int, pos: Vector3) -> void:
	if enemies.size() >= 62:
		return
	var e := Enemy.new()
	add_child(e)
	e.setup(kind, level)
	e.global_position = Vector3(clampf(pos.x, -PLAY_LIMIT, PLAY_LIMIT), 0, clampf(pos.z, -PLAY_LIMIT, PLAY_LIMIT))
	e.global_position.y = height_at(e.global_position.x, e.global_position.z)
	enemies.append(e)

func _spawn_boss() -> void:
	boss_spawned = true
	var a := randf() * TAU
	_spawn_enemy_at("bride", 8, Vector3(cos(a) * 13.0, 0, sin(a) * 13.0))
	boss_bar.visible = true

# ---------------------------------------------------------------- gems & level
func _drop_gem(pos: Vector3, amount: int) -> void:
	for i in amount:
		var g := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.3
		sm.radial_segments = 5
		sm.rings = 3
		g.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.82, 0.74, 0.52)
		m.emission_enabled = true
		m.emission = Color(0.85, 0.66, 0.32)
		m.emission_energy_multiplier = 1.1
		g.material_override = m
		g.position = pos + Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5))
		add_child(g)
		gems.append(g)

func _tick_gems(delta: float) -> void:
	var hp := hero.global_position
	var keep: Array[Node3D] = []
	for g in gems:
		if not is_instance_valid(g):
			continue
		var to := hp - g.position
		to.y = 0
		var d := to.length()
		if d < 4.5:
			g.position += to.normalized() * (6.0 + (4.5 - d) * 4.0) * delta
		g.position.y = 0.32 + sin(time * 3.0 + g.position.x) * 0.06
		g.rotate_y(delta * 2.0)
		if d < 0.75:
			xp += 1
			g.queue_free()
			if xp >= xp_need:
				_level_up()
			continue
		keep.append(g)
	gems = keep

func _level_up() -> void:
	xp -= xp_need
	level += 1
	xp_need = int(round(xp_need * 1.35 + 2))
	_show_cards()

# ---------------------------------------------------------------- camera
func _tick_camera(delta: float) -> void:
	var p := hero.global_position
	var lead := Vector3(hero.velocity.x, 0, hero.velocity.z) * 0.22
	var want := p + lead + CAM_OFFSET
	if world_desert != null:
		want = world_desert.call("resolve_camera", want, p)
	cam.global_position = cam.global_position.lerp(want, clampf(delta * 5.5, 0, 1))
	cam.look_at(p + Vector3(0, 1.0, 0), Vector3.UP)

# ---------------------------------------------------------------- HUD
func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	root_ui = Control.new()
	root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root_ui)
	_build_vignette()

	var bar_bg := Panel.new()
	bar_bg.position = Vector2(28, 26)
	bar_bg.size = Vector2(280, 22)
	bar_bg.add_theme_stylebox_override("panel", _style(Color(0.035, 0.045, 0.05, 0.82), 2))
	root_ui.add_child(bar_bg)
	hp_fill = ColorRect.new()
	hp_fill.position = Vector2(3, 3)
	hp_fill.size = Vector2(274, 16)
	hp_fill.color = Color(0.5, 0.09, 0.1)
	bar_bg.add_child(hp_fill)

	var xp_bg := Panel.new()
	xp_bg.position = Vector2(28, 54)
	xp_bg.size = Vector2(280, 12)
	xp_bg.add_theme_stylebox_override("panel", _style(Color(0.035, 0.045, 0.05, 0.82), 2))
	root_ui.add_child(xp_bg)
	xp_fill = ColorRect.new()
	xp_fill.position = Vector2(2, 2)
	xp_fill.size = Vector2(0, 8)
	xp_fill.color = Color(0.56, 0.45, 0.22)
	xp_bg.add_child(xp_fill)

	lv_label = _label("行者 Lv.1", Vector2(322, 24), 18)
	time_label = _label("00:00", Vector2(600, 14), 30)
	kill_label = _label("击杀 0", Vector2(612, 52), 16)

	var names := ["刀", "气", "震", "环"]
	for i in 4:
		var p := Panel.new()
		p.position = Vector2(490 + i * 68, 640)
		p.size = Vector2(56, 56)
		var sb := _style(Color(0.05, 0.055, 0.06, 0.86), 2)
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = Color(0.26, 0.22, 0.16)
		p.add_theme_stylebox_override("panel", sb)
		root_ui.add_child(p)
		var l := _label(names[i], Vector2(0, 0), 20, p)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		skill_labels.append(l)
		skill_panels.append(p)

	boss_bar = Panel.new()
	boss_bar.visible = false
	boss_bar.position = Vector2(390, 96)
	boss_bar.size = Vector2(500, 26)
	boss_bar.add_theme_stylebox_override("panel", _style(Color(0.05, 0.03, 0.03, 0.85), 2))
	root_ui.add_child(boss_bar)
	boss_fill = ColorRect.new()
	boss_fill.position = Vector2(3, 3)
	boss_fill.size = Vector2(494, 20)
	boss_fill.color = Color(0.55, 0.09, 0.09)
	boss_bar.add_child(boss_fill)

	var room := _label("旧城断巷 · 纸新娘", Vector2(28, 88), 16)
	room.modulate = Color(0.85, 0.78, 0.62, 0.85)
	var seed_lbl := _label("巷子 #%d" % map_seed, Vector2(28, 648), 14)
	seed_lbl.modulate = Color(0.82, 0.78, 0.66, 0.7)
	var hint := _label("WASD 移动 · 空格冲刺 · 攻击全自动", Vector2(28, 676), 15)
	hint.modulate = Color(0.9, 0.86, 0.76, 0.6)

## 暗角：GD23 要求"中下部最亮、四周全暗"。3D 相机做不出真正的屏幕空间暗角，
## 所以用一层径向透明渐变压在最上面；它不吃鼠标事件，不影响操作。
func _build_vignette() -> void:
	# 荒漠不做屏幕暗角。
	# 旧实现用 GradientTexture2D.FILL_RADIAL，参数一旦铺到全屏就会变成一块亮圆盘
	# （实测中心/白边到 250~255 纯中性灰），把整片地面盖掉。
	# 白天场景不需要压边，直接留空最稳，也不会误伤画面。
	return

func _style(c: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	return s

func _label(text: String, pos: Vector2, size_px: int, parent: Node = null) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", Color(0.94, 0.89, 0.78))
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.025, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	if parent == null:
		root_ui.add_child(l)
	else:
		parent.add_child(l)
	return l

func _update_hud() -> void:
	if hp_fill == null:
		return
	var r: float = clampf(hero.hp / hero.max_hp, 0.0, 1.0)
	hp_fill.size.x = 274.0 * r
	xp_fill.size.x = 276.0 * clampf(float(xp) / float(xp_need), 0.0, 1.0)
	lv_label.text = "行者 Lv.%d" % level
	var m := int(time) / 60
	var s := int(time) % 60
	time_label.text = "%02d:%02d" % [m, s]
	kill_label.text = "击杀 %d" % kills
	var cds := [0.0, skill_cd["qi"], skill_cd["slam"], skill_cd["ring"]]
	var maxs := [0.0, 3.4, 6.2, 8.6]
	for i in 4:
		var p := skill_panels[i]
		var t: float = clampf(float(cds[i]) / maxs[i], 0.0, 1.0) if i > 0 else 0.0
		p.modulate = Color(1, 1, 1, 1.0 - t * 0.62)
	if boss_bar.visible:
		var boss: Enemy = null
		for e in enemies:
			if e.is_boss:
				boss = e
				break
		if boss:
			boss_fill.size.x = 494.0 * clampf(boss.hp / boss.max_hp, 0.0, 1.0)

# ---------------------------------------------------------------- cards & end
func _show_cards() -> void:
	state = "levelup"
	card_layer = Control.new()
	card_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(card_layer)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.012, 0.016, 0.76)
	card_layer.add_child(dim)

	var title := Label.new()
	title.text = "境界提升 · 择一"
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.93, 0.82, 0.6))
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-120, 150)
	card_layer.add_child(title)

	var pool := [
		{"t": "刃势", "d": "攻击 +18%", "k": "power"},
		{"t": "疾风", "d": "攻速 +14%", "k": "haste"},
		{"t": "长驱", "d": "范围 +13%", "k": "range"},
		{"t": "轻身", "d": "移速 +8%", "k": "move"},
		{"t": "厚生", "d": "生命上限 +34 并回复", "k": "hp"},
	]
	pool.shuffle()
	for i in 3:
		var opt: Dictionary = pool[i]
		var b := Button.new()
		b.position = Vector2(300 + i * 240, 260)
		b.size = Vector2(210, 250)
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 22)
		b.text = "%s\n\n%s" % [opt["t"], opt["d"]]
		b.add_theme_stylebox_override("normal", _style(Color(0.055, 0.06, 0.065, 0.95), 2))
		b.add_theme_stylebox_override("hover", _style(Color(0.13, 0.115, 0.085, 0.98), 2))
		b.add_theme_color_override("font_color", Color(0.92, 0.87, 0.76))
		var key: String = opt["k"]
		b.pressed.connect(func(): _pick_card(key))
		card_layer.add_child(b)

func _pick_card(kind: String) -> void:
	match kind:
		"power":
			stats["power"] += 0.18
		"haste":
			stats["haste"] += 0.14
		"range":
			stats["range"] += 0.13
		"move":
			stats["move"] += 0.08
			hero.speed = 7.0 * float(stats["move"])
		"hp":
			hero.max_hp += 34.0
			hero.heal(34.0)
	hero.power = 10.0 * float(stats["power"])
	hero.atk_interval = 0.55 / float(stats["haste"])
	if card_layer:
		card_layer.queue_free()
		card_layer = null
	state = "play"

func _game_over(title: String, sub: String) -> void:
	if state == "over" or state == "win":
		return
	state = "over"
	_show_end(title, sub)

func _win() -> void:
	if state == "over" or state == "win":
		return
	state = "win"
	_show_end("胜", "纸新娘已化 · 用时 %d 秒 · 击杀 %d" % [int(time), kills])

func _show_end(title: String, sub: String) -> void:
	over_layer = Control.new()
	over_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(over_layer)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.012, 0.016, 0.86)
	over_layer.add_child(dim)
	over_title = Label.new()
	over_title.text = title
	over_title.add_theme_font_override("font", font)
	over_title.add_theme_font_size_override("font_size", 96)
	over_title.add_theme_color_override("font_color", Color(0.9, 0.78, 0.55))
	over_title.set_anchors_preset(Control.PRESET_CENTER)
	over_title.position = Vector2(-40, -140)
	over_layer.add_child(over_title)
	over_sub = Label.new()
	over_sub.text = sub + "\n\n按 R 重开"
	over_sub.add_theme_font_override("font", font)
	over_sub.add_theme_font_size_override("font_size", 22)
	over_sub.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72))
	over_sub.set_anchors_preset(Control.PRESET_CENTER)
	over_sub.position = Vector2(-160, -20)
	over_layer.add_child(over_sub)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R and (state == "over" or state == "win"):
			get_tree().reload_current_scene()
		if state == "levelup" and card_layer:
			var idx := -1
			if event.keycode == KEY_1:
				idx = 0
			elif event.keycode == KEY_2:
				idx = 1
			elif event.keycode == KEY_3:
				idx = 2
			if idx >= 0:
				var btns := card_layer.get_children().filter(func(n): return n is Button)
				if idx < btns.size():
					btns[idx].emit_signal("pressed")
