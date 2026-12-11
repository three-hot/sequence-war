extends Node3D
class_name Enemy
## 旧城断巷的怪物（GD25 怪物名录 · 房间 1）：
## 杂兵 游魂 / 纸人 / 破伞 / 红烛，精英 纸扎人·拾魂 / 断头客，
## 稀有 游魂·抱头，首领 纸新娘。
##
## 造型原则：都是"纸扎与丧事"体系的低模，明度压在近黑，只有火与封条发光——
## 与 2D 纸片主角的黑甲红披取得同一套色彩逻辑，不再是第一版的糖果绿史莱姆。
##
## 性能：每只怪的全部部件合并成 1 个 ArrayMesh（1 次 draw call），
## 只有真正需要发光的部件（烛火、纸新娘的红灯、盖头）才是独立节点。

const PAPER := Color(0.66, 0.63, 0.55)
const PAPER_DIM := Color(0.46, 0.43, 0.37)
const PAPER_DIRTY := Color(0.36, 0.33, 0.28)
const RED := Color(0.45, 0.075, 0.07)
const RED_DEEP := Color(0.3, 0.05, 0.05)
const INK := Color(0.035, 0.035, 0.04)
const CLOTH := Color(0.17, 0.175, 0.2)
const GHOST := Color(0.200, 0.235, 0.275)
const BONE := Color(0.56, 0.52, 0.44)
const WOOD := Color(0.13, 0.11, 0.085)
const OIL_PAPER := Color(0.205, 0.170, 0.100)
const WARM := Color(1.0, 0.5, 0.18)
const GOLD := Color(0.4, 0.3, 0.11)

var kind := "paper"
var hp := 10.0
var max_hp := 10.0
var speed := 3.0
var damage := 4.0
var radius := 0.45
var is_boss := false
var dead := false
var atk_cd := 0.0
var flash := 0.0
var phase := 0.0
var rig: Node3D
var mat: StandardMaterial3D
var extra: Array[Node3D] = []

# 行为开关，由 game.gd 读取
var stationary := false
var keep_dist := 0.0
var shoot_interval := 0.0
var shoot_t := 0.0
var slow_aura := false
var summon_t := 0.0
var pulse_t := 0.0
var pulse_cd := 0.0
var revived := false
var veil_off := false
var veil: MeshInstance3D
var face: MeshInstance3D
var flame: MeshInstance3D
var canopy: Node3D

static var _blob_tex: ImageTexture

func setup(p_kind: String, level: int) -> void:
	kind = p_kind
	phase = randf() * TAU
	_configure(level)

	rig = Node3D.new()
	add_child(rig)

	var st := MeshKit.begin()
	match kind:
		"wisp":
			_geo_wisp(st)
		"paper":
			_geo_paper(st)
		"umbrella":
			_geo_umbrella(st)
		"candle":
			_geo_candle(st)
		"papersoul":
			_geo_papersoul(st)
		"headless":
			_geo_headless(st)
		"embrace":
			_geo_embrace(st)
		_:
			_geo_bride(st)

	var mi := MeshInstance3D.new()
	mi.mesh = MeshKit.commit(st)
	mat = MeshKit.vc_material(0.72 if kind == "wisp" or kind == "embrace" else 1.0)
	mi.material_override = mat
	rig.add_child(mi)

	_add_shadow()
	if kind == "candle":
		_add_flame()
	elif kind == "bride":
		_add_bride_parts()

