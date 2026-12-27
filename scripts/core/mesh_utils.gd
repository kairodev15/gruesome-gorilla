class_name MeshUtils
extends RefCounted

# Procedural faceted vertex-colored mesh builder for Godot 4 (Mobile/Quest optimized).
# Winding order follows Godot's right-handed front-face CW convention when looking at the outside.

var st: SurfaceTool
var _rng_seed: int = 11

func _init() -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> MeshUtils:
	# Caller provides (a, b, c) in CCW order when viewed from the outside.
	# Godot uses right-handed coordinates with CW front-face winding, so we emit (a, c, b)
	# and compute the outward normal via (b - a).cross(c - a).
	var n: Vector3 = (b - a).cross(c - a).normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	return self

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> MeshUtils:
	# Given a, b, c, d in CCW order viewed from outside, emit two triangles with Godot CW front-face.
	tri(a, b, c, col)
	tri(a, c, d, col)
	return self

func _rot_y(v: Vector3, yaw: float) -> Vector3:
	return v.rotated(Vector3.UP, yaw)

func box(center: Vector3, size: Vector3, col: Color, yaw: float = 0.0) -> MeshUtils:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var v := func(sx: float, sy: float, sz: float) -> Vector3:
		return center + _rot_y(Vector3(sx * hx, sy * hy, sz * hz), yaw)
	quad(v.call(-1,-1, 1), v.call( 1,-1, 1), v.call( 1, 1, 1), v.call(-1, 1, 1), col) # +Z
	quad(v.call( 1,-1,-1), v.call(-1,-1,-1), v.call(-1, 1,-1), v.call( 1, 1,-1), col) # -Z
	quad(v.call( 1,-1, 1), v.call( 1,-1,-1), v.call( 1, 1,-1), v.call( 1, 1, 1), col) # +X
	quad(v.call(-1,-1,-1), v.call(-1,-1, 1), v.call(-1, 1, 1), v.call(-1, 1,-1), col) # -X
	quad(v.call(-1, 1, 1), v.call( 1, 1, 1), v.call( 1, 1,-1), v.call(-1, 1,-1), col) # +Y
	quad(v.call(-1,-1,-1), v.call( 1,-1,-1), v.call( 1,-1, 1), v.call(-1,-1, 1), col) # -Y
	return self

func box_basis(center: Vector3, size: Vector3, basis: Basis, col: Color) -> MeshUtils:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var v := func(sx: float, sy: float, sz: float) -> Vector3:
		return center + basis * Vector3(sx * hx, sy * hy, sz * hz)
	quad(v.call(-1,-1, 1), v.call( 1,-1, 1), v.call( 1, 1, 1), v.call(-1, 1, 1), col)
	quad(v.call( 1,-1,-1), v.call(-1,-1,-1), v.call(-1, 1,-1), v.call( 1, 1,-1), col)
	quad(v.call( 1,-1, 1), v.call( 1,-1,-1), v.call( 1, 1,-1), v.call( 1, 1, 1), col)
	quad(v.call(-1,-1,-1), v.call(-1,-1, 1), v.call(-1, 1, 1), v.call(-1, 1,-1), col)
	quad(v.call(-1, 1, 1), v.call( 1, 1, 1), v.call( 1, 1,-1), v.call(-1, 1,-1), col)
	quad(v.call(-1,-1,-1), v.call( 1,-1,-1), v.call( 1,-1, 1), v.call(-1,-1, 1), col)
	return self

func cyl(base_center: Vector3, r0: float, r1: float, h: float, sides: int, col: Color) -> MeshUtils:
	for i in range(sides):
		var a0: float = float(i) / sides * TAU
		var a1: float = float(i + 1) / sides * TAU
		var b0: Vector3 = base_center + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
		var b1: Vector3 = base_center + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
		var t0: Vector3 = base_center + Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var t1: Vector3 = base_center + Vector3(cos(a1) * r1, h, sin(a1) * r1)
		# Note: sin increases clockwise viewed from +Y, so b1 -> b0 faces outward
		if r1 > 0.001:
			quad(b1, b0, t0, t1, col)
			tri(base_center + Vector3(0.0, h, 0.0), t1, t0, col)
		else:
			tri(b1, b0, base_center + Vector3(0.0, h, 0.0), col)
		if r0 > 0.001:
			tri(base_center, b0, b1, col)
	return self

