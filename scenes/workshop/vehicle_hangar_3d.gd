class_name VehicleHangar3D
extends Node3D

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")

var _camera: Camera3D
var _env: Environment
var _key_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _fill_light: OmniLight3D

var _turntable: Node3D
var _pedestal_mesh: MeshInstance3D
var _water_basin: MeshInstance3D
var _status_ring: MeshInstance3D
var _vehicle_root: Node3D
var _spinning_props: Array[Node3D] = []

var _active_vehicle_type: String = "tank"
var _yaw: float = 0.62
var _idle_time: float = 2.0
var _anim_time: float = 0.0
var _mouse_dragging: bool = false


func _ready() -> void:
	var env_node: WorldEnvironment = WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = HollowayThemeScript.BG_OCEAN
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#C8D4E0")
	_env.ambient_light_energy = 0.76
	env_node.environment = _env
	add_child(env_node)

	_camera = Camera3D.new()
	_camera.fov = 36.0
	_camera.near = 0.1
	_camera.far = 30.0
	add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 1.48, 3.62), Vector3(0.0, 0.34, 0.0), Vector3.UP)

	# Studio 3-Point Lighting (Warm Key + Cyan Metallic Rim + Soft Frontal Fill)
	_key_light = DirectionalLight3D.new()
	_key_light.rotation_degrees = Vector3(-46.0, 36.0, 0.0)
	_key_light.light_energy = 1.58
	_key_light.light_color = Color("#FFE8C2")
	add_child(_key_light)

	_rim_light = DirectionalLight3D.new()
	_rim_light.rotation_degrees = Vector3(-24.0, -144.0, 0.0)
	_rim_light.light_energy = 0.94
	_rim_light.light_color = HollowayThemeScript.ACCENT_SCIENCE
	add_child(_rim_light)

	_fill_light = OmniLight3D.new()
	_fill_light.position = Vector3(-2.4, 1.5, 2.5)
	_fill_light.omni_range = 9.0
	_fill_light.light_energy = 0.64
	_fill_light.light_color = Color("#E8F0F8")
	add_child(_fill_light)

	_turntable = Node3D.new()
	_turntable.name = "Turntable"
	_turntable.rotation.y = _yaw
	add_child(_turntable)

	_build_technical_pedestal()

	_vehicle_root = Node3D.new()
	_vehicle_root.name = "VehicleRoot"
	_turntable.add_child(_vehicle_root)


func _build_technical_pedestal() -> void:
	var rim_mat: StandardMaterial3D = _make_mat(Color("#2D4056"), 0.34, 0.68)
	var deck_mat: StandardMaterial3D = _make_mat(Color("#1A2634"), 0.52, 0.42)
	var rib_mat: StandardMaterial3D = _make_mat(Color("#5F7690"), 0.28, 0.78)

	# Outer chamfered metallic base ring
	var base_cyl: CylinderMesh = CylinderMesh.new()
	base_cyl.top_radius = 1.50
	base_cyl.bottom_radius = 1.60
	base_cyl.height = 0.11
	base_cyl.radial_segments = 48
	_pedestal_mesh = MeshInstance3D.new()
	_pedestal_mesh.mesh = base_cyl
	_pedestal_mesh.position = Vector3(0.0, -0.06, 0.0)
	_pedestal_mesh.material_override = rim_mat
	_turntable.add_child(_pedestal_mesh)

	# Recessed dark steel inspection deck
	var inner_cyl: CylinderMesh = CylinderMesh.new()
	inner_cyl.top_radius = 1.38
	inner_cyl.bottom_radius = 1.38
	inner_cyl.height = 0.02
	inner_cyl.radial_segments = 48
	var inner_deck: MeshInstance3D = MeshInstance3D.new()
	inner_deck.mesh = inner_cyl
	inner_deck.position = Vector3(0.0, -0.002, 0.0)
	inner_deck.material_override = deck_mat
	_turntable.add_child(inner_deck)

	# 8 radial docking lugs / technical calibration ribs around turntable
	for i: int in range(8):
		var ang: float = float(i) * (TAU / 8.0)
		var lug: MeshInstance3D = _add_box(_turntable, Vector3(0.06, 0.035, 0.18), Vector3(sin(ang) * 1.34, 0.008, cos(ang) * 1.34), rib_mat)
		lug.rotation.y = ang

	# Deep reflective water basin for Naval Hulls
	var water_cyl: CylinderMesh = CylinderMesh.new()
	water_cyl.top_radius = 1.36
	water_cyl.bottom_radius = 1.36
	water_cyl.height = 0.032
	water_cyl.radial_segments = 48
	_water_basin = MeshInstance3D.new()
	_water_basin.mesh = water_cyl
	_water_basin.position = Vector3(0.0, 0.008, 0.0)
	_water_basin.material_override = _make_mat(Color("#10324A"), 0.12, 0.25)
	_water_basin.visible = false
	_turntable.add_child(_water_basin)

	# Emissive Engineering Status Ring
	var ring_torus: TorusMesh = TorusMesh.new()
	ring_torus.inner_radius = 1.43
	ring_torus.outer_radius = 1.50
	ring_torus.rings = 48
	ring_torus.ring_segments = 16
	_status_ring = MeshInstance3D.new()
	_status_ring.mesh = ring_torus
	_status_ring.position = Vector3(0.0, 0.012, 0.0)
	_status_ring.material_override = _make_unshaded(HollowayThemeScript.STATUS_OK)
	_turntable.add_child(_status_ring)