func _configure(level: int) -> void:
	match kind:
		"wisp":
			hp = 16.0 + level * 9.0
			speed = 2.35 + level * 0.05
			damage = 3.0 + level * 0.7
			radius = 0.45
		"paper":
			hp = 12.0 + level * 7.0
			speed = 4.15 + level * 0.08
			damage = 3.4 + level * 0.8
			radius = 0.42
		"umbrella":
			hp = 38.0 + level * 20.0
			speed = 2.05
			damage = 4.6 + level * 1.0
			radius = 0.72
		"candle":
			hp = 20.0 + level * 11.0
			speed = 0.0
			damage = 4.0 + level * 0.85
			radius = 0.5
			stationary = true
			pulse_cd = 2.4
		"papersoul":
			hp = 66.0 + level * 30.0
			speed = 1.95
			damage = 3.8 + level * 0.7
			radius = 0.5
			shoot_interval = 2.6
			shoot_t = randf_range(0.6, 1.6)
			keep_dist = 7.0
			hp *= 1.0
		"headless":
			hp = 104.0 + level * 44.0
			speed = 3.45
			damage = 7.4 + level * 1.3
			radius = 0.6
		"embrace":
			hp = 118.0 + level * 52.0
			speed = 3.85
			damage = 4.6 + level * 0.9
			radius = 0.55
			slow_aura = true
		_:
			hp = 780.0
			speed = 1.9
			damage = 15.0
			radius = 1.25
			is_boss = true
			summon_t = 5.0
	max_hp = hp

# ------------------------------------------------------------------ 几何
func _geo_wisp(st: SurfaceTool) -> void:
	# 游魂：没有脚，靠一团浮起的下摆站在地上。躯干是布，不是果冻。
	MeshKit.sphere(st, Vector3(0, 0.92, 0), 0.335, 10, 6, GHOST, 1.12)
	MeshKit.cyl(st, Vector3(0, 0.12, 0), 0.05, 0.32, 0.62, 9, GHOST)
	# 垂布：三段飘带，让它看起来是"挂"着的
	for k in 3:
		var a := TAU * float(k) / 3.0 + 0.4
		MeshKit.box(st, Vector3(cos(a) * 0.19, 0.45, sin(a) * 0.19), Vector3(0.1, 0.5, 0.03), GHOST,
			Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.1))
	# 双袖：垂到膝盖的宽袖
	for side in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.31 * side, 0.92, 0.04), Vector3(0.13, 0.56, 0.12), GHOST,
			Basis(Vector3.BACK, 0.18 * side))
	# 眼窝：必须真的露出球面外部（z 要大于球半径，否则被吃进去看不见）
	for side in [-1.0, 1.0]:
		MeshKit.sphere(st, Vector3(0.115 * side, 1.02, 0.355), 0.075, 6, 3, INK, 1.5)
	MeshKit.box(st, Vector3(0, 0.86, 0.34), Vector3(0.1, 0.16, 0.05), INK)

func _geo_paper(st: SurfaceTool) -> void:
	# 纸人：一片对折的硬纸，瘦、直、无关节
	MeshKit.box(st, Vector3(0, 0.74, 0), Vector3(0.4, 0.68, 0.14), PAPER)
	MeshKit.box(st, Vector3(0, 0.74, 0.08), Vector3(0.26, 0.44, 0.02), RED_DEEP)     # 纸衣前襟
	MeshKit.box(st, Vector3(0, 0.5, 0.09), Vector3(0.34, 0.05, 0.02), RED)           # 腰带
	# 头：窄长的纸筒头，不用球
	MeshKit.box(st, Vector3(0, 1.22, 0), Vector3(0.29, 0.28, 0.22), PAPER)
	MeshKit.cyl(st, Vector3(0, 1.36, 0), 0.13, 0.0, 0.26, 7, PAPER_DIM)              # 尖帽
	# 额前符纸：纸人身上唯一"镇过"的证据
	MeshKit.box(st, Vector3(0, 1.31, 0.115), Vector3(0.09, 0.13, 0.01), Color(0.5, 0.09, 0.07))
	for side in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.085 * side, 1.19, 0.115), Vector3(0.07, 0.055, 0.012), Color(0.46, 0.11, 0.1))
		MeshKit.box(st, Vector3(0.07 * side, 1.27, 0.115), Vector3(0.038, 0.04, 0.012), INK)
		# 扁平的纸袖
		MeshKit.box(st, Vector3(0.25 * side, 0.82, 0), Vector3(0.09, 0.46, 0.1), PAPER_DIM,
			Basis(Vector3.BACK, 0.24 * side))
		# 竹签做的腿
		MeshKit.box(st, Vector3(0.09 * side, 0.19, 0), Vector3(0.07, 0.4, 0.07), PAPER_DIRTY)

