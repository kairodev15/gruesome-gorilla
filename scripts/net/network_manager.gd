class_name NetworkManager
extends Node

# Real Godot 4 ENetMultiplayerPeer 20-player authoritative lobby server & client.
# Supports:
#   - Dedicated headless server (-- --server --port=7777): hosts MANY isolated 20-player rooms at once!
#   - Player-hosted 20-player room (Host 20P on Quest or PC)
#   - Client joining by IP:Port + Room Code
#   - Authoritative Be The Monster role rotation, infection into corrupted minions, roar/tag validation,
#     disconnect recovery, and batched 20Hz pose snapshots so Quest Wi-Fi stays buttery smooth.

signal connection_status_changed(text: String, connected: bool)
signal room_state_updated(state: Dictionary)
signal pose_snapshot_received(entries: Array)
signal banner_received(msg: String, duration: float, color: Color)
signal roar_event_received(origin: Vector3, caster_id: int, froze_local: bool)
signal tag_event_received(target_id: int, target_pos: Vector3, new_caught: int, survivors_left: int)
signal round_spawn_received(role: int, spawn_pos: Vector3, headstart_freeze: float)

enum Mode { OFFLINE, HOST, CLIENT, DEDICATED }

var mode: int = Mode.OFFLINE
var my_room_code: String = GameConstants.DEFAULT_ROOM_CODE
var my_name: String = "Monkey"
var my_fur_idx: int = 0
var server_ip: String = "127.0.0.1"
var server_port: int = GameConstants.DEFAULT_PORT

# Client-side cached room snapshot
var current_state: Dictionary = {
	"room": GameConstants.DEFAULT_ROOM_CODE,
	"phase": GameConstants.PHASE_LOBBY,
	"time_left": 0.0,
	"monster_id": 0,
	"host_id": 1,
	"caught": 0,
	"total_survivors": 0,
	"roster": []
}

# Server-side state (used when mode == HOST or DEDICATED)
var _rooms: Dictionary = {} # room_code -> room Dict
var _peer_to_room: Dictionary = {} # peer_id -> room_code
var _snapshot_timer: float = 0.0
var _bot_seq: int = -1000
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func is_server() -> bool:
	return mode == Mode.HOST or mode == Mode.DEDICATED

func is_online() -> bool:
	return mode != Mode.OFFLINE

func start_dedicated_server(port: int = GameConstants.DEFAULT_PORT, max_peers: int = GameConstants.MAX_SERVER_PEERS) -> int:
	leave_network()
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(port, max_peers)
	if err != OK:
		printerr("[Gruesome Gorilla Server] Failed to bind UDP port %d (err %d)" % [port, err])
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.DEDICATED
	server_port = port
	print("[Gruesome Gorilla Dedicated Server] Listening on UDP :%d (max %d peers, %d players/room)" % [port, max_peers, GameConstants.MAX_PLAYERS_PER_ROOM])
	connection_status_changed.emit("DEDICATED SERVER :%d" % port, true)
	return OK

func host_lobby(room_code: String, p_name: String, p_fur: int, port: int = GameConstants.DEFAULT_PORT) -> int:
	leave_network()
	my_room_code = GameConstants.sanitize_room_code(room_code)
	my_name = GameConstants.sanitize_player_name(p_name)
	my_fur_idx = p_fur
	server_port = port

	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(port, GameConstants.MAX_PLAYERS_PER_ROOM)
	if err != OK:
		connection_status_changed.emit("Host failed (port %d busy?)" % port, false)
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	_handle_join_room(1, my_room_code, my_name, my_fur_idx)
	connection_status_changed.emit("HOSTING ROOM %s  (:%d)" % [my_room_code, port], true)
	return OK

func join_lobby(ip: String, port: int, room_code: String, p_name: String, p_fur: int) -> int:
	leave_network()
	server_ip = ip.strip_edges() if ip.strip_edges() != "" else "127.0.0.1"
	server_port = port
	my_room_code = GameConstants.sanitize_room_code(room_code)
	my_name = GameConstants.sanitize_player_name(p_name)
	my_fur_idx = p_fur

	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_client(server_ip, server_port)
	if err != OK:
		connection_status_changed.emit("Could not connect to %s:%d" % [server_ip, server_port], false)
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	connection_status_changed.emit("Connecting to %s:%d..." % [server_ip, server_port], false)
	return OK

