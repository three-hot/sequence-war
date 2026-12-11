extends CharacterBody3D
class_name Hero
## 2D 纸片主角：8 帧已确认跑姿 + 3D 世界位移。
## 骨架说明：当前美术只交付奔跑步态，无攻击/待机帧。因此打斗由刀光与特效表达，
## 人物本身不做伪造的攻击姿态（避免"人物不动只出数字"的假动作）。

const RUN_FRAME_TIME := 0.08
const IDLE_FRAME := 0

var frames: Array[Texture2D] = []
var sprite: Sprite3D
var shadow: MeshInstance3D
var idx := 0
var ft := 0.0
var facing := 1.0
var moving := false
var locked := false
var dash_time := 0.0
var dash_cd := 0.0
var dash_dir := Vector3.ZERO
var inv := 0.0
var hurt_flash := 0.0
## 主角位置的场景光色（暖=灯笼，冷=暗巷），由 game.gd 每帧写入。
var scene_light := Color.WHITE
var pose_lock := 0.0
var pose_total := 0.0

# 规则数值（由 game.gd 的升级卡加成）
var max_hp := 260.0
var hp := 260.0
var power := 10.0
var atk_interval := 0.55
var range_mul := 1.0
var speed := 7.0

var world_limit := 27.0
var demo_dir := Vector2.ZERO
var slow_t := 0.0

func setup(tex_frames: Array[Texture2D]) -> void:
	frames = tex_frames
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45
	cyl.height = 1.6
	shape.shape = cyl
	shape.position.y = 0.8
	add_child(shape)

	sprite = Sprite3D.new()
	sprite.texture = frames[IDLE_FRAME]
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.pixel_size = 0.0052
	sprite.offset = Vector2(0, 204)
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	sprite.no_depth_test = true
	sprite.render_priority = 10
	add_child(sprite)

	shadow = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.78, 0.78)
	shadow.mesh = quad
	shadow.rotation_degrees.x = -90
	shadow.position.y = 0.02
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _blob_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0, 0, 0, 0.42)
	mat.no_depth_test = false
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shadow.material_override = mat
	add_child(shadow)

static func _blob_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size / 2.0, size / 2.0)
	for y in size:
		for x in size:
			var d := Vector2(x, y).distance_to(c) / (size / 2.0)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input.y += 1.0
	if input.length() > 1.0:
		input = input.normalized()
	if demo_dir != Vector2.ZERO:
		input = demo_dir

	if inv > 0.0:
		inv -= delta
	if dash_cd > 0.0:
		dash_cd -= delta
	if hurt_flash > 0.0:
		hurt_flash -= delta
	if slow_t > 0.0:
		slow_t -= delta

	if dash_time > 0.0:
		dash_time -= delta
		velocity = dash_dir * 26.0
	else:
		var mul: float = 0.52 if slow_t > 0.0 else 1.0
		velocity.x = input.x * speed * mul
		velocity.z = input.y * speed * mul
	move_and_slide()

	var pos := global_position
	pos.x = clampf(pos.x, -world_limit, world_limit)
	pos.z = clampf(pos.z, -world_limit, world_limit)
	global_position = pos

	moving = input.length() > 0.1 and dash_time <= 0.0
	if not locked and absf(input.x) > 0.15:
		facing = signf(input.x)
	sprite.flip_h = facing < 0.0

	_update_anim(delta)
	_update_tint()

## 出手时定格到已确认素材里持刀前伸的 04 帧，配轻微前倾。
## 这是"用现有帧表现出手"，不生成新姿态，也不伪造攻击序列。
func attack_pose(dur: float) -> void:
	pose_lock = dur
	pose_total = dur

func _update_anim(delta: float) -> void:
	if pose_lock > 0.0:
		pose_lock -= delta
		var k: float = clampf(pose_lock / maxf(pose_total, 0.001), 0.0, 1.0)
		sprite.texture = frames[3]
		sprite.rotation.z = -0.16 * sin(k * PI)
		sprite.position.y = 0.02
		return
	sprite.rotation.z = 0.0
	if moving:
		ft += delta
		while ft >= RUN_FRAME_TIME:
			ft -= RUN_FRAME_TIME
			idx = (idx + 1) % frames.size()
		sprite.texture = frames[idx]
	else:
		ft = 0.0
		idx = IDLE_FRAME
		sprite.texture = frames[IDLE_FRAME]
	# 跑动时轻微上下起伏，保留纸片人节奏（幅度远小于原图 dy 位移，不伪造腾空）
	var bob: float = absf(sin(float(idx) / float(frames.size()) * TAU)) * 0.05 if moving else 0.0
	sprite.position.y = bob

## 场景光色：由 game.gd 每帧算「主角所在位置被哪盏灯照、环境是什么色」后写进来。
## 这是解决"场景和人物两张皮"的关键一步：纸片人是预渲染贴图，本身不接受 3D 光照，
## 如果只在场景里加灯，主角永远是一块贴上去的亮片。把他的贴图按局部光色染色，
## 站在灯笼下就偏暖、站在暗巷里就偏冷，两张皮才变成同一张画。
func apply_scene_light(c: Color) -> void:
	scene_light = c

func _update_tint() -> void:
	var base := scene_light
	if hurt_flash > 0.0:
		sprite.modulate = Color(1.5, 0.68, 0.68) * base
	elif dash_time > 0.0:
		sprite.modulate = Color(0.82, 1.1, 1.18) * base
	elif slow_t > 0.0:
		sprite.modulate = Color(0.82, 0.9, 1.06) * base
	else:
		sprite.modulate = base

func try_dash() -> bool:
	if dash_cd > 0.0:
		return false
	var dir := Vector3(facing, 0, 0)
	if moving and velocity.length() > 0.1:
		dir = Vector3(velocity.x, 0, velocity.z).normalized()
	dash_dir = dir
	dash_time = 0.16
	dash_cd = 1.4
	inv = 0.18
	return true

## 被游魂·抱头缠住：不是不能动，是动不快。减速比定身更让人想挣脱。
func apply_slow(dur: float) -> void:
	slow_t = maxf(slow_t, dur)

func take_damage(amount: float) -> bool:
	if inv > 0.0:
		return false
	hp = maxf(0.0, hp - amount)
	hurt_flash = 0.18
	inv = 0.62
	return true

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
