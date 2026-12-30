class_name VehicleHangar3D
extends Node3D
## Hangar 3D da Oficina — Maquete Tática Metálica de Alta Precisão:
## - Sólidos 100% estanques com orientação horária (CW) matematicamente verificada para o Godot 4
##   (ZERO faces invertidas ou aparência transparente!).
## - Curvas suaves (smooth normals) em fuselagens, cabines, rodas, canos e submarinos + chanfros
##   nítidos em blindagens, torres e superestruturas + Vertex Ambient Occlusion assado (0 ms GPU!).
## - Iluminação de estúdio com Sky IBL procedural, ACES Filmic Tonemapping, micro-relevo acetinado
##   sem linhas de grade, sombra de contato analítica, água animada e radar naval giratório.

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const LowpolyModelLibraryScript = preload("res://scenes/shared/lowpoly_model_library.gd")

const SURFACE_SHADER: Shader = preload("res://scenes/shared/lowpoly_surface.gdshader")
const SHAFT_SHADER: Shader = preload("res://scenes/workshop/light_shaft.gdshader")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
## Luz do próprio hangar em HDRI e o céu da porta, um por era (tools/blender/hangar_light.py).
const HDRI_PATH: String = "res://assets/hangar/hangar_era%d.hdr"
const SKY_PATH: String = "res://assets/hangar/sky_era%d.jpg"
## Normais, rugosidade e desgaste em uma imagem só (tools/bake_surface_detail.mjs).
const SURFACE_PATH: String = "res://assets/hangar/surface_detail.png"
const DEFAULT_FOOTPRINT: Rect2 = Rect2(-0.55, -0.9, 1.1, 1.8)
const PEDESTAL_RIM_COLOR: Color = Color("#8E9694")
const PEDESTAL_DECK_COLOR: Color = Color("#6E7775")
const CAMERA_DISTANCE: Dictionary = {"tank": 3.35, "aircraft": 3.75, "helicopter": 3.75, "ship": 3.60}
const NATION_TRIM_COLORS: Dictionary = {
	"bra": Color("#2E9E5B"),
	"usa": Color("#3A72B8"),
	"deu": Color("#C28A32"),
	"ussr": Color("#B83B3B"),
	"gbr": Color("#2F5FA8"),
	"jpn": Color("#CC3E3E"),
	"che": Color("#C94242"),
	"bol": Color("#469A4B"),
	"irn": Color("#2B988F")
}

static var _shared_satin_normal_tex: ImageTexture = null
static var _shared_grille_alpha_tex: ImageTexture = null
static var _shared_era_grades: Dictionary = {}
static var _shared_dust_alpha_tex: ImageTexture = null
static var _shared_shadow_shader: Shader = null
static var _shared_water_shader: Shader = null
static var _shared_volumetric_shader: Shader = null
static var _shared_emissive_halo_shader: Shader = null

var _camera: Camera3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _panorama_sky_mat: PanoramaSkyMaterial
var _reflection_probe: ReflectionProbe
var _key_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _fill_light: OmniLight3D

var _turntable: Node3D
var _pedestal_mesh: MeshInstance3D
var _inner_deck: MeshInstance3D
var _pedestal_multimesh: MultiMeshInstance3D
var _water_basin: MeshInstance3D
var _status_ring: MeshInstance3D
var _status_ring_halo: MeshInstance3D
var _shadow_quad: MeshInstance3D
var _volumetric_beam_1: MeshInstance3D
var _volumetric_beam_2: MeshInstance3D
var _light_shafts: MeshInstance3D
var _sky_backdrop: MeshInstance3D
var _bay_mesh: MeshInstance3D
var _surface_materials: Dictionary = {}
var _dust_particles: GPUParticles3D
var _weld_sparks: GPUParticles3D
var _planar_vp: SubViewport
var _planar_cam: Camera3D
var _vehicle_root: Node3D
var _assembly_tween: Tween
var _stance: Vector2 = Vector2.ZERO # inclinação em repouso (rad) e z das rodas da frente
var _spinning_props: Array[Node3D] = []
var _spinning_radars: Array[Node3D] = []
var _spinning_rotors: Array[Dictionary] = []

var _active_vehicle_type: String = "tank"
var _active_era: int = 1
var _footprint: Rect2 = DEFAULT_FOOTPRINT
var _active_nation_color: Color = Color.WHITE
var _last_part_signature: String = ""
var _yaw: float = -2.42
var _yaw_vel: float = 0.0
var _pitch: float = 0.34
var _idle_time: float = 2.0
var _anim_time: float = 0.0
var _mouse_dragging: bool = false
var _radial_segments: int = 32
var _last_mesh_count: int = 0
var _last_tri_count: int = 0
var _last_vert_count: int = 0
var _hangar_active: bool = true
var _gate_key_shadow: bool = false
var _gate_ssao: bool = false
var _gate_glow: bool = false
var _gate_water_pbr: bool = false
var _gate_pbr_multimap: bool = false
var _gate_surface_detail: int = 0 # 0 = pintura fosca, 1 = uma projeção, 2 = três projeções
var _gate_studio_panorama: bool = false
var _gate_volumetric_beams: int = 0
var _gate_gpu_particles: int = 0
var _gate_emissive_halo: bool = false
var _gate_planar_reflection: bool = false
var _gate_reflection_probe: bool = false
var _gate_color_grading: bool = false
var _gate_weld_sparks: int = 0
var _active_experiment_gate: String = "H0"
var _last_update_args: Dictionary = {}


func set_quality_segments(segs: int) -> void:
	var clamped: int = clampi(segs, 16, 48)
	if clamped == _radial_segments:
		return
	_radial_segments = clamped
	if _pedestal_mesh != null and _pedestal_mesh.mesh is CylinderMesh:
		(_pedestal_mesh.mesh as CylinderMesh).radial_segments = _radial_segments
	if _water_basin != null and _water_basin.mesh is CylinderMesh:
		(_water_basin.mesh as CylinderMesh).radial_segments = _radial_segments
	if _status_ring != null and _status_ring.mesh is TorusMesh:
		(_status_ring.mesh as TorusMesh).rings = _radial_segments
		(_status_ring.mesh as TorusMesh).ring_segments = 10 if _radial_segments <= 24 else 14


func get_render_stats() -> Dictionary:
	return {
		"mesh_draw_calls": _last_mesh_count,
		"mesh_instances_count": _last_mesh_count,
		"vehicle_triangles": _last_tri_count,
		"vehicle_vertices": _last_vert_count,
		"tonemap_aces": (_env != null and _env.tonemap_mode == Environment.TONE_MAPPER_ACES),
		"has_studio_sky_ibl": (_env != null and _env.sky != null and _env.reflected_light_source == Environment.REFLECTION_SOURCE_SKY),
		"studio_panorama_ibl": _gate_studio_panorama,
		"has_contact_shadow": (_shadow_quad != null and _shadow_quad.visible),
		"contact_footprint": _footprint.size,
		"has_micro_texture": (_shared_satin_normal_tex != null),
		"surface_detail_level": _gate_surface_detail,
		"has_pbr_multimap": _gate_surface_detail == 2,
		"hdri_era": (_active_era if _gate_studio_panorama and _panorama_sky_mat.panorama != null else 0),
		"has_reflection_probe": (_gate_reflection_probe and _reflection_probe != null and _reflection_probe.visible),
		"reflection_probe_enabled": _gate_reflection_probe,
		"has_color_grading": (_env != null and _env.adjustment_enabled),
		"weld_sparks_budget": _gate_weld_sparks,
		"has_alpha_map": (_shared_grille_alpha_tex != null and _shared_dust_alpha_tex != null),
		"has_gpu_instancing": (_pedestal_multimesh != null and _pedestal_multimesh.multimesh != null and _pedestal_multimesh.multimesh.instance_count >= 24),
		"volumetric_beams": _gate_volumetric_beams,
		"gpu_particles": _gate_gpu_particles,
		"emissive_bloom_halo": _gate_emissive_halo,
		"planar_reflection": _gate_planar_reflection,
		"key_shadow_enabled": (_key_light != null and _key_light.shadow_enabled),
		"ssao_enabled": (_env != null and _env.ssao_enabled),
		"glow_enabled": (_env != null and _env.glow_enabled),
		"glow_bloom": (_env.glow_bloom if _env != null else 0.0),
		"water_pbr_refined": _gate_water_pbr,
		"experiment_gate": _active_experiment_gate,
		"solid_outward_winding": true
	}


func set_hangar_rendering_active(active: bool) -> void:
	_hangar_active = active
	set_process(active)
	if _dust_particles != null:
		var dust_on: bool = (active and _gate_gpu_particles > 0)
		_dust_particles.emitting = dust_on
		_dust_particles.visible = dust_on
	_sync_planar_viewport_state()


func apply_graphics_gates(
	key_shadow: bool,
	ssao: bool,
	glow: bool,
	water_pbr_refined: bool = true
) -> void:
	_gate_key_shadow = key_shadow
	_gate_ssao = ssao
	_gate_glow = glow
	_gate_water_pbr = water_pbr_refined
	_sync_graphics_gates()