func _geo_umbrella(st: SurfaceTool) -> void:
	# 破伞：撑开的油纸伞 + 伞下挂着的一截身子。伞本身要旋转，靠"挡路"制造压迫。
	# 伞面用两层锥叠出弧度：单层锥从上方看就是一张平板，像朵蘑菇。
	# 半径收到 0.44：第三人称俯视时伞面就是一块正对镜头的圆，太大会盖住半屏。
	MeshKit.cyl(st, Vector3(0, 1.24, 0), 0.44, 0.30, 0.11, 12, OIL_PAPER)
	MeshKit.cyl(st, Vector3(0, 1.35, 0), 0.30, 0.12, 0.13, 12, OIL_PAPER.lerp(PAPER_DIM, 0.45))
	MeshKit.cyl(st, Vector3(0, 1.48, 0), 0.12, 0.0, 0.10, 10, PAPER_DIM)
	MeshKit.cyl(st, Vector3(0, 1.21, 0), 0.465, 0.465, 0.04, 12, Color(0.16, 0.135, 0.08))  # 伞沿
	# 伞面上的骨线：俯视时靠这几条深色放射线才认得出是伞
	for k in 8:
		var ak := TAU * float(k) / 8.0
		MeshKit.box(st, Vector3(cos(ak) * 0.22, 1.30, sin(ak) * 0.22), Vector3(0.02, 0.02, 0.44), WOOD,
			Basis(Vector3.UP, -ak))
	# 破口：两处撕开，用近黑的楔形压出"洞"
	for k in 2:
		var a := 0.9 + float(k) * 2.3
		MeshKit.box(st, Vector3(cos(a) * 0.30, 1.31, sin(a) * 0.30), Vector3(0.18, 0.04, 0.15), INK,
			Basis(Vector3.UP, -a))
	# 外露的伞骨（从侧面看得见，压在伞沿下）
	for k in 5:
		var a2 := TAU * float(k) / 5.0 + 0.2
		MeshKit.box(st, Vector3(cos(a2) * 0.32, 1.19, sin(a2) * 0.32), Vector3(0.03, 0.03, 0.46), WOOD,
			Basis(Vector3.UP, -a2) * Basis(Vector3.RIGHT, 0.3))
	MeshKit.cyl(st, Vector3(0, 0.0, 0), 0.04, 0.04, 1.5, 6, WOOD)                       # 伞杆
	# 伞下的人：一团布 + 一只手，比全身人形更吓人（看得到抓伞的手，看不到脸）
	MeshKit.box(st, Vector3(0, 0.72, 0), Vector3(0.3, 0.6, 0.22), PAPER_DIRTY)
	MeshKit.box(st, Vector3(0, 0.36, 0), Vector3(0.22, 0.36, 0.18), PAPER_DIRTY)
	MeshKit.sphere(st, Vector3(0.0, 1.05, 0.12), 0.09, 6, 4, BONE, 1.1)                 # 抓杆的手
	MeshKit.sphere(st, Vector3(0, 0.68, 0.12), 0.13, 6, 3, INK, 0.6)                    # 低垂的头影

