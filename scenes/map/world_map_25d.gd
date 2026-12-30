class_name WorldMap25D
extends Node2D
## Mapa Estratégico 2.5D com Camada Cartográfica de Tela (Screen-Space CanvasLayer, layer = 4):
## - Nomes de países e tags de conflito/guerra renderizam ACIMA das miniaturas 3D (nunca ocultos!).
## - Fonte limpa Inter-Bold sem bordas escuras (outline_size = 0) sobre cápsulas escuras de alto contraste.
## - Solver 2D de anticolisão garante que tags de conflito (% conquista + mini-barra) tenham prioridade
##   máxima, nunca sobreponham nomes de países e fiquem sempre visíveis dentro da área útil da tela.

signal country_selected(country_id: String)
signal map_drag_started()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const LayoutKitScript = preload("res://scenes/ui/kit/layout_kit.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const MapTerrainTexturesScript = preload("res://scenes/map/map_terrain_textures.gd")
const CartographicCameraScript = preload("res://scenes/map/cartographic_camera_2d.gd")
const UnitMiniatures3DScript = preload("res://scenes/map/unit_miniatures_3d.gd")
const FrontProgressAnimatorScript = preload("res://scenes/map/front_progress_animator.gd")
const BattlefrontGeometryScript = preload("res://scenes/map/battlefront_geometry.gd")
const MapAtmosphereParticlesScript = preload("res://scenes/map/map_atmosphere_particles.gd")
const BaseArtLayerScript = preload("res://scenes/map/base_art_layer.gd")
const CartographicShader = preload("res://scenes/map/map_cartographic.gdshader")

const ID_TEX_PATH: String = "res://assets/map/world_id_map.png"
const REGION_FIELD_PATH: String = "res://assets/map/world_region_field.png"
const HITGRID_BIN_PATH: String = "res://assets/map/world_hitgrid.bin"
const ANCHORS_PATH: String = "res://assets/map/map_anchors.json"

const INDEX_TO_ID: Array[String] = ["", "bra", "deu", "ussr", "usa", "gbr", "che", "bol", "irn", "jpn"]

# Compact 128 KB country hit-grid (replaces 8.4 MB uncompressed 2048x1024 RGBA Image in CPU RAM -> -98% RAM!)
const ID_GRID_W: int = 512
const ID_GRID_H: int = 256

const LABEL_OFFSETS: Dictionary = {
	"gbr": Vector2(-28.0, -18.0),
	"deu": Vector2(18.0, -20.0),
	"che": Vector2(-14.0, 22.0),
	"bol": Vector2(-26.0, 12.0),
	"bra": Vector2(16.0, 0.0),
	"jpn": Vector2(12.0, -16.0)
}

var selected_country_id: String = ""

var _ocean_backdrop: ColorRect
var _map_sprite: Sprite2D
var _shader_mat: ShaderMaterial
var _atmo_particles: Node2D
var _camera_2d: Camera2D
var _miniatures_layer: CanvasLayer
var _mini_viewport_container: SubViewportContainer
var _mini_subviewport: SubViewport
var _miniatures_3d: Node3D

# Dedicated Top-Priority Screen-Space Overlay Layer (layer = 4 > miniatures layer = 2!)
var _overlay_layer: CanvasLayer
var _labels_root: Control
var _front_badges_root: Control

var _id_grid: PackedByteArray = PackedByteArray()
var _loaded_from_baked_hitgrid: bool = false
var _war_hulls: Dictionary = {}
var _war_colors: Array[Color] = []
var _anchors: Dictionary = {}
var _country_labels: Dictionary = {}
var _country_world_anchors: Dictionary = {}
var _conflict_entries: Array = []
var _front_anim: RefCounted = FrontProgressAnimatorScript.new()
var _front_meta: Array[Vector4] = []
var _front_slot_ids: Array[String] = []
var _ui_top_margin: float = 210.0
var _ui_bottom_margin: float = 420.0
var _pulse_time: float = 0.0
var _rendering_active: bool = true
var _last_cam_pos: Vector2 = Vector2.ZERO
var _last_cam_zoom: float = 1.0
var _base_art: Node2D
var _map_fx_quality: int = 0 # nível leve até o perfil do aparelho ser aplicado


func _ready() -> void:
	_load_anchors_and_compact_id_grid()
	_setup_2d_cartography()
	_setup_3d_miniatures_overlay()
	_setup_screen_space_labels_overlay()
	_sync_camera_dependent_overlays(_camera_2d.position, maxf(0.1, _camera_2d.zoom.x), _camera_2d.call("get_effective_viewport_size") as Vector2)


func get_id_grid_byte_size() -> int:
	return _id_grid.size()


func has_loaded_baked_hitgrid() -> bool:
	return _loaded_from_baked_hitgrid


func get_overlay_layer_index() -> int:
	return _overlay_layer.layer if _overlay_layer != null else 0


func get_miniatures_layer_index() -> int:
	return _miniatures_layer.layer if _miniatures_layer != null else 0


func get_conflict_badges() -> Array:
	var out: Array = []
	for e_v: Variant in _conflict_entries:
		var e: Dictionary = e_v as Dictionary
		if e.has("node") and is_instance_valid(e["node"] as Object):
			out.append(e["node"])
	return out


func is_camera_moving() -> bool:
	if _camera_2d == null:
		return false
	var moved: bool = _camera_2d.position.distance_squared_to(_last_cam_pos) > 0.04 or absf(_camera_2d.zoom.x - _last_cam_zoom) > 0.001
	_last_cam_pos = _camera_2d.position
	_last_cam_zoom = _camera_2d.zoom.x
	return moved


func reset_camera_input() -> void:
	if _camera_2d != null and _camera_2d.has_method("reset_input_state"):
		_camera_2d.call("reset_input_state")


func set_rendering_active(active: bool) -> void:
	if _rendering_active == active and _mini_subviewport != null:
		return
	_rendering_active = active
	set_process(active)
	if _camera_2d != null:
		_camera_2d.set_process(active)
	if _miniatures_3d != null:
		_miniatures_3d.set_process(active)
	if _atmo_particles != null and _atmo_particles.has_method("set_rendering_active"):
		_atmo_particles.call("set_rendering_active", active)
	if _mini_subviewport != null:
		_mini_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED


func apply_performance_specs(
	scale_val: float,
	msaa_val: int,
	secondary_shadows: bool,
	mini_stretch_shrink: int = 1,
	mini_fps_cap: int = 60,
	map_fx_quality: int = 1
) -> void:
	_apply_map_fx_quality(map_fx_quality)
	if _miniatures_3d != null:
		_miniatures_3d.call("set_secondary_shadows_enabled", secondary_shadows)
		if _miniatures_3d.has_method("set_animation_fps_cap"):
			_miniatures_3d.call("set_animation_fps_cap", mini_fps_cap)
	if _mini_viewport_container != null:
		_mini_viewport_container.stretch_shrink = clampi(mini_stretch_shrink, 1, 2)
	if _mini_subviewport != null and DisplayServer.get_name() != "headless":
		_mini_subviewport.scaling_3d_scale = scale_val
		_mini_subviewport.msaa_3d = msaa_val as Viewport.MSAA


func _apply_map_fx_quality(fx_quality: int) -> void:
	_map_fx_quality = clampi(fx_quality, 0, 2)
	if _shader_mat != null:
		MapTerrainTexturesScript.apply(_shader_mat, _map_fx_quality)


func apply_pacote_b_specs(specs: Dictionary) -> void:
	var fx_q: int = int(specs.get("map_fx_quality", _map_fx_quality))
	_apply_map_fx_quality(fx_q)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("near_noise_tex", load("res://assets/map/near_noise.png"))
		_shader_mat.set_shader_parameter("micro_noise_strength", 1.0 if bool(specs.get("map_micro_noise", false)) else 0.0)
		_shader_mat.set_shader_parameter("caustics_strength", 1.0 if bool(specs.get("map_caustics", false)) else 0.0)
		var scatter_on: bool = bool(specs.get("map_atmosphere_scatter", false))
		var scatter_val: float = (1.0 if fx_q >= 2 else 0.45) if scatter_on else 0.0
		_shader_mat.set_shader_parameter("scatter_strength", scatter_val)
		_shader_mat.set_shader_parameter("color_grade_strength", float(specs.get("map_color_grade_strength", 0.0)))
	if _atmo_particles != null and _atmo_particles.has_method("set_particles_cap"):
		_atmo_particles.call("set_particles_cap", int(specs.get("map_particles_cap", 0)))
	if _miniatures_3d != null and _miniatures_3d.has_method("set_3d_detail_high"):
		_miniatures_3d.call("set_3d_detail_high", bool(specs.get("map_3d_detail_high", true)))
	if _miniatures_3d != null and _miniatures_3d.has_method("set_performance_tier"):
		_miniatures_3d.call("set_performance_tier", str(specs.get("tier", "balanced")))
	if _mini_subviewport != null and DisplayServer.get_name() != "headless":
		_mini_subviewport.mesh_lod_threshold = float(specs.get("mesh_lod_threshold", 1.5))


func set_dynamic_3d_scale(scale_val: float) -> void:
	if _mini_subviewport != null and DisplayServer.get_name() != "headless":
		_mini_subviewport.scaling_3d_scale = scale_val


func get_atmosphere_stats() -> Dictionary:
	if _atmo_particles != null and _atmo_particles.has_method("get_stats"):
		return _atmo_particles.call("get_stats") as Dictionary
	return {}


func set_ui_pan_margins(top_px: float, bottom_px: float) -> void:
	_ui_top_margin = maxf(90.0, top_px)
	_ui_bottom_margin = maxf(180.0, bottom_px)
	if _camera_2d != null:
		_camera_2d.call("set_ui_pan_margins", top_px, bottom_px)
		_sync_camera_dependent_overlays(_camera_2d.position, maxf(0.1, _camera_2d.zoom.x), _camera_2d.call("get_effective_viewport_size") as Vector2)


func on_viewport_resized(vp_sz: Vector2) -> void:
	if _camera_2d != null:
		_camera_2d.call("set_viewport_size_hint", vp_sz)
		_sync_camera_dependent_overlays(_camera_2d.position, maxf(0.1, _camera_2d.zoom.x), vp_sz)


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
		if _front_anim.call("advance", delta):
			for i: int in range(mini(_front_slot_ids.size(), _front_meta.size())):
				_front_meta[i].z = float(_front_anim.call("get_shown", _front_slot_ids[i], _front_meta[i].z))
			_shader_mat.set_shader_parameter("active_war_meta", _front_meta)
			if _miniatures_3d != null:
				_miniatures_3d.call("set_front_progress", _front_anim.call("get_all_shown"))


## Atualização semanal leve: só o alvo do avanço muda, sem recriar etiquetas nem miniaturas.
func sync_front_targets(state: RefCounted) -> void:
	var targets: Dictionary = {}
	for slot_v: Variant in _collect_war_slots(state):
		var slot: Dictionary = slot_v as Dictionary
		targets[str(slot["id"])] = float(slot["prog"])
	_front_anim.call("sync_targets", targets, DisplayServer.get_name() == "headless")
	if _war_colors.is_empty():
		return
	var wars: Array = _build_story_wars(state)
	if _shader_mat != null and wars.slice(0, BattlefrontGeometryScript.MAX_WARS).map(func(w: Variant) -> String: return str((w as Dictionary)["id"])) == Array(_front_slot_ids):
		BattlefrontGeometryScript.apply_rates(_shader_mat, wars)
	if _miniatures_3d != null:
		_miniatures_3d.call("sync_battlefronts", wars, _id_grid, state.era, _collect_story_outcomes(state))


## Frentes do jogador primeiro, depois as guerras entre outras nações.
static func _collect_war_slots(state: RefCounted) -> Array:
	var war_slots: Array = []
	for f_v: Variant in state.fronts:
		var fr: Dictionary = f_v as Dictionary
		if str(fr.get("status", "")) == "active":
			var opp: String = str(fr.get("opponent_country_id", ""))
			war_slots.append({
				"id": "front|%s|%s" % [str(fr.get("id", "")), opp],
				"att": state.player_country_id,
				"tgt": opp,
				"prog": clampf(float(fr.get("progress", 0.0)) / 100.0, -1.0, 1.0),
				"focus": true,
				"offensive": bool(fr.get("offensive_launched", false))
			})
	for aw_v: Variant in state.ai_wars:
		var aw: Dictionary = aw_v as Dictionary
		if str(aw.get("status", "")) == "active":
			var att: String = str(aw.get("attacker_id", ""))
			var tgt: String = str(aw.get("defender_id", ""))
			war_slots.append({
				"id": "war|%s|%s|%s" % [str(aw.get("id", "")), att, tgt],
				"att": att,
				"tgt": tgt,
				"prog": clampf(float(aw.get("progress", 0.0)) / 100.0, -1.0, 1.0),
				"focus": false,
				"offensive": false
			})
	return war_slots


func _world_to_screen(world_px: Vector2, cam_pos: Vector2, cam_zoom: float, vp_sz: Vector2) -> Vector2:
	# Exact zero-lag analytical projection matching Camera2D (ANCHOR_MODE_DRAG_CENTER, zero rotation/offset)
	return (world_px - cam_pos) * cam_zoom + vp_sz * 0.5


func _sync_camera_dependent_overlays(cam_pos: Vector2, cam_zoom: float, vp_sz: Vector2) -> void:
	var z: float = maxf(0.1, cam_zoom)
	var eff_vp: Vector2 = vp_sz
	var vp_2d: Viewport = get_viewport()
	if vp_2d != null and DisplayServer.get_name() != "headless":
		var vr: Rect2 = vp_2d.get_visible_rect()
		if vr.size.x > 10.0 and vr.size.y > 10.0:
			eff_vp = vr.size

	# Safe screen band between TopHud/ResourceStrip and MapTab/BottomNav (leaves right margin for ForceSidebar!)
	var safe_left: float = 20.0
	var safe_right: float = maxf(safe_left + 120.0, eff_vp.x - 126.0)
	var safe_top: float = minf(_ui_top_margin + 12.0, eff_vp.y * 0.42)
	var safe_bottom: float = maxf(safe_top + 120.0, eff_vp.y - _ui_bottom_margin - 12.0)

	# 1. Position high-priority Conflict Tags FIRST (always on top, clamped inside safe map band for player wars!)
	var occupied_rects: Array[Rect2] = []
	for c_var: Variant in _conflict_entries:
		var entry: Dictionary = c_var as Dictionary
		var pill: Control = entry.get("node", null) as Control
		if pill == null or not is_instance_valid(pill):
			continue
		var world_p: Vector2 = entry.get("world_pos", Vector2(1024.0, 512.0)) as Vector2
		var is_player_front: bool = bool(entry.get("is_player_front", false))
		var sc: Vector2 = _world_to_screen(world_p, cam_pos, z, eff_vp)
		var psz: Vector2 = pill.get_combined_minimum_size()
		if psz.x < 80.0:
			psz = Vector2(210.0, 54.0)

		var px: float = sc.x - psz.x * 0.5
		var py: float = sc.y - psz.y * 0.5

		if is_player_front:
			# Player active wars stay 100% visible inside the safe visible map band!
			px = clampf(px, safe_left, maxf(safe_left, safe_right - psz.x))
			py = clampf(py, safe_top, maxf(safe_top, safe_bottom - psz.y))
			pill.visible = true
		else:
			# AI-vs-AI wars hide cleanly only if completely outside the screen, and stay inside vertical safe band when on-screen
			var on_screen: bool = (sc.x >= -psz.x and sc.x <= eff_vp.x + psz.x and sc.y >= -psz.y and sc.y <= eff_vp.y + psz.y)
			pill.visible = on_screen
			if on_screen:
				px = clampf(px, safe_left, maxf(safe_left, safe_right - psz.x))
				py = clampf(py, safe_top, maxf(safe_top, safe_bottom - psz.y))

		if pill.visible:
			var resolved: Rect2 = _resolve_pill_collision(Rect2(Vector2(px, py), psz), occupied_rects, safe_top, safe_bottom)
			pill.position = resolved.position
			pill.size = resolved.size
			occupied_rects.append(resolved.grow(4.0))

	# 2. Position Country Name Pills locked 1:1 to their geographic territory anchor (NO edge-clamping or drag jitter!)
	# Only gently dodge active Conflict Tags if directly overlapped so names stay rock-solid while panning!
	var conflict_rects: Array[Rect2] = occupied_rects.duplicate()
	for cid: String in _country_labels.keys():
		var pill_c: Control = _country_labels[cid] as Control
		if pill_c == null or not is_instance_valid(pill_c):
			continue
		var sub_lbl: Label = pill_c.find_child("SubTag", true, false) as Label
		if sub_lbl != null:
			sub_lbl.visible = (z >= 2.05 or cid == selected_country_id)

		var w_anchor: Vector2 = _country_world_anchors.get(cid, _get_country_pixel(cid)) as Vector2
		var sc_c: Vector2 = _world_to_screen(w_anchor, cam_pos, z, eff_vp)
		var csz: Vector2 = pill_c.get_combined_minimum_size()
		if csz.x < 70.0:
			csz = Vector2(150.0, 42.0)

		var cx: float = sc_c.x - csz.x * 0.5
		var cy: float = sc_c.y - csz.y * 0.5
		var in_view: bool = (
			cx >= 8.0 and cx + csz.x <= eff_vp.x - 8.0
			and cy + csz.y >= safe_top - 16.0 and cy <= safe_bottom + 16.0
		)
		pill_c.visible = in_view
		if in_view:
			var c_rect: Rect2 = Rect2(Vector2(cx, cy), csz)
			var res_c: Rect2 = _resolve_pill_collision(c_rect, conflict_rects, safe_top, safe_bottom)
			pill_c.position = res_c.position
			pill_c.size = res_c.size

	# 3. Sync 3D Miniatures orthographic camera directly from the EXACT same-frame (cam_pos, z, eff_vp)
	# (Eliminates 1-frame stale get_canvas_transform() lag & drag flicker on tanks, ships, planes & arcs!)
	if _miniatures_3d != null and _mini_subviewport != null:
		_miniatures_3d.call("sync_with_2d_camera", cam_pos, z, eff_vp)
	if _base_art != null:
		_base_art.call("sync_zoom", z)
	if _labels_root != null:
		_labels_root.modulate.a = BaseArtLayerScript.get_label_alpha(z)
		_labels_root.visible = _labels_root.modulate.a > 0.01


static func _resolve_pill_collision(rect: Rect2, occupied: Array[Rect2], min_y: float, max_y: float) -> Rect2:
	var best: Rect2 = rect
	var step_y: float = rect.size.y + 8.0
	for attempt: int in range(6):
		var collided: bool = false
		for occ: Rect2 in occupied:
			if best.intersects(occ):
				collided = true
				break
		if not collided:
			return best
		var sign_dir: float = -1.0 if (attempt % 2 == 0) else 1.0
		var mag: float = float((attempt / 2) + 1)
		var cand_y: float = clampf(rect.position.y + sign_dir * mag * step_y, min_y, maxf(min_y, max_y - rect.size.y))
		best = Rect2(Vector2(rect.position.x, cand_y), rect.size)
	return best


func _load_anchors_and_id_image() -> void:
	_load_anchors_and_compact_id_grid()


func _load_anchors_and_compact_id_grid() -> void:
	if FileAccess.file_exists(ANCHORS_PATH):
		var f: FileAccess = FileAccess.open(ANCHORS_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				_anchors = ((parsed as Dictionary).get("countries", {}) as Dictionary).duplicate(true)

	_loaded_from_baked_hitgrid = false
	if FileAccess.file_exists(HITGRID_BIN_PATH):
		var raw_bytes: PackedByteArray = FileAccess.get_file_as_bytes(HITGRID_BIN_PATH)
		if raw_bytes.size() == ID_GRID_W * ID_GRID_H:
			_id_grid = raw_bytes
			_loaded_from_baked_hitgrid = true
			return

	var id_img: Image = null
	var id_tex: Texture2D = ResourceCacheScript.get_texture(ID_TEX_PATH)
	if id_tex != null:
		id_img = id_tex.get_image()
		if id_img != null and id_img.is_compressed():
			id_img.decompress()
	if id_img == null and FileAccess.file_exists(ProjectSettings.globalize_path(ID_TEX_PATH)):
		var fallback_img: Image = Image.new()
		if fallback_img.load(ProjectSettings.globalize_path(ID_TEX_PATH)) == OK:
			id_img = fallback_img

	_id_grid.resize(ID_GRID_W * ID_GRID_H)
	_id_grid.fill(0)
	if id_img == null:
		return

	var img_w: int = id_img.get_width()
	var img_h: int = id_img.get_height()
	var scale_x: float = float(img_w) / float(ID_GRID_W)
	var scale_y: float = float(img_h) / float(ID_GRID_H)

	for gy: int in range(ID_GRID_H):
		var py0: int = clampi(int(floorf(float(gy) * scale_y)), 0, img_h - 1)
		var py1: int = clampi(int(floorf((float(gy) + 0.5) * scale_y)), 0, img_h - 1)
		var row_off: int = gy * ID_GRID_W
		for gx: int in range(ID_GRID_W):
			var px0: int = clampi(int(floorf(float(gx) * scale_x)), 0, img_w - 1)
			var px1: int = clampi(int(floorf((float(gx) + 0.5) * scale_x)), 0, img_w - 1)
			var picked_id: int = _decode_img_pixel(id_img, px1, py1)
			if picked_id == 0:
				picked_id = _decode_img_pixel(id_img, px0, py0)
			if picked_id == 0:
				picked_id = _decode_img_pixel(id_img, px1, py0)
			if picked_id == 0:
				picked_id = _decode_img_pixel(id_img, px0, py1)
			_id_grid[row_off + gx] = picked_id

	id_img = null


static func _decode_img_pixel(img: Image, px: int, py: int) -> int:
	var col: Color = img.get_pixel(px, py)
	if col.g > 0.5:
		var idx: int = int(floorf((col.r * 255.0 + 14.0) / 28.0))
		if idx >= 1 and idx < INDEX_TO_ID.size():
			return idx
	return 0


func _setup_2d_cartography() -> void:
	_ocean_backdrop = ColorRect.new()
	_ocean_backdrop.name = "OceanBackdrop"
	_ocean_backdrop.position = Vector2(-2048.0, -2048.0)
	_ocean_backdrop.size = Vector2(6144.0, 5120.0)
	_ocean_backdrop.z_index = -5
	_ocean_backdrop.color = HollowayThemeScript.BG_OCEAN
	_ocean_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ocean_backdrop)

	_map_sprite = Sprite2D.new()
	_map_sprite.centered = false
	_map_sprite.position = Vector2.ZERO
	_map_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var btex: Texture2D = ResourceCacheScript.get_texture(MapTerrainTexturesScript.BASE_PATH)
	if btex != null:
		_map_sprite.texture = btex
		if btex.get_width() > 0 and btex.get_height() > 0:
			_map_sprite.scale = Vector2(2048.0 / float(btex.get_width()), 1024.0 / float(btex.get_height()))

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = CartographicShader
	var region_tex: Texture2D = ResourceCacheScript.get_texture(REGION_FIELD_PATH)
	if region_tex != null:
		_shader_mat.set_shader_parameter("region_tex", region_tex)
	_shader_mat.set_shader_parameter("accent_color", HollowayThemeScript.ACCENT_PRIMARY)
	_shader_mat.set_shader_parameter("danger_color", HollowayThemeScript.STATUS_DANGER)
	_map_sprite.material = _shader_mat
	_apply_map_fx_quality(_map_fx_quality)
	add_child(_map_sprite)

	_base_art = BaseArtLayerScript.new()
	_base_art.name = "BaseArtLayer"
	add_child(_base_art)

	_atmo_particles = MapAtmosphereParticlesScript.new() as Node2D
	_atmo_particles.name = "MapAtmosphereParticles"
	add_child(_atmo_particles)

	_camera_2d = CartographicCameraScript.new()
	_camera_2d.map_tapped.connect(_on_map_pixel_tapped)
	_camera_2d.map_drag_started.connect(func() -> void: map_drag_started.emit())
	_camera_2d.camera_updated.connect(_sync_camera_dependent_overlays)
	add_child(_camera_2d)


func _setup_3d_miniatures_overlay() -> void:
	_miniatures_layer = CanvasLayer.new()
	_miniatures_layer.name = "MiniaturesLayer"
	_miniatures_layer.layer = 2
	add_child(_miniatures_layer)

	_mini_viewport_container = SubViewportContainer.new()
	_mini_viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mini_viewport_container.stretch = true
	_mini_viewport_container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_mini_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_viewport_container.material = BattlefrontGeometryScript.make_overlay_material()
	_miniatures_layer.add_child(_mini_viewport_container)

	_mini_subviewport = SubViewport.new()
	_mini_subviewport.own_world_3d = true
	_mini_subviewport.transparent_bg = true
	_mini_subviewport.handle_input_locally = false
	_mini_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_mini_viewport_container.add_child(_mini_subviewport)

	_miniatures_3d = UnitMiniatures3DScript.new()
	_mini_subviewport.add_child(_miniatures_3d)


func _setup_screen_space_labels_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "MapOverlayTagsLayer"
	_overlay_layer.layer = 4
	add_child(_overlay_layer)

	_labels_root = Control.new()
	_labels_root.name = "LabelsRoot"
	_labels_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_labels_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_labels_root.z_index = 10
	_overlay_layer.add_child(_labels_root)

	_front_badges_root = Control.new()
	_front_badges_root.name = "FrontBadgesRoot"
	_front_badges_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front_badges_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front_badges_root.z_index = 20
	_overlay_layer.add_child(_front_badges_root)


static func _make_map_pill_style(accent_col: Color, bg_alpha: float = 0.86, left_bar_px: int = 0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.082, 0.122, bg_alpha)
	sb.set_corner_radius_all(10)
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_width_left = maxi(1, left_bar_px)
	sb.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.78 if left_bar_px > 0 else 0.34)
	sb.content_margin_left = 12 if left_bar_px > 0 else 10
	sb.content_margin_right = 12 if left_bar_px > 0 else 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