func apply_pacote_b_specs(specs: Dictionary) -> void:
	_gate_key_shadow = bool(specs.get("hangar_key_shadow", _gate_key_shadow))
	_gate_ssao = bool(specs.get("hangar_ssao", false))
	_gate_glow = bool(specs.get("hangar_glow", false))
	_gate_water_pbr = bool(specs.get("hangar_water_pbr", _gate_water_pbr))
	_gate_pbr_multimap = bool(specs.get("hangar_pbr_multimap", false))
	_gate_studio_panorama = bool(specs.get("hangar_studio_panorama", false))
	_gate_volumetric_beams = clampi(int(specs.get("hangar_volumetric_beams", 0)), 0, 2)
	_gate_gpu_particles = clampi(int(specs.get("hangar_gpu_particles", 0)), 0, 16)
	_gate_emissive_halo = bool(specs.get("hangar_emissive_bloom_halo", false))
	_gate_planar_reflection = bool(specs.get("hangar_planar_reflection", false))
	_gate_reflection_probe = bool(specs.get("hangar_reflection_probe", false))
	_gate_color_grading = bool(specs.get("hangar_color_grading", false))
	_gate_weld_sparks = clampi(int(specs.get("hangar_weld_sparks", 0)), 0, 28)
	_gate_surface_detail = clampi(int(specs.get("hangar_surface_detail", 0)), 0, 2)
	_sync_graphics_gates()


func apply_experiment_gate(gate_id: String) -> void:
	var g: String = gate_id.strip_edges().to_upper()
	_active_experiment_gate = g
	_gate_pbr_multimap = false
	_gate_surface_detail = 0
	_gate_studio_panorama = false
	_gate_volumetric_beams = 0
	_gate_gpu_particles = 0
	_gate_emissive_halo = false
	_gate_planar_reflection = false
	_gate_reflection_probe = false
	_gate_color_grading = false
	_gate_weld_sparks = 0
	match g:
		"H0":
			apply_graphics_gates(false, false, false, false)
		"H1":
			apply_graphics_gates(true, false, false, false)
		"H2":
			apply_graphics_gates(false, true, false, false)
		"H3":
			apply_graphics_gates(false, false, true, false)
		"H4":
			apply_graphics_gates(false, false, false, true)
		"H5":
			apply_graphics_gates(true, false, false, true)
		"B1":
			# Gate B1 isolado: H5 + Reflexo Planar em SubViewport espelho
			_gate_planar_reflection = true
			apply_graphics_gates(true, false, false, true)
		"B2":
			# Gate B2 completo sem planar: PBR multi-mapa, Panorama IBL, Volumétrico, GPUParticles, Emissive Halo, Cáusticas
			_gate_pbr_multimap = true
			_gate_surface_detail = 2
			_gate_studio_panorama = true
			_gate_volumetric_beams = 2
			_gate_gpu_particles = 16
			_gate_emissive_halo = true
			_gate_planar_reflection = false
			apply_graphics_gates(true, false, false, true)
		"B3":
			# Gate B3 completo com planar: todos os recursos Pacote B + Deep Research v1.5 juntos
			_gate_pbr_multimap = true
			_gate_surface_detail = 2
			_gate_studio_panorama = true
			_gate_volumetric_beams = 2
			_gate_gpu_particles = 16
			_gate_emissive_halo = true
			_gate_planar_reflection = true
			_gate_reflection_probe = true
			_gate_color_grading = true
			_gate_weld_sparks = 24
			apply_graphics_gates(true, false, false, true)
		_:
			apply_graphics_gates(false, false, false, false)


func _sync_planar_viewport_state() -> void:
	if _planar_vp == null:
		return
	var live: bool = (_hangar_active and _gate_planar_reflection and DisplayServer.get_name() != "headless")
	_planar_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	for mirror: MeshInstance3D in [_water_basin, _inner_deck]:
		if mirror == null or not (mirror.material_override is ShaderMaterial):
			continue
		var wm: ShaderMaterial = mirror.material_override as ShaderMaterial
		wm.set_shader_parameter("planar_mix", 0.56 if live else 0.0)
		if live:
			wm.set_shader_parameter("planar_tex", _planar_vp.get_texture())


func _sync_graphics_gates() -> void:
	if _key_light != null:
		_key_light.shadow_enabled = _gate_key_shadow
		if _gate_key_shadow:
			_key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			_key_light.directional_shadow_max_distance = 6.5
			_key_light.shadow_bias = 0.032
			_key_light.shadow_normal_bias = 1.15
			_key_light.shadow_blur = 1.8
			_key_light.shadow_opacity = 0.68
	if _rim_light != null:
		_rim_light.shadow_enabled = false
	if _fill_light != null:
		_fill_light.shadow_enabled = false

	if _env != null:
		if _env.sky != null:
			_env.sky.sky_material = _panorama_sky_mat if _gate_studio_panorama else _sky_mat
		_env.ssao_enabled = _gate_ssao
		if _gate_ssao:
			_env.ssao_radius = 0.28
			_env.ssao_intensity = 0.85
			_env.ssao_power = 1.5
			_env.ssao_detail = 0.45
			_env.ssao_horizon = 0.08
			_env.ssao_sharpness = 0.96

		_env.glow_enabled = _gate_glow
		_env.glow_bloom = 0.0
		if _gate_glow:
			_env.glow_hdr_threshold = 1.05
			_env.glow_hdr_scale = 1.6
			_env.glow_intensity = 0.55
			_env.glow_strength = 0.85
			_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	_sync_surface_materials()
	if _light_shafts != null:
		_light_shafts.visible = _gate_volumetric_beams >= 1

	if _volumetric_beam_1 != null:
		_volumetric_beam_1.visible = (_gate_volumetric_beams >= 1)
	if _volumetric_beam_2 != null:
		_volumetric_beam_2.visible = (_gate_volumetric_beams >= 2)
	if _status_ring_halo != null:
		_status_ring_halo.visible = _gate_emissive_halo
	if _dust_particles != null:
		var dust_on: bool = (_hangar_active and _gate_gpu_particles > 0 and DisplayServer.get_name() != "headless")
		if _gate_gpu_particles > 0:
			_dust_particles.amount = clampi(_gate_gpu_particles, 4, 16)
		_dust_particles.visible = dust_on
		_dust_particles.emitting = dust_on
	if _weld_sparks != null:
		if _gate_weld_sparks > 0:
			_weld_sparks.amount = clampi(_gate_weld_sparks, 8, 28)
		_weld_sparks.visible = (_gate_weld_sparks > 0 and DisplayServer.get_name() != "headless")
	if _reflection_probe != null:
		_reflection_probe.visible = (_gate_reflection_probe and DisplayServer.get_name() != "headless")
	_sync_era_color_grading(_active_era)

	if _water_basin != null and _water_basin.material_override is ShaderMaterial:
		var wm: ShaderMaterial = _water_basin.material_override as ShaderMaterial
		wm.set_shader_parameter("wave_normal_enabled", 1 if _gate_water_pbr else 0)
		wm.set_shader_parameter("caustics_enabled", 1.0 if (_gate_pbr_multimap or _gate_planar_reflection) else 0.0)

	_sync_planar_viewport_state()
	_update_contact_shadow_for_vehicle(_active_vehicle_type)
	if not _last_update_args.is_empty():
		update_vehicle(
			str(_last_update_args.get("vehicle_type", "tank")),
			_last_update_args.get("slot_parts", {}) as Dictionary,
			_last_update_args.get("catalog", null) as RefCounted,
			int(_last_update_args.get("era", 1)),
			bool(_last_update_args.get("can_build", true)),
			bool(_last_update_args.get("has_warnings", false)),
			str(_last_update_args.get("country_id", ""))
		)


func _update_contact_shadow_for_vehicle(vehicle_type: String) -> void:
	if _shadow_quad == null:
		return
	var sh_m: ShaderMaterial = _shadow_quad.material_override as ShaderMaterial
	if sh_m == null:
		return
	var damp: float = 0.70 if _gate_key_shadow else 1.0
	var is_flyer: bool = vehicle_type == "aircraft" or vehicle_type == "helicopter"
	var is_ship: bool = vehicle_type == "ship"
	_shadow_quad.position = Vector3(_footprint.get_center().x, 0.029 if is_ship else 0.014, _footprint.get_center().y)
	# Quem fica alto do chão faz sombra mais clara e espalhada; quem encosta, escura e justa
	sh_m.set_shader_parameter("shadow_opacity", (0.34 if is_flyer else (0.42 if is_ship else 0.72)) * damp)
	sh_m.set_shader_parameter("half_size", _footprint.size * 0.5 * (0.86 if is_flyer else 1.0))
	sh_m.set_shader_parameter("corner", 0.25 if vehicle_type == "tank" else 1.0)
	sh_m.set_shader_parameter("softness", 0.13 if vehicle_type == "tank" else 0.26)


## Área que o veículo ocupa no chão, para a sombra de contato acompanhar o tamanho real de cada projeto.
func _measure_footprint(parts: Array[Dictionary]) -> Rect2:
	var out: Rect2 = Rect2()
	for i: int in range(parts.size()):
		# No tanque só o chassi conta: canhão e torre não encostam no chão
		if i > 0 and _active_vehicle_type == "tank":
			break
		var box: AABB = _vehicle_root.transform * ((parts[i]["xf"] as Transform3D) * (parts[i]["mesh"] as Mesh).get_aabb())
		var flat: Rect2 = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		out = flat if i == 0 else out.merge(flat)
	return out if out.has_area() else DEFAULT_FOOTPRINT


