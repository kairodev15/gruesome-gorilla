class_name FirstPersonArms
extends Node3D

# Renders the LOCAL player's arms matching their exact active role:
# - Survivor / Minion: unmistakable chunky Gorilla Tag monkey arms & fist hands
# - The Deer: long gaunt ominous dark-furred forelimbs + obsidian talons + peripheral antler brow tips!

var role: int = GameConstants.ROLE_SURVIVOR
var fur_idx: int = 0

var left_upper: MeshInstance3D
var left_elbow: MeshInstance3D
var left_fore: MeshInstance3D
var left_hand: MeshInstance3D

var right_upper: MeshInstance3D
var right_elbow: MeshInstance3D
var right_fore: MeshInstance3D
var right_hand: MeshInstance3D

var antler_brow: MeshInstance3D # subtle upper-edge peripheral antlers when YOU are The Deer!

func configure(p_role: int, p_fur_idx: int) -> void:
	role = p_role
	fur_idx = p_fur_idx
	for c in get_children():
		c.queue_free()
	antler_brow = null

	var arm_m: ArrayMesh
	var elb_m: ArrayMesh
	var lh_m: ArrayMesh
	var rh_m: ArrayMesh

	if role == GameConstants.ROLE_DEER:
		arm_m = DeerMonsterAvatar.build_deer_arm_segment_mesh()
		elb_m = DeerMonsterAvatar.build_deer_elbow_mesh()
		lh_m = DeerMonsterAvatar.build_deer_hand_mesh(-1.0)
		rh_m = DeerMonsterAvatar.build_deer_hand_mesh(1.0)
		_build_peripheral_antlers()
	else:
		var is_min: bool = (role == GameConstants.ROLE_MINION)
		var fur: Color = GameConstants.MINION_FUR if is_min else GameConstants.get_fur_color(fur_idx)
		var fur_dark: Color = fur.darkened(0.24)
		arm_m = MonkeyAvatar.build_arm_segment_mesh(fur, fur_dark)
		elb_m = MonkeyAvatar.build_elbow_mesh(fur)
		lh_m = MonkeyAvatar.build_gorilla_hand_mesh(-1.0, fur, fur_dark, is_min)
		rh_m = MonkeyAvatar.build_gorilla_hand_mesh(1.0, fur, fur_dark, is_min)

	left_upper = _mi(arm_m)
	left_elbow = _mi(elb_m)
	left_fore = _mi(arm_m)
	left_hand = _mi(lh_m)

	right_upper = _mi(arm_m)
	right_elbow = _mi(elb_m)
	right_fore = _mi(arm_m)
	right_hand = _mi(rh_m)

func _mi(m: ArrayMesh) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func _build_peripheral_antlers() -> void:
	# High & wide peripheral antler tines visible just at the top corners when playing as The Deer
	# so you genuinely feel like the towering ominous deer without blocking forward sightlines!
	var mb := MeshUtils.new()
	var a_col := GameConstants.DEER_ANTLER
	var tip_col := GameConstants.DEER_ANTLER_TIP
	mb.curved_branch(
		[Vector3(-0.24, 0.28, -0.26), Vector3(-0.40, 0.42, -0.34), Vector3(-0.48, 0.56, -0.44)],
		[0.022, 0.015, 0.004], 5, a_col, tip_col
	)
	mb.curved_branch(
		[Vector3(0.24, 0.28, -0.26), Vector3(0.42, 0.44, -0.36), Vector3(0.46, 0.60, -0.45)],
		[0.022, 0.015, 0.004], 5, a_col, tip_col
	)
	mb.spike(Vector3(-0.34, 0.36, -0.30), Vector3(-0.24, 0.48, -0.48), 0.012, tip_col, 4)
	mb.spike(Vector3(0.35, 0.37, -0.31), Vector3(0.26, 0.49, -0.49), 0.012, tip_col, 4)
	antler_brow = _mi(mb.commit(null, MeshUtils.make_vc_material(false, false, false, 0.88)))

func update_arms(head_world_pos: Vector3, head_yaw: float, head_basis: Basis, lh_world_pos: Vector3, lh_world_rot: Vector3, rh_world_pos: Vector3, rh_world_rot: Vector3) -> void:
	if left_hand == null:
		return
	var is_deer: bool = (role == GameConstants.ROLE_DEER)
	var sh_x: float = 0.28 if is_deer else 0.23
	var sh_y: float = -0.34 if is_deer else -0.30
	var upper_len: float = 0.60 if is_deer else 0.44
	var fore_len: float = 0.64 if is_deer else 0.46
	var arm_r: float = 0.052 if is_deer else 0.068
	var fore_r: float = 0.040 if is_deer else 0.054

	var l_sh: Vector3 = head_world_pos + Vector3(-sh_x, sh_y, 0.14).rotated(Vector3.UP, head_yaw)
	var r_sh: Vector3 = head_world_pos + Vector3(sh_x, sh_y, 0.14).rotated(Vector3.UP, head_yaw)

	_update_one(l_sh, lh_world_pos, lh_world_rot, -1.0, head_yaw, upper_len, fore_len, arm_r, fore_r, is_deer, left_upper, left_elbow, left_fore, left_hand)
	_update_one(r_sh, rh_world_pos, rh_world_rot, 1.0, head_yaw, upper_len, fore_len, arm_r, fore_r, is_deer, right_upper, right_elbow, right_fore, right_hand)

	if antler_brow != null:
		antler_brow.global_transform = Transform3D(head_basis, head_world_pos)

func _update_one(sh: Vector3, hand_pos: Vector3, hand_rot: Vector3, side: float, yaw: float, up_l: float, lo_l: float, r_up: float, r_lo: float, is_deer: bool, up_mi: MeshInstance3D, el_mi: MeshInstance3D, fo_mi: MeshInstance3D, h_mi: MeshInstance3D) -> void:
	h_mi.global_position = hand_pos
	h_mi.global_rotation = hand_rot
	var wrist: Vector3 = hand_pos + Basis.from_euler(hand_rot) * Vector3(0.0, 0.0, 0.095 if is_deer else 0.085)
	var pole: Vector3 = Vector3(side * 0.72, 0.18 if is_deer else -0.45, 0.55 if is_deer else 0.20).rotated(Vector3.UP, yaw)
	var elbow: Vector3 = MeshUtils.solve_two_bone_ik(sh, wrist, up_l, lo_l, pole)
	up_mi.global_transform = MeshUtils.transform_between(sh, elbow, r_up)
	el_mi.global_position = elbow
	fo_mi.global_transform = MeshUtils.transform_between(elbow, wrist, r_lo)