func _process(delta: float) -> void:
	_anim_time += delta
	_idle_time += delta
	if _idle_time >= 1.5:
		_yaw = fmod(_yaw + delta * 0.38, TAU)
	if _turntable != null:
		_turntable.rotation.y = _yaw

	if _vehicle_root != null:
		if _active_vehicle_type == "aircraft":
			_vehicle_root.position.y = 0.48 + sin(_anim_time * 2.4) * 0.032
			_vehicle_root.rotation.z = sin(_anim_time * 1.6) * 0.038
		elif _active_vehicle_type == "ship":
			_vehicle_root.position.y = 0.025 + sin(_anim_time * 1.9) * 0.014
			_vehicle_root.rotation.z = sin(_anim_time * 1.4) * 0.018
		else:
			_vehicle_root.position.y = 0.0
			_vehicle_root.rotation.z = 0.0

	for prop: Node3D in _spinning_props:
		if is_instance_valid(prop):
			prop.rotation.z = fmod(prop.rotation.z + delta * 18.0, TAU)


func handle_drag_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_idle_time = 0.0
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_yaw += sd.relative.x * 0.012
		_idle_time = 0.0
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = mb.pressed
			if mb.pressed:
				_idle_time = 0.0
	elif _mouse_dragging and event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw += mm.relative.x * 0.012
		_idle_time = 0.0


func get_yaw() -> float:
	return _yaw


func update_vehicle(
	vehicle_type: String,
	slot_parts: Dictionary,
	catalog: RefCounted,
	era: int,
	can_build: bool,
	has_warnings: bool
) -> void:
	_active_vehicle_type = vehicle_type
	_spinning_props.clear()
	for child: Node in _vehicle_root.get_children():
		_vehicle_root.remove_child(child)
		child.queue_free()

	var era_pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	if _env != null:
		_env.background_color = (era_pal["base"] as Color).lightened(0.03)
	if _key_light != null:
		_key_light.light_color = (era_pal["light_color"] as Color).lerp(Color.WHITE, 0.25)

	var ring_col: Color = HollowayThemeScript.STATUS_OK
	if not can_build:
		ring_col = HollowayThemeScript.STATUS_DANGER
	elif has_warnings:
		ring_col = HollowayThemeScript.STATUS_WARN
	if _status_ring != null:
		_status_ring.material_override = _make_unshaded(ring_col)
	if _water_basin != null:
		_water_basin.visible = (vehicle_type == "ship")

	if vehicle_type == "aircraft":
		_build_aircraft(slot_parts, catalog, era_pal["accent"] as Color)
	elif vehicle_type == "ship":
		_build_ship(slot_parts, catalog, era_pal["accent"] as Color)
	else:
		_build_tank(slot_parts, catalog, era_pal["accent"] as Color)


