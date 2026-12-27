class_name PlayerRig
extends Node3D

# Unified Meta Quest OpenXR + Desktop Fallback Rig with authentic GorillaLocomotion arm-swing physics.
# Handles climbing trees/walls/roofs, haptics, snap/smooth turning, left wrist watch,
# toggleable wrist flashlight, VR laser pointer for the Camp Board, Roar, Lunge, and Frozen/Heartbeat effects.

signal roar_requested()
signal board_button_clicked(action_name: String)

var xr_active: bool = false
var origin: XROrigin3D
var camera: XRCamera3D
var left_ctrl: XRController3D
var right_ctrl: XRController3D
var fp_arms: FirstPersonArms
var wrist_watch: WristWatch
var flashlight: SpotLight3D
var pointer_ray: RayCast3D
var pointer_line: MeshInstance3D
var pointer_dot: MeshInstance3D

var role: int = GameConstants.ROLE_SURVIVOR
var fur_idx: int = 0
var smooth_turn: bool = false
var flashlight_on: bool = false

var body_vel: Vector3 = Vector3.ZERO
var grounded: bool = true
var wall_timer: float = 0.0
var turn_ready: bool = true
var roar_cd: float = 0.0
var pounce_cd: float = 0.0
var roar_active_t: float = 0.0
var pounce_active_t: float = 0.0
var frozen_timer: float = 0.0
var headstart_lock: float = 0.0 # Deer waits briefly at round start so monkeys scatter!
var _walk_phase: float = 0.0
var _flat_yaw: float = 0.0
var _flat_pitch: float = -0.10
var _flat_head_y: float = GameConstants.MONKEY_EYE_H_FLAT
var _flat_swipe: float = 0.0
var _flat_lh_world: Vector3 = Vector3.ZERO
var _flat_rh_world: Vector3 = Vector3.ZERO
var _flat_lh_rot: Vector3 = Vector3.ZERO
var _flat_rh_rot: Vector3 = Vector3.ZERO
var _head_y0: float = 0.0
var _hist: Array[Array] = [] # [Vector3 delta_move, float dt]
var _hand_state: Array[Dictionary] = [
	{"pos": Vector3.ZERO, "contact": Vector3.ZERO, "normal": Vector3.UP, "stuck": false, "init": false, "target": Vector3.ZERO, "rot": Vector3.ZERO, "tracked": false},
	{"pos": Vector3.ZERO, "contact": Vector3.ZERO, "normal": Vector3.UP, "stuck": false, "init": false, "target": Vector3.ZERO, "rot": Vector3.ZERO, "tracked": false}
]
var _was_trigger: Array[bool] = [false, false]
var _was_grip: Array[bool] = [false, false]
var _was_ax: Array[bool] = [false, false]
var _pointer_target_action: String = ""
var _current_board: CampBoard = null
var _heartbeat_t: float = 0.0
var _sounds: SoundBank
var _sphere_query_hand: PhysicsShapeQueryParameters3D
var _sphere_query_body: PhysicsShapeQueryParameters3D
var _hand_shape: SphereShape3D
var _body_head_shape: SphereShape3D
var _body_torso_shape: SphereShape3D
var _input_locked_for_overlay: bool = false
var _last_local_pos_hint: Vector3 = GameConstants.SURVIVOR_SPAWN_CENTER
var _roar_ring_local: MeshInstance3D
var _roar_ring_t: float = 99.0

