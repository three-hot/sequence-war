class_name MeshKit
extends RefCounted
## 低模几何合并工具：把一整套箱体/圆柱/球体写进同一个 SurfaceTool，
## 用顶点色区分部件，最终一个 ArrayMesh = 一次 draw call。
##
## 为什么需要它：v8 第一版每个部件一个 MeshInstance3D，草地场景 900+ 次 draw call；
## 换成夜色巷子后建筑部件更多，不合并会直接掉帧。
## 法线全部解析给出（不靠 generate_normals），因为合并后相邻部件不共享顶点，
## 自动法线会把墙面算歪。

static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, c: Color) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.add_vertex(p)

static func _f4(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_v(st, a, n, col)
	_v(st, b, n, col)
	_v(st, c, n, col)
	_v(st, a, n, col)
	_v(st, c, n, col)
	_v(st, d, n, col)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	_v(st, a, n, col)
	_v(st, b, n, col)
	_v(st, c, n, col)

## 轴对齐长方体（可带旋转基）；center 为几何中心。
static func box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color, basis: Basis = Basis()) -> void:
	var h := size * 0.5
	var p := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z),
		Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
	]
	var w: Array[Vector3] = []
	for q in p:
		var v: Vector3 = q
		w.append(center + basis * v)
	var ny := Vector3(0, -1, 0)
	var uy := Vector3(0, 1, 0)
	var nz := Vector3(0, 0, -1)
	var pz := Vector3(0, 0, 1)
	var px := Vector3(1, 0, 0)
	var nx := Vector3(-1, 0, 0)
	_f4(st, w[0], w[3], w[2], w[1], basis * ny, col)   # 底
	_f4(st, w[4], w[5], w[6], w[7], basis * uy, col)   # 顶
	_f4(st, w[0], w[1], w[5], w[4], basis * nz, col)   # -Z
	_f4(st, w[3], w[7], w[6], w[2], basis * pz, col)   # +Z
	_f4(st, w[1], w[2], w[6], w[5], basis * px, col)   # +X
	_f4(st, w[0], w[4], w[7], w[3], basis * nx, col)   # -X

## 圆柱/圆锥：base 为底面圆心，沿 +Y 长出 h，r_top=0 即圆锥。
static func cyl(st: SurfaceTool, base: Vector3, r_bot: float, r_top: float, h: float, seg: int, col: Color,
		basis: Basis = Basis(), caps: bool = true) -> void:
	var bottom: Array[Vector3] = []
	var top: Array[Vector3] = []
	for i in seg:
		var a := TAU * float(i) / float(seg)
		var d := Vector3(cos(a), 0, sin(a))
		bottom.append(base + basis * (d * r_bot))
		top.append(base + basis * (d * r_top + Vector3(0, h, 0)))
	for i in seg:
		var j := (i + 1) % seg
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var n := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		_f4(st, bottom[i], bottom[j], top[j], top[i], basis * n, col)
	if caps:
		var cb := base
		var ct := base + basis * Vector3(0, h, 0)
		for i in seg:
			var j := (i + 1) % seg
			if r_bot > 0.001:
				_tri(st, cb, bottom[j], bottom[i], basis * Vector3(0, -1, 0), col)
			if r_top > 0.001:
				_tri(st, ct, top[i], top[j], basis * Vector3(0, 1, 0), col)

## 低模球：rings × seg 经纬网格，sy 用来压扁/拉长。
static func sphere(st: SurfaceTool, center: Vector3, r: float, seg: int, rings: int, col: Color,
		sy: float = 1.0, basis: Basis = Basis()) -> void:
	for ri in rings:
		var v0 := PI * float(ri) / float(rings)
		var v1 := PI * float(ri + 1) / float(rings)
		for si in seg:
			var u0 := TAU * float(si) / float(seg)
			var u1 := TAU * float(si + 1) / float(seg)
			var p00 := _sph(u0, v0, r, sy)
			var p01 := _sph(u1, v0, r, sy)
			var p10 := _sph(u0, v1, r, sy)
			var p11 := _sph(u1, v1, r, sy)
			var n := (p00 + p11).normalized()
			var mid := Vector3(cos((u0 + u1) * 0.5), 0, sin((u0 + u1) * 0.5))
			var nm := (mid * sin((v0 + v1) * 0.5) + Vector3(0, cos((v0 + v1) * 0.5), 0)).normalized()
			_tri(st, center + basis * p00, center + basis * p01, center + basis * p11, basis * nm, col)
			_tri(st, center + basis * p00, center + basis * p11, center + basis * p10, basis * nm, col)

static func _sph(u: float, v: float, r: float, sy: float) -> Vector3:
	return Vector3(sin(v) * cos(u) * r, cos(v) * r * sy, sin(v) * sin(u) * r)

## 双面薄片（纸钱、布帘）：没有厚度但正反都亮，避免看背面时全黑。
static func sheet(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, (b - a).cross(c - a).normalized(), col)
	_tri(st, a, c, d, (b - a).cross(c - a).normalized(), col)
	_tri(st, c, b, a, -(b - a).cross(c - a).normalized(), col)
	_tri(st, d, c, a, -(b - a).cross(c - a).normalized(), col)

## 单三角形，三个顶点各带一色：地面光斑这类需要逐顶点渐变的贴片用它。
static func tri(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, c2: Color) -> void:
	var n := (b - a).cross(c - a)
	var nn := n.normalized() if n.length() > 0.000001 else Vector3.UP
	_v(st, a, nn, ca)
	_v(st, b, nn, cb)
	_v(st, c, nn, c2)

static func commit(st: SurfaceTool) -> ArrayMesh:
	return st.commit()

## 统一材质：顶点色即颜色，关背面剔除（低模合并后绕序不保证一致），
## 关高光（夜色场景里高光会把人眼吸到不该看的地方）。
static func vc_material(alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.92
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.albedo_color = Color(1, 1, 1, alpha)
	if alpha < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	return m