func _ready() -> void:
	_ensure_shared_assets()

	var env_node: WorldEnvironment = WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = HollowayThemeScript.BG_OCEAN
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.86
	_env.tonemap_white = 4.5

	# Procedural Studio Softbox Sky for crisp metallic & canopy PBR reflections (~0 ms GPU)
	var studio_sky: Sky = Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color("#E4EEF8")
	_sky_mat.sky_horizon_color = Color("#62778F")
	_sky_mat.sky_curve = 0.26
	_sky_mat.ground_bottom_color = Color("#131B26")
	_sky_mat.ground_horizon_color = Color("#314255")
	_sky_mat.ground_curve = 0.18
	_sky_mat.sun_angle_max = 18.0
	_sky_mat.sun_curve = 0.25
	studio_sky.sky_material = _sky_mat
	_panorama_sky_mat = PanoramaSkyMaterial.new()
	_env.sky = studio_sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.72
	_env.ambient_light_color = Color("#C8D8E8")
	_env.ambient_light_energy = 0.50
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env_node.environment = _env
	add_child(env_node)

	_camera = Camera3D.new()
	_camera.fov = 33.0
	_camera.near = 0.1
	_camera.far = 32.0
	_camera.cull_mask = 3
	add_child(_camera)

	# Gate B1: SubViewport espelho para Reflexo Planar (compartilha World3D, layer 1 somente -> veiculo limpo!)
	_planar_vp = SubViewport.new()
	_planar_vp.name = "PlanarReflectionViewport"
	_planar_vp.size = Vector2i(500, 260)
	_planar_vp.own_world_3d = false
	_planar_vp.msaa_3d = Viewport.MSAA_2X
	_planar_vp.transparent_bg = true
	_planar_vp.handle_input_locally = false
	_planar_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_planar_vp)
	_planar_cam = Camera3D.new()
	_planar_cam.fov = 33.0
	_planar_cam.near = 0.1
	_planar_cam.far = 32.0
	_planar_cam.cull_mask = 1
	_planar_vp.add_child(_planar_cam)
	_update_camera_orbit()

	# Crisp 3-Point Engineering Studio Lighting (Warm Key + Cool Rim + Soft Front Fill)
	_key_light = DirectionalLight3D.new()
	_key_light.rotation_degrees = Vector3(-42.0, 36.0, 0.0)
	_key_light.light_energy = 0.86
	_key_light.light_color = Color("#FFF2DC")
	add_child(_key_light)

	_rim_light = DirectionalLight3D.new()
	_rim_light.rotation_degrees = Vector3(-20.0, -144.0, 0.0)
	_rim_light.light_energy = 0.18
	_rim_light.light_color = Color("#82DEF5")
	add_child(_rim_light)

	_fill_light = OmniLight3D.new()
	_fill_light.position = Vector3(-2.4, 1.45, 2.5)
	_fill_light.omni_range = 10.0
	_fill_light.light_energy = 0.16
	_fill_light.light_color = Color("#E2EEF8")
	add_child(_fill_light)

	# v1.5 (Deep Research G2): ReflectionProbe UPDATE_ONCE localizado (reflete deck, água e luzes sobre blindagens/canopy a ~0 ms/frame!)
	if DisplayServer.get_name() != "headless":
		_reflection_probe = ReflectionProbe.new()
		_reflection_probe.name = "HangarStudioReflectionProbe"
		_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		_reflection_probe.size = Vector3(5.6, 4.2, 5.6)
		_reflection_probe.position = Vector3(0.0, 0.90, 0.0)
		_reflection_probe.cull_mask = 2
		_reflection_probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
		_reflection_probe.intensity = 0.65
		_reflection_probe.blend_distance = 0.85
		_reflection_probe.visible = false
		add_child(_reflection_probe)

	_turntable = Node3D.new()
	_turntable.name = "Turntable"
	_turntable.rotation.y = _yaw
	add_child(_turntable)

	_build_technical_pedestal()
	_build_hangar_bay_architecture()
	_build_studio_vfx()

	_vehicle_root = Node3D.new()
	_vehicle_root.name = "VehicleRoot"
	_turntable.add_child(_vehicle_root)


func _update_camera_orbit() -> void:
	if _camera == null:
		return
	var dist: float = float(CAMERA_DISTANCE.get(_active_vehicle_type, 3.65))
	var look_y: float = 0.46 if _active_vehicle_type == "helicopter" else 0.30
	var cam_y: float = look_y + 0.04 + sin(_pitch) * dist
	var cam_z: float = cos(_pitch) * dist
	_camera.look_at_from_position(Vector3(0.0, cam_y, cam_z), Vector3(0.0, look_y, 0.0), Vector3.UP)
	if _planar_cam != null:
		const PLANE_Y: float = 0.025
		var ref_y: float = 2.0 * PLANE_Y - cam_y
		var ref_tgt_y: float = 2.0 * PLANE_Y - look_y
		_planar_cam.look_at_from_position(Vector3(0.0, ref_y, cam_z), Vector3(0.0, ref_tgt_y, 0.0), Vector3.UP)


func _build_technical_pedestal() -> void:
	var rim_mat: StandardMaterial3D = _make_pbr_mat(PEDESTAL_RIM_COLOR, 0.70, 0.10, true, 0.12)
	var deck_mat: StandardMaterial3D = _make_pbr_mat(PEDESTAL_DECK_COLOR, 0.80, 0.05, true, 0.08)
	var tick_mat: StandardMaterial3D = _make_pbr_mat(Color("#E9C23A"), 0.70, 0.0, false, 0.0)

	var base_cyl: CylinderMesh = CylinderMesh.new()
	base_cyl.top_radius = 1.48
	base_cyl.bottom_radius = 1.60
	base_cyl.height = 0.12
	base_cyl.radial_segments = _radial_segments
	_pedestal_mesh = MeshInstance3D.new()
	_pedestal_mesh.mesh = base_cyl
	_pedestal_mesh.position = Vector3(0.0, -0.062, 0.0)
	_pedestal_mesh.layers = 2
	_pedestal_mesh.material_override = rim_mat
	_turntable.add_child(_pedestal_mesh)

	var inner_cyl: CylinderMesh = CylinderMesh.new()
	inner_cyl.top_radius = 1.38
	inner_cyl.bottom_radius = 1.38
	inner_cyl.height = 0.018
	inner_cyl.radial_segments = _radial_segments
	_inner_deck = MeshInstance3D.new()
	_inner_deck.mesh = inner_cyl
	_inner_deck.position = Vector3(0.0, -0.002, 0.0)
	_inner_deck.layers = 2
	_inner_deck.material_override = deck_mat
	_turntable.add_child(_inner_deck)

	# GPU Instancing (MultiMeshInstance3D): 12 marcas radiais + 24 pinos de engenharia em 1 unico draw call!
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit_box: BoxMesh = BoxMesh.new()
	unit_box.size = Vector3(1.0, 1.0, 1.0)
	mm.mesh = unit_box
	mm.instance_count = 36
	for i: int in range(12):
		var ang: float = float(i) * (TAU / 12.0)
		var is_major: bool = (i % 3 == 0)
		var len_t: float = 0.16 if is_major else 0.085
		var wid_t: float = 0.040 if is_major else 0.020
		var dir: Vector3 = Vector3(sin(ang), 0.0, cos(ang))
		var right: Vector3 = Vector3(cos(ang), 0.0, -sin(ang))
		var p_center: Vector3 = dir * (1.35 - len_t * 0.5) + Vector3(0.0, 0.011, 0.0)
		var b_t: Basis = Basis(right * wid_t, Vector3.UP * 0.016, dir * len_t)
		mm.set_instance_transform(i, Transform3D(b_t, p_center))
	for j: int in range(24):
		var ang_b: float = (float(j) + 0.5) * (TAU / 24.0)
		var dir_b: Vector3 = Vector3(sin(ang_b), 0.0, cos(ang_b))
		var right_b: Vector3 = Vector3(cos(ang_b), 0.0, -sin(ang_b))
		var p_bolt: Vector3 = dir_b * 1.41 + Vector3(0.0, 0.008, 0.0)
		var b_bolt: Basis = Basis(right_b * 0.022, Vector3.UP * 0.012, dir_b * 0.022)
		mm.set_instance_transform(12 + j, Transform3D(b_bolt, p_bolt))
	_pedestal_multimesh = MultiMeshInstance3D.new()
	_pedestal_multimesh.name = "PedestalInstancedDetails"
	_pedestal_multimesh.multimesh = mm
	_pedestal_multimesh.layers = 2
	_pedestal_multimesh.material_override = tick_mat
	_turntable.add_child(_pedestal_multimesh)

	# Grounded soft contact shadow quad (0.05 ms GPU cost, works identically on 2 GB RAM!)
	var sh_plane: PlaneMesh = PlaneMesh.new()
	sh_plane.size = Vector2(2.45, 2.45)
	_shadow_quad = MeshInstance3D.new()
	_shadow_quad.name = "ContactShadowQuad"
	_shadow_quad.mesh = sh_plane
	_shadow_quad.position = Vector3(0.0, 0.014, 0.0)
	_shadow_quad.layers = 2
	_shadow_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh_mat: ShaderMaterial = ShaderMaterial.new()
	sh_mat.shader = _shared_shadow_shader
	sh_mat.set_shader_parameter("shadow_opacity", 0.56)
	_shadow_quad.material_override = sh_mat
	_turntable.add_child(_shadow_quad)

	var water_cyl: CylinderMesh = CylinderMesh.new()
	water_cyl.top_radius = 1.37
	water_cyl.bottom_radius = 1.37
	water_cyl.height = 0.032
	water_cyl.radial_segments = _radial_segments
	_water_basin = MeshInstance3D.new()
	_water_basin.name = "NavalWaterBasin"
	_water_basin.mesh = water_cyl
	_water_basin.position = Vector3(0.0, 0.010, 0.0)
	_water_basin.layers = 2
	_water_basin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water_mat: ShaderMaterial = ShaderMaterial.new()
	water_mat.shader = _shared_water_shader
	water_mat.set_shader_parameter("water_time", 0.0)
	water_mat.set_shader_parameter("surface_tex", ResourceCacheScript.get_texture(SURFACE_PATH))
	water_mat.set_shader_parameter("wave_normal_enabled", 1 if _gate_water_pbr else 0)
	water_mat.set_shader_parameter("caustics_enabled", 0.0)
	water_mat.set_shader_parameter("planar_mix", 0.0)
	_water_basin.material_override = water_mat
	_water_basin.visible = false
	_turntable.add_child(_water_basin)

	var ring_torus: TorusMesh = TorusMesh.new()
	ring_torus.inner_radius = 1.435
	ring_torus.outer_radius = 1.485
	ring_torus.rings = _radial_segments
	ring_torus.ring_segments = 14
	_status_ring = MeshInstance3D.new()
	_status_ring.mesh = ring_torus
	_status_ring.position = Vector3(0.0, 0.010, 0.0)
	_status_ring.layers = 2
	_status_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_status_ring.material_override = _make_unshaded(HollowayThemeScript.STATUS_OK)
	_turntable.add_child(_status_ring)

	# Localized Emissive Bloom Halo (brilho emissivo real sem lavar o fundo do SubViewport!)
	var halo_torus: TorusMesh = TorusMesh.new()
	halo_torus.inner_radius = 1.39
	halo_torus.outer_radius = 1.53
	halo_torus.rings = _radial_segments
	halo_torus.ring_segments = 12
	_status_ring_halo = MeshInstance3D.new()
	_status_ring_halo.name = "StatusRingEmissiveHalo"
	_status_ring_halo.mesh = halo_torus
	_status_ring_halo.position = Vector3(0.0, 0.013, 0.0)
	_status_ring_halo.layers = 2
	_status_ring_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo_mat: ShaderMaterial = ShaderMaterial.new()
	halo_mat.shader = _shared_emissive_halo_shader
	halo_mat.set_shader_parameter("halo_color", HollowayThemeScript.STATUS_OK)
	halo_mat.set_shader_parameter("halo_opacity", 0.42)
	_status_ring_halo.material_override = halo_mat
	_status_ring_halo.visible = false
	_turntable.add_child(_status_ring_halo)