func setup(sounds: SoundBank, is_xr: bool, board: CampBoard) -> void:
	_sounds = sounds
	xr_active = is_xr
	_current_board = board

	origin = XROrigin3D.new()
	origin.name = "XROrigin3D"
	add_child(origin)

	camera = XRCamera3D.new()
	camera.name = "XRCamera3D"
	camera.near = 0.05
	camera.far = 160.0
	origin.add_child(camera)

	left_ctrl = XRController3D.new()
	left_ctrl.name = "LeftHand"
	left_ctrl.tracker = &"left_hand"
	origin.add_child(left_ctrl)

	right_ctrl = XRController3D.new()
	right_ctrl.name = "RightHand"
	right_ctrl.tracker = &"right_hand"
	origin.add_child(right_ctrl)

	# First-person arms (Gorilla Tag monkey arms OR gaunt ominous Deer forelimbs + peripheral antlers!)
	fp_arms = FirstPersonArms.new()
	fp_arms.name = "FirstPersonArms"
	add_child(fp_arms)
	fp_arms.configure(role, fur_idx)

	# Diegetic Left Wrist Watch (visible in VR, mirrored cleanly on HUD on desktop)
	wrist_watch = WristWatch.new()
	wrist_watch.name = "WristWatch"
	add_child(wrist_watch)

	# Subtle wrist flashlight (survivors toggle with Grip or F on PC)
	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.90, 0.72)
	flashlight.light_energy = 2.6
	flashlight.spot_range = 17.0
	flashlight.spot_angle = 30.0
	flashlight.spot_attenuation = 1.3
	flashlight.shadow_enabled = false
	flashlight.visible = false
	add_child(flashlight)

	# VR UI pointer ray & dot (only visible when aimed at Camp Board Layer 3!)
	pointer_ray = RayCast3D.new()
	pointer_ray.target_position = Vector3(0.0, 0.0, -7.5)
	pointer_ray.collision_mask = GameConstants.LAYER_UI
	pointer_ray.collide_with_areas = true
	pointer_ray.collide_with_bodies = false
	add_child(pointer_ray)

	pointer_line = MeshInstance3D.new()
	pointer_line.mesh = MeshUtils.new().cyl(Vector3.ZERO, 0.006, 0.004, 1.0, 5, Color(1.0, 0.74, 0.28)).commit(null, MeshUtils.make_vc_material(true))
	pointer_line.visible = false
	add_child(pointer_line)

	pointer_dot = MeshInstance3D.new()
	pointer_dot.mesh = MeshUtils.new().ball(Vector3.ZERO, Vector3(0.028, 0.028, 0.028), Color(1.0, 0.85, 0.42), 4, 6).commit(null, MeshUtils.make_vc_material(true))
	pointer_dot.visible = false
	add_child(pointer_dot)

	# Local expanding roar ring visual when playing as The Deer
	_roar_ring_local = MeshInstance3D.new()
	_roar_ring_local.mesh = MeshUtils.new().ring(Vector3.ZERO, 0.84, 1.0, 32, Color(1.0, 0.24, 0.08, 0.75)).commit(null, MeshUtils.make_vc_material(true, true, true, 1.0, 0.0, true))
	_roar_ring_local.visible = false
	add_child(_roar_ring_local)

	# Reusable physics shape queries (zero per-frame allocations on Quest!)
	_hand_shape = SphereShape3D.new()
	_hand_shape.radius = GameConstants.HAND_RADIUS
	_body_head_shape = SphereShape3D.new()
	_body_head_shape.radius = 0.17
	_body_torso_shape = SphereShape3D.new()
	_body_torso_shape.radius = 0.24

	_sphere_query_hand = PhysicsShapeQueryParameters3D.new()
	_sphere_query_hand.shape = _hand_shape
	_sphere_query_hand.collision_mask = GameConstants.LAYER_WORLD

	_sphere_query_body = PhysicsShapeQueryParameters3D.new()
	_sphere_query_body.collision_mask = GameConstants.LAYER_WORLD

	set_role_and_fur(role, fur_idx)
	respawn_at(GameConstants.SURVIVOR_SPAWN_CENTER, 0.0)

func set_role_and_fur(new_role: int, new_fur_idx: int) -> void:
	role = new_role
	fur_idx = new_fur_idx
	if fp_arms != null:
		fp_arms.configure(role, fur_idx)
	if role == GameConstants.ROLE_DEER and flashlight_on:
		flashlight_on = false
		if flashlight != null:
			flashlight.visible = false
	_flat_head_y = _eye_height()

func set_overlay_input_lock(locked: bool) -> void:
	_input_locked_for_overlay = locked
	if locked and not xr_active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _eye_height() -> float:
	if role == GameConstants.ROLE_DEER:
		return GameConstants.DEER_EYE_H_VR if xr_active else GameConstants.DEER_EYE_H_FLAT
	if role == GameConstants.ROLE_MINION:
		return GameConstants.MINION_EYE_H_VR if xr_active else GameConstants.MINION_EYE_H_FLAT
	return GameConstants.MONKEY_EYE_H_VR if xr_active else GameConstants.MONKEY_EYE_H_FLAT

func _arm_scale() -> float:
	if role == GameConstants.ROLE_DEER:
		return GameConstants.DEER_ARM_SCALE
	if role == GameConstants.ROLE_MINION:
		return GameConstants.MINION_ARM_SCALE
	return GameConstants.MONKEY_ARM_SCALE