func _geo_candle(st: SurfaceTool) -> void:
	# 红烛：一整座小祭台，不只一根蜡烛
	MeshKit.cyl(st, Vector3(0, 0.02, 0), 0.34, 0.3, 0.06, 10, Color(0.07, 0.06, 0.05))   # 台面
	MeshKit.cyl(st, Vector3(0, 0.06, 0), 0.17, 0.16, 0.72, 9, Color(0.38, 0.06, 0.055))   # 主烛
	for k in 4:
		var a := TAU * float(k) / 4.0 + 0.3
		MeshKit.sphere(st, Vector3(cos(a) * 0.16, 0.24 + float(k) * 0.13, sin(a) * 0.16), 0.045, 5, 3,
			Color(0.32, 0.05, 0.045), 1.8)                                               # 烛泪
	# 两支矮烛：把"祭"的信息补足
	for side in [-1.0, 1.0]:
		MeshKit.cyl(st, Vector3(0.24 * side, 0.06, 0.14), 0.06, 0.05, 0.3, 6, Color(0.34, 0.05, 0.045))
	# 香灰与烧过的纸
	MeshKit.sphere(st, Vector3(0, 0.05, 0.28), 0.14, 6, 3, Color(0.09, 0.08, 0.07), 0.4)

func _geo_papersoul(st: SurfaceTool) -> void:
	# 纸扎人·拾魂：2.2m 的高瘦纸人，比主角高一头。压迫感靠比例，不靠体积。
	MeshKit.box(st, Vector3(0, 1.12, 0), Vector3(0.42, 1.06, 0.18), PAPER)
	for side in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.225 * side, 1.12, 0), Vector3(0.04, 1.0, 0.2), RED)      # 红纸边
		MeshKit.box(st, Vector3(0.3 * side, 1.0, 0), Vector3(0.1, 0.72, 0.11), PAPER_DIM,
			Basis(Vector3.BACK, 0.1 * side))                                              # 长袖
		MeshKit.box(st, Vector3(0.11 * side, 0.28, 0), Vector3(0.1, 0.56, 0.1), PAPER_DIRTY)
	MeshKit.box(st, Vector3(0, 0.6, 0.02), Vector3(0.44, 0.07, 0.2), RED)                 # 红腰带
	MeshKit.box(st, Vector3(0, 1.8, 0), Vector3(0.28, 0.28, 0.23), PAPER)                 # 头
	for side in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.07 * side, 1.76, 0.12), Vector3(0.045, 0.05, 0.012), INK)
	MeshKit.box(st, Vector3(0, 1.94, 0.12), Vector3(0.08, 0.11, 0.012), Color(0.5, 0.09, 0.07))  # 额前符
	MeshKit.cyl(st, Vector3(0, 1.93, 0), 0.115, 0.1, 0.34, 8, INK)                        # 高帽
	MeshKit.cyl(st, Vector3(0, 2.24, 0), 0.13, 0.13, 0.03, 8, INK)
	# 纸钱篮
	MeshKit.cyl(st, Vector3(0.34, 0.78, 0.14), 0.14, 0.2, 0.22, 8, Color(0.2, 0.16, 0.09))
	MeshKit.box(st, Vector3(0.34, 0.99, 0.14), Vector3(0.26, 0.03, 0.03), WOOD)
	for k in 3:
		MeshKit.box(st, Vector3(0.34 + rng_offset(0.07), 0.95, 0.14), Vector3(0.09, 0.07, 0.012),
			PAPER, Basis(Vector3.UP, rng_angle()))