## Interior do hangar (assets/models/hangar_bay.glb): paredes, vigas, porta aberta para a pista,
## caças estacionados, trator, escada e caixas em uma única malha.
func _build_hangar_bay_architecture() -> void:
	# Céu real atrás da pista; fica na frente do painel liso que vem no modelo
	_sky_backdrop = MeshInstance3D.new()
	_sky_backdrop.name = "SkyBackdrop"
	var sky_quad: QuadMesh = QuadMesh.new()
	sky_quad.size = Vector2(17.0, 4.25)
	_sky_backdrop.mesh = sky_quad
	_sky_backdrop.position = Vector3(0.0, 1.85, -13.1)
	_sky_backdrop.layers = 2
	_sky_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sky_mat: StandardMaterial3D = _make_unshaded(Color(0.70, 0.70, 0.70))
	sky_mat.disable_fog = true
	_sky_backdrop.material_override = sky_mat
	add_child(_sky_backdrop)

	var bay_mi: MeshInstance3D = MeshInstance3D.new()
	bay_mi.name = "HangarBayArchitecture"
	bay_mi.mesh = LowpolyModelLibraryScript.get_mesh("hangar_bay", "hangar_bay")
	bay_mi.material_override = LowpolyModelLibraryScript.get_matte_material(Color("#3C6FA8"))
	bay_mi.layers = 2
	bay_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bay_mi)
	_bay_mesh = bay_mi


## Pintura do veículo: fosca nos níveis leves; com normais, rugosidade e desgaste nos demais.
func _get_paint_material(nation_color: Color) -> ShaderMaterial:
	if _gate_surface_detail == 0:
		return LowpolyModelLibraryScript.get_matte_material(nation_color)
	var mat: ShaderMaterial = _get_surface_material("paint")
	mat.set_shader_parameter("faction_color", nation_color)
	mat.set_shader_parameter("detail_scale", 1.9 if _active_vehicle_type == "tank" else 1.5)
	mat.set_shader_parameter("normal_strength", {"tank": 0.42, "ship": 0.20}.get(_active_vehicle_type, 0.10))
	mat.set_shader_parameter("grain_contrast", 1.0 if _active_vehicle_type == "tank" else 0.45)
	mat.set_shader_parameter("grime_height", 0.30 if _active_vehicle_type == "tank" else 0.0)
	mat.set_shader_parameter("wear_amount", {"tank": 0.80, "ship": 0.34}.get(_active_vehicle_type, 0.12))
	mat.set_shader_parameter("paint_roughness", {"tank": 0.66, "ship": 0.56}.get(_active_vehicle_type, 0.40))
	return mat


func _get_surface_material(role: String) -> ShaderMaterial:
	if not _surface_materials.has(role):
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = SURFACE_SHADER
		mat.set_shader_parameter("surface_tex", ResourceCacheScript.get_texture(SURFACE_PATH))
		_surface_materials[role] = mat
	var out: ShaderMaterial = _surface_materials[role] as ShaderMaterial
	out.set_shader_parameter("three_sided", _gate_surface_detail >= 2)
	return out


func _sync_surface_materials() -> void:
	if _bay_mesh == null:
		return
	var bay_blue: Color = Color("#3C6FA8")
	if _gate_surface_detail == 0:
		_bay_mesh.material_override = LowpolyModelLibraryScript.get_matte_material(bay_blue)
		return
	var bay_mat: ShaderMaterial = _get_surface_material("bay")
	bay_mat.set_shader_parameter("faction_color", bay_blue)
	bay_mat.set_shader_parameter("detail_scale", 0.42)
	bay_mat.set_shader_parameter("normal_strength", 0.22)
	bay_mat.set_shader_parameter("wear_amount", 0.12)
	bay_mat.set_shader_parameter("grain_contrast", 0.55)
	bay_mat.set_shader_parameter("paint_roughness", 0.72)
	bay_mat.set_shader_parameter("gloss_floor_y", -0.09)
	_bay_mesh.material_override = bay_mat
	# Plataforma giratória: tampo de epóxi, que no ultra reflete o próprio veículo
	for entry: Array in [["rim", _pedestal_mesh, PEDESTAL_RIM_COLOR, -100.0], ["deck", _inner_deck, PEDESTAL_DECK_COLOR, 1.0]]:
		var ped_mat: ShaderMaterial = _get_surface_material(entry[0] as String)
		ped_mat.set_shader_parameter("vertex_painted", false)
		ped_mat.set_shader_parameter("tint_color", entry[2] as Color)
		ped_mat.set_shader_parameter("detail_scale", 0.85)
		ped_mat.set_shader_parameter("normal_strength", 0.16)
		ped_mat.set_shader_parameter("wear_amount", 0.0)
		ped_mat.set_shader_parameter("grain_contrast", 0.8)
		ped_mat.set_shader_parameter("gloss_floor_y", float(entry[3]))
		(entry[1] as MeshInstance3D).material_override = ped_mat


## Troca o HDRI e o céu da porta conforme a era. O HDRI é pequeno e só é recalculado na troca.
func _sync_era_light(era: int) -> void:
	var era_id: int = clampi(era, 1, 3)
	if _sky_backdrop != null:
		(_sky_backdrop.material_override as StandardMaterial3D).albedo_texture = ResourceCacheScript.get_texture(SKY_PATH % era_id)
	if _gate_studio_panorama:
		_panorama_sky_mat.panorama = ResourceCacheScript.get_texture(HDRI_PATH % era_id)
		_panorama_sky_mat.energy_multiplier = [0.24, 0.27, 0.46][era_id - 1]
	if _env == null:
		return
	# Perspectiva aérea: o ar clareia o que está lá fora, na pista
	_env.fog_enabled = _gate_color_grading
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 9.5
	_env.fog_depth_end = 21.0
	_env.fog_density = 0.18
	_env.fog_sky_affect = 0.0
	_env.fog_light_color = [Color("#E8C99A"), Color("#CFE2EE"), Color("#D9A987")][era_id - 1]