func _arm_max_reach() -> float:
	if role == GameConstants.ROLE_DEER:
		return GameConstants.DEER_MAX_ARM_REACH
	if role == GameConstants.ROLE_MINION:
		return GameConstants.MINION_MAX_ARM_REACH
	return GameConstants.MONKEY_MAX_ARM_REACH

func _boost() -> float:
	if role == GameConstants.ROLE_DEER:
		return GameConstants.DEER_BOOST
	if role == GameConstants.ROLE_MINION:
		return GameConstants.MINION_BOOST
	return GameConstants.MONKEY_BOOST

func _max_fling() -> float:
	if role == GameConstants.ROLE_DEER:
		return GameConstants.DEER_MAX_FLING
	if role == GameConstants.ROLE_MINION:
		return GameConstants.MINION_MAX_FLING
	return GameConstants.MONKEY_MAX_FLING

func respawn_at(world_spawn: Vector3, face_yaw: float = 0.0) -> void:
	_last_local_pos_hint = world_spawn
	body_vel = Vector3.ZERO
	_hist.clear()
	for hs in _hand_state:
		hs["stuck"] = false
		hs["init"] = false
	if xr_active:
		_head_y0 = camera.position.y
		var h_yaw: float = camera.rotation.y
		origin.rotation = Vector3(0.0, face_yaw - h_yaw, 0.0)
		var off: Vector3 = Vector3(camera.position.x, 0.0, camera.position.z).rotated(Vector3.UP, origin.rotation.y)
		origin.global_position = Vector3(world_spawn.x - off.x, world_spawn.y + _eye_height() - _head_y0, world_spawn.z - off.z)
	else:
		_flat_yaw = face_yaw
		_flat_pitch = -0.06
		_flat_head_y = _eye_height()
		origin.global_position = world_spawn
		origin.rotation = Vector3.ZERO
		camera.position = Vector3(0.0, _flat_head_y, 0.0)
		camera.rotation = Vector3(_flat_pitch, _flat_yaw, 0.0)

func apply_freeze(duration: float) -> void:
	if role == GameConstants.ROLE_SURVIVOR:
		frozen_timer = maxf(frozen_timer, duration)
		body_vel = Vector3.ZERO
		_hist.clear()
		if _sounds != null:
			SoundBank.play_2d(self, _sounds.scream, -6.0, randf_range(0.92, 1.08))

func trigger_local_roar_visual() -> void:
	_roar_ring_t = 0.0
	if _roar_ring_local != null:
		_roar_ring_local.visible = true
		_roar_ring_local.global_position = Vector3(camera.global_position.x, 0.14, camera.global_position.z)
	for c in [left_ctrl, right_ctrl]:
		if xr_active and c != null:
			c.trigger_haptic_pulse("haptic", 0.0, 0.85, 0.35, 0.0)

func handle_desktop_input(event: InputEvent) -> void:
	if xr_active or _input_locked_for_overlay:
		return
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_flat_yaw -= event.relative.x * 0.0028
			_flat_pitch = clampf(_flat_pitch - event.relative.y * 0.0028, -1.35, 1.35)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			# First check if clicking a Camp Board button under cursor/crosshair
			if _pointer_target_action != "":
				board_button_clicked.emit(_pointer_target_action)
				if _sounds != null:
					SoundBank.play_2d(self, _sounds.ui_click, -6.0)
				return
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				return
			if role == GameConstants.ROLE_DEER:
				_try_pounce()
			else:
				_flat_swipe = 0.28 # playful monkey clap/swing!
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			_try_roar()
		elif event.keycode == KEY_F:
			_toggle_flashlight()
		elif event.keycode == KEY_R:
			respawn_at(_last_local_pos_hint, 0.0)
		elif event.keycode == KEY_ESCAPE and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _try_roar() -> void:
	if role != GameConstants.ROLE_DEER or roar_cd > 0.0 or headstart_lock > 0.0:
		return
	roar_cd = GameConstants.ROAR_COOLDOWN
	roar_active_t = 0.9
	roar_requested.emit()
	trigger_local_roar_visual()

