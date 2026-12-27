extends Node3D

# Gruesome Gorilla â€” Main Scene Orchestrator
# Supports:
#   1) Standalone Meta Quest OpenXR VR (20-player real multiplayer lobbies + Be The Monster)
#   2) Dedicated Headless Server (-- --server --port=7777) hosting isolated 20-player rooms
#   3) Desktop Flat-Screen Fallback (testing solo, multi-window 20P lobbies, & monkey/deer preview!)

var net: NetworkManager
var sounds: SoundBank
var world: ForestWorld
var camp_board: CampBoard
var welcome_sign: SignPanel
var vr_banner: SignPanel
var rig: PlayerRig

var is_dedicated_server: bool = false
var is_xr_active: bool = false
var local_fur_idx: int = 0
var local_name: String = "Monkey"
var room_preset_idx: int = 0
var current_room_code: String = GameConstants.DEFAULT_ROOM_CODE
var server_ip: String = "127.0.0.1"
var server_port: int = GameConstants.DEFAULT_PORT
var offline_preview_role: int = GameConstants.ROLE_SURVIVOR
var net_status_text: String = "OFFLINE PRACTICE â€” Click HOST 20P or JOIN on the board"

# Offline showcase/practice bots (when not hosted on network)
var offline_bots: Array[PracticeBot] = []
var remote_avatars: Dictionary = {} # id -> {node: Node3D, role: int, fur: int, name: String, target_pose: Dictionary}
var particles: Array[Dictionary] = []
var particle_mesh: ArrayMesh

var _pose_send_t: float = 0.0
var _banner_msg: String = ""
var _banner_t: float = 0.0
var _banner_col: Color = Color(1.0, 0.88, 0.48)
var _roar_flash: float = 0.0
var _xr_warmup: int = 24
var _last_countdown_sec: int = -1
var _tag_cooldown: float = 0.0

# Desktop-only subtle HUD & Tab settings overlay
var hud_layer: CanvasLayer
var hud_top_left: Label
var hud_top_right: Label
var hud_banner: Label
var hud_hint: Label
var overlay_vignette: ColorRect
var desktop_overlay: PanelContainer
var edit_ip: LineEdit
var edit_port: LineEdit
var edit_room: LineEdit
var edit_name: LineEdit
var _wind_player: AudioStreamPlayer

func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	args.append_array(OS.get_cmdline_args())
	_parse_cli_args(args)

	net = NetworkManager.new()
	net.name = "NetworkManager"
	add_child(net)
	net.connection_status_changed.connect(_on_net_status)
	net.room_state_updated.connect(_on_room_state_updated)
	net.pose_snapshot_received.connect(_on_pose_snapshot)
	net.banner_received.connect(_show_banner)
	net.roar_event_received.connect(_on_roar_event)
	net.tag_event_received.connect(_on_tag_event)
	net.round_spawn_received.connect(_on_round_spawn)

	if is_dedicated_server or DisplayServer.get_name() == "headless":
		is_dedicated_server = true
		net.start_dedicated_server(server_port, GameConstants.MAX_SERVER_PEERS)
		return

	# Initialize OpenXR cleanly if a Meta Quest / PCVR headset runtime is present
	_init_openxr()

	sounds = SoundBank.new()
	particle_mesh = MeshUtils.new().box(Vector3.ZERO, Vector3(0.055, 0.055, 0.055), Color.WHITE).commit(null, MeshUtils.make_vc_material(true))

	world = ForestWorld.new()
	world.name = "ForestWorld"
	add_child(world)
	world.build(sounds)

	# Ambient wind loop
	_wind_player = AudioStreamPlayer.new()
	_wind_player.stream = sounds.wind_loop
	_wind_player.volume_db = -14.0
	add_child(_wind_player)
	_wind_player.play()

	# Interactive Gorilla Tag-style camp lobby board at spawn
	camp_board = CampBoard.new()
	camp_board.name = "CampBoard"
	camp_board.position = GameConstants.LOBBY_BOARD_POS
	camp_board.action_triggered.connect(_on_board_action)
	add_child(camp_board)

	# Overhead welcome / controls sign (same iconic Howl Hollow clarity!)
	welcome_sign = SignPanel.new()
	welcome_sign.position = GameConstants.SIGN_PANEL_POS
	add_child(welcome_sign)
	welcome_sign.setup(2.9, 1.05, 1024, 384, false)
	welcome_sign.set_lines([
		["GRUESOME GORILLA", 74, Color(1.0, 0.86, 0.48)],
		["20-Player Be The Monster  â€¢  Gorilla Tag Survivors vs. The Ominous Deer", 30, Color(0.96, 0.94, 1.0)],
		["VR: Push ground & trees with arms  |  Deer Trigger: Roar  |  Grip: Lunge / Light", 26, Color(1.0, 0.62, 0.36)]
	])

	# Floating in-headset banner
	vr_banner = SignPanel.new()
	vr_banner.visible = false
	add_child(vr_banner)
	vr_banner.setup(1.15, 0.28, 1024, 240, true)

	rig = PlayerRig.new()
	rig.name = "PlayerRig"
	add_child(rig)
	rig.setup(sounds, is_xr_active, camp_board)
	rig.roar_requested.connect(_on_local_roar_requested)
	rig.board_button_clicked.connect(_on_board_action)

	_build_desktop_hud()
	_refresh_board()

	# Spawn a dramatic offline Deer preview statue across the campfire so you immediately see BOTH
	# Gorilla Tag monkey arms AND the menacing ominous deer right when you open the game!
	_spawn_offline_deer_showcase()

	if args.has("--auto-join"):
		net.join_lobby(server_ip, server_port, current_room_code, local_name, local_fur_idx)
	elif args.has("--preview-deer"):
		_set_offline_role_preview(GameConstants.ROLE_DEER)