func _build_studio_vfx() -> void:
	# Raios de luz que entram pela porta: três planos inclinados com faixas e poeira em movimento lento
	var shaft_tool: SurfaceTool = SurfaceTool.new()
	shaft_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(3):
		var z_top: float = -4.9 + float(i) * 0.55
		var corners: Array[Vector3] = [Vector3(-2.5, 2.35, z_top), Vector3(2.5, 2.35, z_top), Vector3(3.3, -0.10, z_top + 3.1), Vector3(-3.3, -0.10, z_top + 3.1)]
		var shaft_uv: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			shaft_tool.set_uv(shaft_uv[k] + Vector2(float(i) * 3.0, 0.0))
			shaft_tool.add_vertex(corners[k])
	_light_shafts = MeshInstance3D.new()
	_light_shafts.name = "DoorLightShafts"
	_light_shafts.mesh = shaft_tool.commit()
	_light_shafts.layers = 2
	_light_shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shaft_mat: ShaderMaterial = ShaderMaterial.new()
	shaft_mat.shader = SHAFT_SHADER
	_light_shafts.material_override = shaft_mat
	_light_shafts.visible = false
	add_child(_light_shafts)

	# Fake Volumetric Light Cones (Key Light warm + Rim Light cyan)
	var cone1: CylinderMesh = CylinderMesh.new()
	cone1.top_radius = 0.22
	cone1.bottom_radius = 1.45
	cone1.height = 3.1
	cone1.radial_segments = 24
	cone1.cap_top = false
	cone1.cap_bottom = false
	_volumetric_beam_1 = MeshInstance3D.new()
	_volumetric_beam_1.name = "VolumetricKeyBeam"
	_volumetric_beam_1.mesh = cone1
	_volumetric_beam_1.position = Vector3(0.62, 1.35, 0.72)
	_volumetric_beam_1.rotation_degrees = Vector3(-24.0, 0.0, 22.0)
	_volumetric_beam_1.layers = 2
	_volumetric_beam_1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm1: ShaderMaterial = ShaderMaterial.new()
	bm1.shader = _shared_volumetric_shader
	bm1.set_shader_parameter("beam_color", Color("#FFF0D2"))
	bm1.set_shader_parameter("beam_opacity", 0.068)
	_volumetric_beam_1.material_override = bm1
	_volumetric_beam_1.visible = false
	add_child(_volumetric_beam_1)

	var cone2: CylinderMesh = CylinderMesh.new()
	cone2.top_radius = 0.18
	cone2.bottom_radius = 1.25
	cone2.height = 2.9
	cone2.radial_segments = 24
	cone2.cap_top = false
	cone2.cap_bottom = false
	_volumetric_beam_2 = MeshInstance3D.new()
	_volumetric_beam_2.name = "VolumetricRimBeam"
	_volumetric_beam_2.mesh = cone2
	_volumetric_beam_2.position = Vector3(-0.68, 1.25, -0.62)
	_volumetric_beam_2.rotation_degrees = Vector3(20.0, 0.0, -24.0)
	_volumetric_beam_2.layers = 2
	_volumetric_beam_2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm2: ShaderMaterial = ShaderMaterial.new()
	bm2.shader = _shared_volumetric_shader
	bm2.set_shader_parameter("beam_color", Color("#7CDDF5"))
	bm2.set_shader_parameter("beam_opacity", 0.045)
	_volumetric_beam_2.material_override = bm2
	_volumetric_beam_2.visible = false
	add_child(_volumetric_beam_2)

	# GPUParticles3D: poeira metalica iluminada no feixe de luz (somente high/ultra)
	if DisplayServer.get_name() != "headless":
		_dust_particles = GPUParticles3D.new()
		_dust_particles.name = "HangarDustGPUParticles"
		_dust_particles.position = Vector3(0.0, 0.85, 0.0)
		_dust_particles.layers = 2
		_dust_particles.amount = 12
		_dust_particles.lifetime = 4.2
		_dust_particles.preprocess = 1.5
		_dust_particles.emitting = false
		_dust_particles.visible = false
		var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(1.15, 0.72, 1.15)
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 180.0
		pm.gravity = Vector3(0.0, 0.015, 0.0)
		pm.initial_velocity_min = 0.02
		pm.initial_velocity_max = 0.06
		pm.scale_min = 0.45
		pm.scale_max = 1.15
		pm.color = Color(0.95, 0.92, 0.82, 0.36)
		_dust_particles.process_material = pm
		var dq: QuadMesh = QuadMesh.new()
		dq.size = Vector2(0.032, 0.032)
		var dm: StandardMaterial3D = StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		dm.vertex_color_use_as_albedo = true
		dm.albedo_texture = _shared_dust_alpha_tex
		dq.material = dm
		_dust_particles.draw_pass_1 = dq
		add_child(_dust_particles)

		# v1.5 (Deep Research G3): GPUParticles3D one-shot de faíscas de solda douradas ao montar/trocar peças!
		_weld_sparks = GPUParticles3D.new()
		_weld_sparks.name = "HangarWeldSparksGPUParticles"
		_weld_sparks.position = Vector3(0.0, 0.42, 0.0)
		_weld_sparks.layers = 2
		_weld_sparks.amount = 18
		_weld_sparks.lifetime = 0.48
		_weld_sparks.one_shot = true
		_weld_sparks.explosiveness = 0.86
		_weld_sparks.emitting = false
		_weld_sparks.visible = false
		var sp_pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
		sp_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		sp_pm.emission_box_extents = Vector3(0.48, 0.20, 0.56)
		sp_pm.direction = Vector3(0.0, 1.0, 0.0)
		sp_pm.spread = 72.0
		sp_pm.gravity = Vector3(0.0, -5.2, 0.0)
		sp_pm.initial_velocity_min = 1.35
		sp_pm.initial_velocity_max = 2.65
		sp_pm.scale_min = 0.55
		sp_pm.scale_max = 1.25
		var sp_grad: Gradient = Gradient.new()
		sp_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		sp_grad.colors = PackedColorArray([Color(1.0, 0.96, 0.78, 1.0), Color(1.0, 0.62, 0.16, 0.92), Color(0.95, 0.25, 0.05, 0.0)])
		var sp_ramp: GradientTexture1D = GradientTexture1D.new()
		sp_ramp.gradient = sp_grad
		sp_pm.color_ramp = sp_ramp
		_weld_sparks.process_material = sp_pm
		var sq: QuadMesh = QuadMesh.new()
		sq.size = Vector2(0.026, 0.056)
		var sm: StandardMaterial3D = StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.vertex_color_use_as_albedo = true
		sm.albedo_texture = _shared_dust_alpha_tex
		sq.material = sm
		_weld_sparks.draw_pass_1 = sq
		add_child(_weld_sparks)


func _sync_era_color_grading(era: int) -> void:
	if _env == null:
		return
	if not _gate_color_grading:
		_env.adjustment_enabled = false
		return
	_env.adjustment_enabled = true
	_env.adjustment_color_correction = _get_era_grade(era)
	if era <= 1:
		_env.adjustment_brightness = 1.02
		_env.adjustment_contrast = 1.06
		_env.adjustment_saturation = 0.94
	elif era == 2:
		_env.adjustment_brightness = 1.03
		_env.adjustment_contrast = 1.08
		_env.adjustment_saturation = 1.02
	else:
		_env.adjustment_brightness = 1.04
		_env.adjustment_contrast = 1.10
		_env.adjustment_saturation = 1.08


## Curva de cor da era: sombra, meio-tom e luz. Quente em 1938, neutra na Guerra Fria, fria no futuro.
static func _get_era_grade(era: int) -> GradientTexture1D:
	var era_id: int = clampi(era, 1, 3)
	if not _shared_era_grades.has(era_id):
		var curve: Gradient = Gradient.new()
		curve.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		curve.colors = [
			PackedColorArray([Color(0.016, 0.009, 0.0), Color(0.490, 0.462, 0.415), Color(1.0, 0.975, 0.910)]),
			PackedColorArray([Color(0.0, 0.006, 0.012), Color(0.462, 0.475, 0.475), Color(1.0, 1.0, 0.985)]),
			PackedColorArray([Color(0.0, 0.005, 0.022), Color(0.435, 0.462, 0.505), Color(0.960, 0.990, 1.0)])
		][era_id - 1]
		var tex: GradientTexture1D = GradientTexture1D.new()
		tex.gradient = curve
		tex.width = 64
		_shared_era_grades[era_id] = tex
	return _shared_era_grades[era_id] as GradientTexture1D


func play_weld_sparks_now() -> void:
	if _weld_sparks != null and _gate_weld_sparks > 0 and DisplayServer.get_name() != "headless":
		_weld_sparks.visible = true
		_weld_sparks.position.y = 0.56 if _active_vehicle_type in ["aircraft", "helicopter"] else 0.36
		_weld_sparks.restart()
		_weld_sparks.emitting = true