func _try_pounce() -> void:
	if role != GameConstants.ROLE_DEER or pounce_cd > 0.0 or headstart_lock > 0.0:
		return
	pounce_cd = GameConstants.POUNCE_COOLDOWN
	pounce_active_t = 0.55
	var f: Vector3 = -camera.global_transform.basis.z
	f.y = 0.0
	f = f.normalized() if f.length_squared() > 0.001 else Vector3.FORWARD
	body_vel = f * GameConstants.POUNCE_SPEED + Vector3(0.0, GameConstants.POUNCE_UP if grounded else body_vel.y, 0.0)
	grounded = false
	for hs in _hand_state:
		hs["stuck"] = false
	if _sounds != null:
		SoundBank.play_3d(self, _sounds.thump_deer, camera.global_position, -2.0, 1.15)

func _toggle_flashlight() -> void:
	if role == GameConstants.ROLE_DEER:
		return
	flashlight_on = not flashlight_on
	flashlight.visible = flashlight_on
	if _sounds != null:
		SoundBank.play_2d(self, _sounds.ui_click, -10.0, 1.2 if flashlight_on else 0.8)

func step_physics(delta: float, deer_distance: float, phase: int) -> void:
	roar_cd = maxf(0.0, roar_cd - delta)
	pounce_cd = maxf(0.0, pounce_cd - delta)
	roar_active_t = maxf(0.0, roar_active_t - delta)
	pounce_active_t = maxf(0.0, pounce_active_t - delta)
	frozen_timer = maxf(0.0, frozen_timer - delta)
	headstart_lock = maxf(0.0, headstart_lock - delta)
	wall_timer = maxf(0.0, wall_timer - delta)

	if _roar_ring_t < 0.9:
		_roar_ring_t += delta
		var r: float = 0.6 + _roar_ring_t * 11.5
		_roar_ring_local.scale = Vector3(r, 1.0, r)
	else:
		_roar_ring_local.visible = false

	var immobilized: bool = frozen_timer > 0.0 or headstart_lock > 0.0
	if xr_active:
		_step_vr(delta, immobilized)
	else:
		_step_desktop(delta, immobilized)

	# Update VR UI pointer raycast (right hand in VR, center camera on desktop)
	_update_ui_pointer()

	# Update local wrist watch & flashlight placement
	if xr_active:
		wrist_watch.visible = true
		var lw: Vector3 = _hand_state[0]["pos"] if _hand_state[0]["tracked"] else left_ctrl.global_position
		wrist_watch.global_position = lw + Vector3(0.0, 0.145, 0.0)
		wrist_watch.look_at(camera.global_position, Vector3.UP)
		wrist_watch.rotate_object_local(Vector3.UP, PI) # QuadMesh faces +Z
		var rf: Transform3D = right_ctrl.global_transform
		flashlight.global_transform = Transform3D(rf.basis, _hand_state[1]["pos"])
	else:
		wrist_watch.visible = false
		flashlight.global_transform = camera.global_transform

	# Update local first-person arms (Gorilla Tag monkey OR gaunt ominous deer!)
	var h_basis: Basis = camera.global_transform.basis
	var h_yaw: float = atan2(-h_basis.z.x, -h_basis.z.z)
	if xr_active:
		var lh_p: Vector3 = _hand_state[0]["pos"]
		var rh_p: Vector3 = _hand_state[1]["pos"]
		fp_arms.update_arms(camera.global_position, h_yaw, h_basis, lh_p, _hand_state[0]["rot"], rh_p, _hand_state[1]["rot"])
	else:
		fp_arms.update_arms(camera.global_position, _flat_yaw, h_basis, _flat_lh_world, _flat_lh_rot, _flat_rh_world, _flat_rh_rot)

	# Proximity heartbeat audio for living Monkey Survivors when The Deer stalks nearby!
	if role == GameConstants.ROLE_SURVIVOR and phase == GameConstants.PHASE_HUNT and deer_distance < 15.0 and _sounds != null:
		var urgency: float = clampf(1.0 - deer_distance / 15.0, 0.0, 1.0)
		_heartbeat_t -= delta
		if _heartbeat_t <= 0.0:
			_heartbeat_t = lerpf(1.25, 0.44, urgency)
			SoundBank.play_2d(self, _sounds.heartbeat, lerpf(-18.0, -3.0, urgency), lerpf(0.92, 1.15, urgency))