func _parse_cli_args(args: PackedStringArray) -> void:
	for a in args:
		if a == "--server":
			is_dedicated_server = true
		elif a.begins_with("--port="):
			server_port = clampi(int(a.split("=")[1]), 1024, 65535)
		elif a.begins_with("--ip="):
			server_ip = a.split("=")[1].strip_edges()
		elif a.begins_with("--room="):
			current_room_code = GameConstants.sanitize_room_code(a.split("=")[1])
		elif a.begins_with("--name="):
			local_name = GameConstants.sanitize_player_name(a.split("=")[1])

func _init_openxr() -> void:
	var xr_if: XRInterface = XRServer.find_interface("OpenXR")
	if xr_if != null and xr_if.is_initialized():
		is_xr_active = true
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if xr_if.has_method("set_foveation_level"):
			xr_if.call("set_foveation_level", 2) # Medium fixed foveation for smooth Quest 2/3 90Hz
		return
	if xr_if != null and xr_if.initialize():
		is_xr_active = true
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if xr_if.has_method("set_foveation_level"):
			xr_if.call("set_foveation_level", 2)
		return
	is_xr_active = false
	get_viewport().use_xr = false

func _spawn_offline_deer_showcase() -> void:
	# Places a menacing breathing Ominous Deer near the far campfire while OFFLINE so players
	# can inspect its antlers, glowing eyes, exposed ribs, and hooved legs immediately!
	if net.is_online():
		return
	if not remote_avatars.has(-9999):
		var d := DeerMonsterAvatar.new()
		add_child(d)
		d.setup("THE DEER (Preview)")
		var pos := Vector3(0.0, GameConstants.DEER_EYE_H_VR, -2.8)
		d.apply_pose_immediate(
			pos, Vector3(0.08, PI, 0.0),
			pos + Vector3(-0.62, -0.78, 0.58), Vector3(0.3, PI, -0.15),
			pos + Vector3(0.62, -0.78, 0.58), Vector3(0.3, PI, 0.15),
			PI, 0
		)
		remote_avatars[-9999] = {"node": d, "role": GameConstants.ROLE_DEER, "fur": 0, "name": "THE DEER", "pose": null, "showcase": true}

func _clear_showcase_deer() -> void:
	if remote_avatars.has(-9999):
		remote_avatars[-9999]["node"].queue_free()
		remote_avatars.erase(-9999)