func leave_network() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	mode = Mode.OFFLINE
	_rooms.clear()
	_peer_to_room.clear()
	current_state = {
		"room": my_room_code,
		"phase": GameConstants.PHASE_LOBBY,
		"time_left": 0.0,
		"monster_id": 0,
		"host_id": 1,
		"caught": 0,
		"total_survivors": 0,
		"roster": []
	}
	connection_status_changed.emit("OFFLINE PRACTICE", false)

# --- High-level Client Actions ---
func update_profile(p_name: String, p_fur: int) -> void:
	my_name = GameConstants.sanitize_player_name(p_name)
	my_fur_idx = p_fur
	if mode == Mode.HOST:
		_handle_set_profile(1, my_name, my_fur_idx)
	elif mode == Mode.CLIENT:
		rpc_set_profile.rpc_id(1, my_name, my_fur_idx)

func request_start_round() -> void:
	if mode == Mode.HOST:
		_handle_start_round(1)
	elif mode == Mode.CLIENT:
		rpc_request_start_round.rpc_id(1)

func request_roar(origin: Vector3) -> void:
	if mode == Mode.HOST:
		_handle_roar(1, origin)
	elif mode == Mode.CLIENT:
		rpc_request_roar.rpc_id(1, origin)

func request_tag(target_id: int) -> void:
	if mode == Mode.HOST:
		_handle_tag(1, target_id)
	elif mode == Mode.CLIENT:
		rpc_request_tag.rpc_id(1, target_id)

func request_bots(action: String) -> void:
	if mode == Mode.HOST:
		_handle_bots(1, action)
	elif mode == Mode.CLIENT:
		rpc_bot_command.rpc_id(1, action)

func send_local_pose(pose: Dictionary) -> void:
	if mode == Mode.HOST:
		_handle_pose(1, pose)
	elif mode == Mode.CLIENT and multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		rpc_send_pose.rpc_id(1, pose)

# --- Connection Signals ---
func _on_peer_connected(_id: int) -> void:
	pass # Wait for rpc_join_room with room code & profile

func _on_peer_disconnected(id: int) -> void:
	if is_server():
		_remove_peer_from_room(id)

func _on_connected_to_server() -> void:
	connection_status_changed.emit("CONNECTED â€” %s  (%s:%d)" % [my_room_code, server_ip, server_port], true)
	rpc_join_room.rpc_id(1, my_room_code, my_name, my_fur_idx)

func _on_connection_failed() -> void:
	leave_network()
	connection_status_changed.emit("Connection failed (%s:%d)" % [server_ip, server_port], false)

func _on_server_disconnected() -> void:
	leave_network()
	connection_status_changed.emit("Disconnected from server", false)

# --- Server Tick ---
func _process(delta: float) -> void:
	if not is_server():
		return
	var empty_rooms: Array[String] = []
	for code in _rooms.keys():
		var room: Dictionary = _rooms[code]
		_tick_room(room, delta)
		if room["peers"].is_empty():
			empty_rooms.append(code)
	for code in empty_rooms:
		_rooms.erase(code)

	_snapshot_timer += delta
	if _snapshot_timer >= GameConstants.NET_TICK_INTERVAL:
		_snapshot_timer = 0.0
		for code in _rooms.keys():
			_broadcast_pose_snapshot(_rooms[code])

func _get_or_create_room(code: String) -> Dictionary:
	if not _rooms.has(code):
		_rooms[code] = {
			"code": code,
			"host_id": 0,
			"phase": GameConstants.PHASE_LOBBY,
			"time_left": 0.0,
			"headstart_t": 0.0,
			"monster_id": 0,
			"last_monster_id": 0,
			"caught": 0,
			"total_survivors": 0,
			"peers": {}, # peer_id -> {id, name, fur, role, pose, last_roar_ms, is_bot}
			"bots": {},  # bot_id -> PracticeBot
			"state_dirty": false,
			"state_sync_t": 0.0
		}
	return _rooms[code]