func _geo_headless(st: SurfaceTool) -> void:
	# 断头客：肩宽过头的壮汉，颈口是全身唯一的高光。左手拎着一把断刀。
	for side in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.18 * side, 0.4, 0), Vector3(0.2, 0.8, 0.2), INK)         # 腿
		MeshKit.box(st, Vector3(0.18 * side, 0.07, 0.03), Vector3(0.22, 0.16, 0.3), Color(0.06, 0.055, 0.05))
	MeshKit.box(st, Vector3(0, 1.02, 0), Vector3(0.6, 0.74, 0.36), CLOTH)                  # 躯干
	MeshKit.box(st, Vector3(0, 1.02, 0.19), Vector3(0.42, 0.5, 0.02), Color(0.13, 0.13, 0.15))
	MeshKit.box(st, Vector3(0, 0.68, 0), Vector3(0.62, 0.09, 0.38), Color(0.06, 0.055, 0.05))  # 腰带
	for side in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.4 * side, 1.3, 0), Vector3(0.3, 0.17, 0.34), CLOTH.darkened(0.2))  # 护肩
		MeshKit.box(st, Vector3(0.42 * side, 1.0, 0), Vector3(0.17, 0.64, 0.17), CLOTH,
			Basis(Vector3.BACK, 0.13 * side))                                            # 臂
		MeshKit.sphere(st, Vector3(0.46 * side, 0.63, 0.02), 0.15, 6, 4, BONE, 1.0)      # 拳
	# 颈口：断口朝上，红得发黑
	MeshKit.cyl(st, Vector3(0, 1.38, 0), 0.1, 0.12, 0.08, 8, Color(0.4, 0.07, 0.06))
	MeshKit.sphere(st, Vector3(0, 1.4, 0), 0.1, 7, 3, Color(0.22, 0.03, 0.03), 0.35)
	# 断刀：刀身只剩半截，斜插在右手
	MeshKit.box(st, Vector3(0.52, 0.85, 0.2), Vector3(0.05, 0.6, 0.02), Color(0.32, 0.33, 0.35),
		Basis(Vector3.BACK, 0.5))
	MeshKit.box(st, Vector3(0.46, 0.6, 0.14), Vector3(0.06, 0.12, 0.06), WOOD)

func _geo_embrace(st: SurfaceTool) -> void:
	# 游魂·抱头：比游魂大一整圈，抱着一颗不属于自己的身体
	MeshKit.sphere(st, Vector3(0, 0.9, 0), 0.48, 10, 6, GHOST, 1.0)
	MeshKit.cyl(st, Vector3(0, 0.05, 0), 0.1, 0.4, 0.6, 9, GHOST)
	MeshKit.sphere(st, Vector3(0, 1.32, 0.05), 0.22, 8, 5, BONE, 1.15)                    # 抱着的头
	for side in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.2 * side, 1.1, 0.13), Vector3(0.1, 0.46, 0.1), GHOST,
			Basis(Vector3.BACK, 0.5 * side))                                            # 环抱双臂
		MeshKit.sphere(st, Vector3(0.07 * side, 1.36, 0.24), 0.05, 5, 3, INK, 1.5)
	# 乱发：三根硬线，剪影比一团头发凶
	for k in 3:
		MeshKit.box(st, Vector3(rng_offset(0.1), 1.52, -0.03), Vector3(0.045, 0.24, 0.045), INK,
			Basis(Vector3.BACK, rng_offset(0.45)))

func _geo_bride(st: SurfaceTool) -> void:
	# 纸新娘：纸扎的"上窄下阔"，但阔不等于胖。
	# 早前裙摆半径给到 1.0、外面又插 7 根 0.09 粗的裙褶，整只怪读成一个红色路障。
	# 现在把裙摆收到 0.60、褶子改成贴面的前襟分色，剪影变成"细腰 + 纸裙"。
	MeshKit.cyl(st, Vector3(0, 0.02, 0), 0.60, 0.24, 1.50, 14, RED_DEEP)                   # 裙
	MeshKit.cyl(st, Vector3(0, 0.02, 0), 0.62, 0.62, 0.05, 14, GOLD)                       # 裙摆金边
	MeshKit.box(st, Vector3(0, 0.86, 0.36), Vector3(0.34, 1.32, 0.05), RED,
		Basis(Vector3.RIGHT, -0.30))                                                       # 裙前襟（亮红压暗红）
	MeshKit.box(st, Vector3(0, 0.5, 0.30), Vector3(0.22, 0.1, 0.04), GOLD)                  # 前襟纹
	MeshKit.box(st, Vector3(0, 1.55, 0), Vector3(0.30, 0.12, 0.22), RED)                    # 腰
	MeshKit.box(st, Vector3(0, 1.82, 0), Vector3(0.34, 0.46, 0.20), RED)                    # 上身
	MeshKit.box(st, Vector3(0, 1.84, 0.11), Vector3(0.18, 0.24, 0.02), GOLD)                # 喜字补子
	MeshKit.cyl(st, Vector3(0, 2.03, 0), 0.06, 0.055, 0.12, 7, BONE)                        # 颈
	for side in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0.26 * side, 1.62, 0), Vector3(0.11, 0.66, 0.11), RED,
			Basis(Vector3.BACK, 0.10 * side))                                              # 长袖
		MeshKit.sphere(st, Vector3(0.31 * side, 1.30, 0.02), 0.075, 6, 4, BONE, 1.15)       # 纸手
		MeshKit.box(st, Vector3(0.11 * side, 0.05, 0.04), Vector3(0.13, 0.09, 0.22), RED_DEEP)  # 绣鞋
	MeshKit.box(st, Vector3(0, 2.20, 0), Vector3(0.20, 0.20, 0.18), BONE)                    # 头（盖头下）

