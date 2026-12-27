class_name GameConstants
extends RefCounted

# --- Arena & Spawn ---
const ARENA_RADIUS: float = 28.0
const SURVIVOR_SPAWN_CENTER: Vector3 = Vector3(0.0, 0.0, 12.2)
const DEER_SPAWN_POS: Vector3 = Vector3(-3.0, 0.0, -15.5)
const LOBBY_BOARD_POS: Vector3 = Vector3(0.0, 1.48, 8.2)
const SIGN_PANEL_POS: Vector3 = Vector3(0.0, 3.05, 8.2)

# --- Networking & Lobby ---
const MAX_PLAYERS_PER_ROOM: int = 20
const DEFAULT_PORT: int = 7777
const DEFAULT_ROOM_CODE: String = "HOWL1"
const ROOM_PRESETS: Array[String] = ["HOWL1", "HOWL2", "DEER9", "DARK7", "PINE4", "CAMP8"]
const NET_TICK_INTERVAL: float = 0.05 # 20 Hz pose updates
const MAX_SERVER_PEERS: int = 64
const SERVER_TAG_MAX_DIST: float = 3.8 # generous tolerance for VR latency

# --- Collision Layers (bitmasks) ---
const LAYER_WORLD: int = 1
const LAYER_UI: int = 4 # bit 3 (value 4)

# --- Roles ---
const ROLE_SURVIVOR: int = 0
const ROLE_DEER: int = 1
const ROLE_MINION: int = 2

# --- Round Phases ---
const PHASE_LOBBY: int = 0
const PHASE_COUNTDOWN: int = 1
const PHASE_HUNT: int = 2
const PHASE_POST_ROUND: int = 3

# --- Round Timers ---
const COUNTDOWN_DURATION: float = 5.0
const ROUND_DURATION: float = 180.0
const DEER_HEADSTART_FREEZE: float = 5.0
const POST_ROUND_DURATION: float = 8.0

# --- Pose Flags ---
const FLAG_GROUNDED: int = 1
const FLAG_ROARING: int = 2
const FLAG_FROZEN: int = 4
const FLAG_POUNCING: int = 8
const FLAG_FLASHLIGHT: int = 16

# --- GorillaLocomotion Tuning (Survivor Monkey vs Ominous Deer vs Minion) ---
const HAND_RADIUS: float = 0.068
const HISTORY_WINDOW: float = 0.105
const FLING_MIN_SPEED: float = 0.38
const GRAVITY: float = 9.8

const MONKEY_ARM_SCALE: float = 1.24
const MONKEY_MAX_ARM_REACH: float = 1.55
const MONKEY_BOOST: float = 1.18
const MONKEY_MAX_FLING: float = 7.2
const MONKEY_EYE_H_VR: float = 0.88
const MONKEY_EYE_H_FLAT: float = 0.96
const MONKEY_FLAT_SPEED: float = 4.2
const MONKEY_FLAT_SPRINT: float = 5.6

const DEER_ARM_SCALE: float = 1.48
const DEER_MAX_ARM_REACH: float = 1.85
const DEER_BOOST: float = 1.22
const DEER_MAX_FLING: float = 8.1
const DEER_EYE_H_VR: float = 1.62
const DEER_EYE_H_FLAT: float = 1.72
const DEER_FLAT_SPEED: float = 4.6
const DEER_FLAT_SPRINT: float = 6.2

const MINION_ARM_SCALE: float = 1.28
const MINION_MAX_ARM_REACH: float = 1.62
const MINION_BOOST: float = 1.19
const MINION_MAX_FLING: float = 7.5
const MINION_EYE_H_VR: float = 0.92
const MINION_EYE_H_FLAT: float = 1.00

# --- Abilities ---
const ROAR_COOLDOWN: float = 7.0
const ROAR_FREEZE_RADIUS: float = 8.5
const ROAR_ALERT_RADIUS: float = 16.5
const ROAR_FREEZE_DURATION: float = 2.0
const POUNCE_COOLDOWN: float = 4.5
const POUNCE_SPEED: float = 7.8
const POUNCE_UP: float = 3.2
const TAG_HAND_REACH: float = 0.38
const TAG_BODY_REACH: float = 0.72
const MINION_HAND_REACH: float = 0.32
const MINION_BODY_REACH: float = 0.56