func _build_desktop_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	overlay_vignette = ColorRect.new()
	overlay_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_vignette.color = Color(0.55, 0.02, 0.02, 0.0)
	hud_layer.add_child(overlay_vignette)

	if is_xr_active:
		return

	hud_top_left = _hud_label(Vector2(18, 12), Vector2(560, 48), 22, HORIZONTAL_ALIGNMENT_LEFT, Color(1.0, 0.88, 0.52))

	hud_top_right = _hud_label(Vector2.ZERO, Vector2(560, 48), 22, HORIZONTAL_ALIGNMENT_RIGHT, Color(0.95, 0.94, 1.0))
	hud_top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud_top_right.offset_left = -580
	hud_top_right.offset_right = -18
	hud_top_right.offset_top = 12
	hud_top_right.offset_bottom = 60

	hud_banner = _hud_label(Vector2.ZERO, Vector2(1280, 64), 34, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.86, 0.44))
	hud_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_banner.offset_left = 0
	hud_banner.offset_right = 0
	hud_banner.offset_top = 96
	hud_banner.offset_bottom = 160

	hud_hint = _hud_label(Vector2.ZERO, Vector2(1280, 32), 16, HORIZONTAL_ALIGNMENT_CENTER, Color(0.84, 0.86, 0.96, 0.88))
	hud_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hud_hint.offset_left = 0
	hud_hint.offset_right = 0
	hud_hint.offset_top = -38
	hud_hint.offset_bottom = -6
	hud_hint.text = "WASD: Move  â€¢  Shift: Sprint  â€¢  Space: Jump/Climb  â€¢  Click: Lunge  â€¢  E: Roar (Deer)  â€¢  F: Light  â€¢  P: Swap Monkey/Deer  â€¢  Tab: Server/Name"

	# Minimal Tab overlay for PC testing (enter Server IP / Port / Room / Name)
	desktop_overlay = PanelContainer.new()
	desktop_overlay.visible = false
	desktop_overlay.set_anchors_preset(Control.PRESET_CENTER)
	desktop_overlay.offset_left = -215
	desktop_overlay.offset_right = 215
	desktop_overlay.offset_top = -155
	desktop_overlay.offset_bottom = 155
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.12, 0.95)
	sb.border_color = Color(0.86, 0.36, 0.16)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(18)
	desktop_overlay.add_theme_stylebox_override("panel", sb)
	hud_layer.add_child(desktop_overlay)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	desktop_overlay.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "Gruesome Gorilla â€” Server & Profile"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	vbox.add_child(hdr)

	edit_name = _add_edit(vbox, "Player Name:", local_name)
	edit_ip = _add_edit(vbox, "Server IP / Host:", server_ip)
	edit_port = _add_edit(vbox, "UDP Port:", str(server_port))
	edit_room = _add_edit(vbox, "Room Code (max 8):", current_room_code)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)
	for spec in [["HOST 20P", "host"], ["JOIN", "join"], ["CLOSE", "close"]]:
		var btn := Button.new()
		btn.text = spec[0]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tag: String = spec[1]
		btn.pressed.connect(func() -> void: _apply_overlay_action(tag))
		row.add_child(btn)

func _hud_label(pos: Vector2, sz: Vector2, fsize: int, align: HorizontalAlignment, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color.BLACK)
	l.add_theme_constant_override("shadow_offset_y", 2)
	hud_layer.add_child(l)
	return l

func _add_edit(parent: Node, label_txt: String, initial: String) -> LineEdit:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := Label.new()
	l.text = label_txt
	l.custom_minimum_size = Vector2(165, 0)
	h.add_child(l)
	var e := LineEdit.new()
	e.text = initial
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(e)
	return e

func _apply_overlay_action(tag: String) -> void:
	local_name = GameConstants.sanitize_player_name(edit_name.text, local_name)
	server_ip = edit_ip.text.strip_edges() if edit_ip.text.strip_edges() != "" else "127.0.0.1"
	server_port = clampi(int(edit_port.text), 1024, 65535)
	current_room_code = GameConstants.sanitize_room_code(edit_room.text)
	net.update_profile(local_name, local_fur_idx)
	if tag == "host":
		_on_board_action("host")
	elif tag == "join":
		_on_board_action("join")
	desktop_overlay.visible = false
	rig.set_overlay_input_lock(false)
	_refresh_board()