func _add_bride_parts() -> void:
	# 盖头：单独节点，半血时整块落下。做成罩下来的锥形，不是套在头上的方盒。
	var st := MeshKit.begin()
	MeshKit.cyl(st, Vector3(0, 1.86, 0), 0.355, 0.215, 0.56, 12, RED)                       # 盖头（兜住肩，往上收）
	MeshKit.cyl(st, Vector3(0, 1.84, 0), 0.375, 0.375, 0.05, 12, Color(0.26, 0.04, 0.04))    # 盖头下摆
	MeshKit.box(st, Vector3(0, 1.86, 0), Vector3(0.46, 0.07, 0.38), Color(0.26, 0.04, 0.04))  # 披肩
	for k in 3:
		var a := TAU * float(k) / 3.0
		MeshKit.sphere(st, Vector3(cos(a) * 0.14, 2.42, sin(a) * 0.14), 0.065, 6, 3, GOLD, 0.9)
	veil = MeshInstance3D.new()
	veil.mesh = MeshKit.commit(st)
	veil.material_override = MeshKit.vc_material()
	rig.add_child(veil)

	# 手里提的红灯：全图最亮的一个点，也是她的攻击预警
	var st2 := MeshKit.begin()
	MeshKit.sphere(st2, Vector3(0, 0, 0), 0.12, 8, 4, WARM, 1.0)
	var lamp := MeshInstance3D.new()
	lamp.mesh = MeshKit.commit(st2)
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(1.0, 0.42, 0.18)
	lamp.material_override = lm
	lamp.position = Vector3(0.44, 1.2, 0.14)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(lamp)
	extra.append(lamp)

	# 灯的提绳
	var st3 := MeshKit.begin()
	MeshKit.box(st3, Vector3(0, 0.08, 0), Vector3(0.02, 0.16, 0.02), Color(0.1, 0.08, 0.06))
	var rope := MeshInstance3D.new()
	rope.mesh = MeshKit.commit(st3)
	rope.material_override = MeshKit.vc_material()
	rope.position = Vector3(0.44, 1.32, 0.14)
	rig.add_child(rope)

func _add_flame() -> void:
	var st := MeshKit.begin()
	MeshKit.sphere(st, Vector3.ZERO, 0.09, 6, 4, WARM, 1.7)
	flame = MeshInstance3D.new()
	flame.mesh = MeshKit.commit(st)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.62, 0.2)
	flame.material_override = fm
	flame.position = Vector3(0, 0.84, 0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(flame)

	# 火光晕：加法公告板，让红烛在暗巷里先被看见
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	q.mesh = qm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gm.albedo_texture = _blob()
	gm.albedo_color = Color(1.0, 0.5, 0.18, 0.55)
	q.material_override = gm
	q.position = Vector3(0, 0.86, 0)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(q)
	extra.append(q)

func _add_shadow() -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var sz: float = 2.6 if is_boss else 1.1
	qm.size = Vector2(sz, sz)
	q.mesh = qm
	q.rotation_degrees.x = -90
	q.position.y = 0.06
	# 用普通 alpha 混合画黑影，不要 MUL：MUL 会把 alpha 也乘进去，
	# 结果是地面上出现一个硬边黑方块（实测过，非常显眼）。
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _blob()
	sm.albedo_color = Color(0, 0, 0, 0.55)
	sm.disable_receive_shadows = true
	q.material_override = sm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)