func _build_tank(slot_parts: Dictionary, catalog: RefCounted, accent_col: Color) -> void:
	var ch_id: String = str(slot_parts.get("chassis", "ch_light_riveted"))
	var eng_id: String = str(slot_parts.get("engine", "eng_gas_inline"))
	var arm_id: String = str(slot_parts.get("armor", "arm_thin_plate"))
	var wpn_id: String = str(slot_parts.get("armament", "wpn_37mm_rapid"))

	var ch_part: Dictionary = catalog.get_part(ch_id) if catalog != null else {}
	var arm_part: Dictionary = catalog.get_part(arm_id) if catalog != null else {}
	var wpn_part: Dictionary = catalog.get_part(wpn_id) if catalog != null else {}

	var base_col: Color = Color("#4E6148")
	if ch_id == "ch_mbt_composite":
		base_col = Color("#4A5D6E")
	elif ch_id == "ch_autonomous_ugv":
		base_col = Color("#2D3E52")

	var hull_mat: StandardMaterial3D = _make_mat(base_col, 0.44, 0.34)
	var armor_mat: StandardMaterial3D = _make_mat(base_col.lightened(0.14), 0.38, 0.44)
	var dark_mat: StandardMaterial3D = _make_mat(Color("#182028"), 0.68, 0.28)
	var steel_mat: StandardMaterial3D = _make_mat(Color("#738699"), 0.28, 0.75)
	var accent_mat: StandardMaterial3D = _make_unshaded(accent_col)

	var w_factor: float = clampf(float(ch_part.get("weight", 12)) / 16.0, 0.80, 1.30)
	var hull_w: float = 0.82 * w_factor
	var hull_l: float = 1.50 * clampf(w_factor, 0.86, 1.24)
	var hull_h: float = 0.32 if ch_id != "ch_autonomous_ugv" else 0.25

	# 1. CHASSIS + SLOPED NOSE + DETAILED TRACK ASSEMBLIES
	var hull: MeshInstance3D = _add_box(_vehicle_root, Vector3(hull_w, hull_h, hull_l * 0.88), Vector3(0.0, 0.26, 0.04), hull_mat)
	hull.name = "ChassisHull"
	var nose_wedge: MeshInstance3D = _add_prism(_vehicle_root, Vector3(hull_w * 0.98, 0.24, hull_h), Vector3(0.0, 0.26, -hull_l * 0.40 - 0.11), hull_mat)
	nose_wedge.rotation_degrees = Vector3(-90.0, 0.0, 0.0)

	var track_w: float = 0.19 * w_factor
	for side: float in [-1.0, 1.0]:
		var tx: float = side * (hull_w * 0.5 + track_w * 0.44)
		_add_box(_vehicle_root, Vector3(track_w, 0.25, hull_l * 1.04), Vector3(tx, 0.14, 0.0), dark_mat)
		_add_box(_vehicle_root, Vector3(track_w * 1.04, 0.03, hull_l * 1.06), Vector3(tx, 0.275, 0.0), hull_mat)

		# Drive sprocket + idler + roadwheels
		var wheels: int = 4 if ch_id == "ch_light_riveted" else (6 if ch_id in ["ch_heavy_cast", "ch_mbt_composite", "ch_autonomous_ugv"] else 5)
		for wi: int in range(wheels):
			var wz: float = lerpf(-hull_l * 0.40, hull_l * 0.40, float(wi) / float(maxi(1, wheels - 1)))
			var wcyl: MeshInstance3D = _add_cyl(_vehicle_root, 0.095, track_w * 1.10, Vector3(tx, 0.11, wz), steel_mat)
			wcyl.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		for end_z: float in [-hull_l * 0.48, hull_l * 0.48]:
			var spr: MeshInstance3D = _add_cyl(_vehicle_root, 0.085, track_w * 1.12, Vector3(tx, 0.18, end_z), steel_mat)
			spr.rotation_degrees = Vector3(0.0, 0.0, 90.0)

	if ch_id in ["ch_torsion_bar", "ch_mbt_composite", "ch_autonomous_ugv"]:
		for side: float in [-1.0, 1.0]:
			_add_box(_vehicle_root, Vector3(0.04, 0.16, hull_l * 1.00), Vector3(side * (hull_w * 0.5 + track_w * 0.94), 0.23, 0.0), armor_mat)
	if ch_id == "ch_autonomous_ugv":
		_add_box(_vehicle_root, Vector3(hull_w * 0.68, 0.04, 0.05), Vector3(0.0, 0.35, -hull_l * 0.52), _make_unshaded(HollowayThemeScript.ACCENT_SCIENCE))

	# 2. ENGINE DECK (REAR LOUVERS, EXHAUSTS, TURBINES)
	var rear_z: float = hull_l * 0.30
	_add_box(_vehicle_root, Vector3(hull_w * 0.74, 0.03, 0.36), Vector3(0.0, 0.43, rear_z), dark_mat)
	match eng_id:
		"eng_gas_inline":
			var ex1: MeshInstance3D = _add_cyl(_vehicle_root, 0.036, 0.38, Vector3(hull_w * 0.28, 0.42, rear_z + 0.18), steel_mat)
			ex1.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		"eng_radial_air":
			_add_cyl(_vehicle_root, 0.24, 0.12, Vector3(0.0, 0.46, rear_z), steel_mat)
			_add_cyl(_vehicle_root, 0.16, 0.14, Vector3(0.0, 0.47, rear_z), dark_mat)
		"eng_v12_diesel":
			for s: float in [-1.0, 1.0]:
				var vp: MeshInstance3D = _add_cyl(_vehicle_root, 0.046, 0.44, Vector3(s * hull_w * 0.26, 0.46, rear_z + 0.14), dark_mat)
				vp.rotation_degrees = Vector3(72.0, 0.0, 0.0)
		"eng_supercharged_v12":
			_add_box(_vehicle_root, Vector3(hull_w * 0.74, 0.12, 0.42), Vector3(0.0, 0.47, rear_z), steel_mat)
			for s: float in [-1.0, 1.0]:
				var sp: MeshInstance3D = _add_cyl(_vehicle_root, 0.052, 0.50, Vector3(s * hull_w * 0.30, 0.50, rear_z + 0.16), dark_mat)
				sp.rotation_degrees = Vector3(68.0, 0.0, 0.0)
		"eng_gas_turbine":
			_add_box(_vehicle_root, Vector3(hull_w * 0.78, 0.11, 0.44), Vector3(0.0, 0.46, rear_z), armor_mat)
			_add_box(_vehicle_root, Vector3(hull_w * 0.58, 0.09, 0.06), Vector3(0.0, 0.32, hull_l * 0.49), _make_unshaded(HollowayThemeScript.STATUS_WARN))
		"eng_hybrid_stealth":
			_add_box(_vehicle_root, Vector3(hull_w * 0.80, 0.09, 0.46), Vector3(0.0, 0.44, rear_z), dark_mat)
			_add_box(_vehicle_root, Vector3(hull_w * 0.62, 0.04, 0.05), Vector3(0.0, 0.49, rear_z + 0.18), _make_unshaded(HollowayThemeScript.ACCENT_SCIENCE))

	# 3. ARMOR PACKAGE (GLACIS + SIDE SKIRTS / ERA / APS)
	var def_val: float = float(arm_part.get("defense", 30))
	var turret_y: float = 0.54 if ch_id != "ch_autonomous_ugv" else 0.46
	if arm_id in ["arm_sloped_steel", "arm_spaced_composite", "arm_era_reactive", "arm_active_cyber"]:
		var glacis: MeshInstance3D = _add_prism(_vehicle_root, Vector3(hull_w * 0.96, 0.28, 0.34), Vector3(0.0, 0.34, -hull_l * 0.42), armor_mat)
		glacis.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	elif arm_id == "arm_rolled_homogeneous":
		_add_box(_vehicle_root, Vector3(hull_w * 0.94, 0.22, 0.10), Vector3(0.0, 0.30, -hull_l * 0.48), steel_mat)

	if arm_id == "arm_spaced_composite":
		for side: float in [-1.0, 1.0]:
			_add_box(_vehicle_root, Vector3(0.036, 0.25, hull_l * 0.84), Vector3(side * (hull_w * 0.5 + track_w + 0.055), 0.30, -0.04), steel_mat)
	elif arm_id == "arm_era_reactive":
		var brick_mat: StandardMaterial3D = _make_mat(Color("#5E7353"), 0.42, 0.36)
		for bx: float in [-0.24, -0.08, 0.08, 0.24]:
			_add_box(_vehicle_root, Vector3(0.13, 0.06, 0.14), Vector3(bx, 0.42, -hull_l * 0.36), brick_mat)

	# 4. CHAMFERED TURRET + COMMANDER CUPOLA + ANTENNA + CANNON
	var fp_val: float = float(wpn_part.get("firepower", 40))
	var tur_w: float = clampf(0.55 + def_val * 0.0014, 0.55, 0.82)
	var tur_l: float = clampf(0.64 + fp_val * 0.0018, 0.64, 0.94)
	var tur_h: float = 0.25 if ch_id != "ch_autonomous_ugv" else 0.19
	_add_box(_vehicle_root, Vector3(tur_w, tur_h, tur_l), Vector3(0.0, turret_y, -0.05), armor_mat)
	var cheek_front: MeshInstance3D = _add_prism(_vehicle_root, Vector3(tur_w * 0.94, 0.16, tur_h * 0.92), Vector3(0.0, turret_y, -0.05 - tur_l * 0.50 - 0.07), armor_mat)
	cheek_front.rotation_degrees = Vector3(-90.0, 0.0, 0.0)

	if ch_id != "ch_autonomous_ugv":
		_add_cyl(_vehicle_root, 0.11, 0.08, Vector3(tur_w * 0.20, turret_y + tur_h * 0.5 + 0.03, 0.06), hull_mat)
	_add_cyl(_vehicle_root, 0.012, 0.46, Vector3(-tur_w * 0.32, turret_y + tur_h * 0.5 + 0.22, tur_l * 0.28), steel_mat)

	if arm_id == "arm_era_reactive":
		var era_tur_mat: StandardMaterial3D = _make_mat(Color("#5E7353"), 0.42, 0.36)
		for side: float in [-1.0, 1.0]:
			_add_box(_vehicle_root, Vector3(0.05, 0.14, tur_l * 0.65), Vector3(side * (tur_w * 0.53), turret_y, -0.05), era_tur_mat)
	elif arm_id == "arm_active_cyber":
		for side: float in [-1.0, 1.0]:
			_add_cyl(_vehicle_root, 0.075, 0.15, Vector3(side * (tur_w * 0.46), turret_y + 0.15, -0.04), steel_mat)
		_add_cyl(_vehicle_root, 0.065, 0.20, Vector3(0.0, turret_y + 0.21, 0.15), accent_mat)

	var barrel_len: float = 0.68
	var barrel_rad: float = 0.032
	match wpn_id:
		"wpn_37mm_rapid":
			barrel_len = 0.58
			barrel_rad = 0.026
		"wpn_75mm_field":
			barrel_len = 0.86
			barrel_rad = 0.038
		"wpn_88mm_hv":
			barrel_len = 1.16
			barrel_rad = 0.045
		"wpn_105mm_howitzer":
			barrel_len = 1.02
			barrel_rad = 0.062
		"wpn_120mm_smoothbore":
			barrel_len = 1.36
			barrel_rad = 0.050
		"wpn_guided_atgm":
			barrel_len = 1.12
			barrel_rad = 0.046

	_add_box(_vehicle_root, Vector3(0.25, 0.16, 0.16), Vector3(0.0, turret_y, -0.08 - tur_l * 0.52), steel_mat)
	var barrel: MeshInstance3D = _add_cyl(_vehicle_root, barrel_rad, barrel_len, Vector3(0.0, turret_y, -0.12 - tur_l * 0.5 - barrel_len * 0.46), steel_mat)
	barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	if wpn_id in ["wpn_88mm_hv", "wpn_105mm_howitzer"]:
		var brake: MeshInstance3D = _add_cyl(_vehicle_root, barrel_rad * 1.58, 0.12, Vector3(0.0, turret_y, -0.12 - tur_l * 0.5 - barrel_len * 0.92), dark_mat)
		brake.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	elif wpn_id == "wpn_120mm_smoothbore":
		var fume: MeshInstance3D = _add_cyl(_vehicle_root, barrel_rad * 1.52, 0.24, Vector3(0.0, turret_y, -0.12 - tur_l * 0.5 - barrel_len * 0.48), armor_mat)
		fume.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	elif wpn_id == "wpn_guided_atgm":
		for side: float in [-1.0, 1.0]:
			_add_box(_vehicle_root, Vector3(0.15, 0.15, 0.44), Vector3(side * (tur_w * 0.58), turret_y + 0.03, -0.05), dark_mat)
			_add_box(_vehicle_root, Vector3(0.11, 0.11, 0.04), Vector3(side * (tur_w * 0.58), turret_y + 0.03, -0.28), accent_mat)


