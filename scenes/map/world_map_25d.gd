class_name WorldMap25D
extends Node2D

signal country_selected(country_id: String)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const CartographicCameraScript = preload("res://scenes/map/cartographic_camera_2d.gd")
const UnitMiniatures3DScript = preload("res://scenes/map/unit_miniatures_3d.gd")
const CartographicShader = preload("res://scenes/map/map_cartographic.gdshader")

const BASE_TEX_PATH: String = "res://assets/map/world_base.png"
const ID_TEX_PATH: String = "res://assets/map/world_id_map.png"
const BORDER_TEX_PATH: String = "res://assets/map/world_borders.png"
const ANCHORS_PATH: String = "res://assets/map/map_anchors.json"

const INDEX_TO_ID: Array[String] = ["", "bra", "deu", "ussr", "usa", "gbr", "che", "bol", "irn", "jpn"]

const LABEL_OFFSETS: Dictionary = {
	"gbr": Vector2(-28.0, -18.0),
	"deu": Vector2(18.0, -20.0),
	"che": Vector2(-14.0, 22.0),
	"bol": Vector2(-26.0, 12.0),
	"bra": Vector2(16.0, 0.0),
	"jpn": Vector2(12.0, -16.0)
}

var selected_country_id: String = ""

var _map_sprite: Sprite2D
var _shader_mat: ShaderMaterial
var _camera_2d: Camera2D
var _labels_root: Node2D
var _front_badges_root: Node2D
var _miniatures_layer: CanvasLayer
var _mini_viewport_container: SubViewportContainer
var _mini_subviewport: SubViewport
var _miniatures_3d: Node3D

var _id_image: Image
var _anchors: Dictionary = {}
var _country_labels: Dictionary = {}
var _pulse_time: float = 0.0


func _ready() -> void:
	_load_anchors_and_id_image()
	_setup_2d_cartography()
	_setup_3d_miniatures_overlay()


func on_viewport_resized(vp_sz: Vector2) -> void:
	if _camera_2d != null:
		_camera_2d.call("set_viewport_size_hint", vp_sz)


func get_camera_visible_map_rect() -> Rect2:
	if _camera_2d != null:
		return _camera_2d.call("get_visible_map_rect") as Rect2
	return Rect2(0.0, 0.0, 2048.0, 1024.0)


func get_camera_zoom() -> Vector2:
	return _camera_2d.zoom if _camera_2d != null else Vector2.ONE


func set_animation_speed_scale(mult: float) -> void:
	if _miniatures_3d != null:
		_miniatures_3d.call("set_animation_speed_scale", mult)


func _process(delta: float) -> void:
	_pulse_time += delta
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("pulse_phase", _pulse_time)

	if _camera_2d != null:
		var z: float = maxf(0.5, _camera_2d.zoom.x)
		var inv_scale: float = 1.0 / clampf(z / 1.65, 0.85, 2.0)
		for cid: String in _country_labels.keys():
			var holder: Node2D = _country_labels[cid] as Node2D
			holder.scale = Vector2(inv_scale, inv_scale)
			var sub_lbl: Label = holder.get_node_or_null("SubTag") as Label
			if sub_lbl != null:
				sub_lbl.visible = (z >= 2.20 or cid == selected_country_id)

		for badge: Node in _front_badges_root.get_children():
			if badge is Node2D:
				(badge as Node2D).scale = Vector2(inv_scale, inv_scale)

		if _miniatures_3d != null and _mini_subviewport != null:
			var vp_sz: Vector2 = _camera_2d.call("get_effective_viewport_size") as Vector2
			if _mini_subviewport.size != Vector2i(maxi(2, int(vp_sz.x)), maxi(2, int(vp_sz.y))):
				_mini_subviewport.size = Vector2i(maxi(2, int(vp_sz.x)), maxi(2, int(vp_sz.y)))
			_miniatures_3d.call("sync_with_2d_camera", _camera_2d.position, z, vp_sz)


