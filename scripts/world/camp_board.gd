class_name CampBoard
extends Node3D

# Interactive Gorilla Tag-style diegetic camp computer / lobby board in the spawn clearing.
# Works seamlessly with Meta Quest VR pointer ray (Layer 3 Area3D) AND desktop mouse raycast clicks!

signal action_triggered(action_name: String)

const BOARD_W: float = 2.85
const BOARD_H: float = 1.78
const PX_W: int = 1024
const PX_H: int = 640

var viewport: SubViewport
var lbl_status: Label
var lbl_room: Label
var lbl_ip: Label
var lbl_fur: Label
var lbl_turn: Label
var lbl_preview: Label
var lbl_roster_title: Label
var roster_grid: GridContainer
var btn_areas: Dictionary = {} # action_name -> {rect_px: Rect2, mesh: MeshInstance3D, col_normal: Color, col_hover: Color, label: String}
var _ui_body: StaticBody3D
var _hovered: String = ""

func _ready() -> void:
	_build_frame()
	_build_screen_ui()
	_build_button_colliders()

func _build_frame() -> void:
	# Rustic wooden signpost holding the diegetic camp lobby board
	var mb := MeshUtils.new()
	var wood := Color(0.32, 0.20, 0.12)
	var trim := Color(0.20, 0.13, 0.08)
	mb.box(Vector3(-1.38, -0.45, -0.06), Vector3(0.16, 2.45, 0.16), wood)
	mb.box(Vector3(1.38, -0.45, -0.06), Vector3(0.16, 2.45, 0.16), wood)
	mb.box(Vector3(0.0, 0.0, -0.07), Vector3(BOARD_W + 0.24, BOARD_H + 0.22, 0.09), trim)
	mb.box(Vector3(0.0, BOARD_H * 0.5 + 0.12, -0.02), Vector3(BOARD_W + 0.34, 0.10, 0.22), wood)
	var frame := MeshInstance3D.new()
	frame.mesh = mb.commit(null, MeshUtils.make_vc_material(false, false, false, 0.92))
	add_child(frame)

	# Warm lantern glowing softly above the board so it's readable across camp
	var lamp := MeshInstance3D.new()
	lamp.mesh = MeshUtils.new().box(Vector3(0.0, BOARD_H * 0.5 + 0.28, 0.10), Vector3(0.22, 0.18, 0.22), Color(1.0, 0.80, 0.36)).commit(null, MeshUtils.make_vc_material(true))
	add_child(lamp)
	var ol := OmniLight3D.new()
	ol.position = Vector3(0.0, BOARD_H * 0.5 + 0.22, 0.85)
	ol.light_color = Color(1.0, 0.78, 0.44)
	ol.light_energy = 1.15
	ol.omni_range = 6.5
	ol.shadow_enabled = false
	add_child(ol)