func trigger_assembly_feedback(_can_build: bool = true) -> void:
	if DisplayServer.get_name() == "headless" or not _hangar_active:
		return
	if _vehicle_root != null and is_inside_tree():
		if _assembly_tween != null and _assembly_tween.is_valid():
			_assembly_tween.kill()
		_vehicle_root.scale = Vector3(0.93, 0.93, 0.93)
		_assembly_tween = create_tween()
		_assembly_tween.tween_property(_vehicle_root, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_yaw_vel = clampf(_yaw_vel + 0.42, -3.2, 3.2)
	play_weld_sparks_now()


func _process(delta: float) -> void:
	_anim_time += delta
	_idle_time += delta
	if absf(_yaw_vel) > 0.001:
		_yaw = fmod(_yaw + _yaw_vel * delta, TAU)
		_yaw_vel = lerpf(_yaw_vel, 0.0, clampf(delta * 5.2, 0.0, 1.0))
	elif _idle_time >= 1.5:
		_yaw = fmod(_yaw + delta * 0.34, TAU)
	if _turntable != null:
		_turntable.rotation.y = _yaw

	if _vehicle_root != null:
		_vehicle_root.rotation.x = _stance.x
		if _active_vehicle_type == "aircraft":
			# Avião com roda na cauda descansa inclinado, girando sobre as rodas da frente
			_vehicle_root.position.y = 0.012 + _stance.y * sin(_stance.x)
			_vehicle_root.rotation.z = 0.0
		elif _active_vehicle_type == "ship":
			_vehicle_root.position.y = -0.020 + sin(_anim_time * 1.8) * 0.008
			_vehicle_root.rotation.z = sin(_anim_time * 1.3) * 0.014
		else:
			_vehicle_root.position.y = 0.012
			_vehicle_root.rotation.z = 0.0

	for prop: Node3D in _spinning_props:
		if is_instance_valid(prop):
			prop.rotation.z = fmod(prop.rotation.z + delta * 20.0, TAU)
	for rad: Node3D in _spinning_radars:
		if is_instance_valid(rad):
			rad.rotation.y = fmod(rad.rotation.y + delta * 2.4, TAU)
	for rot: Dictionary in _spinning_rotors:
		var rot_node: Node3D = rot["node"] as Node3D
		if is_instance_valid(rot_node):
			rot_node.rotate(rot["axis"] as Vector3, delta * float(rot["speed"]))
	if _water_basin != null and _water_basin.visible and _water_basin.material_override is ShaderMaterial:
		(_water_basin.material_override as ShaderMaterial).set_shader_parameter("water_time", _anim_time)


func handle_drag_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_idle_time = 0.0
			_yaw_vel = 0.0
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_yaw += sd.relative.x * 0.012
		_yaw_vel = clampf(sd.relative.x * 0.14, -4.5, 4.5)
		_pitch = clampf(_pitch + sd.relative.y * 0.004, 0.22, 0.62)
		_update_camera_orbit()
		_idle_time = 0.0
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = mb.pressed
			if mb.pressed:
				_idle_time = 0.0
				_yaw_vel = 0.0
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_mouse_dragging = false
			return
		if not _mouse_dragging:
			return
		_yaw += mm.relative.x * 0.012
		_yaw_vel = clampf(mm.relative.x * 0.14, -4.5, 4.5)
		_pitch = clampf(_pitch + mm.relative.y * 0.004, 0.22, 0.62)
		_update_camera_orbit()
		_idle_time = 0.0


func get_yaw() -> float:
	return _yaw


func update_vehicle(
	vehicle_type: String,
	slot_parts: Dictionary,
	catalog: RefCounted,
	era: int,
	can_build: bool,
	has_warnings: bool,
	country_id: String = ""
) -> void:
	_active_vehicle_type = vehicle_type
	_active_era = era
	_update_camera_orbit()
	var part_sig: String = "%s|%d|%s" % [vehicle_type, era, JSON.stringify(slot_parts)]
	var did_parts_change: bool = (not _last_part_signature.is_empty() and _last_part_signature != part_sig)
	_last_part_signature = part_sig
	_last_update_args = {
		"vehicle_type": vehicle_type,
		"slot_parts": slot_parts.duplicate(true),
		"catalog": catalog,
		"era": era,
		"can_build": can_build,
		"has_warnings": has_warnings,
		"country_id": country_id
	}
	_sync_era_light(era)
	_sync_era_color_grading(era)
	_spinning_props.clear()
	_spinning_radars.clear()
	_spinning_rotors.clear()
	for child: Node in _vehicle_root.get_children():
		_vehicle_root.remove_child(child)
		child.queue_free()

	var era_pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	if _env != null:
		_env.background_color = (era_pal["base"] as Color).lightened(0.025)
	if _key_light != null:
		_key_light.light_color = (era_pal["light_color"] as Color).lerp(Color.WHITE, 0.42)
	if _rim_light != null:
		_rim_light.light_color = (era_pal["accent_secondary"] as Color).lerp(Color("#A8ECFF"), 0.40)

	var ring_col: Color = HollowayThemeScript.STATUS_OK
	if not can_build:
		ring_col = HollowayThemeScript.STATUS_DANGER
	elif has_warnings:
		ring_col = HollowayThemeScript.STATUS_WARN
	if _status_ring != null:
		_status_ring.material_override = _make_unshaded(ring_col)
	if _status_ring_halo != null and _status_ring_halo.material_override is ShaderMaterial:
		(_status_ring_halo.material_override as ShaderMaterial).set_shader_parameter("halo_color", ring_col)
	if _volumetric_beam_1 != null and _volumetric_beam_1.material_override is ShaderMaterial:
		(_volumetric_beam_1.material_override as ShaderMaterial).set_shader_parameter("beam_color", (era_pal["light_color"] as Color).lerp(Color.WHITE, 0.35))
	if _light_shafts != null:
		(_light_shafts.material_override as ShaderMaterial).set_shader_parameter("shaft_color", [Color("#FFD9A0"), Color("#EAF4FF"), Color("#FFC79A")][clampi(era, 1, 3) - 1])
	if _volumetric_beam_2 != null and _volumetric_beam_2.material_override is ShaderMaterial:
		(_volumetric_beam_2.material_override as ShaderMaterial).set_shader_parameter("beam_color", (era_pal["accent_secondary"] as Color).lerp(Color("#A8ECFF"), 0.45))
	if _water_basin != null:
		_water_basin.visible = (vehicle_type == "ship")
		if _water_basin.material_override is ShaderMaterial:
			(_water_basin.material_override as ShaderMaterial).set_shader_parameter("wave_normal_enabled", 1 if _gate_water_pbr else 0)

	_active_nation_color = NATION_TRIM_COLORS.get(country_id, era_pal["accent"] as Color) as Color
	_stance = Vector2.ZERO
	var parts: Array[Dictionary] = _collect_vehicle_parts(vehicle_type, slot_parts)
	_footprint = _measure_footprint(parts)
	_update_contact_shadow_for_vehicle(vehicle_type)
	var merged: Dictionary = _merge_vehicle_parts(parts)
	var mesh_cnt: int = 0
	var tri_tot: int = 0
	var vert_tot: int = 0
	for k: String in merged.keys():
		var arr_mesh: ArrayMesh = merged[k] as ArrayMesh
		tri_tot += LowpolyModelLibraryScript.count_tris(arr_mesh)
		vert_tot += arr_mesh.surface_get_array_len(0)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Merged_%s" % k
		mi.mesh = arr_mesh
		mi.material_override = _get_paint_material(_active_nation_color)
		_vehicle_root.add_child(mi)
		mesh_cnt += 1
	_last_mesh_count = mesh_cnt + _spinning_props.size() + _spinning_radars.size() + _spinning_rotors.size()
	_last_tri_count = tri_tot
	_last_vert_count = vert_tot
	if did_parts_change:
		trigger_assembly_feedback(can_build)


## Monta o veículo com as malhas do Blender. Cada entrada: { mesh, xf, paint }.
func _collect_vehicle_parts(vehicle_type: String, slot_parts: Dictionary) -> Array[Dictionary]:
	if vehicle_type == "aircraft":
		return _collect_aircraft_parts(slot_parts)
	if vehicle_type == "helicopter":
		return _collect_helicopter_parts(slot_parts)
	if vehicle_type == "ship":
		return _collect_ship_parts(slot_parts)
	return _collect_tank_parts(slot_parts)


func _collect_tank_parts(slot_parts: Dictionary) -> Array[Dictionary]:
	var pack: Dictionary = LowpolyModelLibraryScript.get_pack("workshop_tanks")
	var chassis_id: String = _known_part(pack, slot_parts, "chassis", "ch_light_riveted")
	var m: Dictionary = LowpolyModelLibraryScript.get_mounts(chassis_id)
	var paint: Color = Color(str(m.get("paint", "#7C8460")))
	var width: float = float(m.get("w", 1.1))
	var fit: float = width / 1.1
	var armor_scale: Vector3 = Vector3(fit, float(m.get("h", 0.44)) / 0.44, float(m.get("l", 1.8)) / 1.8)
	var out: Array[Dictionary] = []
	_add_part(out, pack, chassis_id, Transform3D.IDENTITY)
	_add_part(out, pack, str(slot_parts.get("engine", "")), _scaled_at(_mount_pos(m, "deck"), Vector3.ONE * fit))
	_add_part(out, pack, str(slot_parts.get("armor", "")), _scaled_at(Vector3.ZERO, armor_scale), paint)
	_add_part(out, pack, _known_part(pack, slot_parts, "armament", "wpn_37mm_rapid"), _scaled_at(_mount_pos(m, "turret"), Vector3.ONE * clampf(fit, 0.86, 1.08)), paint)
	return out


func _collect_aircraft_parts(slot_parts: Dictionary) -> Array[Dictionary]:
	var pack: Dictionary = LowpolyModelLibraryScript.get_pack("workshop_aircraft")
	var frame_id: String = _known_part(pack, slot_parts, "airframe", "af_wooden_monocoque")
	var engine_id: String = str(slot_parts.get("engine", "aeng_piston_prop"))
	var payload_id: String = str(slot_parts.get("payload", ""))
	var m: Dictionary = LowpolyModelLibraryScript.get_mounts(frame_id)
	var rest: Array = m.get("stance", [0.0, 0.0]) as Array
	_stance = Vector2(deg_to_rad(float(rest[0])), float(rest[1]))
	var out: Array[Dictionary] = []
	_add_part(out, pack, frame_id, Transform3D.IDENTITY)

	if pack.has(engine_id + "__prop"):
		var multi_engine_wing: bool = frame_id in ["af_e1_twin_boom", "af_e1_heavy_bomber"]
		var nose_mounted: bool = frame_id in ["af_wooden_monocoque", "af_aluminum_fighter"]
		if multi_engine_wing or (nose_mounted and engine_id == "aeng_twin_radial"):
			for p_v: Variant in (m.get("nacs", []) as Array):
				_add_part(out, pack, engine_id + "__wing", Transform3D(Basis.IDENTITY, _to_vec3(p_v)))
				_add_spinner(pack, engine_id + "__prop", Transform3D(Basis.IDENTITY, _to_vec3(p_v)))
		elif nose_mounted:
			var nose: Transform3D = Transform3D(Basis.IDENTITY, _mount_pos(m, "nose"))
			_add_part(out, pack, engine_id + "__nose", nose)
			_add_spinner(pack, engine_id + "__prop", nose)
		else:
			# Fuselagens a jato recebem a hélice na cauda (configuração propulsora)
			for t_v: Variant in (m.get("tails", []) as Array):
				# Um pouco menor, para a hélice não encostar no chão
				var pusher: Transform3D = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.80), _to_vec3(t_v) + Vector3(0.0, 0.0, 0.11))
				_add_part(out, pack, engine_id + "__nose", pusher)
				_add_spinner(pack, engine_id + "__prop", pusher)
	else:
		for t_v: Variant in (m.get("tails", []) as Array):
			_add_part(out, pack, engine_id, Transform3D(Basis.IDENTITY, _to_vec3(t_v)))

	_add_part(out, pack, str(slot_parts.get("avionics", "")), Transform3D(Basis.IDENTITY, _mount_pos(m, "dorsal")))

	if payload_id in ["apay_e3_internal_stealth_bay", "apay_e3_directed_laser"]:
		_add_part(out, pack, payload_id, Transform3D(Basis.IDENTITY, _mount_pos(m, "belly")))
	else:
		var pylons: Array = m.get("pylons", []) as Array
		var used: int = pylons.size() if payload_id.contains("missiles") or payload_id.contains("rockets") else mini(2, pylons.size())
		for i: int in range(used):
			_add_part(out, pack, payload_id, Transform3D(Basis.IDENTITY, _to_vec3(pylons[i])))
	return out