func _handle_join_room(peer_id: int, raw_code: String, raw_name: String, fur_idx: int) -> void:
	_remove_peer_from_room(peer_id)
	var code: String = GameConstants.sanitize_room_code(raw_code)
	var room: Dictionary = _get_or_create_room(code)

	var real_count: int = 0
	for pid in room["peers"].keys():
		if not room["peers"][pid]["is_bot"]:
			real_count += 1
	if real_count >= GameConstants.MAX_PLAYERS_PER_ROOM:
		if peer_id == 1 and mode == Mode.HOST:
			banner_received.emit("Room %s is FULL (20/20)" % code, 3.0, Color(1.0, 0.35, 0.25))
		else:
			rpc_join_rejected.rpc_id(peer_id, "Room %s is full (20/20 players)." % code)
		return

	# If real players push past 20 combined with bots, trim bots cleanly first
	while room["peers"].size() >= GameConstants.MAX_PLAYERS_PER_ROOM and room["bots"].size() > 0:
		var bid: int = room["bots"].keys()[0]
		room["bots"].erase(bid)
		room["peers"].erase(bid)

	var p_name: String = GameConstants.sanitize_player_name(raw_name, "Monkey %d" % (real_count + 1))
	var join_role: int = GameConstants.ROLE_SURVIVOR
	if room["phase"] == GameConstants.PHASE_HUNT:
		join_role = GameConstants.ROLE_MINION # late joiners help hunt until next round!

	room["peers"][peer_id] = {
		"id": peer_id,
		"name": p_name,
		"fur": posmod(fur_idx, GameConstants.FUR_COLORS.size()),
		"role": join_role,
		"is_bot": false,
		"last_roar_t": -99.0,
		"pose": _default_pose(GameConstants.SURVIVOR_SPAWN_CENTER)
	}
	_peer_to_room[peer_id] = code
	if room["host_id"] == 0 or not room["peers"].has(room["host_id"]):
		room["host_id"] = peer_id
	room["state_dirty"] = true
	_send_room_state(room)

func _remove_peer_from_room(peer_id: int) -> void:
	if not _peer_to_room.has(peer_id):
		return
	var code: String = _peer_to_room[peer_id]
	_peer_to_room.erase(peer_id)
	if not _rooms.has(code):
		return
	var room: Dictionary = _rooms[code]
	var was_monster: bool = (room["monster_id"] == peer_id)
	room["peers"].erase(peer_id)

	if room["host_id"] == peer_id:
		room["host_id"] = 0
		for pid in room["peers"].keys():
			if not room["peers"][pid]["is_bot"]:
				room["host_id"] = pid
				break

	if room["phase"] == GameConstants.PHASE_HUNT and was_monster:
		_end_round(room, false, "The Deer left! Survivors escape!")
	elif room["phase"] == GameConstants.PHASE_HUNT:
		_check_hunt_victory(room)
	room["state_dirty"] = true
	_send_room_state(room)

func _handle_set_profile(peer_id: int, raw_name: String, fur_idx: int) -> void:
	var room: Dictionary = _room_of(peer_id)
	if room.is_empty():
		return
	var p: Dictionary = room["peers"][peer_id]
	p["name"] = GameConstants.sanitize_player_name(raw_name, p["name"])
	p["fur"] = posmod(fur_idx, GameConstants.FUR_COLORS.size())
	room["state_dirty"] = true
	_send_room_state(room)

func _handle_bots(peer_id: int, action: String) -> void:
	var room: Dictionary = _room_of(peer_id)
	if room.is_empty() or room["host_id"] != peer_id:
		return
	if action == "clear":
		for bid in room["bots"].keys():
			room["peers"].erase(bid)
		room["bots"].clear()
	elif action == "add":
		for i in range(3):
			if room["peers"].size() >= GameConstants.MAX_PLAYERS_PER_ROOM:
				break
			_bot_seq -= 1
			var bid: int = _bot_seq
			var spot_v2: Vector2 = GameConstants.BOT_SPOTS[posmod(room["bots"].size(), GameConstants.BOT_SPOTS.size())]
			var spawn := Vector3(spot_v2.x + _rng.randf_range(-0.8, 0.8), 0.0, spot_v2.y + _rng.randf_range(-0.8, 0.8))
			var fur: int = (room["bots"].size() * 2 + 1) % GameConstants.FUR_COLORS.size()
			var bot := PracticeBot.new(bid, "[BOT] Camper %d" % (room["bots"].size() + 1), fur, spawn)
			room["bots"][bid] = bot
			room["peers"][bid] = {
				"id": bid, "name": bot.bot_name, "fur": fur, "role": GameConstants.ROLE_SURVIVOR,
				"is_bot": true, "last_roar_t": -99.0, "pose": bot.get_pose_payload()
			}
	room["state_dirty"] = true
	_send_room_state(room)