func _load_anchors_and_id_image() -> void:
	if FileAccess.file_exists(ANCHORS_PATH):
		var f: FileAccess = FileAccess.open(ANCHORS_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				_anchors = ((parsed as Dictionary).get("countries", {}) as Dictionary).duplicate(true)

	if ResourceLoader.exists(ID_TEX_PATH):
		var id_tex: Texture2D = load(ID_TEX_PATH) as Texture2D
		if id_tex != null:
			_id_image = id_tex.get_image()
			if _id_image != null and _id_image.is_compressed():
				_id_image.decompress()
	if _id_image == null and FileAccess.file_exists(ProjectSettings.globalize_path(ID_TEX_PATH)):
		var fallback_img: Image = Image.new()
		if fallback_img.load(ProjectSettings.globalize_path(ID_TEX_PATH)) == OK:
			_id_image = fallback_img


func _setup_2d_cartography() -> void:
	_map_sprite = Sprite2D.new()
	_map_sprite.centered = false
	_map_sprite.position = Vector2.ZERO
	_map_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(BASE_TEX_PATH):
		var btex: Texture2D = load(BASE_TEX_PATH) as Texture2D
		_map_sprite.texture = btex
		if btex != null and btex.get_width() > 0 and btex.get_height() > 0:
			# Preserve exact 2:1 cartographic aspect ratio (4096x2048 -> 2048x1024 logical world)
			_map_sprite.scale = Vector2(2048.0 / float(btex.get_width()), 1024.0 / float(btex.get_height()))

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = CartographicShader
	if ResourceLoader.exists(ID_TEX_PATH):
		_shader_mat.set_shader_parameter("id_tex", load(ID_TEX_PATH))
	if ResourceLoader.exists(BORDER_TEX_PATH):
		_shader_mat.set_shader_parameter("border_tex", load(BORDER_TEX_PATH))
	_shader_mat.set_shader_parameter("accent_color", HollowayThemeScript.ACCENT_PRIMARY)
	_shader_mat.set_shader_parameter("danger_color", HollowayThemeScript.STATUS_DANGER)
	_map_sprite.material = _shader_mat
	add_child(_map_sprite)

	_labels_root = Node2D.new()
	_labels_root.name = "LabelsRoot"
	add_child(_labels_root)

	_front_badges_root = Node2D.new()
	_front_badges_root.name = "FrontBadgesRoot"
	add_child(_front_badges_root)

	_camera_2d = CartographicCameraScript.new()
	_camera_2d.map_tapped.connect(_on_map_pixel_tapped)
	add_child(_camera_2d)


func _setup_3d_miniatures_overlay() -> void:
	_miniatures_layer = CanvasLayer.new()
	_miniatures_layer.layer = 2
	add_child(_miniatures_layer)

	_mini_viewport_container = SubViewportContainer.new()
	_mini_viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mini_viewport_container.stretch = true
	_mini_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_miniatures_layer.add_child(_mini_viewport_container)

	_mini_subviewport = SubViewport.new()
	_mini_subviewport.own_world_3d = true
	_mini_subviewport.transparent_bg = true
	_mini_subviewport.handle_input_locally = false
	_mini_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_mini_viewport_container.add_child(_mini_subviewport)

	_miniatures_3d = UnitMiniatures3DScript.new()
	_mini_subviewport.add_child(_miniatures_3d)


func populate_countries(catalog: RefCounted, state: RefCounted) -> void:
	for child: Node in _labels_root.get_children():
		_labels_root.remove_child(child)
		child.queue_free()
	_country_labels.clear()

	var disp_f: Font = HollowayThemeScript.get_font_display(state.era if state != null else 1)

	for c_var: Variant in catalog.countries:
		var c: Dictionary = c_var as Dictionary
		var cid: String = str(c.get("id", ""))
		var px_pos: Vector2 = _get_country_pixel(cid)
		var offset: Vector2 = LABEL_OFFSETS.get(cid, Vector2.ZERO) as Vector2

		var holder: Node2D = Node2D.new()
		holder.position = px_pos + offset
		_labels_root.add_child(holder)
		_country_labels[cid] = holder

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.position = Vector2(-105.0, -24.0)
		vbox.custom_minimum_size = Vector2(210.0, 0.0)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 2)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(vbox)

		var name_lbl: Label = Label.new()
		name_lbl.name = "NameLabel"
		var is_player: bool = (cid == state.player_country_id)
		name_lbl.text = ("★ " if is_player else "") + str(c.get("name", cid.to_upper())).to_upper()
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_font_size_override("font_size", 25)
		name_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_HOVER if is_player else HollowayThemeScript.TEXT_PRIMARY)
		name_lbl.add_theme_color_override("font_outline_color", HollowayThemeScript.BG_OCEAN)
		name_lbl.add_theme_constant_override("outline_size", 8)
		if disp_f != null:
			name_lbl.add_theme_font_override("font", disp_f)
		vbox.add_child(name_lbl)

		var sub_lbl: Label = Label.new()
		sub_lbl.name = "SubTag"
		sub_lbl.text = _build_resource_tag(c)
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.add_theme_font_size_override("font_size", 22)
		sub_lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_SECONDARY)
		sub_lbl.add_theme_color_override("font_outline_color", HollowayThemeScript.BG_OCEAN)
		sub_lbl.add_theme_constant_override("outline_size", 6)
		vbox.add_child(sub_lbl)

	refresh_state(catalog, state)