func _build_aircraft(slot_parts: Dictionary, _catalog: RefCounted, accent_col: Color) -> void:
	var af_id: String = str(slot_parts.get("airframe", "af_wooden_monocoque"))
	var eng_id: String = str(slot_parts.get("engine", "aeng_piston_prop"))
	var av_id: String = str(slot_parts.get("avionics", "aav_optical_sight"))
	var pay_id: String = str(slot_parts.get("payload", "apay_autocannon_20mm"))

	var body_col: Color = Color("#5C7058")
	if af_id == "af_aluminum_fighter":
		body_col = Color("#96A8BA")
	elif af_id == "af_swept_wing_jet":
		body_col = Color("#637992")
	elif af_id == "af_autonomous_drone":
		body_col = Color("#2C3D50")

	var body_mat: StandardMaterial3D = _make_mat(body_col, 0.28, 0.62)
	var wing_mat: StandardMaterial3D = _make_mat(body_col.lightened(0.10), 0.32, 0.56)
	var glass_mat: StandardMaterial3D = _make_mat(Color("#7CE8F5"), 0.12, 0.25)
	var dark_mat: StandardMaterial3D = _make_mat(Color("#1A232E"), 0.55, 0.40)

	# 1. AERODYNAMIC AIRFRAME + INTAKES + WINGS
	if af_id == "af_autonomous_drone":
		_add_box(_vehicle_root, Vector3(0.46, 0.15, 1.44), Vector3(0.0, 0.0, 0.04), body_mat)
		var d_nose: MeshInstance3D = _add_prism(_vehicle_root, Vector3(0.44, 0.42, 0.14), Vector3(0.0, 0.0, -0.88), body_mat)
		d_nose.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		for side: float in [-1.0, 1.0]:
			var dw: MeshInstance3D = _add_box(_vehicle_root, Vector3(1.22, 0.038, 0.52), Vector3(side * 0.68, -0.01, 0.12), wing_mat)
			dw.rotation_degrees = Vector3(0.0, -side * 30.0, 0.0)
			var canted: MeshInstance3D = _add_box(_vehicle_root, Vector3(0.032, 0.28, 0.28), Vector3(side * 0.22, 0.14, 0.62), wing_mat)
			canted.rotation_degrees = Vector3(0.0, 0.0, -side * 28.0)
		_add_box(_vehicle_root, Vector3(0.26, 0.05, 0.36), Vector3(0.0, 0.09, -0.22), _make_unshaded(HollowayThemeScript.ACCENT_SCIENCE))
	elif af_id == "af_swept_wing_jet":
		var j_fuse: MeshInstance3D = _add_cyl(_vehicle_root, 0.16, 1.72, Vector3(0.0, 0.0, 0.06), body_mat)
		j_fuse.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		var j_nose: MeshInstance3D = _add_prism(_vehicle_root, Vector3(0.28, 0.48, 0.26), Vector3(0.0, 0.0, -1.02), body_mat)
		j_nose.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_add_box(_vehicle_root, Vector3(0.19, 0.14, 0.48), Vector3(0.0, 0.15, -0.34), glass_mat)
		for side: float in [-1.0, 1.0]:
			_add_box(_vehicle_root, Vector3(0.12, 0.13, 0.56), Vector3(side * 0.19, -0.02, -0.05), dark_mat)
			var sw: MeshInstance3D = _add_box(_vehicle_root, Vector3(1.12, 0.038, 0.42), Vector3(side * 0.60, -0.02, 0.08), wing_mat)
			sw.rotation_degrees = Vector3(0.0, -side * 27.0, 0.0)
			var tail_v: MeshInstance3D = _add_box(_vehicle_root, Vector3(0.036, 0.38, 0.34), Vector3(side * 0.14, 0.22, 0.76), wing_mat)
			tail_v.rotation_degrees = Vector3(0.0, 0.0, -side * 16.0)
	else:
		var span: float = 2.08 if af_id == "af_wooden_monocoque" else 2.36
		var flen: float = 1.54 if af_id == "af_wooden_monocoque" else 1.76
		var p_fuse: MeshInstance3D = _add_cyl(_vehicle_root, 0.15, flen, Vector3(0.0, 0.0, 0.02), body_mat)
		p_fuse.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_add_box(_vehicle_root, Vector3(0.19, 0.14, 0.40), Vector3(0.0, 0.16, -0.14), glass_mat)
		_add_box(_vehicle_root, Vector3(span, 0.042, 0.42), Vector3(0.0, -0.03, -0.12), wing_mat)
		_add_box(_vehicle_root, Vector3(0.78, 0.032, 0.24), Vector3(0.0, 0.04, flen * 0.46), wing_mat)
		_add_box(_vehicle_root, Vector3(0.036, 0.36, 0.28), Vector3(0.0, 0.20, flen * 0.46), wing_mat)

	# 2. ENGINE / PROPULSION
	match eng_id:
		"aeng_piston_prop":
			var spin_mat: StandardMaterial3D = _make_mat(accent_col, 0.30, 0.60) if af_id == "af_aluminum_fighter" else dark_mat
			var spinner: MeshInstance3D = _add_prism(_vehicle_root, Vector3(0.18, 0.20, 0.18), Vector3(0.0, 0.0, -0.88), spin_mat)
			spinner.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			_add_propeller(_vehicle_root, Vector3(0.0, 0.0, -0.82), dark_mat)
		"aeng_twin_radial":
			for side: float in [-1.0, 1.0]:
				var nac: MeshInstance3D = _add_cyl(_vehicle_root, 0.12, 0.44, Vector3(side * 0.54, -0.02, -0.22), body_mat)
				nac.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				_add_propeller(_vehicle_root, Vector3(side * 0.54, -0.02, -0.46), dark_mat)
		"aeng_afterburner_jet":
			var noz: MeshInstance3D = _add_cyl(_vehicle_root, 0.12, 0.28, Vector3(0.0, 0.0, 0.98), dark_mat)
			noz.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			var glow: MeshInstance3D = _add_cyl(_vehicle_root, 0.085, 0.14, Vector3(0.0, 0.0, 1.10), _make_unshaded(HollowayThemeScript.STATUS_WARN))
			glow.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		"aeng_vector_turbofan":
			for side: float in [-1.0, 1.0]:
				_add_box(_vehicle_root, Vector3(0.14, 0.10, 0.26), Vector3(side * 0.10, 0.0, 0.88), dark_mat)
				_add_box(_vehicle_root, Vector3(0.10, 0.06, 0.08), Vector3(side * 0.10, 0.0, 1.02), _make_unshaded(HollowayThemeScript.ACCENT_SCIENCE))

	# 3. AVIONICS
	match av_id:
		"aav_optical_sight":
			_add_box(_vehicle_root, Vector3(0.024, 0.22, 0.04), Vector3(0.0, 0.23, 0.18), dark_mat)
		"aav_early_radar":
			var rpod: MeshInstance3D = _add_cyl(_vehicle_root, 0.068, 0.28, Vector3(0.74, -0.07, -0.18), dark_mat)
			rpod.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		"aav_doppler_ew":
			for side: float in [-1.0, 1.0]:
				_add_box(_vehicle_root, Vector3(0.06, 0.06, 0.36), Vector3(side * 1.14, -0.02, 0.12), _make_unshaded(accent_col))
		"aav_stealth_aesa":
			_add_box(_vehicle_root, Vector3(0.22, 0.07, 0.32), Vector3(0.0, 0.15, 0.16), _make_unshaded(HollowayThemeScript.ACCENT_SCIENCE))

	# 4. PAYLOAD / UNDERWING PYLONS & ORDNANCE
	match pay_id:
		"apay_autocannon_20mm":
			for side: float in [-1.0, 1.0]:
				for off: float in [0.34, 0.44]:
					var gun: MeshInstance3D = _add_cyl(_vehicle_root, 0.018, 0.28, Vector3(side * off, -0.03, -0.36), dark_mat)
					gun.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		"apay_heavy_bombs":
			for side: float in [-1.0, 1.0]:
				_add_box(_vehicle_root, Vector3(0.03, 0.07, 0.18), Vector3(side * 0.42, -0.07, -0.08), wing_mat)
				var bmb: MeshInstance3D = _add_cyl(_vehicle_root, 0.088, 0.48, Vector3(side * 0.42, -0.14, -0.08), dark_mat)
				bmb.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				_add_box(_vehicle_root, Vector3(0.16, 0.16, 0.03), Vector3(side * 0.42, -0.14, 0.14), dark_mat)
		"apay_ir_missiles":
			var m_mat: StandardMaterial3D = _make_mat(HollowayThemeScript.TEXT_PRIMARY, 0.26, 0.30)
			for side: float in [-1.0, 1.0]:
				for off: float in [0.54, 0.86]:
					_add_box(_vehicle_root, Vector3(0.025, 0.05, 0.22), Vector3(side * off, -0.05, 0.02), dark_mat)
					var msl: MeshInstance3D = _add_cyl(_vehicle_root, 0.032, 0.50, Vector3(side * off, -0.10, 0.02), m_mat)
					msl.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		"apay_guided_hypersonic":
			var hyp_mat: StandardMaterial3D = _make_mat(accent_col, 0.24, 0.65)
			for side: float in [-1.0, 1.0]:
				_add_box(_vehicle_root, Vector3(0.03, 0.06, 0.26), Vector3(side * 0.46, -0.06, 0.02), dark_mat)
				var hmsl: MeshInstance3D = _add_cyl(_vehicle_root, 0.054, 0.68, Vector3(side * 0.46, -0.12, 0.02), hyp_mat)
				hmsl.rotation_degrees = Vector3(90.0, 0.0, 0.0)


