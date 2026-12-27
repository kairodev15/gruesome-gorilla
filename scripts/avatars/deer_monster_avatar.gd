class_name DeerMonsterAvatar
extends Node3D

# Menacing, ominous Wendigo-style cryptid Deer Monster avatar for the Be The Monster player!
# Towering skeletal silhouette (~3.25m at antler tips) with pale bone ribs, skull snout,
# hinged roaring jaw, unblinking glowing crimson-amber pinpoint eyes, massive asymmetrical
# gnarled antler crown with hanging moss, digitigrade cloven-hoofed legs, and gaunt IK forelimbs.

var display_name: String = "THE DEER"

var body_pivot: Node3D
var neck_pivot: Node3D
var head_pivot: Node3D
var jaw_pivot: Node3D
var eye_mesh: MeshInstance3D
var name_label: Label3D
var shadow_disc: MeshInstance3D
var roar_ring: MeshInstance3D

# Long gaunt IK forelimbs driven directly by the VR Deer player's hands
var left_upper_arm: MeshInstance3D
var left_forearm: MeshInstance3D
var left_elbow_cap: MeshInstance3D
var left_hand: MeshInstance3D

var right_upper_arm: MeshInstance3D
var right_forearm: MeshInstance3D
var right_elbow_cap: MeshInstance3D
var right_hand: MeshInstance3D

# Spindly digitigrade cloven-hoofed legs animated procedurally from movement speed
var left_leg_upper: MeshInstance3D
var left_leg_lower: MeshInstance3D
var left_hoof: MeshInstance3D
var right_leg_upper: MeshInstance3D
var right_leg_lower: MeshInstance3D
var right_hoof: MeshInstance3D

var _cur_head_pos: Vector3 = Vector3(0.0, 1.72, 0.0)
var _cur_lh_pos: Vector3 = Vector3(-0.55, 0.85, -0.55)
var _cur_rh_pos: Vector3 = Vector3(0.55, 0.85, -0.55)
var _cur_head_rot: Vector3 = Vector3.ZERO
var _cur_lh_rot: Vector3 = Vector3.ZERO
var _cur_rh_rot: Vector3 = Vector3.ZERO
var _cur_yaw: float = 0.0
var _cur_flags: int = 0
var _prev_pos: Vector3 = Vector3.ZERO
var _stride_phase: float = 0.0
var _roar_open: float = 0.0
var _roar_ring_t: float = 99.0
var _clock: float = 0.0
var _initialized: bool = false

func setup(p_name: String = "THE DEER") -> void:
	display_name = p_name
	_rebuild_meshes()

func trigger_roar_anim() -> void:
	_roar_open = 1.0
	_roar_ring_t = 0.0