func _step_vr(delta: float, immobilized: bool) -> void:
	var ctrls: Array[XRController3D] = [left_ctrl, right_ctrl]
	var trig: Array[bool] = [false, false]
	var grip: Array[bool] = [false, false]
	var ax: Array[bool] = [false, false]
	var r_stick_x: float = 0.0

	for i in range(2):
		var c: XRController3D = ctrls[i]
		_hand_state[i]["tracked"] = c.get_is_active()
		trig[i] = c.get_float("trigger") > 0.65
		grip[i] = c.get_float("grip") > 0.65
		ax[i] = c.is_button_pressed("ax_button")
		if i == 1:
			var stick: Vector2 = c.get_vector2("primary")
			r_stick_x = stick.x

		if trig[i] and not _was_trigger[i]:
			if _pointer_target_action != "" and i == 1:
				board_button_clicked.emit(_pointer_target_action)
				if _sounds != null:
					SoundBank.play_2d(self, _sounds.ui_click, -6.0)
			elif role == GameConstants.ROLE_DEER:
				_try_roar()
		if grip[i] and not _was_grip[i]:
			if role == GameConstants.ROLE_DEER and i == 1:
				_try_pounce()
			elif role != GameConstants.ROLE_DEER and i == 1:
				_toggle_flashlight()
		if ax[i] and not _was_ax[i]:
			respawn_at(_last_local_pos_hint, 0.0)

		_was_trigger[i] = trig[i]
		_was_grip[i] = grip[i]
		_was_ax[i] = ax[i]

	# Turning (Snap 30Â° OR Smooth 95Â°/s)
	if smooth_turn:
		if absf(r_stick_x) > 0.18:
			_rotate_rig_around_head(-r_stick_x * deg_to_rad(95.0) * delta)
	else:
		if absf(r_stick_x) > 0.65 and turn_ready:
			_rotate_rig_around_head(-PI / 6.0 if r_stick_x > 0.0 else PI / 6.0)
			turn_ready = false
		elif absf(r_stick_x) < 0.30:
			turn_ready = true

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var pushes: Array[Vector3] = []
	var head_w: Vector3 = camera.global_position
	var anchor: Vector3 = head_w + Vector3(0.0, -0.20, 0.0)

	for i in range(2):
		var hs: Dictionary = _hand_state[i]
		if not hs["tracked"]:
			hs["init"] = false
			hs["stuck"] = false
			hs["pos"] = anchor + Vector3(-0.28 if i == 0 else 0.28, -0.25, -0.35).rotated(Vector3.UP, camera.global_rotation.y)
			continue
		var c: XRController3D = ctrls[i]
		var d: Vector3 = (c.global_position - anchor) * _arm_scale()
		var max_r: float = _arm_max_reach()
		if d.length() > max_r:
			d = d.normalized() * max_r
		hs["target"] = anchor + d
		hs["rot"] = c.global_rotation
		_update_vr_hand(space, hs, c, delta)
		if hs["stuck"] and not immobilized:
			pushes.append(hs["contact"] - hs["target"])

	if immobilized:
		body_vel = Vector3(0.0, body_vel.y - GameConstants.GRAVITY * delta, 0.0)
		origin.global_position.y += body_vel.y * delta
	elif pushes.size() > 0:
		var mv: Vector3 = (pushes[0] + pushes[1]) * 0.5 if pushes.size() > 1 else pushes[0]
		if mv.length() > 0.32:
			mv = mv.normalized() * 0.32
		origin.global_position += mv
		body_vel = Vector3.ZERO
		_remember_push(mv, delta)
	else:
		_apply_fling(_max_fling())
		body_vel.y -= GameConstants.GRAVITY * delta
		origin.global_position += body_vel * delta

	_resolve_body_physics(space, delta, pushes.size() > 0, 3.4)

	# Second pass keeps free hands from tunneling after rig shift
	for i in range(2):
		var hs2: Dictionary = _hand_state[i]
		if hs2["tracked"] and not hs2["stuck"]:
			var d2: Vector3 = (ctrls[i].global_position - anchor) * _arm_scale()
			if d2.length() > _arm_max_reach():
				d2 = d2.normalized() * _arm_max_reach()
			hs2["target"] = anchor + d2
			_update_vr_hand(space, hs2, ctrls[i], delta)

