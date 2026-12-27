class_name MonkeyAvatar
extends Node3D

# Authentic Gorilla Tag-style legless monkey avatar for survivors (and corrupted antlered minions).
# Reuses static hand & arm builders in FirstPersonArms so first-person & third-person arms match 100%.

var fur_color: Color = Color(0.45, 0.28, 0.16)
var is_minion: bool = false
var display_name: String = "Monkey"

var body_pivot: Node3D
var head_pivot: Node3D
var name_label: Label3D
var shadow_disc: MeshInstance3D

var left_upper_arm: MeshInstance3D
var left_forearm: MeshInstance3D
var left_elbow_cap: MeshInstance3D
var left_hand: MeshInstance3D

var right_upper_arm: MeshInstance3D
var right_forearm: MeshInstance3D
var right_elbow_cap: MeshInstance3D
var right_hand: MeshInstance3D

var _cur_head_pos: Vector3 = Vector3(0.0, 0.90, 0.0)
var _cur_lh_pos: Vector3 = Vector3(-0.32, 0.45, -0.35)
var _cur_rh_pos: Vector3 = Vector3(0.32, 0.45, -0.35)
var _cur_head_rot: Vector3 = Vector3.ZERO
var _cur_lh_rot: Vector3 = Vector3.ZERO
var _cur_rh_rot: Vector3 = Vector3.ZERO
var _cur_yaw: float = 0.0
var _cur_flags: int = 0
var _initialized: bool = false
var _clock: float = 0.0

func setup(p_name: String, p_fur_idx: int, p_minion: bool = false) -> void:
	display_name = p_name
	is_minion = p_minion
	fur_color = GameConstants.MINION_FUR if p_minion else GameConstants.get_fur_color(p_fur_idx)
	_rebuild_meshes()

func _clear_children() -> void:
	for c in get_children():
		c.queue_free()