func _handle_start_round(peer_id: int) -> void:
	var room: Dictionary = _room_of(peer_id)
	if room.is_empty():
		return
	if room["phase"] != GameConstants.PHASE_LOBBY:
		return
	# Require at least 2 total participants (real players or real + practice bots)
	if room["peers"].size() < 2:
		_send_banner_to_peer(peer_id, "Need 2+ players (or click +3 BOTS) to start!", 3.2, Color(1.0, 0.78, 0.38))
		return

	# Fair Be The Monster selection among REAL players (avoid picking last round's Deer twice in a row!)
	var real_ids: Array[int] = []
	for pid in room["peers"].keys():
		if not room["peers"][pid]["is_bot"]:
			real_ids.append(pid)
	var candidates: Array[int] = []
	for pid in real_ids:
		if pid != room["last_monster_id"] or real_ids.size() == 1:
			candidates.append(pid)
	if candidates.is_empty():
		candidates = real_ids
	var monster_id: int = candidates[_rng.randi_range(0, candidates.size() - 1)]

	room["monster_id"] = monster_id
	room["last_monster_id"] = monster_id
	room["phase"] = GameConstants.PHASE_COUNTDOWN
	room["time_left"] = GameConstants.COUNTDOWN_DURATION
	room["caught"] = 0
	room["total_survivors"] = 0

	var s_idx: int = 0
	for pid in room["peers"].keys():
		var p: Dictionary = room["peers"][pid]
		if pid == monster_id:
			p["role"] = GameConstants.ROLE_DEER
		else:
			p["role"] = GameConstants.ROLE_SURVIVOR
			room["total_survivors"] += 1
			if p["is_bot"]:
				var b: PracticeBot = room["bots"][pid]
				var sv: Vector2 = GameConstants.BOT_SPOTS[posmod(s_idx, GameConstants.BOT_SPOTS.size())]
				b.role = GameConstants.ROLE_SURVIVOR
				b.state = 0
				b.pos = Vector3(sv.x, GameConstants.MONKEY_EYE_H_VR, sv.y)
				s_idx += 1

	var m_name: String = room["peers"][monster_id]["name"]
	_broadcast_banner(room, "OMINOUS DEER CHOSEN: %s!" % m_name, 4.2, Color(1.0, 0.34, 0.22))
	room["state_dirty"] = true
	_send_room_state(room)

func _begin_hunt(room: Dictionary) -> void:
	room["phase"] = GameConstants.PHASE_HUNT
	room["time_left"] = GameConstants.ROUND_DURATION
	room["headstart_t"] = GameConstants.DEER_HEADSTART_FREEZE

	var survivor_i: int = 0
	for pid in room["peers"].keys():
		var p: Dictionary = room["peers"][pid]
		if p["is_bot"]:
			continue
		if pid == room["monster_id"]:
			_send_round_spawn(pid, GameConstants.ROLE_DEER, GameConstants.DEER_SPAWN_POS, GameConstants.DEER_HEADSTART_FREEZE)
			_send_banner_to_peer(pid, "YOU ARE THE DEER!  Hunting starts in 5s...", 4.5, Color(1.0, 0.30, 0.18))
		else:
			var ang: float = float(survivor_i) / maxf(1.0, float(room["total_survivors"])) * TAU
			var rad: float = 1.6 if room["total_survivors"] > 4 else 0.9
			var sp := GameConstants.SURVIVOR_SPAWN_CENTER + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
			survivor_i += 1
			_send_round_spawn(pid, GameConstants.ROLE_SURVIVOR, sp, 0.0)
			_send_banner_to_peer(pid, "RUN! Survive the Ominous Deer until sunrise!", 4.5, Color(0.65, 1.0, 0.80))

	room["state_dirty"] = true
	_send_room_state(room)