func _update_vr_hand(space: PhysicsDirectSpaceState3D, hs: Dictionary, ctrl: XRController3D, delta: float) -> void:
	var target: Vector3 = hs["target"]
	if not hs["init"]:
		hs["pos"] = target
		hs["stuck"] = false
		hs["init"] = true
		return
	if hs["stuck"]:
		var d: Vector3 = target - hs["contact"]
		if d.dot(hs["normal"]) > 0.025 or d.length() > 1.05:
			hs["stuck"] = false
		else:
			return
	var from_p: Vector3 = hs["pos"]
	var move: Vector3 = target - from_p
	var dist: float = move.length()
	if dist < 2.0 and dist > 0.0005:
		_sphere_query_hand.transform = Transform3D(Basis.IDENTITY, from_p)
		_sphere_query_hand.motion = move
		var cast: PackedFloat32Array = space.cast_motion(_sphere_query_hand)
		if cast.size() == 2 and cast[1] < 1.0:
			var hit_p: Vector3 = from_p + move * cast[0]
			_sphere_query_hand.transform = Transform3D(Basis.IDENTITY, from_p + move * cast[1])
			_sphere_query_hand.motion = Vector3.ZERO
			var info: Dictionary = space.get_rest_info(_sphere_query_hand)
			var n: Vector3 = info.get("normal", Vector3.UP)
			hs["stuck"] = true
			hs["contact"] = hit_p
			hs["normal"] = n.normalized() if n.length_squared() > 0.0001 else Vector3.UP
			hs["pos"] = hit_p
			if dist > 0.9 * delta:
				if _sounds != null:
					var strm: AudioStream = _sounds.thump_deer if role == GameConstants.ROLE_DEER else _sounds.thump_monkey
					SoundBank.play_3d(self, strm, hit_p, -5.0 if role == GameConstants.ROLE_DEER else -9.0, randf_range(0.9, 1.12), 18.0)
				ctrl.trigger_haptic_pulse("haptic", 0.0, 0.42 if role == GameConstants.ROLE_DEER else 0.30, 0.035, 0.0)
			return
	hs["pos"] = target

func _remember_push(mv: Vector3, dt: float) -> void:
	_hist.append([mv, dt])
	var total: float = 0.0
	for e in _hist:
		total += e[1]
	while _hist.size() > 1 and total - _hist[0][1] >= GameConstants.HISTORY_WINDOW:
		total -= _hist.pop_front()[1]

func _apply_fling(top_speed: float) -> bool:
	if _hist.is_empty():
		return false
	var total_t: float = 0.0
	var sum_v := Vector3.ZERO
	for e in _hist:
		sum_v += e[0]
		total_t += e[1]
	_hist.clear()
	if total_t <= 0.001:
		return false
	var v: Vector3 = sum_v / total_t
	var sp: float = v.length()
	if sp <= GameConstants.FLING_MIN_SPEED:
		return false
	body_vel = v.normalized() * minf(sp * _boost(), top_speed)
	return true

func _rotate_rig_around_head(angle: float) -> void:
	var h: Vector3 = camera.global_position
	origin.rotate_y(angle)
	var off: Vector3 = Vector3(camera.position.x, 0.0, camera.position.z).rotated(Vector3.UP, origin.rotation.y)
	origin.global_position = Vector3(h.x - off.x, origin.global_position.y, h.z - off.z)
	body_vel = body_vel.rotated(Vector3.UP, angle)
	_hist.clear()
	for hs in _hand_state:
		hs["stuck"] = false
		hs["init"] = false

func _resolve_body_physics(space: PhysicsDirectSpaceState3D, delta: float, holding: bool, ground_drag: float) -> void:
	var head_w: Vector3 = camera.global_position
	for spec in [[0.0, _body_head_shape], [-0.46, _body_torso_shape]]:
		var dy: float = spec[0]
		_sphere_query_body.shape = spec[1]
		_sphere_query_body.transform = Transform3D(Basis.IDENTITY, head_w + Vector3(0.0, dy, 0.0))
		_sphere_query_body.motion = Vector3.ZERO
		var info: Dictionary = space.get_rest_info(_sphere_query_body)
		if not info.is_empty():
			var n: Vector3 = info.get("normal", Vector3.UP)
			var pt: Vector3 = info.get("point", head_w)
			var pen_r: float = (spec[1] as SphereShape3D).radius
			var d_vec: Vector3 = (head_w + Vector3(0.0, dy, 0.0)) - pt
			var push_len: float = maxf(0.0, pen_r - d_vec.dot(n))
			if push_len > 0.001:
				origin.global_position += n * push_len
				var vn: float = body_vel.dot(n)
				if vn < 0.0:
					body_vel -= n * vn
				if absf(n.y) < 0.52:
					wall_timer = 0.16
				head_w = camera.global_position

	# Ground rest support (VR offsets origin by headset tracking baseline; desktop camera is already at _eye_height)
	var ray := PhysicsRayQueryParameters3D.create(head_w + Vector3(0.0, 0.15, 0.0), Vector3(head_w.x, head_w.y - 3.5, head_w.z), GameConstants.LAYER_WORLD)
	var hit: Dictionary = space.intersect_ray(ray)
	var floor_y: float = hit.get("position", Vector3(head_w.x, 0.0, head_w.z)).y if not hit.is_empty() else 0.0
	var rest_y: float = (floor_y + _eye_height() - _head_y0) if xr_active else floor_y
	grounded = false
	if not holding:
		if origin.global_position.y < rest_y:
			origin.global_position.y = minf(rest_y, origin.global_position.y + (maxf(-body_vel.y, 0.0) + 3.0) * delta)
		if origin.global_position.y <= rest_y + 0.01 and body_vel.y <= 0.0:
			origin.global_position.y = rest_y
			body_vel.y = 0.0
			grounded = true
			var k: float = exp(-ground_drag * delta)
			body_vel.x *= k
			body_vel.z *= k
	# Keep inside arena safety radius
	var r_xz := Vector2(camera.global_position.x, camera.global_position.z)
	if r_xz.length() > GameConstants.ARENA_RADIUS - 0.35:
		var clamped := r_xz.normalized() * (GameConstants.ARENA_RADIUS - 0.35)
		origin.global_position += Vector3(clamped.x - r_xz.x, 0.0, clamped.y - r_xz.y)