func _rebuild_meshes() -> void:
	_clear_children()
	var fur: Color = fur_color
	var fur_dark: Color = fur.darkened(0.24)
	var belly_col: Color = Color(0.38, 0.28, 0.42) if is_minion else GameConstants.SKIN_MUZZLE
	var eye_col: Color = GameConstants.MINION_EYE if is_minion else Color(0.05, 0.04, 0.07)

	# Grounded soft shadow blob
	var s_mesh := MeshUtils.new().disc(Vector3.ZERO, 0.34, 14, Color(0.0, 0.0, 0.0, 0.42)).commit(null, MeshUtils.make_vc_material(true, true, true))
	shadow_disc = MeshInstance3D.new()
	shadow_disc.mesh = s_mesh
	add_child(shadow_disc)

	body_pivot = Node3D.new()
	add_child(body_pivot)

	# Legless iconic Gorilla Tag torso (broad shoulders, tapered base, rounded tan belly patch)
	var tm := MeshUtils.new()
	tm.ball(Vector3(0.0, 0.0, 0.0), Vector3(0.22, 0.26, 0.19), fur, 7, 10, 0.06)
	tm.ball(Vector3(0.0, 0.14, 0.0), Vector3(0.25, 0.13, 0.18), fur, 6, 10, 0.05) # hunched ape shoulders
	tm.ball(Vector3(0.0, -0.04, -0.105), Vector3(0.15, 0.17, 0.11), belly_col, 6, 9) # rounded front belly
	tm.ball(Vector3(0.0, -0.17, 0.02), Vector3(0.16, 0.12, 0.15), fur_dark, 5, 9) # rounded legless bottom
	# Short curved subtle tuft on back of torso
	tm.ball(Vector3(0.0, 0.15, 0.16), Vector3(0.12, 0.10, 0.06), fur_dark, 4, 7)
	var torso_mi := MeshInstance3D.new()
	torso_mi.mesh = tm.commit(null, MeshUtils.make_vc_material(false, false, false, 0.88))
	body_pivot.add_child(torso_mi)

	# Expressive Gorilla Tag monkey head (wide ears, light muzzle, brow ridge, dark eyes or glowing minion eyes)
	head_pivot = Node3D.new()
	body_pivot.add_child(head_pivot)
	var hm := MeshUtils.new()
	hm.ball(Vector3(0.0, 0.02, 0.0), Vector3(0.175, 0.175, 0.168), fur, 7, 11, 0.04) # cranium
	# Iconic prominent side ears
	for s in [-1.0, 1.0]:
		hm.ball(Vector3(s * 0.185, 0.03, 0.01), Vector3(0.045, 0.068, 0.055), fur, 5, 7)
		hm.ball(Vector3(s * 0.188, 0.03, -0.022), Vector3(0.028, 0.048, 0.028), belly_col, 4, 6)
	# Protruding Gorilla Tag muzzle/snout
	hm.ball(Vector3(0.0, -0.042, -0.118), Vector3(0.125, 0.088, 0.095), belly_col, 6, 9)
	# Subtle brow ridge
	hm.box(Vector3(0.0, 0.075, -0.128), Vector3(0.20, 0.042, 0.07), fur_dark)
	# Nostrils & mouth
	hm.box(Vector3(-0.028, -0.018, -0.205), Vector3(0.020, 0.016, 0.014), Color(0.14, 0.09, 0.08))
	hm.box(Vector3(0.028, -0.018, -0.205), Vector3(0.020, 0.016, 0.014), Color(0.14, 0.09, 0.08))
	hm.box(Vector3(0.0, -0.080, -0.198), Vector3(0.088, 0.016, 0.014), Color(0.18, 0.08, 0.08))
	if is_minion:
		# Corrupted mini twig-antlers on infected minion monkeys
		for s in [-1.0, 1.0]:
			var base := Vector3(s * 0.09, 0.14, -0.02)
			var mid := Vector3(s * 0.18, 0.28, -0.04)
			var tip := Vector3(s * 0.22, 0.42, 0.02)
			hm.tube_between(base, mid, 0.022, 0.013, 5, GameConstants.DEER_ANTLER)
			hm.spike(mid, tip, 0.013, GameConstants.DEER_ANTLER_TIP, 5)
			hm.spike(mid, mid + Vector3(s * 0.08, 0.07, -0.09), 0.010, GameConstants.DEER_ANTLER_TIP, 4)
	var head_mi := MeshInstance3D.new()
	head_mi.mesh = hm.commit(null, MeshUtils.make_vc_material(false, false, false, 0.86))
	head_pivot.add_child(head_mi)

	# Eyes (unshaded emissive if corrupted minion, dark glossy if survivor!)
	var em := MeshUtils.new()
	for s in [-1.0, 1.0]:
		em.ball(Vector3(s * 0.062, 0.036, -0.145), Vector3(0.032, 0.036, 0.022), eye_col, 5, 7)
		if not is_minion:
			em.box(Vector3(s * 0.052, 0.048, -0.165), Vector3(0.011, 0.011, 0.008), Color(0.95, 0.96, 1.0))
	var eyes_mi := MeshInstance3D.new()
	eyes_mi.mesh = em.commit(null, MeshUtils.make_vc_material(is_minion, false, false, 0.25))
	head_pivot.add_child(eyes_mi)

	# Long Gorilla Tag arms (upper arm + elbow cap + forearm + chunky fist hands)
	var arm_mesh: ArrayMesh = build_arm_segment_mesh(fur, fur_dark)
	var elbow_mesh: ArrayMesh = build_elbow_mesh(fur)
	var lh_mesh: ArrayMesh = build_gorilla_hand_mesh(-1.0, fur, fur_dark, is_minion)
	var rh_mesh: ArrayMesh = build_gorilla_hand_mesh(1.0, fur, fur_dark, is_minion)

	left_upper_arm = _spawn_mi(arm_mesh)
	left_forearm = _spawn_mi(arm_mesh)
	left_elbow_cap = _spawn_mi(elbow_mesh)
	left_hand = _spawn_mi(lh_mesh)

	right_upper_arm = _spawn_mi(arm_mesh)
	right_forearm = _spawn_mi(arm_mesh)
	right_elbow_cap = _spawn_mi(elbow_mesh)
	right_hand = _spawn_mi(rh_mesh)

	# Crisp floating nametag above monkey head
	name_label = Label3D.new()
	name_label.text = display_name
	name_label.font_size = 36
	name_label.pixel_size = 0.0042
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.no_depth_test = false
	name_label.outline_size = 8
	name_label.outline_modulate = Color(0.04, 0.03, 0.08, 0.9)
	name_label.modulate = Color(1.0, 0.65, 0.28) if is_minion else Color(0.96, 0.96, 1.0)
	add_child(name_label)