# --- Original Howl Hollow camper starting spots (reused for practice bots!) ---
const BOT_SPOTS: Array[Vector2] = [
	Vector2(-2.8, -1.2),
	Vector2(2.9, -1.4),
	Vector2(-8.0, 0.0),
	Vector2(8.0, -2.0),
	Vector2(-4.5, -11.0),
	Vector2(5.0, -13.0)
]

# --- 12 Iconic Gorilla Tag Fur Colors ---
const FUR_COLORS: Array[Dictionary] = [
	{"name": "Bark", "col": Color(0.45, 0.28, 0.16)},
	{"name": "Crimson", "col": Color(0.76, 0.18, 0.20)},
	{"name": "Cobalt", "col": Color(0.18, 0.42, 0.85)},
	{"name": "Moss", "col": Color(0.22, 0.58, 0.28)},
	{"name": "Mango", "col": Color(0.92, 0.52, 0.16)},
	{"name": "Grape", "col": Color(0.55, 0.30, 0.78)},
	{"name": "Snow", "col": Color(0.86, 0.88, 0.92)},
	{"name": "Slate", "col": Color(0.26, 0.30, 0.36)},
	{"name": "Mint", "col": Color(0.32, 0.80, 0.68)},
	{"name": "Berry", "col": Color(0.86, 0.32, 0.58)},
	{"name": "Lemon", "col": Color(0.92, 0.82, 0.22)},
	{"name": "Obsidian", "col": Color(0.14, 0.13, 0.16)}
]

# --- Shared Palette ---
const SKIN_MUZZLE: Color = Color(0.82, 0.67, 0.52)
const PALM_RUBBER: Color = Color(0.20, 0.16, 0.14)
const DEER_HIDE: Color = Color(0.11, 0.095, 0.09)
const DEER_HIDE_DARK: Color = Color(0.055, 0.048, 0.05)
const DEER_BONE: Color = Color(0.76, 0.71, 0.61)
const DEER_ANTLER: Color = Color(0.22, 0.18, 0.14)
const DEER_ANTLER_TIP: Color = Color(0.56, 0.50, 0.40)
const DEER_HOOF: Color = Color(0.04, 0.04, 0.045)
const DEER_EYE_GLOW: Color = Color(1.0, 0.26, 0.08)
const DEER_MOSS: Color = Color(0.14, 0.22, 0.13)
const MINION_FUR: Color = Color(0.18, 0.14, 0.22)
const MINION_EYE: Color = Color(1.0, 0.56, 0.14)

static func get_fur_color(idx: int) -> Color:
	var n: int = FUR_COLORS.size()
	return FUR_COLORS[posmod(idx, n)]["col"]

static func get_fur_name(idx: int) -> String:
	var n: int = FUR_COLORS.size()
	return FUR_COLORS[posmod(idx, n)]["name"]

static func role_name(role: int) -> String:
	match role:
		ROLE_DEER:
			return "THE DEER"
		ROLE_MINION:
			return "MINION"
		_:
			return "SURVIVOR"

static func format_clock(secs: float) -> String:
	var s: int = maxi(0, int(ceil(secs)))
	return "%d:%02d" % [s / 60, s % 60]

static func sanitize_room_code(raw: String) -> String:
	var clean: String = raw.strip_edges().to_upper()
	var out: String = ""
	for i in range(clean.length()):
		var ch: String = clean[i]
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			out += ch
			if out.length() >= 8:
				break
	return out if out.length() > 0 else DEFAULT_ROOM_CODE

static func sanitize_player_name(raw: String, fallback: String = "Monkey") -> String:
	var clean: String = raw.strip_edges()
	if clean.is_empty():
		return fallback
	return clean.left(16)