func _input(event: InputEvent) -> void:
	if is_dedicated_server or rig == null:
		return
	if not is_xr_active and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB and desktop_overlay != null:
			desktop_overlay.visible = not desktop_overlay.visible
			rig.set_overlay_input_lock(desktop_overlay.visible)
			return
		elif event.keycode == KEY_P and not net.is_online() and (desktop_overlay == null or not desktop_overlay.visible):
			_on_board_action("role_preview")
			return
	rig.handle_desktop_input(event)

func _on_board_action(action: String) -> void:
	match action:
		"host":
			_clear_showcase_deer()
			_clear_offline_bots()
			net.host_lobby(current_room_code, local_name, local_fur_idx, server_port)
		"join":
			_clear_showcase_deer()
			_clear_offline_bots()
			net.join_lobby(server_ip, server_port, current_room_code, local_name, local_fur_idx)
		"leave":
			net.leave_network()
			rig.set_role_and_fur(offline_preview_role, local_fur_idx)
			_clear_remote_avatars()
			_spawn_offline_deer_showcase()
		"room_prev":
			room_preset_idx = posmod(room_preset_idx - 1, GameConstants.ROOM_PRESETS.size())
			current_room_code = GameConstants.ROOM_PRESETS[room_preset_idx]
		"room_next":
			room_preset_idx = posmod(room_preset_idx + 1, GameConstants.ROOM_PRESETS.size())
			current_room_code = GameConstants.ROOM_PRESETS[room_preset_idx]
		"start":
			if net.is_online():
				net.request_start_round()
			else:
				_show_banner("Offline preview! Press HOST 20P + +3 BOTS to play a round!", 3.2, Color(1.0, 0.80, 0.36))
		"fur_prev":
			local_fur_idx = posmod(local_fur_idx - 1, GameConstants.FUR_COLORS.size())
			rig.set_role_and_fur(rig.role, local_fur_idx)
			net.update_profile(local_name, local_fur_idx)
		"fur_next":
			local_fur_idx = posmod(local_fur_idx + 1, GameConstants.FUR_COLORS.size())
			rig.set_role_and_fur(rig.role, local_fur_idx)
			net.update_profile(local_name, local_fur_idx)
		"turn_toggle":
			rig.smooth_turn = not rig.smooth_turn
		"bots_add":
			if net.is_online():
				net.request_bots("add")
			else:
				_spawn_offline_bots(3)
		"bots_clear":
			if net.is_online():
				net.request_bots("clear")
			else:
				_clear_offline_bots()
		"role_preview":
			if net.is_online():
				_show_banner("Role swap preview is for Offline mode â€” rounds pick the Deer fairly!", 2.8, Color(1.0, 0.72, 0.36))
			else:
				var next_r: int = GameConstants.ROLE_DEER if offline_preview_role == GameConstants.ROLE_SURVIVOR else GameConstants.ROLE_SURVIVOR
				_set_offline_role_preview(next_r)
	_refresh_board()

func _set_offline_role_preview(r: int) -> void:
	offline_preview_role = r
	rig.set_role_and_fur(r, local_fur_idx)
	_show_banner("SOLO PREVIEW: OMINOUS DEER (E: Roar, Click/Grip: Lunge)" if r == GameConstants.ROLE_DEER else "SOLO PREVIEW: GORILLA TAG MONKEY", 3.0, Color(1.0, 0.38, 0.24) if r == GameConstants.ROLE_DEER else Color(0.65, 1.0, 0.78))

func _spawn_offline_bots(n: int) -> void:
	for _i in range(n):
		if offline_bots.size() >= 6:
			break
		var idx: int = offline_bots.size()
		var sv: Vector2 = GameConstants.BOT_SPOTS[idx % GameConstants.BOT_SPOTS.size()]
		var bot := PracticeBot.new(-500 - idx, "[BOT] Monkey %d" % (idx + 1), (idx * 2 + 2) % GameConstants.FUR_COLORS.size(), Vector3(sv.x, 0.0, sv.y))
		offline_bots.append(bot)
		var av := MonkeyAvatar.new()
		add_child(av)
		av.setup(bot.bot_name, bot.fur_idx, false)
		remote_avatars[bot.bot_id] = {"node": av, "role": GameConstants.ROLE_SURVIVOR, "fur": bot.fur_idx, "name": bot.bot_name, "pose": bot.get_pose_payload()}