func refresh_state(catalog: RefCounted, state: RefCounted) -> void:
	if state == null or _shader_mat == null:
		return

	var era_pal: Dictionary = HollowayThemeScript.get_era_palette(state.era)
	_shader_mat.set_shader_parameter("era_ocean_tint", era_pal["ocean_color"] as Color)
	_shader_mat.set_shader_parameter("era_light_tint", era_pal["light_color"] as Color)
	_shader_mat.set_shader_parameter("accent_color", era_pal["accent"] as Color)
	_shader_mat.set_shader_parameter("danger_color", HollowayThemeScript.STATUS_DANGER)

	var colors_arr: Array[Color] = []
	colors_arr.resize(10)
	colors_arr[0] = HollowayThemeScript.BG_SURFACE

	var conflict_mask: int = 0
	var active_fronts_by_opp: Dictionary = {}
	for f_var: Variant in state.fronts:
		var front: Dictionary = f_var as Dictionary
		if str(front.get("status", "")) == "active":
			var opp_id: String = str(front.get("opponent_country_id", ""))
			active_fronts_by_opp[opp_id] = front
			var opp_idx: int = INDEX_TO_ID.find(opp_id)
			if opp_idx > 0:
				conflict_mask |= (1 << opp_idx)

	for w_var: Variant in state.ai_wars:
		var aw: Dictionary = w_var as Dictionary
		if str(aw.get("status", "")) == "active":
			var a_idx: int = INDEX_TO_ID.find(str(aw.get("attacker_id", "")))
			var d_idx: int = INDEX_TO_ID.find(str(aw.get("defender_id", "")))
			if a_idx > 0:
				conflict_mask |= (1 << a_idx)
			if d_idx > 0:
				conflict_mask |= (1 << d_idx)

	for idx: int in range(1, 10):
		var cid: String = INDEX_TO_ID[idx]
		var is_player: bool = (cid == state.player_country_id)
		var bloc_id: String = state.player_bloc if is_player else str((state.ai_nations.get(cid, {}) as Dictionary).get("bloc", "non_aligned"))
		colors_arr[idx] = HollowayThemeScript.get_bloc_color(bloc_id)

	_shader_mat.set_shader_parameter("country_colors", colors_arr)
	_shader_mat.set_shader_parameter("player_index", maxi(0, INDEX_TO_ID.find(state.player_country_id)))
	_shader_mat.set_shader_parameter("selected_index", maxi(0, INDEX_TO_ID.find(selected_country_id)))
	_shader_mat.set_shader_parameter("conflict_mask", conflict_mask)

	for child: Node in _front_badges_root.get_children():
		_front_badges_root.remove_child(child)
		child.queue_free()

	var player_px: Vector2 = _get_country_pixel(state.player_country_id)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	for opp_id: String in active_fronts_by_opp.keys():
		var front: Dictionary = active_fronts_by_opp[opp_id] as Dictionary
		var opp_px: Vector2 = _get_country_pixel(opp_id)
		var mid_px: Vector2 = player_px.lerp(opp_px, 0.62)
		var prog: float = float(front.get("progress", 0.0))
		var divs: int = int(front.get("player_divisions_assigned", 0))
		var b_col: Color = HollowayThemeScript.STATUS_OK if prog >= 20.0 else (HollowayThemeScript.STATUS_WARN if prog >= -10.0 else HollowayThemeScript.STATUS_DANGER)

		var b_holder: Node2D = Node2D.new()
		b_holder.position = mid_px
		_front_badges_root.add_child(b_holder)

		var chip: PanelContainer = PanelContainer.new()
		chip.position = Vector2(-76.0, -20.0)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", HollowayThemeScript.make_chip(b_col, 0.36))
		b_holder.add_child(chip)

		var lbl: Label = Label.new()
		lbl.text = "⚔ %+.0f%% · %dD" % [prog, divs]
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_PRIMARY)
		if mono_f != null:
			lbl.add_theme_font_override("font", mono_f)
		chip.add_child(lbl)

	# Render autonomous AI-vs-AI War Badges right on the World Map!
	for w_var2: Variant in state.ai_wars:
		var aw2: Dictionary = w_var2 as Dictionary
		if str(aw2.get("status", "")) != "active":
			continue
		var att_id2: String = str(aw2.get("attacker_id", ""))
		var def_id2: String = str(aw2.get("defender_id", ""))
		var att_px2: Vector2 = _get_country_pixel(att_id2)
		var def_px2: Vector2 = _get_country_pixel(def_id2)
		var w_mid: Vector2 = att_px2.lerp(def_px2, 0.50)
		var w_prog: float = float(aw2.get("progress", 0.0))

		var w_holder: Node2D = Node2D.new()
		w_holder.position = w_mid
		_front_badges_root.add_child(w_holder)

		var w_chip: PanelContainer = PanelContainer.new()
		w_chip.position = Vector2(-92.0, -20.0)
		w_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w_chip.add_theme_stylebox_override("panel", HollowayThemeScript.make_chip(HollowayThemeScript.STATUS_WARN, 0.34))
		w_holder.add_child(w_chip)

		var w_lbl: Label = Label.new()
		w_lbl.text = "⚔ %s×%s %+.0f%%" % [att_id2.to_upper(), def_id2.to_upper(), w_prog]
		w_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w_lbl.add_theme_font_size_override("font_size", 22)
		w_lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_PRIMARY)
		if mono_f != null:
			w_lbl.add_theme_font_override("font", mono_f)
		w_chip.add_child(w_lbl)

	if _miniatures_3d != null:
		_miniatures_3d.call("rebuild_miniatures", state, catalog, _anchors)