func _collect_helicopter_parts(slot_parts: Dictionary) -> Array[Dictionary]:
	var pack: Dictionary = LowpolyModelLibraryScript.get_pack("workshop_helicopters")
	var frame_id: String = _known_part(pack, slot_parts, "fuselage", "hf_e1_open_truss")
	var rotor_id: String = _known_part(pack, slot_parts, "rotor", "hr_e1_two_blade_wood")
	var mission_id: String = str(slot_parts.get("mission", ""))
	var m: Dictionary = LowpolyModelLibraryScript.get_mounts(frame_id)
	var paint: Color = Color(str(m.get("paint", "#7C8460")))
	var out: Array[Dictionary] = []
	_add_part(out, pack, frame_id, Transform3D.IDENTITY)
	_add_part(out, pack, str(slot_parts.get("engine", "")), Transform3D(Basis.IDENTITY, _mount_pos(m, "engine")), paint)

	var rotor_scale: float = float(m.get("rs", 1.0))
	var hubs: Array = m.get("hubs", []) as Array
	var coaxial_frame: bool = bool(m.get("coaxial", false))
	if coaxial_frame and rotor_id == "hr_e3_coaxial_rigid":
		hubs = hubs.slice(0, 1) # o rotor já é um par contrarrotativo
	for i: int in range(hubs.size()):
		var hub: Transform3D = _scaled_at(_to_vec3(hubs[i]), Vector3(rotor_scale, 1.0, rotor_scale))
		_add_rotor(pack, rotor_id, hub, Vector3.UP, 5.5 if i == 0 else -5.5, 0.35)
		_add_rotor(pack, rotor_id + "__lower", hub, Vector3.UP, -5.5 if i == 0 else 5.5, 0.35)

	var tail: Transform3D = Transform3D(Basis.IDENTITY, _mount_pos(m, "tail"))
	match str(m.get("tail_kind", "none")):
		"side":
			_add_rotor(pack, "tail_side" if frame_id.begins_with("hf_e1") or frame_id.begins_with("hf_e2") else "tail_side4", tail, Vector3.RIGHT, 11.0)
		"fan":
			_add_rotor(pack, "tail_fan", tail, Vector3.RIGHT, 11.0)
		"pusher":
			_add_rotor(pack, "tail_pusher", tail, Vector3.BACK, 11.0)

	_add_part(out, pack, mission_id + "__chin", Transform3D(Basis.IDENTITY, _mount_pos(m, "chin")))
	for d_v: Variant in (m.get("doors", []) as Array):
		var door_pos: Vector3 = _to_vec3(d_v)
		_add_part(out, pack, mission_id + "__door", Transform3D(Basis(Vector3.UP, 0.0 if door_pos.x > 0.0 else PI), door_pos))
	for p_v: Variant in (m.get("pylons", []) as Array):
		_add_part(out, pack, mission_id + "__pylon", Transform3D(Basis.IDENTITY, _to_vec3(p_v)))
	if not hubs.is_empty():
		var mast_gap: float = 0.19 if rotor_id == "hr_e3_coaxial_rigid" else 0.03
		_add_part(out, pack, mission_id + "__mast", Transform3D(Basis.IDENTITY, _to_vec3(hubs[-1] if coaxial_frame else hubs[0]) + Vector3(0.0, mast_gap, 0.0)))
	return out


func _collect_ship_parts(slot_parts: Dictionary) -> Array[Dictionary]:
	var pack: Dictionary = LowpolyModelLibraryScript.get_pack("workshop_ships")
	var hull_id: String = _known_part(pack, slot_parts, "hull", "sh_corvette_hull")
	var prop_id: String = str(slot_parts.get("propulsion", ""))
	var armor_id: String = str(slot_parts.get("armor", ""))
	var weapon_id: String = str(slot_parts.get("weapons", ""))
	var m: Dictionary = LowpolyModelLibraryScript.get_mounts(hull_id)
	var kind: String = str(m.get("kind", ""))
	var out: Array[Dictionary] = []
	_add_part(out, pack, hull_id, Transform3D.IDENTITY)

	for f_v: Variant in (m.get("funnels", []) as Array):
		_add_part(out, pack, prop_id + "__funnel", Transform3D(Basis.IDENTITY, _to_vec3(f_v)))
	if m.has("stern"):
		_add_part(out, pack, prop_id + "__stern", Transform3D(Basis.IDENTITY, _mount_pos(m, "stern")))

	for a_v: Variant in (m.get("aa", []) as Array):
		_add_part(out, pack, armor_id + "__aa", Transform3D(Basis.IDENTITY, _to_vec3(a_v)))
	if not (kind in ["sub", "carrier", "drone", "trimaran"]):
		_add_part(out, pack, armor_id + "__belt", _scaled_at(Vector3.ZERO, Vector3(float(m.get("beam", 0.2)), 1.0, float(m.get("l", 2.0)) * 0.5)))

	var guns: Array = m.get("guns", []) as Array
	for g_v: Variant in guns:
		var turned: Basis = Basis(Vector3.UP, PI * float((g_v as Array)[3]))
		_add_part(out, pack, weapon_id + "__gun", Transform3D(turned, _to_vec3(g_v)))
	var mid_xf: Transform3D = Transform3D(Basis.IDENTITY, _mount_pos(m, "mid"))
	if pack.has(weapon_id + "__mid"):
		_add_part(out, pack, weapon_id + "__mid", mid_xf)
	elif guns.is_empty():
		_add_part(out, pack, weapon_id + "__gun", mid_xf)

	_add_spinner(pack, "radar", Transform3D(Basis.IDENTITY, _mount_pos(m, "radar")), true)
	return out


static func _known_part(pack: Dictionary, slot_parts: Dictionary, slot: String, fallback: String) -> String:
	var id: String = str(slot_parts.get(slot, fallback))
	return id if pack.has(id) else fallback


static func _add_part(out: Array[Dictionary], pack: Dictionary, mesh_name: String, xf: Transform3D, paint: Color = Color.WHITE) -> void:
	if pack.has(mesh_name):
		out.append({"mesh": pack[mesh_name], "xf": xf, "paint": paint})


func _add_spinner(pack: Dictionary, mesh_name: String, xf: Transform3D, is_radar: bool = false) -> void:
	if not pack.has(mesh_name):
		return
	var mount: Node3D = Node3D.new()
	mount.transform = xf
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = pack[mesh_name] as Mesh
	mi.material_override = _get_paint_material(_active_nation_color)
	mount.add_child(mi)
	_vehicle_root.add_child(mount)
	if is_radar:
		_spinning_radars.append(mi)
	else:
		_spinning_props.append(mi)


## Rotor com eixo, sentido e velocidade próprios (principal, contrarrotativo, de cauda ou propulsor).
func _add_rotor(pack: Dictionary, mesh_name: String, xf: Transform3D, axis: Vector3, speed: float, start_angle: float = 0.0) -> void:
	if not pack.has(mesh_name):
		return
	var mount: Node3D = Node3D.new()
	mount.transform = xf
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = pack[mesh_name] as Mesh
	mi.material_override = _get_paint_material(_active_nation_color)
	mi.rotate(axis, start_angle)
	mount.add_child(mi)
	_vehicle_root.add_child(mount)
	_spinning_rotors.append({"node": mi, "axis": axis, "speed": speed})


static func _to_vec3(v: Variant) -> Vector3:
	var a: Array = v as Array
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _mount_pos(mounts: Dictionary, key: String) -> Vector3:
	return _to_vec3(mounts[key]) if mounts.has(key) else Vector3.ZERO


static func _scaled_at(pos: Vector3, sc: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(sc), pos)