func _clear_offline_bots() -> void:
	for b in offline_bots:
		if remote_avatars.has(b.bot_id):
			remote_avatars[b.bot_id]["node"].queue_free()
			remote_avatars.erase(b.bot_id)
	offline_bots.clear()

func _clear_remote_avatars() -> void:
	for id in remote_avatars.keys():
		remote_avatars[id]["node"].queue_free()
	remote_avatars.clear()

func _physics_process(delta: float) -> void:
	if is_dedicated_server or rig == null:
		return
	if is_xr_active and _xr_warmup > 0:
		_xr_warmup -= 1
		if _xr_warmup == 1:
			rig.respawn_at(GameConstants.SURVIVOR_SPAWN_CENTER, 0.0)

	var deer_dist: float = _distance_to_deer()
	var phase: int = int(net.current_state.get("phase", GameConstants.PHASE_LOBBY))
	rig.step_physics(delta, deer_dist, phase)

	# Local deer roar shockwave can also spook offline bots during solo preview
	_tag_cooldown = maxf(0.0, _tag_cooldown - delta)
	if net.is_online() and phase == GameConstants.PHASE_HUNT and (rig.role == GameConstants.ROLE_DEER or rig.role == GameConstants.ROLE_MINION) and _tag_cooldown <= 0.0:
		_check_local_tags()

	# Send 20 Hz pose updates to server
	if net.is_online():
		_pose_send_t += delta
		if _pose_send_t >= GameConstants.NET_TICK_INTERVAL:
			_pose_send_t = 0.0
			net.send_local_pose(rig.get_pose_payload())