func tube_between(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, cap_ends: bool = true) -> MeshUtils:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.0005:
		return self
	var up: Vector3 = diff / length
	var ref: Vector3 = Vector3.RIGHT if absf(up.y) > 0.92 else Vector3.UP
	var tangent: Vector3 = ref.cross(up).normalized()
	var bitangent: Vector3 = up.cross(tangent).normalized()
	for i in range(sides):
		var ang0: float = float(i) / sides * TAU
		var ang1: float = float(i + 1) / sides * TAU
		var dir0: Vector3 = tangent * cos(ang0) + bitangent * sin(ang0)
		var dir1: Vector3 = tangent * cos(ang1) + bitangent * sin(ang1)
		var p0: Vector3 = a + dir0 * r0
		var p1: Vector3 = a + dir1 * r0
		var q0: Vector3 = b + dir0 * r1
		var q1: Vector3 = b + dir1 * r1
		if r1 > 0.001:
			quad(p0, p1, q1, q0, col)
			if cap_ends:
				tri(b, q0, q1, col)
		else:
			tri(p0, p1, b, col)
		if cap_ends and r0 > 0.001:
			tri(a, p1, p0, col)
	return self

func curved_branch(points: Array[Vector3], radii: Array[float], sides: int, col_base: Color, col_tip: Color) -> MeshUtils:
	var count: int = points.size()
	if count < 2:
		return self
	for i in range(count - 1):
		var t: float = float(i) / float(maxi(1, count - 2))
		var c: Color = col_base.lerp(col_tip, t)
		var r0: float = radii[i]
		var r1: float = radii[i + 1] if i + 1 < radii.size() else 0.0
		tube_between(points[i], points[i + 1], r0, r1, sides, c, i == 0 or i == count - 2)
	return self

func spike(a: Vector3, b: Vector3, r: float, col: Color, sides: int = 5) -> MeshUtils:
	return tube_between(a, b, r, 0.0, sides, col, true)

func ball(center: Vector3, radii: Vector3, col: Color, stacks: int = 6, slices: int = 9, lump: float = 0.0) -> MeshUtils:
	var pt := func(i: int, j: int) -> Vector3:
		var phi: float = PI * float(i) / float(stacks)
		var jj: int = j % slices
		var theta: float = TAU * float(jj) / float(slices)
		var k: float = 1.0
		if lump > 0.0 and i > 0 and i < stacks:
			var h: float = sin(float(i) * 12.9898 + float(jj) * 78.233 + center.x * 3.1 + center.z * 1.7) * 43758.5453
			k = 1.0 + lump * (h - floorf(h) - 0.5)
		return Vector3(
			center.x + radii.x * k * sin(phi) * cos(theta),
			center.y + radii.y * k * cos(phi),
			center.z + radii.z * k * sin(phi) * sin(theta)
		)
	for i in range(stacks):
		for j in range(slices):
			var a: Vector3 = pt.call(i, j)
			var b: Vector3 = pt.call(i, j + 1)
			var c: Vector3 = pt.call(i + 1, j + 1)
			var d: Vector3 = pt.call(i + 1, j)
			if i > 0:
				tri(a, b, c, col)
			if i < stacks - 1:
				tri(a, c, d, col)
	return self

func prism(base_center: Vector3, w: float, h: float, d: float, col_roof: Color, col_end: Color, yaw: float = 0.0) -> MeshUtils:
	var v := func(lx: float, ly: float, lz: float) -> Vector3:
		return base_center + _rot_y(Vector3(lx, ly, lz), yaw)
	var A: Vector3 = v.call(-w * 0.5, 0.0, d * 0.5)
	var B: Vector3 = v.call( w * 0.5, 0.0, d * 0.5)
	var C: Vector3 = v.call(0.0, h, d * 0.5)
	var D: Vector3 = v.call(-w * 0.5, 0.0, -d * 0.5)
	var E: Vector3 = v.call( w * 0.5, 0.0, -d * 0.5)
	var F: Vector3 = v.call(0.0, h, -d * 0.5)
	tri(A, B, C, col_end)
	tri(E, D, F, col_end)
	quad(B, E, F, C, col_roof)
	quad(D, A, C, F, col_roof)
	return self

