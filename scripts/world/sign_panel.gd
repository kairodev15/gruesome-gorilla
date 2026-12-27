class_name SignPanel
extends MeshInstance3D

# Crisp diegetic 3D UI sign panel backed by a SubViewport (used for welcome sign & floating headset banners).

var viewport: SubViewport
var panel_bg: PanelContainer
var label_box: VBoxContainer
var _last_key: String = ""

func setup(world_w: float, world_h: float, px_w: int = 1024, px_h: int = 384, always_on_top: bool = false) -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(px_w, px_h)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.disable_3d = true
	add_child(viewport)

	panel_bg = PanelContainer.new()
	panel_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.13, 0.90)
	style.border_color = Color(0.82, 0.36, 0.16, 1.0)
	style.set_border_width_all(6)
	style.set_corner_radius_all(24)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel_bg.add_theme_stylebox_override("panel", style)
	viewport.add_child(panel_bg)

	label_box = VBoxContainer.new()
	label_box.alignment = BoxContainer.ALIGNMENT_CENTER
	label_box.add_theme_constant_override("separation", 6)
	panel_bg.add_child(label_box)

	var qm := QuadMesh.new()
	qm.size = Vector2(world_w, world_h)
	mesh = qm

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = viewport.get_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if always_on_top:
		mat.no_depth_test = true
		mat.render_priority = 20
	material_override = mat

func set_lines(lines: Array) -> void:
	# Each entry: [text: String, font_size: int, color: Color]
	var key: String = str(lines)
	if key == _last_key:
		return
	_last_key = key
	for c in label_box.get_children():
		c.queue_free()
	for entry in lines:
		var lbl := Label.new()
		lbl.text = str(entry[0])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", int(entry[1]))
		lbl.add_theme_color_override("font_color", entry[2])
		label_box.add_child(lbl)

func set_border_color(col: Color) -> void:
	if panel_bg == null:
		return
	var style: StyleBoxFlat = panel_bg.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.border_color = col
