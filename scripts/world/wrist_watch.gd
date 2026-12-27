class_name WristWatch
extends Node3D

# Diegetic left-wrist VR HUD matching Howl Hollow's wrist panel, upgraded for Be The Monster & 20-player lobbies.

var viewport: SubViewport
var panel_style: StyleBoxFlat
var lbl_role: Label
var lbl_stats: Label
var lbl_ability: Label
var lbl_room: Label
var _last_sig: String = ""

func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(512, 256)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.disable_3d = true
	add_child(viewport)

	var bg := PanelContainer.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.04, 0.11, 0.92)
	panel_style.border_color = Color(0.86, 0.42, 0.18, 1.0)
	panel_style.set_border_width_all(6)
	panel_style.set_corner_radius_all(28)
	panel_style.content_margin_left = 20
	panel_style.content_margin_right = 20
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 14
	bg.add_theme_stylebox_override("panel", panel_style)
	viewport.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 4)
	bg.add_child(vbox)

	lbl_role = _make_label(40, Color(1.0, 0.88, 0.56))
	lbl_stats = _make_label(34, Color(0.95, 0.94, 1.0))
	lbl_ability = _make_label(28, Color(1.0, 0.54, 0.24))
	lbl_room = _make_label(22, Color(0.68, 0.72, 0.88))
	vbox.add_child(lbl_role)
	vbox.add_child(lbl_stats)
	vbox.add_child(lbl_ability)
	vbox.add_child(lbl_room)

	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.19, 0.095)
	quad.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = viewport.get_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material_override = mat
	add_child(quad)

func _make_label(sz: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l

func update_status(role: int, alive_count: int, total_survivors: int, time_left: float, roar_cd: float, pounce_cd: float, room_code: String, player_count: int, phase: int, flashlight_on: bool) -> void:
	var sig := "%d|%d|%d|%d|%d|%d|%s|%d|%d|%d" % [role, alive_count, total_survivors, int(ceil(time_left)), int(ceil(roar_cd)), int(ceil(pounce_cd)), room_code, player_count, phase, int(flashlight_on)]
	if sig == _last_sig:
		return
	_last_sig = sig

	if role == GameConstants.ROLE_DEER:
		panel_style.border_color = Color(0.95, 0.22, 0.14)
		lbl_role.text = "YOU ARE THE DEER"
		lbl_role.add_theme_color_override("font_color", Color(1.0, 0.36, 0.22))
		var r_txt := ("Roar %ds" % int(ceil(roar_cd))) if roar_cd > 0.05 else "Roar READY"
		var p_txt := ("Lunge %ds" % int(ceil(pounce_cd))) if pounce_cd > 0.05 else "Lunge READY"
		lbl_ability.text = r_txt + "   |   " + p_txt
	elif role == GameConstants.ROLE_MINION:
		panel_style.border_color = Color(0.95, 0.56, 0.18)
		lbl_role.text = "CORRUPTED MINION"
		lbl_role.add_theme_color_override("font_color", Color(1.0, 0.65, 0.28))
		lbl_ability.text = "Hunt the remaining monkeys!"
	else:
		panel_style.border_color = Color(0.32, 0.78, 0.58)
		lbl_role.text = "MONKEY SURVIVOR"
		lbl_role.add_theme_color_override("font_color", Color(0.62, 1.0, 0.78))
		lbl_ability.text = "Light: " + ("ON" if flashlight_on else "OFF") + "  (Grip)"

	if phase == GameConstants.PHASE_HUNT:
		lbl_stats.text = "ALIVE %d/%d   SUNRISE %s" % [alive_count, maxi(1, total_survivors), GameConstants.format_clock(time_left)]
	elif phase == GameConstants.PHASE_COUNTDOWN:
		lbl_stats.text = "STARTING IN %ds" % int(ceil(time_left))
	elif phase == GameConstants.PHASE_POST_ROUND:
		lbl_stats.text = "ROUND OVER  (%ds)" % int(ceil(time_left))
	else:
		lbl_stats.text = "LOBBY  %d/%d PLAYERS" % [player_count, GameConstants.MAX_PLAYERS_PER_ROOM]

	lbl_room.text = "ROOM %s   â€¢   %d/20" % [room_code, player_count]