func populate_countries(catalog: RefCounted, state: RefCounted) -> void:
	for child: Node in _labels_root.get_children():
		_labels_root.remove_child(child)
		child.queue_free()
	_country_labels.clear()
	_country_world_anchors.clear()

	# Clean Inter-Bold font with ZERO dark font outline for crystal-clear legibility on mobile!
	var clean_f: Font = HollowayThemeScript.get_font_clean_bold()

	for c_var: Variant in catalog.countries:
		var c: Dictionary = c_var as Dictionary
		var cid: String = str(c.get("id", ""))
		var px_pos: Vector2 = _get_country_pixel(cid)
		var offset: Vector2 = LABEL_OFFSETS.get(cid, Vector2.ZERO) as Vector2
		_country_world_anchors[cid] = px_pos + offset

		var is_player: bool = (state != null and cid == state.player_country_id)
		var bloc_id: String = str(c.get("bloc", "non_aligned"))
		if state != null:
			bloc_id = state.player_bloc if is_player else str((state.ai_nations.get(cid, c) as Dictionary).get("bloc", bloc_id))
		var b_col: Color = HollowayThemeScript.get_bloc_color(bloc_id)

		var pill: PanelContainer = PanelContainer.new()
		pill.name = "CountryPill_%s" % cid
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		_labels_root.add_child(pill)
		_country_labels[cid] = pill

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 1)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(vbox)

		var name_row: HBoxContainer = HBoxContainer.new()
		name_row.alignment = BoxContainer.ALIGNMENT_CENTER
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_theme_constant_override("separation", 6)
		vbox.add_child(name_row)

		var name_lbl: Label = LayoutKitScript.map_label(str(c.get("name", cid.to_upper())), 15.0 if is_player else 12.5, Color.WHITE)
		name_lbl.name = "NameLabel"
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(name_lbl)

		var sub_lbl: Label = LayoutKitScript.map_label(_build_resource_tag(c), 11.0, Color("#D5DEE6"))
		sub_lbl.name = "SubTag"
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(sub_lbl)

	refresh_state(catalog, state)