func _handle_roar(peer_id: int, origin: Vector3) -> void:
	var room: Dictionary = _room_of(peer_id)
	if room.is_empty() or room["phase"] != GameConstants.PHASE_HUNT:
		return
	if peer_id != room["monster_id"]:
		return
	var p: Dictionary = room["peers"][peer_id]
	var now_s: float = Time.get_ticks_msec() / 1000.0
	if now_s - float(p["last_roar_t"]) < GameConstants.ROAR_COOLDOWN - 0.5:
		return
	p["last_roar_t"] = now_s

	# Freeze nearby survivor bots & notify real peers in room!
	for bid in room["bots"].keys():
		var b: PracticeBot = room["bots"][bid]
		if b.role == GameConstants.ROLE_SURVIVOR:
			var d: float = Vector2(b.pos.x - origin.x, b.pos.z - origin.z).length()
			if d < GameConstants.ROAR_FREEZE_RADIUS:
				b.state = 2
				b.state_t = GameConstants.ROAR_FREEZE_DURATION
			elif d < GameConstants.ROAR_ALERT_RADIUS:
				b.state = 1

	for pid in room["peers"].keys():
		if room["peers"][pid]["is_bot"]:
			continue
		var target_p: Dictionary = room["peers"][pid]
		var target_pos: Vector3 = target_p["pose"]["hp"]
		var froze: bool = (pid != peer_id and target_p["role"] == GameConstants.ROLE_SURVIVOR and Vector2(target_pos.x - origin.x, target_pos.z - origin.z).length() < GameConstants.ROAR_FREEZE_RADIUS)
		if pid == 1 and mode == Mode.HOST:
			roar_event_received.emit(origin, peer_id, froze)
		else:
			rpc_roar_event.rpc_id(pid, origin, peer_id, froze)

func _handle_tag(attacker_id: int, target_id: int) -> void:
	var room: Dictionary = _room_of(attacker_id)
	if room.is_empty() or room["phase"] != GameConstants.PHASE_HUNT:
		return
	if not room["peers"].has(target_id):
		return
	var atk: Dictionary = room["peers"][attacker_id]
	var tgt: Dictionary = room["peers"][target_id]
	if atk["role"] != GameConstants.ROLE_DEER and atk["role"] != GameConstants.ROLE_MINION:
		return
	if tgt["role"] != GameConstants.ROLE_SURVIVOR:
		return

	# Authoritative distance check with latency leeway for Meta Quest Wi-Fi
	var dist: float = (atk["pose"]["hp"] - tgt["pose"]["hp"]).length()
	if dist > GameConstants.SERVER_TAG_MAX_DIST:
		return

	_infect_target(room, target_id)

func _infect_target(room: Dictionary, target_id: int) -> void:
	var tgt: Dictionary = room["peers"][target_id]
	if tgt["role"] != GameConstants.ROLE_SURVIVOR:
		return
	tgt["role"] = GameConstants.ROLE_MINION
	if tgt["is_bot"]:
		(room["bots"][target_id] as PracticeBot).role = GameConstants.ROLE_MINION
	room["caught"] += 1
	var left: int = maxi(0, room["total_survivors"] - room["caught"])
	var t_pos: Vector3 = tgt["pose"]["hp"]

	for pid in room["peers"].keys():
		if room["peers"][pid]["is_bot"]:
			continue
		if pid == 1 and mode == Mode.HOST:
			tag_event_received.emit(target_id, t_pos, room["caught"], left)
		else:
			rpc_tag_event.rpc_id(pid, target_id, t_pos, room["caught"], left)

	room["state_dirty"] = true
	_send_room_state(room)
	_check_hunt_victory(room)

func _check_hunt_victory(room: Dictionary) -> void:
	var alive: int = 0
	for pid in room["peers"].keys():
		if room["peers"][pid]["role"] == GameConstants.ROLE_SURVIVOR:
			alive += 1
	if alive == 0:
		_end_round(room, true, "THE DEER CAUGHT EVERY MONKEY!")

func _end_round(room: Dictionary, deer_won: bool, msg: String) -> void:
	room["phase"] = GameConstants.PHASE_POST_ROUND
	room["time_left"] = GameConstants.POST_ROUND_DURATION
	_broadcast_banner(room, msg, 6.5, Color(1.0, 0.30, 0.18) if deer_won else Color(1.0, 0.88, 0.48))
	room["state_dirty"] = true
	_send_room_state(room)

func _return_to_lobby(room: Dictionary) -> void:
	room["phase"] = GameConstants.PHASE_LOBBY
	room["monster_id"] = 0
	room["caught"] = 0
	for pid in room["peers"].keys():
		room["peers"][pid]["role"] = GameConstants.ROLE_SURVIVOR
		if room["peers"][pid]["is_bot"]:
			(room["bots"][pid] as PracticeBot).role = GameConstants.ROLE_SURVIVOR
			(room["bots"][pid] as PracticeBot).state = 0
		elif pid == 1 and mode == Mode.HOST:
			round_spawn_received.emit(GameConstants.ROLE_SURVIVOR, GameConstants.SURVIVOR_SPAWN_CENTER, 0.0)
		else:
			rpc_round_spawn.rpc_id(pid, GameConstants.ROLE_SURVIVOR, GameConstants.SURVIVOR_SPAWN_CENTER, 0.0)
	room["state_dirty"] = true
	_send_room_state(room)