func _build_ship(slot_parts: Dictionary, _catalog: RefCounted, accent_col: Color) -> void:
	var hull_id: String = str(slot_parts.get("hull", "sh_corvette_hull"))
	var prop_id: String = str(slot_parts.get("propulsion", "sprop_steam_boiler"))
	var arm_id: String = str(slot_parts.get("armor", "sarm_deck_steel"))
	var wpn_id: String = str(slot_parts.get("weapons", "swpn_dual_120mm"))

	var hull_col: Color = Color("#4E647A") if hull_id != "sh_stealth_trimaran" else Color("#35485C")
	var hull_mat: StandardMaterial3D = _make_mat(hull_col, 0.36, 0.48)
	var antifoul_mat: StandardMaterial3D = _make_mat(Color("#5E2B2B"), 0.55, 0.25)
	var deck_mat: StandardMaterial3D = _make_mat(Color("#2B3948"), 0.58, 0.25)
	var super_mat: StandardMaterial3D = _make_mat(hull_col.lightened(0.16), 0.34, 0.42)
	var dark_mat: StandardMaterial3D = _make_mat(Color("#18222C"), 0.62, 0.35)

	var ship_w: float = 0.44
	var ship_l: float = 1.96
	if hull_id == "sh_cruiser_hull":
		ship_w = 0.54
		ship_l = 2.40
	elif hull_id == "sh_destroyer_missile":
		ship_w = 0.50
		ship_l = 2.32
	elif hull_id == "sh_stealth_trimaran":
		ship_w = 0.46
		ship_l = 2.34

	# 1. HULL + WATERLINE BELT + CLIPPER BOW + MULTI-DECK BRIDGE + RADAR MAST
	_add_box(_vehicle_root, Vector3(ship_w * 0.96, 0.07, ship_l * 0.80), Vector3(0.0, 0.035, 0.12), antifoul_mat)
	_add_box(_vehicle_root, Vector3(ship_w, 0.20, ship_l * 0.78), Vector3(0.0, 0.15, 0.12), hull_mat)
	_add_box(_vehicle_root, Vector3(ship_w * 0.92, 0.03, ship_l * 0.76), Vector3(0.0, 0.26, 0.12), deck_mat)
	var bow: MeshInstance3D = _add_prism(_vehicle_root, Vector3(ship_w, 0.54, 0.24), Vector3(0.0, 0.14, -ship_l * 0.27 - 0.26), hull_mat)
	bow.rotation_degrees = Vector3(-90.0, 0.0, 0.0)

	if hull_id == "sh_stealth_trimaran":
		for side: float in [-1.0, 1.0]:
			_add_box(_vehicle_root, Vector3(0.12, 0.17, 1.16), Vector3(side * 0.44, 0.10, 0.26), hull_mat)

	var bridge_h: float = 0.28 if hull_id == "sh_corvette_hull" else 0.38
	_add_box(_vehicle_root, Vector3(ship_w * 0.70, bridge_h * 0.62, 0.56), Vector3(0.0, 0.26 + bridge_h * 0.30, -0.04), super_mat)
	_add_box(_vehicle_root, Vector3(ship_w * 0.86, 0.08, 0.18), Vector3(0.0, 0.26 + bridge_h * 0.72, -0.14), super_mat)
	_add_box(_vehicle_root, Vector3(ship_w * 0.48, bridge_h * 0.45, 0.30), Vector3(0.0, 0.26 + bridge_h * 0.80, -0.08), super_mat)
	_add_cyl(_vehicle_root, 0.022, 0.28, Vector3(0.0, 0.26 + bridge_h + 0.14, -0.08), dark_mat)
	_add_box(_vehicle_root, Vector3(0.20, 0.035, 0.03), Vector3(0.0, 0.26 + bridge_h + 0.26, -0.08), dark_mat)

	# 2. PROPULSION (FUNNELS / NUCLEAR / ELECTRIC)
	match prop_id:
		"sprop_steam_boiler":
			var f1: MeshInstance3D = _add_cyl(_vehicle_root, 0.082, 0.36, Vector3(0.0, 0.48, 0.34), super_mat)
			f1.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
			var cap1: MeshInstance3D = _add_cyl(_vehicle_root, 0.086, 0.06, Vector3(0.0, 0.64, 0.37), dark_mat)
			cap1.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
		"sprop_geared_turbine":
			for z_off: float in [0.28, 0.50]:
				var fn: MeshInstance3D = _add_cyl(_vehicle_root, 0.076, 0.38, Vector3(0.0, 0.48, z_off), super_mat)
				fn.rotation_degrees = Vector3(-14.0, 0.0, 0.0)
		"sprop_nuclear_reactor":
			_add_cyl(_vehicle_root, 0.14, 0.18, Vector3(0.0, 0.36, 0.38), super_mat)
			_add_cyl(_vehicle_root, 0.095, 0.05, Vector3(0.0, 0.46, 0.38), _make_unshaded(HollowayThemeScript.ACCENT_SCIENCE))
		"sprop_hybrid_electric":
			_add_box(_vehicle_root, Vector3(ship_w * 0.56, 0.14, 0.38), Vector3(0.0, 0.34, 0.40), dark_mat)
			_add_box(_vehicle_root, Vector3(ship_w * 0.44, 0.035, 0.30), Vector3(0.0, 0.42, 0.40), _make_unshaded(HollowayThemeScript.ACCENT_SCIENCE))

	# 3. ARMOR / DEFENSIVE SUITE
	match arm_id:
		"sarm_citadel_heavy":
			for side: float in [-1.0, 1.0]:
				_add_box(_vehicle_root, Vector3(0.055, 0.18, ship_l * 0.68), Vector3(side * (ship_w * 0.52), 0.16, 0.10), dark_mat)
		"sarm_ciws_shield":
			var white_mat: StandardMaterial3D = _make_mat(HollowayThemeScript.TEXT_PRIMARY, 0.22, 0.20)
			_add_cyl(_vehicle_root, 0.058, 0.16, Vector3(0.0, 0.28 + bridge_h + 0.06, -0.20), white_mat)
			_add_cyl(_vehicle_root, 0.058, 0.16, Vector3(0.0, 0.35, 0.72), white_mat)
		"sarm_cyber_aegis":
			for side: float in [-1.0, 1.0]:
				_add_box(_vehicle_root, Vector3(0.022, 0.16, 0.24), Vector3(side * (ship_w * 0.36), 0.44, -0.06), _make_unshaded(HollowayThemeScript.ACCENT_SCIENCE))

	# 4. NAVAL WEAPONS BATTERY
	match wpn_id:
		"swpn_dual_120mm":
			_add_naval_turret(_vehicle_root, Vector3(0.0, 0.31, -0.54), 2, 0.34, super_mat, dark_mat)
			_add_naval_turret(_vehicle_root, Vector3(0.0, 0.31, 0.78), 2, -0.34, super_mat, dark_mat)
		"swpn_triple_203mm":
			_add_naval_turret(_vehicle_root, Vector3(0.0, 0.32, -0.56), 3, 0.46, super_mat, dark_mat)
			_add_naval_turret(_vehicle_root, Vector3(0.0, 0.32, 0.78), 3, -0.46, super_mat, dark_mat)
		"swpn_cruise_vls":
			_add_box(_vehicle_root, Vector3(0.26, 0.05, 0.38), Vector3(0.0, 0.29, -0.54), _make_unshaded(accent_col))
			for side: float in [-1.0, 1.0]:
				var can: MeshInstance3D = _add_cyl(_vehicle_root, 0.042, 0.34, Vector3(side * 0.12, 0.37, 0.68), dark_mat)
				can.rotation_degrees = Vector3(45.0, 0.0, 0.0)
		"swpn_railgun_guided":
			_add_box(_vehicle_root, Vector3(0.23, 0.15, 0.30), Vector3(0.0, 0.33, -0.52), super_mat)
			_add_box(_vehicle_root, Vector3(0.065, 0.065, 0.58), Vector3(0.0, 0.35, -0.86), _make_unshaded(HollowayThemeScript.ACCENT_SCIENCE))
			_add_box(_vehicle_root, Vector3(0.24, 0.05, 0.32), Vector3(0.0, 0.29, 0.76), _make_unshaded(accent_col))