func refresh_state(catalog: RefCounted, state: RefCounted) -> void:
	if state == null or _shader_mat == null:
		return

	var era_pal: Dictionary = HollowayThemeScript.get_era_palette(state.era)
	var ocean_c: Color = era_pal["ocean_color"] as Color
	if _ocean_backdrop != null:
		_ocean_backdrop.color = ocean_c
	_shader_mat.set_shader_parameter("era_ocean_tint", ocean_c)
	_shader_mat.set_shader_parameter("era_light_tint", era_pal["light_color"] as Color)
	_shader_mat.set_shader_parameter("era_grade_id", clampi(int(state.era), 1, 3))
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
		var b_col: Color = HollowayThemeScript.get_bloc_color(bloc_id)
		colors_arr[idx] = b_col
		if is_player and _country_labels.has(cid) and is_instance_valid(_country_labels[cid]):
			var own_name: Label = (_country_labels[cid] as Control).find_child("NameLabel", true, false) as Label
			own_name.add_theme_color_override("font_color", (era_pal["accent"] as Color).lightened(0.12))

	_shader_mat.set_shader_parameter("country_colors", colors_arr)
	_shader_mat.set_shader_parameter("player_index", maxi(0, INDEX_TO_ID.find(state.player_country_id)))
	_shader_mat.set_shader_parameter("selected_index", maxi(0, INDEX_TO_ID.find(selected_country_id)))
	_shader_mat.set_shader_parameter("conflict_mask", conflict_mask)
	_sync_story_frontline_uniforms(state, colors_arr)

	for child: Node in _front_badges_root.get_children():
		_front_badges_root.remove_child(child)
		child.queue_free()
	_conflict_entries.clear()

	var player_px: Vector2 = _get_country_pixel(state.player_country_id)
	var clean_f: Font = HollowayThemeScript.get_font_clean_bold()

	# 1. Player Active Battlefronts — High-Contrast Borderless Typography + Inline Progress Bar!
	for opp_id: String in active_fronts_by_opp.keys():
		var front: Dictionary = active_fronts_by_opp[opp_id] as Dictionary
		var opp_px: Vector2 = _get_country_pixel(opp_id)
		var mid_px: Vector2 = player_px.lerp(opp_px, 0.58)
		var prog: float = float(front.get("progress", 0.0))
		var is_off: bool = bool(front.get("offensive_launched", false))
		var b_col: Color = HollowayThemeScript.STATUS_OK if prog >= 15.0 else (HollowayThemeScript.STATUS_WARN if prog >= -10.0 else HollowayThemeScript.STATUS_DANGER)
		var opp_name: String = opp_id.to_upper()
		if catalog != null:
			var oc: Dictionary = catalog.get_country(opp_id)
			if not oc.is_empty():
				opp_name = str(oc.get("name", opp_name))

		var chip: PanelContainer = _build_conflict_pill(
			"FrontBadge_%s" % opp_id,
			"offensive" if is_off else "sword",
			"%s %+.0f%%" % [opp_name, prog],
			prog,
			b_col,
			clean_f
		)
		_front_badges_root.add_child(chip)
		_conflict_entries.append({
			"node": chip,
			"world_pos": mid_px,
			"is_player_front": true
		})

	# 2. Autonomous AI-vs-AI War Badges — Crisp Clean Pill Above Miniatures!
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

		var att_lbl: String = _short_country_code(att_id2)
		var def_lbl: String = _short_country_code(def_id2)
		var w_chip: PanelContainer = _build_conflict_pill(
			"AiWarBadge_%s_%s" % [att_id2, def_id2],
			"sword",
			"%s × %s %+.0f%%" % [att_lbl, def_lbl, w_prog],
			w_prog,
			HollowayThemeScript.STATUS_WARN,
			clean_f
		)
		_front_badges_root.add_child(w_chip)
		_conflict_entries.append({
			"node": w_chip,
			"world_pos": w_mid,
			"is_player_front": false
		})

	if _atmo_particles != null and _atmo_particles.has_method("set_conflict_points"):
		var c_pts: Array[Vector2] = []
		for ce_v: Variant in _conflict_entries:
			var ce: Dictionary = ce_v as Dictionary
			c_pts.append(ce.get("world_pos", Vector2(1024.0, 512.0)) as Vector2)
		_atmo_particles.call("set_conflict_points", c_pts)

	# 3. Active Neutrality Flashpoint High-Priority Map Badge
	if typeof(state.active_flashpoint) == TYPE_DICTIONARY:
		var fp: Dictionary = state.active_flashpoint as Dictionary
		var inter_d: Dictionary = fp.get("intercept_px", {}) as Dictionary
		var fp_px: Vector2 = Vector2(float(inter_d.get("x", player_px.x)), float(inter_d.get("y", player_px.y)))
		var fp_prog: float = clampf(float(fp.get("anim_progress", fp.get("progress", 0.5))) * 200.0 - 100.0, -100.0, 100.0)
		var fp_chip: PanelContainer = _build_conflict_pill(
			"FlashpointBadge",
			str(fp.get("icon", "warning")),
			str(fp.get("map_tag", "Incidente")),
			fp_prog,
			HollowayThemeScript.STATUS_DANGER,
			clean_f
		)
		_front_badges_root.add_child(fp_chip)
		_conflict_entries.append({
			"node": fp_chip,
			"world_pos": fp_px,
			"is_player_front": true
		})

	# 4. Active AI-Initiated Inbound Diplomatic Flight Badge
	if typeof(state.active_inbound_diplomatic_mission) == TYPE_DICTIONARY:
		var inb: Dictionary = state.active_inbound_diplomatic_mission as Dictionary
		var s_cid: String = str(inb.get("sender_country_id", ""))
		var s_name: String = str(inb.get("sender_name", s_cid.to_upper()))
		var s_bloc: String = str(inb.get("sender_bloc", "non_aligned"))
		var s_px: Vector2 = _get_country_pixel(s_cid)
		var inb_t: float = clampf(float(inb.get("progress", 0.3)), 0.0, 1.0)
		var inb_pos: Vector2 = s_px.lerp(player_px, inb_t)
		var inb_chip: PanelContainer = _build_conflict_pill(
			"InboundDiplomaticBadge",
			"diplomacy_plane",
			"EMISSÁRIO: %s" % s_name.to_upper(),
			inb_t * 200.0 - 100.0,
			HollowayThemeScript.get_bloc_color(s_bloc).lightened(0.22),
			clean_f
		)
		_front_badges_root.add_child(inb_chip)
		_conflict_entries.append({
			"node": inb_chip,
			"world_pos": inb_pos,
			"is_player_front": true
		})

	if _miniatures_3d != null:
		_miniatures_3d.call("rebuild_miniatures", state, catalog, _anchors)
		_base_art.call("set_sites", _miniatures_3d.get("base_marks"), state.era)
	if _camera_2d != null:
		_sync_camera_dependent_overlays(_camera_2d.position, maxf(0.1, _camera_2d.zoom.x), _camera_2d.call("get_effective_viewport_size") as Vector2)