func focus_country(_catalog: RefCounted, country_id: String, immediate: bool = false) -> void:
	selected_country_id = country_id
	if _camera_2d != null:
		var init_z: float = float(_camera_2d.call("get_dynamic_min_zoom")) * 1.05 if immediate else -1.0
		_camera_2d.call("focus_pixel", _get_country_pixel(country_id), init_z, immediate)


func zoom_camera(delta_dist: float) -> void:
	if _camera_2d != null:
		_camera_2d.call("step_zoom", delta_dist)


func handle_viewport_input(event: InputEvent, viewport_pos: Vector2) -> void:
	if _camera_2d != null:
		_camera_2d.call("handle_input", event, viewport_pos)


func pick_country_at_pixel(map_px: Vector2) -> String:
	if _id_image == null:
		return ""
	var ix: int = clampi(int(roundf(map_px.x)), 0, _id_image.get_width() - 1)
	var iy: int = clampi(int(roundf(map_px.y)), 0, _id_image.get_height() - 1)
	var col: Color = _id_image.get_pixel(ix, iy)
	if col.g > 0.5:
		var idx: int = int(floorf((col.r * 255.0 + 14.0) / 28.0))
		if idx >= 1 and idx < INDEX_TO_ID.size():
			return INDEX_TO_ID[idx]
	for radius: int in [3, 6]:
		for off: Vector2 in [Vector2(radius, 0), Vector2(-radius, 0), Vector2(0, radius), Vector2(0, -radius)]:
			var nx: int = clampi(ix + int(off.x), 0, _id_image.get_width() - 1)
			var ny: int = clampi(iy + int(off.y), 0, _id_image.get_height() - 1)
			var nc: Color = _id_image.get_pixel(nx, ny)
			if nc.g > 0.5:
				var nidx: int = int(floorf((nc.r * 255.0 + 14.0) / 28.0))
				if nidx >= 1 and nidx < INDEX_TO_ID.size():
					return INDEX_TO_ID[nidx]
	return ""


func _on_map_pixel_tapped(map_px: Vector2) -> void:
	var cid: String = pick_country_at_pixel(map_px)
	if not cid.is_empty():
		selected_country_id = cid
		country_selected.emit(cid)


func _get_country_pixel(country_id: String) -> Vector2:
	if _anchors.has(country_id):
		var px_d: Dictionary = (_anchors[country_id] as Dictionary).get("pixel", {}) as Dictionary
		return Vector2(float(px_d.get("x", 1024.0)), float(px_d.get("y", 512.0)))
	return Vector2(1024.0, 512.0)


static func _build_resource_tag(country: Dictionary) -> String:
	var res: Dictionary = country.get("resource_output", {}) as Dictionary
	var tags: Array[String] = []
	if float(res.get("oil", 0.0)) >= 14.0:
		tags.append("Petróleo++")
	if float(res.get("ore", 0.0)) >= 15.0:
		tags.append("Minério+")
	if float(res.get("food", 0.0)) >= 16.0:
		tags.append("Alim.+")
	if not bool(country.get("is_coastal", true)):
		tags.append("Sem Mar")
	if tags.is_empty():
		var stats: Dictionary = country.get("starting_stats", {}) as Dictionary
		tags.append("P&D+" if float(stats.get("research", 0.0)) >= 65.0 else "Industrial")
	return " · ".join(PackedStringArray(tags))