func _spawn_mi(m: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	add_child(mi)
	return mi

static func build_arm_segment_mesh(fur: Color, fur_dark: Color) -> ArrayMesh:
	# Unit Y-up tapered furred Gorilla Tag arm segment from y=0 to y=1 with subtle fur bulk.
	var mb := MeshUtils.new()
	mb.cyl(Vector3.ZERO, 1.12, 0.88, 0.60, 8, fur)
	mb.cyl(Vector3(0.0, 0.58, 0.0), 0.88, 0.80, 0.42, 8, fur_dark.lerp(fur, 0.45))
	return mb.commit(null, MeshUtils.make_vc_material(false, false, false, 0.88))

static func build_elbow_mesh(fur: Color) -> ArrayMesh:
	var mb := MeshUtils.new()
	mb.ball(Vector3.ZERO, Vector3(0.078, 0.078, 0.078), fur, 5, 8, 0.14)
	return mb.commit(null, MeshUtils.make_vc_material(false, false, false, 0.88))

static func build_gorilla_hand_mesh(side: float, fur: Color, fur_dark: Color, corrupted: bool = false) -> ArrayMesh:
	# Unmistakable Gorilla Tag monkey hand!
	# side: -1.0 = left hand, +1.0 = right hand.
	# Palm faces INWARD (-side along X), fingers curl forward/down along -Z, thumb angles inward & forward.
	var palm_col: Color = Color(0.16, 0.12, 0.18) if corrupted else GameConstants.PALM_RUBBER
	var knuckle_col: Color = GameConstants.SKIN_MUZZLE.darkened(0.18) if not corrupted else Color(0.28, 0.22, 0.30)
	var m := MeshUtils.new()

	# Chunky rounded wrist cuff blending seamlessly from forearm
	m.ball(Vector3(0.0, 0.0, 0.068), Vector3(0.058, 0.070, 0.060), fur_dark, 5, 8, 0.10)
	# Broad chunky Gorilla Tag palm/fist body
	m.ball(Vector3(0.0, -0.005, -0.01), Vector3(0.056, 0.088, 0.088), fur, 6, 9)
	# Broad matte inner palm pad (classic dark rubbery Gorilla Tag ape hand interior!)
	m.ball(Vector3(-side * 0.044, -0.010, -0.012), Vector3(0.022, 0.064, 0.062), palm_col, 5, 7)

	# 3 chunky curled ape fingers (index, middle, pinky/ring block â€” classic chunky GTag look!)
	for i in range(3):
		var fy: float = 0.048 - float(i) * 0.048
		# Proximal knuckle puff
		m.ball(Vector3(side * 0.006, fy, -0.095), Vector3(0.032, 0.027, 0.046), fur, 4, 6)
		# Curled finger pad bending inward toward palm
		m.ball(Vector3(-side * 0.020, fy - 0.006, -0.132), Vector3(0.026, 0.025, 0.036), knuckle_col, 4, 6)
		if corrupted:
			# Tiny jagged twig claw on corrupted minion monkeys only
			m.spike(Vector3(-side * 0.026, fy - 0.006, -0.155), Vector3(-side * 0.042, fy - 0.012, -0.205), 0.012, GameConstants.DEER_ANTLER_TIP, 4)

	# Chunky opposable thumb sticking up & slightly inward (super recognizable in VR!)
	m.ball(Vector3(-side * 0.024, 0.088, -0.042), Vector3(0.028, 0.034, 0.044), fur, 4, 6)
	m.ball(Vector3(-side * 0.038, 0.104, -0.082), Vector3(0.024, 0.026, 0.032), knuckle_col, 4, 6)

	return m.commit(null, MeshUtils.make_vc_material(false, false, false, 0.84))

func apply_pose_immediate(head_pos: Vector3, head_rot: Vector3, lh_pos: Vector3, lh_rot: Vector3, rh_pos: Vector3, rh_rot: Vector3, yaw: float, flags: int) -> void:
	_cur_head_pos = head_pos
	_cur_head_rot = head_rot
	_cur_lh_pos = lh_pos
	_cur_lh_rot = lh_rot
	_cur_rh_pos = rh_pos
	_cur_rh_rot = rh_rot
	_cur_yaw = yaw
	_cur_flags = flags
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
	_cur_flags = flags
	_update_visuals(delta)

func _update_visuals(delta: float) -> void:
	_clock += delta
	var frozen: bool = (_cur_flags & GameConstants.FLAG_FROZEN) != 0
	var shake: float = sin(_clock * 58.0) * 0.022 if frozen else 0.0

	# Torso hangs right underneath head, matching classic Gorilla Tag silhouette
	var head_p: Vector3 = _cur_head_pos + Vector3(shake, 0.0, 0.0)
	var body_p: Vector3 = head_p + Vector3(0.0, -0.34, 0.0) + Vector3(0.0, 0.0, 0.05).rotated(Vector3.UP, _cur_yaw)
	body_pivot.global_position = body_p
	body_pivot.global_rotation = Vector3(0.0, _cur_yaw, 0.0)

	head_pivot.global_position = head_p
	head_pivot.global_rotation = _cur_head_rot

	# Shoulders relative to torso
	var l_shoulder: Vector3 = body_p + Vector3(-0.23, 0.14, -0.01).rotated(Vector3.UP, _cur_yaw)
	var r_shoulder: Vector3 = body_p + Vector3(0.23, 0.14, -0.01).rotated(Vector3.UP, _cur_yaw)

	_place_arm(l_shoulder, _cur_lh_pos, _cur_lh_rot, -1.0, left_upper_arm, left_elbow_cap, left_forearm, left_hand)
	_place_arm(r_shoulder, _cur_rh_pos, _cur_rh_rot, 1.0, right_upper_arm, right_elbow_cap, right_forearm, right_hand)

	# Ground shadow disc stays below monkey torso
	shadow_disc.global_position = Vector3(head_p.x, 0.025, head_p.z)

	name_label.global_position = head_p + Vector3(0.0, 0.44 if is_minion else 0.34, 0.0)

func _place_arm(shoulder: Vector3, wrist_center: Vector3, hand_rot: Vector3, side: float, upper_mi: MeshInstance3D, elbow_mi: MeshInstance3D, fore_mi: MeshInstance3D, hand_mi: MeshInstance3D) -> void:
	hand_mi.global_position = wrist_center
	hand_mi.global_rotation = hand_rot
	var wrist: Vector3 = wrist_center + Basis.from_euler(hand_rot) * Vector3(0.0, 0.0, 0.085)
	var pole: Vector3 = Vector3(side * 0.82, -0.45, 0.25).rotated(Vector3.UP, _cur_yaw)
	var elbow: Vector3 = MeshUtils.solve_two_bone_ik(shoulder, wrist, 0.44, 0.46, pole)
	upper_mi.global_transform = MeshUtils.transform_between(shoulder, elbow, 0.068)
	elbow_mi.global_position = elbow
	fore_mi.global_transform = MeshUtils.transform_between(elbow, wrist, 0.056)

func set_nametag_visible(v: bool) -> void:
	if name_label != null:
		name_label.visible = v