func _process(delta: float) -> void:
	if is_dedicated_server or rig == null:
		return

	# Tick offline preview bots gently
	if not net.is_online():
		var hp: Vector3 = rig.camera.global_position
		for b in offline_bots:
			b.step_ai(delta, hp, offline_preview_role == GameConstants.ROLE_DEER, [hp], GameConstants.PHASE_HUNT if offline_preview_role == GameConstants.ROLE_DEER else GameConstants.PHASE_LOBBY, 0)
			if remote_avatars.has(b.bot_id):
				var p: Dictionary = b.get_pose_payload()
				(remote_avatars[b.bot_id]["node"] as MonkeyAvatar).set_target_pose(p["hp"], p["hr"], p["lhp"], p["lhr"], p["rhp"], p["rhr"], p["yaw"], p["flags"], delta)

	# Tick showcase deer idle breathing
	if remote_avatars.has(-9999):
		var sc: Dictionary = remote_avatars[-9999]
		var sp := Vector3(0.0, GameConstants.DEER_EYE_H_VR, -2.8)
		(sc["node"] as DeerMonsterAvatar).set_target_pose(
			sp, Vector3(0.08, PI, 0.0),
			sp + Vector3(-0.62, -0.78, 0.58), Vector3(0.3, PI, -0.15),
			sp + Vector3(0.62, -0.78, 0.58), Vector3(0.3, PI, 0.15),
			PI, 0, delta
		)

	# Smoothly interpolate remote multiplayer avatars
	var phase: int = int(net.current_state.get("phase", GameConstants.PHASE_LOBBY))
	for id in remote_avatars.keys():
		if id == -9999:
			continue
		var entry: Dictionary = remote_avatars[id]
		if entry["pose"] == null:
			continue
		var ps: Dictionary = entry["pose"]
		var node: Node3D = entry["node"]
		if node is DeerMonsterAvatar:
			var dm := node as DeerMonsterAvatar
			dm.set_target_pose(ps["hp"], ps["hr"], ps["lhp"], ps["lhr"], ps["rhp"], ps["rhr"], ps["yaw"], ps["flags"], delta)
			dm.set_nametag_visible(phase != GameConstants.PHASE_HUNT) # Deer hides nametag during HUNT!
		elif node is MonkeyAvatar:
			(node as MonkeyAvatar).set_target_pose(ps["hp"], ps["hr"], ps["lhp"], ps["lhr"], ps["rhp"], ps["rhr"], ps["yaw"], ps["flags"], delta)

	# Update forest dawn lighting, fog dread, campfires, & fireflies
	_roar_flash = maxf(0.0, _roar_flash - delta * 1.1)
	var deer_d: float = _distance_to_deer()
	var proximity: float = clampf(1.0 - deer_d / 16.0, 0.0, 1.0) if (rig.role == GameConstants.ROLE_SURVIVOR and phase == GameConstants.PHASE_HUNT) else 0.0
	var time_left: float = float(net.current_state.get("time_left", 0.0))
	world.update_atmosphere(delta, time_left, phase, proximity, _roar_flash)

	# Countdown tick sounds during round intermission & final 10s
	if (phase == GameConstants.PHASE_COUNTDOWN or (phase == GameConstants.PHASE_HUNT and time_left <= 10.0)) and time_left > 0.0:
		var csec: int = int(ceil(time_left))
		if csec != _last_countdown_sec:
			_last_countdown_sec = csec
			SoundBank.play_2d(self, sounds.tick, -8.0)

	# Update subtle vignette for frozen/deer dread
	if overlay_vignette != null:
		var target_a: float = 0.0
		if rig.frozen_timer > 0.0:
			target_a = 0.28 + sin(Time.get_ticks_msec() * 0.025) * 0.06
		elif proximity > 0.15:
			target_a = proximity * 0.20 * (0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.008))
		overlay_vignette.color.a = lerpf(overlay_vignette.color.a, target_a, minf(1.0, delta * 8.0))

	# Particles (tag bursts)
	for i in range(particles.size() - 1, -1, -1):
		var pt: Dictionary = particles[i]
		pt["t"] -= delta
		if pt["t"] <= 0.0:
			pt["node"].queue_free()
			particles.remove_at(i)
		else:
			pt["v"].y -= 5.2 * delta
			pt["node"].global_position += pt["v"] * delta
			pt["node"].rotation.y += delta * 8.0

	# Update wrist watch & floating VR banner / desktop HUD
	var caught: int = int(net.current_state.get("caught", 0))
	var total_s: int = int(net.current_state.get("total_survivors", 0))
	var alive: int = maxi(0, total_s - caught)
	var pcount: int = maxi(1, (net.current_state.get("roster", []) as Array).size())
	rig.wrist_watch.update_status(rig.role, alive, total_s, time_left, rig.roar_cd, rig.pounce_cd, current_room_code, pcount, phase, rig.flashlight_on)

	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0:
			_banner_msg = ""

	if is_xr_active:
		if _banner_msg != "":
			vr_banner.visible = true
			vr_banner.set_lines([[_banner_msg, 52, _banner_col]])
			vr_banner.set_border_color(_banner_col)
			var fwd: Vector3 = -rig.camera.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
			var want: Vector3 = rig.camera.global_position + fwd * 1.45 + Vector3(0.0, 0.14, 0.0)
			vr_banner.global_position = vr_banner.global_position.lerp(want, minf(1.0, delta * 6.5))
			vr_banner.look_at(rig.camera.global_position, Vector3.UP)
			vr_banner.rotate_object_local(Vector3.UP, PI)
		else:
			vr_banner.visible = false
	else:
		var r_str: String = GameConstants.role_name(rig.role)
		if rig.role == GameConstants.ROLE_DEER:
			var r_cd: String = ("Roar %ds" % int(ceil(rig.roar_cd))) if rig.roar_cd > 0.05 else "Roar READY (E)"
			var p_cd: String = ("Lunge %ds" % int(ceil(rig.pounce_cd))) if rig.pounce_cd > 0.05 else "Lunge READY (Click)"
			hud_top_left.text = "%s  â€¢  %s  â€¢  %s" % [r_str, r_cd, p_cd]
		else:
			hud_top_left.text = "%s  â€¢  Light %s (F)" % [r_str, "ON" if rig.flashlight_on else "OFF"]
		if phase == GameConstants.PHASE_HUNT:
			hud_top_right.text = "ALIVE %d/%d  â€¢  SUNRISE %s  â€¢  %d/20" % [alive, maxi(1, total_s), GameConstants.format_clock(time_left), pcount]
		elif phase == GameConstants.PHASE_COUNTDOWN:
			hud_top_right.text = "STARTING %ds  â€¢  %d/20" % [int(ceil(time_left)), pcount]
		else:
			hud_top_right.text = "ROOM %s  â€¢  %d/20 PLAYERS" % [current_room_code, pcount]
		hud_banner.text = _banner_msg
		hud_banner.add_theme_color_override("font_color", _banner_col)