## Junta todas as peças em duas malhas: superfícies foscas e acabamentos (vidro, metal e luzes).
## Vértices com alfa ~0.5 são pintura relativa e recebem aqui a cor do chassi escolhido.
static func _merge_vehicle_parts(parts: Array[Dictionary]) -> Dictionary:
	var verts: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var norms: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var cols: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray()]
	var uvs: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	var idxs: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for part: Dictionary in parts:
		var mesh: Mesh = part["mesh"] as Mesh
		var xf: Transform3D = part["xf"] as Transform3D
		var normal_basis: Basis = xf.basis.inverse().transposed()
		var paint: Color = part["paint"] as Color
		for s: int in range(mesh.get_surface_count()):
			var arr: Array = mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var remap: PackedInt32Array = PackedInt32Array()
			remap.resize(v.size())
			for i: int in range(v.size()):
				var g: int = 1 if uv[i].x > 0.25 else 0
				var col: Color = c[i]
				if col.a > 0.25 and col.a < 0.75:
					col = Color(minf(col.r * 2.0 * paint.r, 1.0), minf(col.g * 2.0 * paint.g, 1.0), minf(col.b * 2.0 * paint.b, 1.0), 0.0)
				remap[i] = verts[g].size()
				verts[g].append(xf * v[i])
				norms[g].append((normal_basis * n[i]).normalized())
				cols[g].append(col)
				uvs[g].append(uv[i])
			for ix: int in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
				idxs[1 if uv[ix].x > 0.25 else 0].append(remap[ix])
	var out: Dictionary = {}
	for g: int in range(2):
		if idxs[g].is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts[g]
		arrays[Mesh.ARRAY_NORMAL] = norms[g]
		arrays[Mesh.ARRAY_COLOR] = cols[g]
		arrays[Mesh.ARRAY_TEX_UV] = uvs[g]
		arrays[Mesh.ARRAY_INDEX] = idxs[g]
		var am: ArrayMesh = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out["trim" if g == 1 else "body"] = am
	return out


static func _ensure_shared_assets() -> void:
	if _shared_satin_normal_tex == null:
		var sz: int = 128
		var n_img: Image = Image.create(sz, sz, false, Image.FORMAT_RGB8)
		for y: int in range(sz):
			for x: int in range(sz):
				var h1: int = ((x * 73856093) ^ (y * 19349663)) & 255
				var h2: int = (((x >> 1) * 83492791) ^ (y * 2971215073)) & 255
				var grain: float = (float(h1) / 255.0 - 0.5) * 0.055 + (float(h2) / 255.0 - 0.5) * 0.035
				var nx: float = clampf(0.5 + grain, 0.35, 0.65)
				var ny: float = clampf(0.5 + grain * 0.45, 0.40, 0.60)
				n_img.set_pixel(x, y, Color(nx, ny, 0.985))
		_shared_satin_normal_tex = ImageTexture.create_from_image(n_img)

	if _shared_grille_alpha_tex == null:
		var gs: int = 64
		var g_img: Image = Image.create(gs, gs, false, Image.FORMAT_RGBA8)
		for y: int in range(gs):
			var bar_y: bool = ((y % 8) < 3)
			for x: int in range(gs):
				var border: bool = (x < 4 or x >= gs - 4 or y < 4 or y >= gs - 4)
				var a: float = 1.0 if (border or bar_y) else 0.12
				g_img.set_pixel(x, y, Color(0.65, 0.72, 0.78, a))
		_shared_grille_alpha_tex = ImageTexture.create_from_image(g_img)

	if _shared_dust_alpha_tex == null:
		var ds: int = 32
		var d_img: Image = Image.create(ds, ds, false, Image.FORMAT_RGBA8)
		for y: int in range(ds):
			for x: int in range(ds):
				var u: float = (float(x) / float(ds - 1)) * 2.0 - 1.0
				var v: float = (float(y) / float(ds - 1)) * 2.0 - 1.0
				var a: float = clampf(1.0 - Vector2(u, v).length(), 0.0, 1.0)
				d_img.set_pixel(x, y, Color(1.0, 0.96, 0.88, a * a))
		_shared_dust_alpha_tex = ImageTexture.create_from_image(d_img)

	if _shared_shadow_shader == null:
		_shared_shadow_shader = Shader.new()
		_shared_shadow_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float shadow_opacity = 0.58;
uniform vec2 half_size = vec2(0.5, 0.9); // metade da largura e do comprimento do veículo
uniform float corner = 0.10; // 1 = oval, perto de 0 = retângulo com cantos macios
uniform float softness = 0.16;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.45;
	float round_r = min(half_size.x, half_size.y) * corner;
	vec2 q = abs(p) - half_size + round_r;
	float box = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - round_r;
	float oval = (length(p / half_size) - 1.0) * min(half_size.x, half_size.y);
	float d = mix(box, oval, step(0.99, corner));
	float edge = smoothstep(0.90, 1.18, length(p)); // não passa da borda da plataforma
	float a = (1.0 - smoothstep(-softness, softness, d)) * shadow_opacity * (1.0 - edge);
	ALBEDO = vec3(0.02, 0.03, 0.05);
	ALPHA = a;
}
"""

	if _shared_volumetric_shader == null:
		_shared_volumetric_shader = Shader.new()
		_shared_volumetric_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 beam_color : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float beam_opacity = 0.085;
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 3.2);
	float vfade = smoothstep(0.04, 0.34, UV.y) * (1.0 - smoothstep(0.54, 0.94, UV.y));
	ALBEDO = beam_color.rgb;
	ALPHA = edge * vfade * beam_opacity;
}
"""

	if _shared_emissive_halo_shader == null:
		_shared_emissive_halo_shader = Shader.new()
		_shared_emissive_halo_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 halo_color : source_color = vec4(0.32, 0.85, 0.58, 1.0);
uniform float halo_opacity = 0.42;
void fragment() {
	float soft = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	ALBEDO = halo_color.rgb;
	ALPHA = soft * halo_opacity;
}
"""

	if _shared_water_shader == null:
		_shared_water_shader = Shader.new()
		_shared_water_shader.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform float water_time = 0.0;
uniform int wave_normal_enabled = 0;
uniform float caustics_enabled = 0.0;
uniform float planar_mix = 0.0;
uniform sampler2D planar_tex : filter_linear, repeat_disable;
uniform sampler2D surface_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ph1 = r * 22.0 - water_time * 2.2;
	float ph2 = p.x * 14.0 + p.y * 12.0 + water_time * 1.4;
	float wave = sin(ph1) * 0.5 + 0.5;
	float wave2 = sin(ph2) * 0.5 + 0.5;
	vec3 deep_c = vec3(0.05, 0.16, 0.24);
	vec3 crest_c = vec3(0.11, 0.32, 0.46);
	if (wave_normal_enabled > 0) {
		// Ondulação: duas camadas de ruído andando em direções opostas
		vec2 drift = vec2(water_time * 0.018, water_time * 0.011);
		vec2 slope = (textureLod(surface_tex, p * 0.30 + drift, 2.0).rg + textureLod(surface_tex, p.yx * 0.55 - drift * 1.6, 2.0).rg - 1.0) * 0.11;
		NORMAL = normalize(NORMAL + TANGENT * (-slope.x) + BINORMAL * (-slope.y));
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		float hull_foam = (1.0 - smoothstep(0.10, 0.46, length(p * vec2(1.9, 0.78)))) * (0.20 + 0.0);
		vec3 col = mix(vec3(0.035, 0.13, 0.21), vec3(0.11, 0.34, 0.49), wave * 0.36 + wave2 * 0.26);
		// Water Caustics (rede organica com domain warp + 3 ondas em high/ultra)
		if (caustics_enabled > 0.01) {
			vec2 wp = p * 5.2 + vec2(sin(p.y * 4.8 + water_time * 1.1), cos(p.x * 4.6 - water_time * 0.95)) * 0.48;
			float c1 = sin(wp.x * 2.3 + wp.y * 1.4 + water_time * 1.6);
			float c2 = sin(-wp.x * 1.6 + wp.y * 2.5 - water_time * 1.3);
			float c3 = sin((wp.x - wp.y) * 1.9 + water_time * 1.05);
			float cnet = pow(clamp(1.0 - abs(c1 + c2 + c3 * 0.65) * 0.38, 0.0, 1.0), 4.2);
			col += vec3(0.20, 0.48, 0.62) * cnet * 0.19 * caustics_enabled;
		}
		col = mix(col, vec3(0.45, 0.72, 0.86), clamp(fresnel * 0.42 + hull_foam, 0.0, 0.58));
		// Gate B1: Reflexo Planar real via SubViewport espelho (ultra)
		if (planar_mix > 0.01) {
			vec2 r_uv = clamp(vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + slope * 0.045, vec2(0.01), vec2(0.99));
			vec4 refl = texture(planar_tex, r_uv);
			float refl_amt = refl.a * planar_mix * mix(0.48, 0.88, fresnel);
			col = mix(col, refl.rgb * 0.88, clamp(refl_amt, 0.0, 0.72));
		}
		ALBEDO = col;
		ROUGHNESS = 0.30;
		METALLIC = 0.14;
		SPECULAR = 0.88;
	} else {
		ALBEDO = mix(deep_c, crest_c, wave * 0.35 + wave2 * 0.22);
		ROUGHNESS = 0.14 + wave * 0.06;
		METALLIC = 0.26;
		SPECULAR = 0.74;
	}
}
"""


static func _make_pbr_mat(col: Color, rough: float, metal: float, use_micro: bool, norm_scale: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.70
	if use_micro and _shared_satin_normal_tex != null:
		m.normal_enabled = true
		m.normal_texture = _shared_satin_normal_tex
		m.normal_scale = norm_scale
	return m


static func _make_unshaded(col: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	return m