static func _blob() -> ImageTexture:
	if _blob_tex != null:
		return _blob_tex
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size / 2.0, size / 2.0)
	for y in size:
		for x in size:
			var d := Vector2(x, y).distance_to(c) / (size / 2.0)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_blob_tex = ImageTexture.create_from_image(img)
	return _blob_tex

func rng_angle() -> float:
	return randf() * TAU

func rng_offset(r: float) -> float:
	return randf_range(-r, r)

# ------------------------------------------------------------------ 受击
func take_hit(amount: float) -> bool:
	if dead:
		return false
	hp -= amount
	flash = 0.12
	return hp <= 0.0

## 断头客专属：第一次被击倒只是"跪一下"，爬起来时血量回 45%。
func revive_once() -> void:
	revived = true
	hp = max_hp * 0.45
	flash = 0.2
	if rig:
		rig.rotation.z = 0.0

func drop_veil() -> void:
	veil_off = true
	if veil != null:
		veil.visible = false
	# 盖头落地：在脚边留一块红
	var st := MeshKit.begin()
	MeshKit.box(st, Vector3(0, 0.05, 0.4), Vector3(0.5, 0.06, 0.4), RED)
	var gone := MeshInstance3D.new()
	gone.mesh = MeshKit.commit(st)
	gone.material_override = MeshKit.vc_material()
	rig.add_child(gone)

# ------------------------------------------------------------------ 每帧
func tick(delta: float) -> void:
	phase += delta
	if flash > 0.0:
		flash -= delta
	if mat != null:
		mat.albedo_color = Color(2.0, 1.35, 1.15) if flash > 0.0 else Color(1, 1, 1)

	match kind:
		"wisp":
			rig.position.y = 0.18 + sin(phase * 1.6) * 0.09
			rig.rotation.z = sin(phase * 1.1) * 0.05
		"embrace":
			rig.position.y = 0.2 + sin(phase * 1.3 + 1.0) * 0.1
			rig.rotation.z = sin(phase * 0.9) * 0.07
		"paper":
			# 纸人：硬纸板一样前倾着扑，抖动来自边缘翘起而不是柔软摆动
			rig.rotation.x = 0.22
			rig.position.y = absf(sin(phase * 9.0)) * 0.05
			rig.rotation.z = sin(phase * 13.0) * 0.035
		"umbrella":
			if canopy == null:
				canopy = rig
			rig.rotation.y = phase * 1.4
			rig.position.y = 0.32 + sin(phase * 1.9) * 0.1
		"candle":
			rig.position.y = 0.0
			if flame != null:
				flame.scale = Vector3(1.0 + sin(phase * 17.0) * 0.18, 1.0 + sin(phase * 23.0) * 0.22, 1.0)
				flame.position.y = 0.84 + sin(phase * 11.0) * 0.015
		"papersoul":
			rig.rotation.z = sin(phase * 2.2) * 0.045
			rig.position.y = absf(sin(phase * 5.2)) * 0.035
		"headless":
			rig.position.y = absf(sin(phase * 5.6)) * 0.07
			rig.rotation.z = sin(phase * 2.8) * 0.05
			rig.rotation.x = 0.14
		"bride":
			rig.position.y = sin(phase * 1.2) * 0.06
			rig.rotation.z = sin(phase * 0.8) * 0.03
			if veil != null and veil.visible:
				veil.rotation.z = sin(phase * 1.5) * 0.05
			if not veil_off and hp <= max_hp * 0.5:
				drop_veil()