func _tick_room(room: Dictionary, delta: float) -> void:
	if room["phase"] == GameConstants.PHASE_COUNTDOWN:
		room["time_left"] -= delta
		if room["time_left"] <= 0.0:
			_begin_hunt(room)
	elif room["phase"] == GameConstants.PHASE_HUNT:
		room["time_left"] -= delta
		room["headstart_t"] = maxf(0.0, room["headstart_t"] - delta)
		_tick_bots(room, delta)
		if room["time_left"] <= 0.0:
			room["time_left"] = 0.0
			_end_round(room, false, "SUNRISE! The monkeys survived!")
	elif room["phase"] == GameConstants.PHASE_POST_ROUND:
		room["time_left"] -= delta
		if room["time_left"] <= 0.0:
			_return_to_lobby(room)

	room["state_sync_t"] += delta
	if room["state_dirty"] or room["state_sync_t"] >= 0.5:
		room["state_dirty"] = false
		room["state_sync_t"] = 0.0
		_send_room_state(room)

func _tick_bots(room: Dictionary, delta: float) -> void:
	if room["bots"].is_empty():
		return
	var has_deer: bool = room["peers"].has(room["monster_id"])
	var deer_pos: Vector3 = room["peers"][room["monster_id"]]["pose"]["hp"] if has_deer else Vector3(999, 0, 999)
	var surv_positions: Array = []
	for pid in room["peers"].keys():
		if room["peers"][pid]["role"] == GameConstants.ROLE_SURVIVOR:
			surv_positions.append(room["peers"][pid]["pose"]["hp"])

	for bid in room["bots"].keys():
		var bot: PracticeBot = room["bots"][bid]
		bot.step_ai(delta, deer_pos, has_deer, surv_positions, room["phase"], room["caught"])
		room["peers"][bid]["pose"] = bot.get_pose_payload()
		# Minion bots can tag nearby living survivor monkeys too!
		if bot.role == GameConstants.ROLE_MINION and room["phase"] == GameConstants.PHASE_HUNT:
			for pid in room["peers"].keys():
				var p: Dictionary = room["peers"][pid]
				if p["role"] == GameConstants.ROLE_SURVIVOR:
					if (p["pose"]["hp"] - bot.pos).length() < 0.72:
						_infect_target(room, pid)

func _handle_pose(peer_id: int, pose: Dictionary) -> void:
	var room: Dictionary = _room_of(peer_id)
	if room.is_empty():
		return
	if pose.has("hp"):
		room["peers"][peer_id]["pose"] = pose

func _room_of(peer_id: int) -> Dictionary:
	if not _peer_to_room.has(peer_id):
		return {}
	var code: String = _peer_to_room[peer_id]
	return _rooms.get(code, {})

func _send_room_state(room: Dictionary) -> void:
	var roster: Array = []
	for pid in room["peers"].keys():
		var p: Dictionary = room["peers"][pid]
		roster.append({"id": p["id"], "name": p["name"], "fur": p["fur"], "role": p["role"], "is_bot": p["is_bot"]})
	var state := {
		"room": room["code"],
		"phase": room["phase"],
		"time_left": room["time_left"],
		"monster_id": room["monster_id"],
		"host_id": room["host_id"],
		"caught": room["caught"],
		"total_survivors": room["total_survivors"],
		"roster": roster
	}
	for pid in room["peers"].keys():
		if room["peers"][pid]["is_bot"]:
			continue
		if pid == 1 and mode == Mode.HOST:
			current_state = state
			room_state_updated.emit(state)
		else:
			rpc_room_state.rpc_id(pid, state)