static func _short_country_code(cid: String) -> String:
	match cid:
		"usa":
			return "EUA"
		"ussr":
			return "URSS"
		"gbr":
			return "R.U."
		"deu":
			return "ALE"
		"che":
			return "SUÍ"
		"irn":
			return "IRÃ"
		_:
			return cid.to_upper()


static func _build_conflict_pill(
	node_name: String,
	icon_id: String,
	text_str: String,
	progress_val: float,
	accent_col: Color,
	clean_f: Font
) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = node_name
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var cv: VBoxContainer = VBoxContainer.new()
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_theme_constant_override("separation", 4)
	chip.add_child(cv)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	cv.add_child(row)

	row.add_child(IconRegistryScript.make_icon_rect(icon_id, 26, accent_col))

	var lbl: Label = LayoutKitScript.map_label(text_str, 12.5, Color.WHITE)
	lbl.name = "ConflictTextLabel"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	# Clean slim conquest progress bar inside the conflict tag (-100%..+100% mapped to 0..1)
	var bar_bg: ColorRect = ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(0.0, 5.0)
	bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_bg.color = Color(0.0, 0.02, 0.05, 0.6)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(bar_bg)

	var frac: float = clampf((progress_val + 100.0) / 200.0, 0.05, 1.0)
	var bar_fill: ColorRect = ColorRect.new()
	bar_fill.anchor_left = 0.0
	bar_fill.anchor_top = 0.0
	bar_fill.anchor_right = frac
	bar_fill.anchor_bottom = 1.0
	bar_fill.color = accent_col
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(bar_fill)

	return chip