func _check_local_tags() -> void:
	var spheres: Array[Array] = rig.get_tag_spheres()
	for id in remote_avatars.keys():
		if id == -9999:
			continue
		var entry: Dictionary = remote_avatars[id]
		if entry["role"] != GameConstants.ROLE_SURVIVOR or entry["pose"] == null:
			continue
		var tp: Vector3 = entry["pose"]["hp"]
		for sp in spheres:
			if (sp[0] - tp).length() < float(sp[1]) + 0.34:
				_tag_cooldown = 0.25
				net.request_tag(id)
				return

func _distance_to_deer() -> float:
	var my_p: Vector3 = rig.camera.global_position
	var best: float = 999.0
	for id in remote_avatars.keys():
		var entry: Dictionary = remote_avatars[id]
		if entry["role"] == GameConstants.ROLE_DEER and entry["pose"] != null:
			best = minf(best, (my_p - entry["pose"]["hp"]).length())
	return best

func _on_local_roar_requested() -> void:
	_roar_flash = 1.0
	SoundBank.play_3d(self, sounds.deer_roar, rig.camera.global_position, 2.0, randf_range(0.95, 1.05), 42.0)
	if net.is_online():
		net.request_roar(rig.camera.global_position)
	else:
		if remote_avatars.has(-9999):
			(remote_avatars[-9999]["node"] as DeerMonsterAvatar).trigger_roar_anim()
		for b in offline_bots:
			if (b.pos - rig.camera.global_position).length() < GameConstants.ROAR_FREEZE_RADIUS:
				b.state = 2
				b.state_t = GameConstants.ROAR_FREEZE_DURATION
				SoundBank.play_3d(self, sounds.scream, b.pos, -6.0)

func _on_roar_event(origin: Vector3, caster_id: int, froze_local: bool) -> void:
	var my_id: int = multiplayer.get_unique_id() if multiplayer.multiplayer_peer != null else 1
	if caster_id != my_id:
		SoundBank.play_3d(self, sounds.deer_roar, origin, 3.0, randf_range(0.94, 1.06), 44.0)
		_roar_flash = 0.85
		if remote_avatars.has(caster_id) and remote_avatars[caster_id]["node"] is DeerMonsterAvatar:
			(remote_avatars[caster_id]["node"] as DeerMonsterAvatar).trigger_roar_anim()
	if froze_local:
		rig.apply_freeze(GameConstants.ROAR_FREEZE_DURATION)
		_show_banner("FROZEN BY THE DEER'S ROAR!", 2.0, Color(1.0, 0.30, 0.22))

func _on_tag_event(target_id: int, target_pos: Vector3, _new_caught: int, survivors_left: int) -> void:
	SoundBank.play_3d(self, sounds.tag_boom, target_pos, 1.5, 1.0, 36.0)
	_spawn_burst(target_pos)
	var my_id: int = multiplayer.get_unique_id() if multiplayer.multiplayer_peer != null else 1
	if target_id == my_id:
		rig.set_role_and_fur(GameConstants.ROLE_MINION, local_fur_idx)
		_show_banner("CAUGHT! You are now a Corrupted Minion â€” hunt the rest!", 3.8, Color(1.0, 0.60, 0.24))
	elif survivors_left > 0:
		_show_banner("Monkey caught! %d survivor%s left!" % [survivors_left, "" if survivors_left == 1 else "s"], 2.4, Color(1.0, 0.78, 0.38))

func _on_round_spawn(new_role: int, sp: Vector3, headstart_freeze: float) -> void:
	rig.set_role_and_fur(new_role, local_fur_idx)
	rig.headstart_lock = headstart_freeze
	rig.frozen_timer = 0.0
	rig.respawn_at(sp, 0.0 if new_role != GameConstants.ROLE_DEER else PI)
	if headstart_freeze > 0.0:
		SoundBank.play_2d(self, sounds.round_start, -2.0)