func _add_propeller(parent: Node3D, pos: Vector3, mat: Material) -> void:
	var hub: Node3D = Node3D.new()
	hub.position = pos
	parent.add_child(hub)
	_add_box(hub, Vector3(0.48, 0.042, 0.02), Vector3.ZERO, mat)
	_add_box(hub, Vector3(0.042, 0.48, 0.02), Vector3.ZERO, mat)
	_spinning_props.append(hub)


func _add_naval_turret(parent: Node3D, pos: Vector3, barrels: int, barrel_dir_z: float, tur_mat: Material, gun_mat: Material) -> void:
	_add_box(parent, Vector3(0.23, 0.12, 0.25), pos, tur_mat)
	for i: int in range(barrels):
		var bx: float = (float(i) - float(barrels - 1) * 0.5) * 0.062
		var gun: MeshInstance3D = _add_cyl(parent, 0.019, absf(barrel_dir_z), pos + Vector3(bx, 0.02, -barrel_dir_z * 0.55), gun_mat)
		gun.rotation_degrees = Vector3(90.0, 0.0, 0.0)


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 18
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_prism(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PrismMesh = PrismMesh.new()
	pm.size = sz
	mi.mesh = pm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _make_mat(col: Color, rough: float = 0.44, metal: float = 0.42) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.65
	return m


static func _make_unshaded(col: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	return m