func focus_country(_catalog: RefCounted, country_id: String, immediate: bool = false) -> void:
	selected_country_id = country_id
	if _camera_2d != null:
		var init_z: float = float(_camera_2d.call("get_dynamic_min_zoom")) * 1.06 if immediate else -1.0
		_camera_2d.call("focus_pixel", _get_country_pixel(country_id), init_z, immediate)


func focus_pixel_smooth(map_px: Vector2, immediate: bool = false) -> void:
	if _camera_2d != null:
		_camera_2d.call("focus_pixel", map_px, -1.0, immediate)


func zoom_camera(delta_dist: float) -> void:
	if _camera_2d != null:
		_camera_2d.call("step_zoom", delta_dist)


func handle_viewport_input(event: InputEvent, viewport_pos: Vector2) -> void:
	if _camera_2d != null:
		_camera_2d.call("handle_input", event, viewport_pos)


func pick_country_at_pixel(map_px: Vector2) -> String:
	if _id_grid.size() != ID_GRID_W * ID_GRID_H:
		return ""
	var gx: int = clampi(int(roundf((map_px.x / 2048.0) * float(ID_GRID_W - 1))), 0, ID_GRID_W - 1)
	var gy: int = clampi(int(roundf((map_px.y / 1024.0) * float(ID_GRID_H - 1))), 0, ID_GRID_H - 1)
	var idx: int = int(_id_grid[gy * ID_GRID_W + gx])
	if idx >= 1 and idx < INDEX_TO_ID.size():
		return INDEX_TO_ID[idx]
	for radius: int in [1, 2]:
		for off: Vector2i in [Vector2i(radius, 0), Vector2i(-radius, 0), Vector2i(0, radius), Vector2i(0, -radius)]:
			var nx: int = clampi(gx + off.x, 0, ID_GRID_W - 1)
			var ny: int = clampi(gy + off.y, 0, ID_GRID_H - 1)
			var nidx: int = int(_id_grid[ny * ID_GRID_W + nx])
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


