class_name PracticeBot
extends RefCounted

# Optional AI practice Gorilla Tag monkey bot for solo testing before real 20-player lobbies fill up.
# Ported faithfully from HowlHollow.apk's camper flee/freeze/minion behavior.

var bot_id: int = -1
var bot_name: String = "[BOT] Camper"
var fur_idx: int = 0
var role: int = GameConstants.ROLE_SURVIVOR
var pos: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var state: int = 0 # 0=calm, 1=flee, 2=frozen
var state_t: float = 1.0
var breath: float = 4.0
var far_t: float = 0.0
var wander_target: Vector3 = Vector3.ZERO
var idle: bool = false
var stride_phase: float = 0.0
var speed: float = 0.0

func _init(p_id: int, p_name: String, p_fur: int, spawn_pos: Vector3) -> void:
	bot_id = p_id
	bot_name = p_name
	fur_idx = p_fur
	pos = Vector3(spawn_pos.x, GameConstants.MONKEY_EYE_H_VR, spawn_pos.z)
	wander_target = pos
	yaw = randf_range(0.0, TAU)
	state_t = randf_range(1.0, 3.0)

func step_ai(delta: float, deer_pos: Vector3, has_deer: bool, survivors: Array, phase: int, caught_count: int) -> void:
	if phase != GameConstants.PHASE_HUNT:
		# Idle sway in lobby
		stride_phase += delta * 2.0
		return

	if role == GameConstants.ROLE_MINION:
		# Corrupted minion bot chases the nearest living survivor monkey!
		var prey_pos := deer_pos
		var best_d: float = 999.0
		var found_prey: bool = false
		for sp in survivors:
			var d: float = Vector2(sp.x - pos.x, sp.z - pos.z).length()
			if d < best_d:
				best_d = d
				prey_pos = sp
				found_prey = true
		var dx: float = prey_pos.x - pos.x
		var dz: float = prey_pos.z - pos.z
		_turn_toward(atan2(-dx, -dz), 6.0 * delta)
		if found_prey and best_d > 0.6:
			_move_forward(2.4, delta)
			stride_phase += delta * 9.0
		return

	# Living survivor monkey AI
	var dx: float = pos.x - deer_pos.x
	var dz: float = pos.z - deer_pos.z
	var dist: float = maxf(0.01, Vector2(dx, dz).length())
	var avoid := Vector2(dx / dist, dz / dist)
	var spooked: bool = has_deer and dist < 8.5

	if state == 0 and spooked:
		state = 1
		far_t = 0.0

	speed = 0.0
	if state == 2: # frozen by Deer's Roar!
		state_t -= delta
		if state_t <= 0.0:
			state = 1
			far_t = 0.0
	elif state == 1: # fleeing
		var r: float = Vector2(pos.x, pos.z).length()
		if r > GameConstants.ARENA_RADIUS - 6.5:
			var k: float = (r - (GameConstants.ARENA_RADIUS - 6.5)) / 4.0
			var ux: float = pos.x / maxf(r, 0.01)
			var uz: float = pos.z / maxf(r, 0.01)
			avoid.x -= ux * k * 1.6
			avoid.y -= uz * k * 1.6
			avoid.x -= uz * k
			avoid.y += ux * k
		_turn_toward(atan2(-avoid.x, -avoid.y), 6.8 * delta)
		breath -= delta
		speed = (2.8 + float(caught_count) * 0.14) if breath > 0.0 else 1.25
		if breath < -2.0:
			breath = 3.8
		far_t = (far_t + delta) if dist > 13.5 else 0.0
		if far_t > 2.2:
			state = 0
	else: # calm wandering
		state_t -= delta
		if state_t <= 0.0:
			state_t = randf_range(2.0, 4.5)
			idle = randf() < 0.35
			wander_target = Vector3(clampf(pos.x + randf_range(-5.0, 5.0), -20.0, 20.0), pos.y, clampf(pos.z + randf_range(-5.0, 5.0), -20.0, 14.0))
		var wx: float = wander_target.x - pos.x
		var wz: float = wander_target.z - pos.z
		if not idle and Vector2(wx, wz).length() > 0.35:
			_turn_toward(atan2(-wx, -wz), 3.0 * delta)
			speed = 1.05
		breath = minf(4.0, breath + delta * 0.6)

	if speed > 0.0:
		_move_forward(speed, delta)
	stride_phase += delta * (12.0 if speed > 1.8 else (6.0 if speed > 0.2 else 1.8))

func _turn_toward(target_yaw: float, step: float) -> void:
	var diff: float = wrapf(target_yaw - yaw, -PI, PI)
	yaw += clampf(diff, -step, step)

func _move_forward(spd: float, delta: float) -> void:
	var nx: float = pos.x - sin(yaw) * spd * delta
	var nz: float = pos.z - cos(yaw) * spd * delta
	var rad: float = Vector2(nx, nz).length()
	if rad > GameConstants.ARENA_RADIUS - 1.5:
		var k: float = (GameConstants.ARENA_RADIUS - 1.5) / rad
		nx *= k
		nz *= k
	pos.x = nx
	pos.z = nz

func get_pose_payload() -> Dictionary:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var hop: float = absf(sin(stride_phase)) * (0.24 if speed > 1.8 else 0.06)
	var hp := Vector3(pos.x, GameConstants.MONKEY_EYE_H_VR + hop, pos.z)
	var s_l: float = sin(stride_phase) * (0.34 if speed > 0.3 else 0.05)
	var s_r: float = sin(stride_phase + PI) * (0.34 if speed > 0.3 else 0.05)
	var panic_y: float = 0.28 if state == 1 or state == 2 else -0.35
	var flags: int = GameConstants.FLAG_FROZEN if state == 2 else 0
	return {
		"hp": hp,
		"hr": Vector3(0.0, yaw, 0.0),
		"lhp": hp - right * 0.34 + fwd * (0.30 + s_l) + Vector3(0.0, panic_y + absf(cos(stride_phase)) * 0.14, 0.0),
		"lhr": Vector3(0.2, yaw, -0.2),
		"rhp": hp + right * 0.34 + fwd * (0.30 + s_r) + Vector3(0.0, panic_y + absf(sin(stride_phase)) * 0.14, 0.0),
		"rhr": Vector3(0.2, yaw, 0.2),
		"yaw": yaw,
		"flags": flags
	}