func _spawn_mi(m: ArrayMesh, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	if parent != null:
		parent.add_child(mi)
	else:
		add_child(mi)
	return mi

func _rebuild_meshes() -> void:
	for c in get_children():
		c.queue_free()

	var hide := GameConstants.DEER_HIDE
	var hide_dark := GameConstants.DEER_HIDE_DARK
	var bone := GameConstants.DEER_BONE
	var antler := GameConstants.DEER_ANTLER
	var antler_tip := GameConstants.DEER_ANTLER_TIP
	var hoof_col := GameConstants.DEER_HOOF
	var moss := GameConstants.DEER_MOSS

	# Shadow disc
	shadow_disc = _spawn_mi(MeshUtils.new().disc(Vector3.ZERO, 0.68, 18, Color(0.0, 0.0, 0.0, 0.56)).commit(null, MeshUtils.make_vc_material(true, true, true)))

	# Expanding ominous crimson-amber roar shockwave ring
	roar_ring = _spawn_mi(MeshUtils.new().ring(Vector3.ZERO, 0.84, 1.0, 32, Color(1.0, 0.24, 0.08, 0.72)).commit(null, MeshUtils.make_vc_material(true, true, true, 1.0, 0.0, true)))
	roar_ring.visible = false

	# --- Emaciated Skeletal Hunched Torso ---
	body_pivot = Node3D.new()
	add_child(body_pivot)
	var bm := MeshUtils.new()
	# Deep gaunt chest / ribcage hunched forward
	bm.ball(Vector3(0.0, 0.14, -0.06), Vector3(0.28, 0.36, 0.28), hide, 7, 10, 0.14)
	# Hunched predatory upper back & scapulae
	bm.ball(Vector3(0.0, 0.42, 0.04), Vector3(0.32, 0.20, 0.25), hide_dark, 6, 10, 0.20)
	bm.ball(Vector3(-0.22, 0.44, -0.02), Vector3(0.14, 0.16, 0.14), hide, 5, 8, 0.18)
	bm.ball(Vector3(0.22, 0.44, -0.02), Vector3(0.14, 0.16, 0.14), hide, 5, 8, 0.18)
	# Pinched emaciated waist & bony pelvis
	bm.tube_between(Vector3(0.0, -0.08, 0.04), Vector3(0.0, -0.52, 0.16), 0.20, 0.15, 7, hide_dark)
	bm.ball(Vector3(0.0, -0.54, 0.18), Vector3(0.22, 0.14, 0.18), hide, 5, 8, 0.16)
	# 5 pairs of pale EXPOSED BONE RIBS wrapping along the gaunt ribcage flanks!
	for i in range(5):
		var ry: float = 0.26 - float(i) * 0.085
		var rw: float = 0.295 - absf(float(i) - 1.5) * 0.024
		var rz: float = -0.08 + float(i) * 0.025
		for s in [-1.0, 1.0]:
			var rib_pts: Array[Vector3] = [
				Vector3(s * 0.04, ry + 0.02, rz + 0.22),
				Vector3(s * (rw * 0.92), ry + 0.01, rz + 0.06),
				Vector3(s * (rw * 0.98), ry - 0.02, rz - 0.10),
				Vector3(s * 0.10, ry - 0.04, rz - 0.24)
			]
			bm.curved_branch(rib_pts, [0.020, 0.022, 0.018, 0.011], 5, bone.darkened(0.18), bone)
	# Jagged dark spine mane / hunched ruff running down the back
	for i in range(7):
		var t: float = float(i) / 6.0
		var sp_base := Vector3(0.0, 0.56 - t * 0.96, 0.12 + t * 0.18)
		var sp_tip := sp_base + Vector3(0.0, 0.05, 0.22 + (1.0 - t) * 0.16)
		bm.spike(sp_base, sp_tip, 0.048 - t * 0.018, hide_dark, 5)
	# Short ragged dark deer tail
	bm.spike(Vector3(0.0, -0.50, 0.30), Vector3(0.0, -0.78, 0.42), 0.06, hide_dark, 5)
	_spawn_mi(bm.commit(null, MeshUtils.make_vc_material(false, false, false, 0.94)), body_pivot)

	# --- Long Sinewy Arched Neck ---
	neck_pivot = Node3D.new()
	body_pivot.add_child(neck_pivot)
	var nm := MeshUtils.new()
	nm.curved_branch(
		[Vector3(0.0, -0.10, 0.06), Vector3(0.0, 0.16, -0.04), Vector3(0.0, 0.38, -0.14)],
		[0.19, 0.135, 0.105],
		7, hide_dark, hide
	)
	# Tattered dark fur mane draping off the throat & nape
	for i in range(4):
		var ny: float = -0.02 + float(i) * 0.11
		var nz: float = 0.08 - float(i) * 0.06
		nm.spike(Vector3(0.0, ny, nz + 0.09), Vector3(0.0, ny - 0.08, nz + 0.28), 0.042, hide_dark, 4)
		nm.spike(Vector3(0.0, ny, nz - 0.09), Vector3(0.0, ny - 0.18, nz - 0.16), 0.032, hide_dark, 4)
	_spawn_mi(nm.commit(null, MeshUtils.make_vc_material(false, false, false, 0.95)), neck_pivot)

	# --- Ominous Bleached Deer Skull Head + Massive Asymmetrical Antlers ---
	head_pivot = Node3D.new()
	add_child(head_pivot)
	var hm := MeshUtils.new()
	# Dark furred back cranium
	hm.ball(Vector3(0.0, 0.04, 0.04), Vector3(0.145, 0.14, 0.16), hide, 6, 9, 0.10)
	# Bleached pale bone deer skull faceplate & elongated snout
	hm.ball(Vector3(0.0, 0.02, -0.095), Vector3(0.125, 0.115, 0.125), bone, 6, 9, 0.08)
	hm.tube_between(Vector3(0.0, 0.00, -0.10), Vector3(0.0, -0.055, -0.44), 0.102, 0.052, 7, bone)
	# Sculpted zygomatic cheek ridges
	for s in [-1.0, 1.0]:
		hm.tube_between(Vector3(s * 0.12, 0.00, -0.02), Vector3(s * 0.10, -0.03, -0.22), 0.026, 0.018, 5, bone.lightened(0.08))
		# Sunken deep black eye sockets (makes the glowing pinpoint eyes TERRIFYING!)
		hm.ball(Vector3(s * 0.086, 0.050, -0.132), Vector3(0.046, 0.042, 0.040), Color(0.015, 0.012, 0.018), 5, 7)
		# Dark hollowed nasal cavity slits at snout tip
		hm.box(Vector3(s * 0.024, -0.048, -0.445), Vector3(0.018, 0.030, 0.020), Color(0.02, 0.015, 0.02))
		# Long swept-back tattered deer ears
		hm.spike(Vector3(s * 0.135, 0.085, 0.03), Vector3(s * 0.34, 0.24, 0.22), 0.045, hide_dark, 5)
		hm.spike(Vector3(s * 0.130, 0.082, 0.02), Vector3(s * 0.29, 0.20, 0.17), 0.022, hide.lightened(0.08), 4)

	# Upper pale sharp bone teeth hints along snout
	for i in range(4):
		var tz: float = -0.20 - float(i) * 0.052
		for s in [-1.0, 1.0]:
			hm.spike(Vector3(s * 0.044, -0.055, tz), Vector3(s * 0.044, -0.100, tz - 0.01), 0.008, Color(0.92, 0.88, 0.78), 4)

	# --- MASSIVE ASYMMETRICAL GNARLED ANTLER CROWN (~1.3m span, ~1.05m tall!) ---
	# Left beam: sweeping wide, tall, curved forward crown
	var l_beam: Array[Vector3] = [
		Vector3(-0.075, 0.14, -0.01),
		Vector3(-0.24, 0.32, 0.04),
		Vector3(-0.46, 0.56, 0.02),
		Vector3(-0.62, 0.82, -0.06),
		Vector3(-0.56, 1.08, -0.16)
	]
	hm.curved_branch(l_beam, [0.036, 0.030, 0.024, 0.018, 0.004], 6, antler, antler_tip)
	hm.curved_branch([l_beam[1], Vector3(-0.28, 0.44, -0.18), Vector3(-0.24, 0.58, -0.28)], [0.020, 0.014, 0.003], 5, antler, antler_tip) # brow tine
	hm.curved_branch([l_beam[2], Vector3(-0.52, 0.72, -0.18), Vector3(-0.58, 0.90, -0.26)], [0.019, 0.013, 0.003], 5, antler, antler_tip)
	hm.curved_branch([l_beam[2], Vector3(-0.66, 0.66, 0.12), Vector3(-0.78, 0.82, 0.18)], [0.017, 0.012, 0.003], 5, antler, antler_tip)
	hm.curved_branch([l_beam[3], Vector3(-0.44, 0.98, 0.06), Vector3(-0.36, 1.16, 0.02)], [0.016, 0.011, 0.003], 5, antler, antler_tip)
	hm.spike(l_beam[3], Vector3(-0.74, 0.96, -0.04), 0.013, antler_tip, 4)

	# Right beam: subtly asymmetrical, twisted eerie silhouette reaching slightly higher!
	var r_beam: Array[Vector3] = [
		Vector3(0.075, 0.14, -0.01),
		Vector3(0.27, 0.30, 0.06),
		Vector3(0.50, 0.58, -0.02),
		Vector3(0.60, 0.88, -0.10),
		Vector3(0.49, 1.18, -0.18)
	]
	hm.curved_branch(r_beam, [0.038, 0.032, 0.025, 0.018, 0.004], 6, antler, antler_tip)
	hm.curved_branch([r_beam[1], Vector3(0.32, 0.42, -0.22), Vector3(0.28, 0.52, -0.35)], [0.021, 0.014, 0.003], 5, antler, antler_tip)
	hm.curved_branch([r_beam[2], Vector3(0.64, 0.72, 0.14), Vector3(0.76, 0.94, 0.18)], [0.018, 0.012, 0.003], 5, antler, antler_tip)
	hm.curved_branch([r_beam[2], Vector3(0.46, 0.78, -0.22), Vector3(0.40, 0.96, -0.30)], [0.017, 0.012, 0.003], 5, antler, antler_tip)
	hm.curved_branch([r_beam[3], Vector3(0.74, 1.04, -0.16), Vector3(0.80, 1.18, -0.12)], [0.014, 0.009, 0.003], 4, antler, antler_tip)
	hm.spike(r_beam[3], Vector3(0.38, 1.06, 0.02), 0.012, antler_tip, 4)

	# Draped dark moss strands hanging ominously from both antler beams
	for mp in [l_beam[1], l_beam[2], r_beam[1], r_beam[2]]:
		hm.spike(mp + Vector3(0.0, -0.02, 0.0), mp + Vector3(0.02, -0.30, 0.03), 0.024, moss, 4)
		hm.spike(mp + Vector3(0.03, -0.02, 0.02), mp + Vector3(-0.02, -0.21, 0.05), 0.018, moss.darkened(0.2), 4)

	_spawn_mi(hm.commit(null, MeshUtils.make_vc_material(false, false, false, 0.90)), head_pivot)

	# Hinged lower jawbone (drops open terrifyingly wide during Roar!)
	jaw_pivot = Node3D.new()
	jaw_pivot.position = Vector3(0.0, -0.04, -0.09)
	head_pivot.add_child(jaw_pivot)
	var jm := MeshUtils.new()
	jm.tube_between(Vector3(0.0, -0.02, 0.0), Vector3(0.0, -0.05, -0.31), 0.072, 0.038, 6, bone.darkened(0.14))
	for i in range(3):
		var tz: float = -0.12 - float(i) * 0.058
		for s in [-1.0, 1.0]:
			jm.spike(Vector3(s * 0.032, -0.015, tz), Vector3(s * 0.032, 0.030, tz - 0.01), 0.008, Color(0.92, 0.88, 0.78), 4)
	_spawn_mi(jm.commit(null, MeshUtils.make_vc_material(false, false, false, 0.90)), jaw_pivot)

	# Piercing unblinking glowing crimson-amber pinpoint eyes (visible through the dark fog!)
	var em := MeshUtils.new()
	for s in [-1.0, 1.0]:
		em.ball(Vector3(s * 0.088, 0.050, -0.160), Vector3(0.026, 0.022, 0.020), GameConstants.DEER_EYE_GLOW, 5, 7)
		em.ball(Vector3(s * 0.088, 0.050, -0.172), Vector3(0.011, 0.011, 0.010), Color(1.0, 0.88, 0.56), 4, 6)
	eye_mesh = _spawn_mi(em.commit(null, MeshUtils.make_vc_material(true)), head_pivot)

	# --- Long Gaunt IK Forelimbs + Split Cloven-Hoof / Taloned Hands ---
	var arm_mesh: ArrayMesh = build_deer_arm_segment_mesh()
	var elbow_mesh: ArrayMesh = build_deer_elbow_mesh()
	var lh_mesh: ArrayMesh = build_deer_hand_mesh(-1.0)
	var rh_mesh: ArrayMesh = build_deer_hand_mesh(1.0)

	left_upper_arm = _spawn_mi(arm_mesh)
	left_forearm = _spawn_mi(arm_mesh)
	left_elbow_cap = _spawn_mi(elbow_mesh)
	left_hand = _spawn_mi(lh_mesh)

	right_upper_arm = _spawn_mi(arm_mesh)
	right_forearm = _spawn_mi(arm_mesh)
	right_elbow_cap = _spawn_mi(elbow_mesh)
	right_hand = _spawn_mi(rh_mesh)

	# --- Long Spindly Digitigrade Deer Legs with Split Cloven Hooves ---
	var l_up_m := MeshUtils.new().cyl(Vector3.ZERO, 0.085, 0.048, 1.0, 6, hide).commit(null, MeshUtils.make_vc_material(false, false, false, 0.94))
	var l_lo_m := MeshUtils.new().cyl(Vector3.ZERO, 0.044, 0.026, 1.0, 6, hide_dark).commit(null, MeshUtils.make_vc_material(false, false, false, 0.94))
	var hf_m := MeshUtils.new()
	hf_m.spike(Vector3(-0.028, 0.05, 0.0), Vector3(-0.036, -0.02, -0.14), 0.036, hoof_col, 4)
	hf_m.spike(Vector3(0.028, 0.05, 0.0), Vector3(0.036, -0.02, -0.14), 0.036, hoof_col, 4)
	hf_m.box(Vector3(0.0, 0.03, 0.02), Vector3(0.08, 0.07, 0.09), hoof_col)
	var hoof_mesh := hf_m.commit(null, MeshUtils.make_vc_material(false, false, false, 0.65))

	left_leg_upper = _spawn_mi(l_up_m)
	left_leg_lower = _spawn_mi(l_lo_m)
	left_hoof = _spawn_mi(hoof_mesh)
	right_leg_upper = _spawn_mi(l_up_m)
	right_leg_lower = _spawn_mi(l_lo_m)
	right_hoof = _spawn_mi(hoof_mesh)

	# Nametag (hidden during HUNT so the Deer stalks ominously through fog without a floating nameplate!)
	name_label = Label3D.new()
	name_label.text = display_name
	name_label.font_size = 38
	name_label.pixel_size = 0.0046
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.outline_size = 8
	name_label.outline_modulate = Color(0.08, 0.01, 0.01, 0.92)
	name_label.modulate = Color(1.0, 0.34, 0.22)
	add_child(name_label)

static func build_deer_arm_segment_mesh() -> ArrayMesh:
	var mb := MeshUtils.new()
	mb.cyl(Vector3.ZERO, 1.05, 0.72, 0.55, 7, GameConstants.DEER_HIDE)
	mb.cyl(Vector3(0.0, 0.52, 0.0), 0.72, 0.62, 0.48, 7, GameConstants.DEER_HIDE_DARK)
	return mb.commit(null, MeshUtils.make_vc_material(false, false, false, 0.92))

static func build_deer_elbow_mesh() -> ArrayMesh:
	var mb := MeshUtils.new()
	mb.ball(Vector3.ZERO, Vector3(0.068, 0.068, 0.068), GameConstants.DEER_HIDE_DARK, 5, 7, 0.22)
	mb.spike(Vector3(0.0, 0.0, 0.02), Vector3(0.0, 0.05, 0.14), 0.022, GameConstants.DEER_BONE.darkened(0.28), 4) # eerie jutting bony spur
	return mb.commit(null, MeshUtils.make_vc_material(false, false, false, 0.90))

static func build_deer_hand_mesh(side: float) -> ArrayMesh:
	# Gaunt dark-furred cryptid deer forehand ending in obsidian talons & split hoof-knuckles!
	var m := MeshUtils.new()
	var hide := GameConstants.DEER_HIDE_DARK
	var bone := GameConstants.DEER_BONE.darkened(0.22)
	var hoof := GameConstants.DEER_HOOF
	# Bony wrist cuff
	m.ball(Vector3(0.0, 0.0, 0.085), Vector3(0.052, 0.062, 0.068), hide, 5, 8, 0.22)
	m.ball(Vector3(0.0, 0.0, -0.01), Vector3(0.044, 0.072, 0.085), hide, 5, 8)
	# Subtle pale exposed wrist bone tendons
	for y in [-0.036, 0.0, 0.036]:
		m.tube_between(Vector3(side * 0.032, y, 0.06), Vector3(side * 0.028, y, -0.07), 0.010, 0.008, 4, bone)
	# Three elongated menacing dark claw-hoof fingers curving downward
	for i in range(3):
		var fy: float = 0.048 - float(i) * 0.048
		m.tube_between(Vector3(0.0, fy, -0.06), Vector3(-side * 0.012, fy - 0.012, -0.17), 0.020, 0.012, 4, hide)
		m.spike(Vector3(-side * 0.012, fy - 0.012, -0.16), Vector3(-side * 0.038, fy - 0.032, -0.295), 0.015, hoof, 4)
	# Sharp dewclaw thumb on upper inner edge
	m.spike(Vector3(-side * 0.024, 0.072, -0.03), Vector3(-side * 0.052, 0.092, -0.175), 0.014, hoof, 4)
	return m.commit(null, MeshUtils.make_vc_material(false, false, false, 0.72))

func apply_pose_immediate(head_pos: Vector3, head_rot: Vector3, lh_pos: Vector3, lh_rot: Vector3, rh_pos: Vector3, rh_rot: Vector3, yaw: float, flags: int) -> void:
	_cur_head_pos = head_pos
	_cur_head_rot = head_rot
	_cur_lh_pos = lh_pos
	_cur_lh_rot = lh_rot
	_cur_rh_pos = rh_pos
	_cur_rh_rot = rh_rot
	_cur_yaw = yaw
	_cur_flags = flags
	_prev_pos = head_pos
	_initialized = true
	_update_visuals(0.0)

func set_target_pose(head_pos: Vector3, head_rot: Vector3, lh_pos: Vector3, lh_rot: Vector3, rh_pos: Vector3, rh_rot: Vector3, yaw: float, flags: int, delta: float) -> void:
	if not _initialized:
		apply_pose_immediate(head_pos, head_rot, lh_pos, lh_rot, rh_pos, rh_rot, yaw, flags)
		return
	var k: float = 1.0 - exp(-15.0 * maxf(delta, 0.001))
	_cur_head_pos = _cur_head_pos.lerp(head_pos, k)
	_cur_lh_pos = _cur_lh_pos.lerp(lh_pos, k)
	_cur_rh_pos = _cur_rh_pos.lerp(rh_pos, k)
	_cur_head_rot = Vector3(lerp_angle(_cur_head_rot.x, head_rot.x, k), lerp_angle(_cur_head_rot.y, head_rot.y, k), lerp_angle(_cur_head_rot.z, head_rot.z, k))
	_cur_lh_rot = Vector3(lerp_angle(_cur_lh_rot.x, lh_rot.x, k), lerp_angle(_cur_lh_rot.y, lh_rot.y, k), lerp_angle(_cur_lh_rot.z, lh_rot.z, k))
	_cur_rh_rot = Vector3(lerp_angle(_cur_rh_rot.x, rh_rot.x, k), lerp_angle(_cur_rh_rot.y, rh_rot.y, k), lerp_angle(_cur_rh_rot.z, rh_rot.z, k))
	_cur_yaw = lerp_angle(_cur_yaw, yaw, k)
	if (flags & GameConstants.FLAG_ROARING) != 0 and (_cur_flags & GameConstants.FLAG_ROARING) == 0:
		trigger_roar_anim()
	_cur_flags = flags
	_update_visuals(delta)

func _update_visuals(delta: float) -> void:
	_clock += delta
	var h_delta := Vector2(_cur_head_pos.x - _prev_pos.x, _cur_head_pos.z - _prev_pos.z).length()
	_prev_pos = _cur_head_pos
	var speed: float = h_delta / maxf(delta, 0.001) if delta > 0.0 else 0.0
	_stride_phase += delta * clampf(speed * 2.1, 0.0, 12.0)

	# Heavy eerie breathing + hunched stalk tilt
	var breath: float = sin(_clock * 1.9) * 0.028
	var head_p: Vector3 = _cur_head_pos + Vector3(0.0, 0.28, 0.0) # Towering menacing silhouette above monkey eye-level!
	var torso_p: Vector3 = head_p + Vector3(0.0, -0.78 + breath, 0.0) + Vector3(0.0, 0.0, 0.24).rotated(Vector3.UP, _cur_yaw)
	body_pivot.global_position = torso_p
	body_pivot.global_rotation = Vector3(-0.22, _cur_yaw, 0.0)

	neck_pivot.position = Vector3(0.0, 0.42, -0.06)
	head_pivot.global_position = head_p
	head_pivot.global_rotation = _cur_head_rot

	# Roaring jaw opens wide + eerie head tilt
	if _roar_open > 0.0:
		_roar_open = maxf(0.0, _roar_open - delta * 0.85)
	jaw_pivot.rotation.x = lerpf(0.06 + maxf(0.0, sin(_clock * 1.9)) * 0.04, 0.56, _roar_open)

	# Expanding crimson roar shockwave ring
	if _roar_ring_t < 0.9:
		_roar_ring_t += delta
		roar_ring.visible = true
		var rad: float = 0.6 + _roar_ring_t * 11.5
		roar_ring.global_position = Vector3(_cur_head_pos.x, 0.14, _cur_head_pos.z)
		roar_ring.scale = Vector3(rad, 1.0, rad)
	else:
		roar_ring.visible = false

	# Long gaunt forelimbs tracking VR Deer hands
	var l_sh: Vector3 = torso_p + Vector3(-0.30, 0.38, -0.04).rotated(Vector3.UP, _cur_yaw)
	var r_sh: Vector3 = torso_p + Vector3(0.30, 0.38, -0.04).rotated(Vector3.UP, _cur_yaw)
	_place_arm(l_sh, _cur_lh_pos, _cur_lh_rot, -1.0, left_upper_arm, left_elbow_cap, left_forearm, left_hand)
	_place_arm(r_sh, _cur_rh_pos, _cur_rh_rot, 1.0, right_upper_arm, right_elbow_cap, right_forearm, right_hand)

	# Digitigrade spindly hooved legs stepping naturally with velocity
	_place_leg(-1.0, torso_p, left_leg_upper, left_leg_lower, left_hoof)
	_place_leg(1.0, torso_p, right_leg_upper, right_leg_lower, right_hoof)

	shadow_disc.global_position = Vector3(_cur_head_pos.x, 0.025, _cur_head_pos.z)
	name_label.global_position = head_p + Vector3(0.0, 1.38, 0.0)

func _place_arm(shoulder: Vector3, wrist_center: Vector3, hand_rot: Vector3, side: float, upper_mi: MeshInstance3D, elbow_mi: MeshInstance3D, fore_mi: MeshInstance3D, hand_mi: MeshInstance3D) -> void:
	hand_mi.global_position = wrist_center
	hand_mi.global_rotation = hand_rot
	var wrist: Vector3 = wrist_center + Basis.from_euler(hand_rot) * Vector3(0.0, 0.0, 0.095)
	var pole: Vector3 = Vector3(side * 0.72, 0.25, 0.65).rotated(Vector3.UP, _cur_yaw) # elbows jut high & spidery!
	var elbow: Vector3 = MeshUtils.solve_two_bone_ik(shoulder, wrist, 0.66, 0.72, pole)
	upper_mi.global_transform = MeshUtils.transform_between(shoulder, elbow, 0.056)
	elbow_mi.global_position = elbow
	fore_mi.global_transform = MeshUtils.transform_between(elbow, wrist, 0.044)

func _place_leg(side: float, torso_p: Vector3, upper_mi: MeshInstance3D, lower_mi: MeshInstance3D, hoof_mi: MeshInstance3D) -> void:
	var hip: Vector3 = torso_p + Vector3(side * 0.20, -0.52, 0.16).rotated(Vector3.UP, _cur_yaw)
	var phase: float = _stride_phase + (0.0 if side < 0.0 else PI)
	var swing: float = sin(phase) * 0.28
	var lift: float = maxf(0.0, cos(phase)) * 0.20
	var foot_y: float = maxf(0.04, lift)
	var hoof_pos := Vector3(hip.x, foot_y, hip.z) + Vector3(0.0, 0.0, swing).rotated(Vector3.UP, _cur_yaw)
	# Inverted digitigrade deer hock/knee jutting slightly BACK & outward for creepy cryptid gait!
	var hock: Vector3 = hip.lerp(hoof_pos, 0.48) + Vector3(side * 0.08, 0.04, 0.24).rotated(Vector3.UP, _cur_yaw)
	upper_mi.global_transform = MeshUtils.transform_between(hip, hock, 1.0)
	lower_mi.global_transform = MeshUtils.transform_between(hock, hoof_pos, 1.0)
	hoof_mi.global_position = hoof_pos
	hoof_mi.global_rotation = Vector3(0.0, _cur_yaw, 0.0)

func set_nametag_visible(v: bool) -> void:
	if name_label != null:
		name_label.visible = v