func _sync_story_frontline_uniforms(state: RefCounted, colors_arr: Array[Color]) -> void:
	if _shader_mat == null or state == null:
		return
	_war_colors = colors_arr
	sync_front_targets(state)
	var wars: Array = _build_story_wars(state)
	_front_slot_ids.clear()
	for w_v: Variant in wars.slice(0, BattlefrontGeometryScript.MAX_WARS):
		_front_slot_ids.append(str((w_v as Dictionary)["id"]))
	_front_meta = BattlefrontGeometryScript.apply_uniforms(_shader_mat, wars)


func _build_story_wars(state: RefCounted) -> Array:
	if _war_hulls.is_empty():
		_war_hulls = BattlefrontGeometryScript.build_hulls(_id_grid, INDEX_TO_ID.size() - 1)
	var out: Array = []
	for slot_v: Variant in _collect_war_slots(state):
		var slot: Dictionary = slot_v as Dictionary
		var id: String = str(slot["id"])
		var att_idx: int = INDEX_TO_ID.find(str(slot["att"]))
		var tgt_idx: int = INDEX_TO_ID.find(str(slot["tgt"]))
		if att_idx < 1 or tgt_idx < 1:
			continue
		var att_px: Vector2 = _get_country_pixel(str(slot["att"]))
		out.append(BattlefrontGeometryScript.make_war(
			id, att_idx, tgt_idx, att_px, att_px, _get_country_pixel(str(slot["tgt"])), _war_hulls,
			float(_front_anim.call("get_shown", id, float(slot["prog"]))), float(_front_anim.call("get_trend", id)),
			_war_colors[att_idx], _war_colors[tgt_idx], bool(slot["focus"]), 1 if bool(slot["offensive"]) else 0
		))
	return out