func _step_desktop(delta: float, immobilized: bool) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var fwd := Vector3(-sin(_flat_yaw), 0.0, -cos(_flat_yaw))
	var right := Vector3(cos(_flat_yaw), 0.0, -sin(_flat_yaw))
	var wish := Vector3.ZERO
	if not _input_locked_for_overlay and not immobilized:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): wish += fwd
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): wish -= fwd
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): wish += right
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): wish -= right
	if wish.length_squared() > 1.0:
		wish = wish.normalized()

	var sprinting: bool = Input.is_key_pressed(KEY_SHIFT)
	var base_spd: float = (GameConstants.DEER_FLAT_SPRINT if sprinting else GameConstants.DEER_FLAT_SPEED) if role == GameConstants.ROLE_DEER else (GameConstants.MONKEY_FLAT_SPRINT if sprinting else GameConstants.MONKEY_FLAT_SPEED)
	var climbing: bool = not immobilized and not _input_locked_for_overlay and Input.is_key_pressed(KEY_SPACE) and wall_timer > 0.0

	if pounce_active_t <= 0.0:
		var k: float = 1.0 - exp(-(10.0 if grounded else 2.2) * delta)
		body_vel.x = lerpf(body_vel.x, wish.x * base_spd, k)
		body_vel.z = lerpf(body_vel.z, wish.z * base_spd, k)

	if not immobilized and not _input_locked_for_overlay and Input.is_key_pressed(KEY_SPACE):
		if grounded:
			body_vel.y = 5.4 if role == GameConstants.ROLE_DEER else 5.1
			grounded = false
			if _sounds != null:
				SoundBank.play_3d(self, _sounds.thump_deer if role == GameConstants.ROLE_DEER else _sounds.thump_monkey, camera.global_position, -9.0)
		elif climbing:
			body_vel.y = 2.8 if role == GameConstants.ROLE_DEER else 3.2

	if not climbing:
		body_vel.y -= GameConstants.GRAVITY * delta

	origin.global_position += body_vel * delta
	_resolve_body_physics(space, delta, climbing, 0.0)

	# Keep camera height aligned cleanly with role (towering Deer vs compact Gorilla Tag Monkey!)
	_flat_head_y = lerpf(_flat_head_y, _eye_height(), minf(1.0, delta * 10.0))
	var h_speed: float = Vector2(body_vel.x, body_vel.z).length()
	if grounded:
		_walk_phase += h_speed * delta * (3.2 if role == GameConstants.ROLE_DEER else 4.2)
	var bob: float = sin(_walk_phase * 2.0) * 0.032 * clampf(h_speed / 4.0, 0.0, 1.0)
	camera.position = Vector3(0.0, _flat_head_y + bob, 0.0)
	camera.rotation = Vector3(_flat_pitch, _flat_yaw, 0.0)

	# Animate desktop Gorilla Tag alternating pushing arms / ominous stalking deer arms!
	_flat_swipe = maxf(0.0, _flat_swipe - delta)
	var swing_amp: float = clampf(h_speed / 3.5, 0.0, 1.0)
	var cam_xf: Transform3D = camera.global_transform
	for side_i in range(2):
		var s: float = -1.0 if side_i == 0 else 1.0
		var ph: float = _walk_phase + (0.0 if side_i == 0 else PI)
		var lunge_z: float = -0.35 if pounce_active_t > 0.2 else (-sin((0.28 - _flat_swipe) / 0.28 * PI) * 0.28 if _flat_swipe > 0.0 else 0.0)
		var reach_y: float = -0.38 if role == GameConstants.ROLE_DEER else -0.34
		var local_p := Vector3(
			s * (0.44 if role == GameConstants.ROLE_DEER else 0.36),
			reach_y + sin(ph) * 0.09 * swing_amp + (0.14 if climbing else 0.0),
			-0.66 - cos(ph) * 0.24 * swing_amp + lunge_z
		)
		var wp: Vector3 = cam_xf * local_p
		var wr: Vector3 = Vector3(_flat_pitch + 0.15 + sin(ph) * 0.25 * swing_amp, _flat_yaw, s * 0.22)
		if side_i == 0:
			_flat_lh_world = wp
			_flat_lh_rot = wr
		else:
			_flat_rh_world = wp
			_flat_rh_rot = wr