func _broadcast_pose_snapshot(room: Dictionary) -> void:
	var entries: Array = []
	for pid in room["peers"].keys():
		var p: Dictionary = room["peers"][pid]
		var ps: Dictionary = p["pose"]
		entries.append([pid, ps["hp"], ps["hr"], ps["lhp"], ps["lhr"], ps["rhp"], ps["rhr"], ps["yaw"], ps["flags"]])
	for pid in room["peers"].keys():
		if room["peers"][pid]["is_bot"]:
			continue
		if pid == 1 and mode == Mode.HOST:
			pose_snapshot_received.emit(entries)
		else:
			rpc_pose_snapshot.rpc_id(pid, entries)

func _broadcast_banner(room: Dictionary, msg: String, dur: float, col: Color) -> void:
	for pid in room["peers"].keys():
		if room["peers"][pid]["is_bot"]:
			continue
		_send_banner_to_peer(pid, msg, dur, col)

func _send_banner_to_peer(pid: int, msg: String, dur: float, col: Color) -> void:
	if pid == 1 and mode == Mode.HOST:
		banner_received.emit(msg, dur, col)
	else:
		rpc_banner.rpc_id(pid, msg, dur, col)

func _send_round_spawn(pid: int, role: int, sp: Vector3, freeze_t: float) -> void:
	if pid == 1 and mode == Mode.HOST:
		round_spawn_received.emit(role, sp, freeze_t)
	else:
		rpc_round_spawn.rpc_id(pid, role, sp, freeze_t)

func _default_pose(pos: Vector3) -> Dictionary:
	return {
		"hp": pos + Vector3(0.0, GameConstants.MONKEY_EYE_H_VR, 0.0),
		"hr": Vector3.ZERO,
		"lhp": pos + Vector3(-0.3, 0.5, -0.35),
		"lhr": Vector3.ZERO,
		"rhp": pos + Vector3(0.3, 0.5, -0.35),
		"rhr": Vector3.ZERO,
		"yaw": 0.0,
		"flags": 0
	}

# --- RPC Endpoints ---
@rpc("any_peer", "reliable")
func rpc_join_room(room_code: String, p_name: String, fur_idx: int) -> void:
	if is_server():
		_handle_join_room(multiplayer.get_remote_sender_id(), room_code, p_name, fur_idx)

@rpc("any_peer", "reliable")
func rpc_set_profile(p_name: String, fur_idx: int) -> void:
	if is_server():
		_handle_set_profile(multiplayer.get_remote_sender_id(), p_name, fur_idx)

@rpc("any_peer", "reliable")
func rpc_request_start_round() -> void:
	if is_server():
		_handle_start_round(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func rpc_request_roar(origin: Vector3) -> void:
	if is_server():
		_handle_roar(multiplayer.get_remote_sender_id(), origin)

@rpc("any_peer", "reliable")
func rpc_request_tag(target_id: int) -> void:
	if is_server():
		_handle_tag(multiplayer.get_remote_sender_id(), target_id)

@rpc("any_peer", "reliable")
func rpc_bot_command(action: String) -> void:
	if is_server():
		_handle_bots(multiplayer.get_remote_sender_id(), action)

@rpc("any_peer", "unreliable_ordered")
func rpc_send_pose(pose: Dictionary) -> void:
	if is_server():
		_handle_pose(multiplayer.get_remote_sender_id(), pose)

@rpc("authority", "reliable")
func rpc_room_state(state: Dictionary) -> void:
	current_state = state
	room_state_updated.emit(state)

@rpc("authority", "unreliable_ordered")
func rpc_pose_snapshot(entries: Array) -> void:
	pose_snapshot_received.emit(entries)

@rpc("authority", "reliable")
func rpc_banner(msg: String, duration: float, col: Color) -> void:
	banner_received.emit(msg, duration, col)

@rpc("authority", "reliable")
func rpc_roar_event(origin: Vector3, caster_id: int, froze_local: bool) -> void:
	roar_event_received.emit(origin, caster_id, froze_local)

@rpc("authority", "reliable")
func rpc_tag_event(target_id: int, target_pos: Vector3, new_caught: int, survivors_left: int) -> void:
	tag_event_received.emit(target_id, target_pos, new_caught, survivors_left)

@rpc("authority", "reliable")
func rpc_round_spawn(role: int, spawn_pos: Vector3, headstart_freeze: float) -> void:
	round_spawn_received.emit(role, spawn_pos, headstart_freeze)

@rpc("authority", "reliable")
func rpc_join_rejected(reason: String) -> void:
	leave_network()
	connection_status_changed.emit(reason, false)
	banner_received.emit(reason, 4.0, Color(1.0, 0.35, 0.25))