## Frentes do jogador decididas: id -> {px, color} com a cor do vencedor.
func _collect_story_outcomes(state: RefCounted) -> Dictionary:
	var out: Dictionary = {}
	for f_v: Variant in state.fronts:
		var fr: Dictionary = f_v as Dictionary
		var status: String = str(fr.get("status", ""))
		if status != "won" and status != "lost":
			continue
		var opp: String = str(fr.get("opponent_country_id", ""))
		var winner_idx: int = INDEX_TO_ID.find(state.player_country_id if status == "won" else opp)
		if winner_idx >= 1:
			out["front|%s|%s" % [str(fr.get("id", "")), opp]] = {"px": _get_country_pixel(opp), "color": _war_colors[winner_idx]}
	return out


static func _build_resource_tag(country: Dictionary) -> String:
	var res: Dictionary = country.get("resource_output", {}) as Dictionary
	var tags: Array[String] = []
	if float(res.get("oil", 0.0)) >= 14.0:
		tags.append("petróleo")
	if float(res.get("ore", 0.0)) >= 15.0:
		tags.append("minério")
	if float(res.get("food", 0.0)) >= 16.0:
		tags.append("alimentos")
	if not bool(country.get("is_coastal", true)):
		tags.append("sem mar")
	if tags.is_empty():
		var stats: Dictionary = country.get("starting_stats", {}) as Dictionary
		tags.append("ciência" if float(stats.get("research", 0.0)) >= 65.0 else "indústria")
	return ", ".join(PackedStringArray(tags))