func disc(center: Vector3, radius: float, segs: int, col: Color) -> MeshUtils:
	for i in range(segs):
		var a0: float = float(i) / segs * TAU
		var a1: float = float(i + 1) / segs * TAU
		tri(center, center + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius), center + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius), col)
	return self

func ring(center: Vector3, r_in: float, r_out: float, segs: int, col: Color) -> MeshUtils:
	for i in range(segs):
		var a0: float = float(i) / segs * TAU
		var a1: float = float(i + 1) / segs * TAU
		var ca0: float = cos(a0)
		var sa0: float = sin(a0)
		var ca1: float = cos(a1)
		var sa1: float = sin(a1)
		quad(
			center + Vector3(ca0 * r_in, 0.0, sa0 * r_in),
			center + Vector3(ca1 * r_in, 0.0, sa1 * r_in),
			center + Vector3(ca1 * r_out, 0.0, sa1 * r_out),
			center + Vector3(ca0 * r_out, 0.0, sa0 * r_out),
			col
		)
	return self

func commit(existing: ArrayMesh = null, mat: Material = null) -> ArrayMesh:
	if mat != null:
		st.set_material(mat)
	return st.commit(existing)

# --- Static Material Factories ---
static func make_vc_material(unshaded: bool = false, transparent: bool = false, double_sided: bool = false, roughness: float = 0.85, emission_energy: float = 0.0, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = roughness
	m.metallic = 0.0
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if emission_energy > 0.0 and not unshaded:
		m.emission_enabled = true
		m.emission = Color.WHITE
		m.emission_energy_multiplier = emission_energy
	return m

static func make_solid_material(col: Color, unshaded: bool = false, roughness: float = 0.82, emission_col: Color = Color.BLACK, emission_energy: float = 0.0, double_sided: bool = false, transparent: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_col
		m.emission_energy_multiplier = emission_energy
	return m

# --- Two-Bone Analytical IK (returns world elbow position) ---
static func solve_two_bone_ik(shoulder: Vector3, wrist: Vector3, upper_len: float, lower_len: float, pole_hint: Vector3) -> Vector3:
	var delta: Vector3 = wrist - shoulder
	var dist: float = clampf(delta.length(), 0.05, upper_len + lower_len - 0.01)
	var dir: Vector3 = delta.normalized() if delta.length_squared() > 0.0001 else Vector3.DOWN
	var cos_ang: float = clampf((upper_len * upper_len + dist * dist - lower_len * lower_len) / (2.0 * upper_len * dist), -1.0, 1.0)
	var sin_ang: float = sqrt(maxf(0.0, 1.0 - cos_ang * cos_ang))
	var ortho: Vector3 = pole_hint - dir * pole_hint.dot(dir)
	if ortho.length_squared() < 0.0001:
		var fallback: Vector3 = Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.DOWN
		ortho = fallback - dir * fallback.dot(dir)
	ortho = ortho.normalized()
	return shoulder + dir * (cos_ang * upper_len) + ortho * (sin_ang * upper_len)

# --- Align a unit Y-up node (height 1.0 from y=0 to y=1) between two world points ---
static func transform_between(a: Vector3, b: Vector3, radius: float) -> Transform3D:
	var diff: Vector3 = b - a
	var length: float = maxf(diff.length(), 0.001)
	var y_axis: Vector3 = diff / length
	var ref: Vector3 = Vector3.RIGHT if absf(y_axis.y) > 0.92 else Vector3.UP
	var x_axis: Vector3 = ref.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	var b_mat := Basis(x_axis * radius, y_axis * length, z_axis * radius)
	return Transform3D(b_mat, a)

# --- Deterministic Linear Congruential RNG (matches HowlHollow.apk seed style) ---
class SeededRng:
	var state: int = 11
	func _init(s: int = 11) -> void:
		state = s
	func next() -> float:
		state = (state * 16807) % 2147483647
		return float(state) / 2147483647.0
	func range_f(a: float, b: float) -> float:
		return a + next() * (b - a)