func _update_ui_pointer() -> void:
	_pointer_target_action = ""
	pointer_line.visible = false
	pointer_dot.visible = false
	if _current_board == null:
		return

	if xr_active:
		pointer_ray.global_transform = right_ctrl.global_transform
	else:
		pointer_ray.global_transform = camera.global_transform
	pointer_ray.force_raycast_update()

	if pointer_ray.is_colliding():
		var col_obj: Object = pointer_ray.get_collider()
		if col_obj != null and col_obj.has_meta("board_action"):
			var act: String = str(col_obj.get_meta("board_action"))
			_pointer_target_action = act
			_current_board.set_hover(act)
			var hit_p: Vector3 = pointer_ray.get_collision_point()
			pointer_dot.visible = true
			pointer_dot.global_position = hit_p
			if xr_active:
				pointer_line.visible = true
				pointer_line.global_transform = MeshUtils.transform_between(right_ctrl.global_position, hit_p, 0.005)
			return
	_current_board.set_hover("")

func get_pose_payload() -> Dictionary:
	var h_p: Vector3 = camera.global_position
	var h_r: Vector3 = camera.global_rotation
	var lh_p: Vector3 = _hand_state[0]["pos"] if xr_active else _flat_lh_world
	var lh_r: Vector3 = _hand_state[0]["rot"] if xr_active else _flat_lh_rot
	var rh_p: Vector3 = _hand_state[1]["pos"] if xr_active else _flat_rh_world
	var rh_r: Vector3 = _hand_state[1]["rot"] if xr_active else _flat_rh_rot
	var yaw: float = atan2(-camera.global_transform.basis.z.x, -camera.global_transform.basis.z.z) if xr_active else _flat_yaw
	var flags: int = 0
	if grounded: flags |= GameConstants.FLAG_GROUNDED
	if roar_active_t > 0.0: flags |= GameConstants.FLAG_ROARING
	if frozen_timer > 0.0: flags |= GameConstants.FLAG_FROZEN
	if pounce_active_t > 0.0: flags |= GameConstants.FLAG_POUNCING
	if flashlight_on: flags |= GameConstants.FLAG_FLASHLIGHT
	return {
		"hp": h_p, "hr": h_r,
		"lhp": lh_p, "lhr": lh_r,
		"rhp": rh_p, "rhr": rh_r,
		"yaw": yaw, "flags": flags
	}

func get_tag_spheres() -> Array[Array]:
	var out: Array[Array] = []
	var hp: Vector3 = camera.global_position
	var is_deer: bool = (role == GameConstants.ROLE_DEER)
	out.append([hp + Vector3(0.0, -0.35, 0.0), GameConstants.TAG_BODY_REACH if is_deer else GameConstants.MINION_BODY_REACH])
	if xr_active:
		for hs in _hand_state:
			if hs["tracked"]:
				out.append([hs["pos"], GameConstants.TAG_HAND_REACH if is_deer else GameConstants.MINION_HAND_REACH])
	else:
		out.append([_flat_lh_world, GameConstants.TAG_HAND_REACH if is_deer else GameConstants.MINION_HAND_REACH])
		out.append([_flat_rh_world, GameConstants.TAG_HAND_REACH if is_deer else GameConstants.MINION_HAND_REACH])
	return out