func _build_screen_ui() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(PX_W, PX_H)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.disable_3d = true
	add_child(viewport)

	var root := Control.new()
	root.size = Vector2(PX_W, PX_H)
	viewport.add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.048, 0.105, 1.0)
	bg.size = Vector2(PX_W, PX_H)
	root.add_child(bg)

	var border := Panel.new()
	border.position = Vector2(6, 6)
	border.size = Vector2(PX_W - 12, PX_H - 12)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0, 0, 0, 0)
	bs.border_color = Color(0.86, 0.34, 0.16)
	bs.set_border_width_all(6)
	bs.set_corner_radius_all(18)
	border.add_theme_stylebox_override("panel", bs)
	root.add_child(border)

	# Header
	var title := _add_lbl(root, Vector2(24, 16), Vector2(PX_W - 48, 52), "GRUESOME GORILLA  â€”  BE THE MONSTER (20P)", 34, Color(1.0, 0.86, 0.48), HORIZONTAL_ALIGNMENT_CENTER)
	title.name = "Title"
	lbl_status = _add_lbl(root, Vector2(24, 68), Vector2(PX_W - 48, 34), "MODE: OFFLINE PRACTICE  |  PRESS HOST OR JOIN FOR 20-PLAYER LOBBY", 20, Color(0.76, 0.84, 0.98), HORIZONTAL_ALIGNMENT_CENTER)

	# Info box left side
	lbl_room = _add_lbl(root, Vector2(36, 122), Vector2(440, 32), "ROOM: HOWL1", 24, Color(1.0, 0.72, 0.36), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_ip = _add_lbl(root, Vector2(36, 158), Vector2(440, 26), "SERVER: 127.0.0.1:7777  (Press Tab to edit on PC)", 17, Color(0.72, 0.74, 0.88), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_fur = _add_lbl(root, Vector2(36, 360), Vector2(440, 30), "MONKEY FUR: Bark", 22, Color(0.95, 0.95, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_turn = _add_lbl(root, Vector2(36, 456), Vector2(440, 28), "TURN: SNAP 30Â°", 20, Color(0.78, 0.92, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_preview = _add_lbl(root, Vector2(36, 540), Vector2(440, 28), "SOLO FORM: MONKEY", 20, Color(1.0, 0.62, 0.42), HORIZONTAL_ALIGNMENT_LEFT)

	# Right side: 20-player lobby roster
	var roster_bg := ColorRect.new()
	roster_bg.position = Vector2(516, 118)
	roster_bg.size = Vector2(476, 488)
	roster_bg.color = Color(0.08, 0.075, 0.145, 1.0)
	root.add_child(roster_bg)

	lbl_roster_title = _add_lbl(root, Vector2(530, 126), Vector2(448, 34), "LOBBY ROSTER  (1 / 20)", 22, Color(1.0, 0.86, 0.52), HORIZONTAL_ALIGNMENT_CENTER)
	roster_grid = GridContainer.new()
	roster_grid.columns = 2
	roster_grid.position = Vector2(530, 168)
	roster_grid.size = Vector2(448, 424)
	roster_grid.add_theme_constant_override("h_separation", 12)
	roster_grid.add_theme_constant_override("v_separation", 8)
	root.add_child(roster_grid)

	# Buttons (rendered cleanly as crisp 2D boxes inside SubViewport AND mapped to 3D Area3D colliders!)
	var defs: Array[Array] = [
		["host", Rect2(36, 198, 140, 56), "HOST 20P", Color(0.86, 0.36, 0.16)],
		["join", Rect2(188, 198, 140, 56), "JOIN", Color(0.20, 0.56, 0.82)],
		["leave", Rect2(340, 198, 140, 56), "LEAVE", Color(0.42, 0.24, 0.30)],

		["room_prev", Rect2(36, 268, 110, 52), "< ROOM", Color(0.28, 0.28, 0.42)],
		["room_next", Rect2(156, 268, 110, 52), "ROOM >", Color(0.28, 0.28, 0.42)],
		["start", Rect2(280, 268, 200, 52), "START ROUND", Color(0.24, 0.68, 0.38)],

		["fur_prev", Rect2(36, 396, 212, 46), "< FUR COLOR", Color(0.32, 0.24, 0.46)],
		["fur_next", Rect2(268, 396, 212, 46), "FUR COLOR >", Color(0.32, 0.24, 0.46)],

		["turn_toggle", Rect2(36, 488, 212, 44), "SNAP / SMOOTH", Color(0.22, 0.42, 0.42)],
		["bots_add", Rect2(268, 488, 102, 44), "+3 BOTS", Color(0.44, 0.36, 0.18)],
		["bots_clear", Rect2(380, 488, 100, 44), "CLR BOT", Color(0.44, 0.22, 0.22)],

		["role_preview", Rect2(36, 570, 444, 42), "SOLO PREVIEW: SWAP MONKEY / OMINOUS DEER", Color(0.58, 0.18, 0.16)]
	]

	for d in defs:
		var act: String = d[0]
		var rect: Rect2 = d[1]
		var text: String = d[2]
		var col: Color = d[3]
		var panel := Panel.new()
		panel.position = rect.position
		panel.size = rect.size
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.border_color = col.lightened(0.35)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(10)
		panel.add_theme_stylebox_override("panel", sb)
		root.add_child(panel)

		var l := Label.new()
		l.text = text
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 20 if rect.size.x > 160 else 18)
		l.add_theme_color_override("font_color", Color(0.98, 0.97, 1.0))
		panel.add_child(l)

		btn_areas[act] = {"rect": rect, "style": sb, "base_col": col}

	# 3D quad displaying the SubViewport
	var screen := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(BOARD_W, BOARD_H)
	screen.mesh = qm
	screen.position = Vector3(0.0, 0.0, 0.005)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = viewport.get_texture()
	screen.material_override = mat
	add_child(screen)

func _add_lbl(parent: Node, pos: Vector2, sz: Vector2, txt: String, font_sz: int, col: Color, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _build_button_colliders() -> void:
	_ui_body = StaticBody3D.new()
	_ui_body.name = "BoardUIColliders"
	_ui_body.collision_layer = GameConstants.LAYER_UI
	_ui_body.collision_mask = 0
	add_child(_ui_body)

	# Full backing box so raycasts always hit the panel cleanly, storing action lookup via metadata
	for act in btn_areas.keys():
		var rect: Rect2 = btn_areas[act]["rect"]
		var cx: float = ((rect.position.x + rect.size.x * 0.5) / float(PX_W) - 0.5) * BOARD_W
		var cy: float = (0.5 - (rect.position.y + rect.size.y * 0.5) / float(PX_H)) * BOARD_H
		var w: float = (rect.size.x / float(PX_W)) * BOARD_W
		var h: float = (rect.size.y / float(PX_H)) * BOARD_H
		var area := Area3D.new()
		area.collision_layer = GameConstants.LAYER_UI
		area.collision_mask = 0
		area.set_meta("board_action", act)
		area.position = Vector3(cx, cy, 0.025)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w, h, 0.06)
		cs.shape = box
		area.add_child(cs)
		_ui_body.add_child(area)

func set_hover(action_name: String) -> void:
	if action_name == _hovered:
		return
	if _hovered != "" and btn_areas.has(_hovered):
		var prev = btn_areas[_hovered]
		prev["style"].bg_color = prev["base_col"]
	_hovered = action_name
	if _hovered != "" and btn_areas.has(_hovered):
		var cur = btn_areas[_hovered]
		cur["style"].bg_color = cur["base_col"].lightened(0.26)

func trigger_action(action_name: String) -> void:
	if action_name != "" and btn_areas.has(action_name):
		action_triggered.emit(action_name)

func update_board(status_text: String, room_code: String, server_addr: String, fur_idx: int, smooth_turn: bool, preview_role: int, roster: Array) -> void:
	lbl_status.text = status_text
	lbl_room.text = "ROOM: %s" % room_code
	lbl_ip.text = "SERVER: %s   (Tab on PC edits IP/Name)" % server_addr
	lbl_fur.text = "MONKEY FUR: %s" % GameConstants.get_fur_name(fur_idx)
	lbl_fur.add_theme_color_override("font_color", GameConstants.get_fur_color(fur_idx).lightened(0.32))
	lbl_turn.text = "TURN: " + ("SMOOTH 95Â°/s" if smooth_turn else "SNAP 30Â°")
	lbl_preview.text = "SOLO PREVIEW: " + ("OMINOUS DEER" if preview_role == GameConstants.ROLE_DEER else "GORILLA MONKEY")
	lbl_roster_title.text = "LOBBY ROSTER  (%d / %d)" % [roster.size(), GameConstants.MAX_PLAYERS_PER_ROOM]

	for c in roster_grid.get_children():
		c.queue_free()
	var shown: int = mini(roster.size(), GameConstants.MAX_PLAYERS_PER_ROOM)
	for i in range(shown):
		var p: Dictionary = roster[i]
		var role: int = int(p.get("role", GameConstants.ROLE_SURVIVOR))
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(214, 34)
		row.add_theme_constant_override("separation", 8)

		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(18, 22)
		if role == GameConstants.ROLE_DEER:
			sw.color = GameConstants.DEER_EYE_GLOW
		elif role == GameConstants.ROLE_MINION:
			sw.color = GameConstants.MINION_EYE
		else:
			sw.color = GameConstants.get_fur_color(int(p.get("fur", 0)))
		row.add_child(sw)

		var tag: String = " [DEER]" if role == GameConstants.ROLE_DEER else (" [MIN]" if role == GameConstants.ROLE_MINION else "")
		var nm := Label.new()
		nm.text = str(p.get("name", "Monkey")).left(13) + tag
		nm.custom_minimum_size = Vector2(186, 28)
		nm.clip_text = true
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color(1.0, 0.42, 0.30) if role == GameConstants.ROLE_DEER else (Color(1.0, 0.72, 0.35) if role == GameConstants.ROLE_MINION else Color(0.92, 0.94, 1.0)))
		row.add_child(nm)
		roster_grid.add_child(row)