func _on_room_state_updated(state: Dictionary) -> void:
	var roster: Array = state.get("roster", [])
	var my_id: int = multiplayer.get_unique_id() if multiplayer.multiplayer_peer != null else 1
	var seen_ids: Dictionary = {}

	for p in roster:
		var pid: int = int(p["id"])
		if pid == my_id:
			var my_r: int = int(p["role"])
			if rig != null and rig.role != my_r:
				rig.set_role_and_fur(my_r, local_fur_idx)
			continue
		seen_ids[pid] = true
		var p_role: int = int(p["role"])
		var p_fur: int = int(p["fur"])
		var p_name: String = str(p["name"])
		if not remote_avatars.has(pid) or remote_avatars[pid]["role"] != p_role or remote_avatars[pid]["fur"] != p_fur:
			var old_pose = remote_avatars[pid]["pose"] if remote_avatars.has(pid) else null
			if remote_avatars.has(pid):
				remote_avatars[pid]["node"].queue_free()
			var av: Node3D
			if p_role == GameConstants.ROLE_DEER:
				var da := DeerMonsterAvatar.new()
				add_child(da)
				da.setup(p_name)
				av = da
			else:
				var ma := MonkeyAvatar.new()
				add_child(ma)
				ma.setup(p_name, p_fur, p_role == GameConstants.ROLE_MINION)
				av = ma
			remote_avatars[pid] = {"node": av, "role": p_role, "fur": p_fur, "name": p_name, "pose": old_pose}

	# Remove disconnected players cleanly
	for old_id in remote_avatars.keys():
		if old_id == -9999:
			continue
		if not seen_ids.has(old_id):
			remote_avatars[old_id]["node"].queue_free()
			remote_avatars.erase(old_id)

	_refresh_board()

func _on_pose_snapshot(entries: Array) -> void:
	var my_id: int = multiplayer.get_unique_id() if multiplayer.multiplayer_peer != null else 1
	for e in entries:
		var pid: int = int(e[0])
		if pid == my_id or not remote_avatars.has(pid):
			continue
		remote_avatars[pid]["pose"] = {
			"hp": e[1], "hr": e[2], "lhp": e[3], "lhr": e[4], "rhp": e[5], "rhr": e[6], "yaw": e[7], "flags": e[8]
		}

func _on_net_status(txt: String, _connected: bool) -> void:
	net_status_text = txt
	_refresh_board()

func _show_banner(msg: String, dur: float, col: Color) -> void:
	_banner_msg = msg
	_banner_t = dur
	_banner_col = col
	if msg.contains("SUNRISE") or msg.contains("escape"):
		SoundBank.play_2d(self, sounds.win_survivors, -2.0)
	elif msg.contains("CAUGHT EVERY"):
		SoundBank.play_2d(self, sounds.win_deer, -1.0)

func _spawn_burst(pos: Vector3) -> void:
	for i in range(26):
		var mi := MeshInstance3D.new()
		mi.mesh = particle_mesh
		var col := Color(1.0, 0.28, 0.12) if i % 2 == 0 else Color(1.0, 0.85, 0.36)
		mi.material_override = MeshUtils.make_solid_material(col, true)
		add_child(mi)
		mi.global_position = pos
		particles.append({
			"node": mi,
			"v": Vector3(randf_range(-2.2, 2.2), randf_range(1.4, 3.6), randf_range(-2.2, 2.2)),
			"t": randf_range(0.45, 0.95)
		})

func _refresh_board() -> void:
	if camp_board == null:
		return
	var roster: Array = []
	if net.is_online():
		roster = net.current_state.get("roster", [])
	else:
		roster.append({"id": 1, "name": local_name, "fur": local_fur_idx, "role": offline_preview_role})
		for b in offline_bots:
			roster.append({"id": b.bot_id, "name": b.bot_name, "fur": b.fur_idx, "role": b.role})
	camp_board.update_board(
		net_status_text,
		current_room_code,
		"%s:%d" % [server_ip, server_port],
		local_fur_idx,
		rig.smooth_turn if rig != null else false,
		offline_preview_role,
		roster
	)
