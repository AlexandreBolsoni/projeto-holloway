class_name TacticalMiniatureMeshes3D
extends RefCounted
## Miniaturas táticas compartilhadas pelo Modo História e pelo Modo Livre (v2.0):
## - Todas as malhas vêm de assets/models/map_set.glb, geradas no Blender em estilo low-poly fosco
##   (tanques, caças e navios de guerra por era, submarino, cargueiro, avião comercial e bases).
## - Cada malha tem duas versões: completa (balanced/high/ultra) e "__lo" (ultra_light/eco).
## - A cor da nação entra apenas nas áreas marcadas do modelo; a pintura militar é preservada.
## - Bases têm MacroCore / RegionalLayer / TacticalLayer para o MapZoomDetailController, com 1 malha cada.

const LowpolyModelLibraryScript = preload("res://scenes/shared/lowpoly_model_library.gd")

const PACK: String = "map_set"
const LOW_SUFFIX: String = "__lo"
const MESH_KEYS: Array[String] = [
	"tank_e1_hull", "tank_e1_turret", "tank_e2_hull", "tank_e2_turret", "tank_e3_hull", "tank_e3_turret",
	"fighter_e1", "fighter_e2", "fighter_e3", "warship_e1", "warship_e2", "warship_e3",
	"submarine", "cargo_ship", "airliner",
	"airbase_core", "airbase_regional", "airbase_tactical",
	"depot_core", "depot_regional", "depot_tactical",
	"shipyard_core", "shipyard_regional", "shipyard_tactical",
	"outpost_core", "outpost_regional", "outpost_tactical",
	"airstrip_core", "airstrip_regional", "airstrip_tactical",
	"naval_post_core", "naval_post_regional", "naval_post_tactical",
	"helibase_core", "helibase_regional", "helibase_tactical",
	"radar_core", "radar_regional", "radar_tactical",
	"missile_base_core", "missile_base_regional", "missile_base_tactical",
	"air_command_core", "air_command_regional", "air_command_tactical"
]
## Tipos de instalação: nome do nó, lado maior da pegada (unidades 3D, escala 1) e família nas estatísticas.
const FACILITIES: Dictionary = {
	"depot": {"node": "LandDepot3D", "reach": 0.25, "family": "depots"},
	"outpost": {"node": "Outpost3D", "reach": 0.14, "family": "depots"},
	"airbase": {"node": "AirbaseRunway3D", "reach": 0.34, "family": "airbases"},
	"airstrip": {"node": "Airstrip3D", "reach": 0.24, "family": "airbases"},
	"air_command": {"node": "AirCommand3D", "reach": 0.44, "family": "airbases"},
	"shipyard": {"node": "NavalBase3D", "reach": 0.29, "family": "navals"},
	"naval_post": {"node": "NavalPost3D", "reach": 0.17, "family": "navals"},
	"helibase": {"node": "Helibase3D", "reach": 0.16, "family": "supports"},
	"radar": {"node": "RadarStation3D", "reach": 0.13, "family": "supports"},
	"missile_base": {"node": "MissileBase3D", "reach": 0.24, "family": "supports"}
}
## Escala única dos dois mapas, relativa aos veículos estacionados nas bases: tanques iguais aos do
## pátio; aeronaves em voo cerca de 1,5x maiores que as do solo, por estarem mais perto da câmera.
const SCALE_TANK: float = 0.38
const SCALE_FIGHTER: float = 0.26
const SCALE_AIRLINER: float = 0.34
const SCALE_WARSHIP: float = 0.62
const SCALE_CARGO_SHIP: float = 0.75
## Comprimento do tanque com escala 1, em pixels do mapa.
const TANK_LENGTH_PX: float = 33.0
## Acima deste zoom as unidades param de crescer na tela, para combinar com as bases desenhadas.
const UNIT_FULL_ZOOM: float = 9.0
const UNIT_MIN_SCALE: float = 0.34

const PLAYER_BASE_COLOR: Color = Color("#1F9BE0")
const FOREIGN_BASE_COLOR: Color = Color("#E8A02E")
const GOLD_LIVERY: Color = Color("#E5B342")

static var _cache_high: Dictionary = {}
static var _cache_low: Dictionary = {}
static var _trail_mesh: ArrayMesh = null
static var _wake_mesh: ArrayMesh = null
static var _shadow_mat: StandardMaterial3D = null


static func get_unit_zoom_scale(cam_zoom: float) -> float:
	return clampf(UNIT_FULL_ZOOM / maxf(0.1, cam_zoom), UNIT_MIN_SCALE, 1.0)


static func ensure_meshes(detail_high: bool = true) -> Dictionary:
	var cache: Dictionary = _cache_high if detail_high else _cache_low
	if cache.is_empty():
		for k: String in MESH_KEYS:
			var m: Mesh = LowpolyModelLibraryScript.get_mesh(PACK, k if detail_high else k + LOW_SUFFIX)
			if m != null:
				cache[k] = m
	return cache


static func get_lod_stats() -> Dictionary:
	var hi: Dictionary = ensure_meshes(true)
	var lo: Dictionary = ensure_meshes(false)
	var tris_hi: int = 0
	var tris_lo: int = 0
	for k: String in hi.keys():
		tris_hi += LowpolyModelLibraryScript.count_tris(hi[k] as Mesh)
		tris_lo += LowpolyModelLibraryScript.count_tris(lo.get(k, null) as Mesh)
	var red: float = (1.0 - float(tris_lo) / float(maxi(tris_hi, 1))) * 100.0
	return {
		"high_total_tris": tris_hi,
		"low_total_tris": tris_lo,
		"lod_reduction_pct": red,
		"mesh_keys_count": hi.size()
	}


## kind: "warship" (varia por era), "cargo" ou "submarine".
static func create_ship_actor(hull_color: Color, detail_high: bool = true, unit_scale: float = 1.0, era: int = 2, kind: String = "warship") -> Dictionary:
	var c: Dictionary = ensure_meshes(detail_high)
	var root: Node3D = Node3D.new()
	var wk_mat: StandardMaterial3D = _make_streak_material(Color(0.88, 0.97, 1.0, 0.50))
	var wake_mi: MeshInstance3D = _add_mesh(root, _get_wake_mesh(), wk_mat, unit_scale)
	wake_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var key: String = "warship_e%d" % clampi(era, 1, 3)
	if kind == "cargo":
		key = "cargo_ship"
	elif kind == "submarine":
		key = "submarine"
	_add_mesh(root, c.get(key, null) as Mesh, LowpolyModelLibraryScript.get_matte_material(hull_color), unit_scale)
	return {"root": root, "wake": wake_mi, "wake_mat": wk_mat}


static func create_commercial_airliner_actor(
	livery_color: Color,
	is_diplomatic: bool = false,
	detail_high: bool = true,
	unit_scale: float = 1.0,
	include_inline_shadow: bool = false
) -> Node3D:
	var mesh: Mesh = ensure_meshes(detail_high).get("airliner", null) as Mesh
	var root: Node3D = Node3D.new()
	root.name = "CommercialAirliner3D" if not is_diplomatic else "DiplomaticAirliner3D"
	root.set_meta("aircraft_role", "diplomatic" if is_diplomatic else "commercial")
	if include_inline_shadow:
		_add_flat_shadow(root, mesh, Vector3(0.050, -0.095, 0.060), unit_scale * 0.94)
	var trail: MeshInstance3D = _add_mesh(root, _get_trail_mesh(), _make_streak_material(Color(1.0, 1.0, 1.0, 0.42)), unit_scale)
	trail.scale = Vector3(unit_scale * 2.6, unit_scale, unit_scale * 1.10)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_mesh(root, mesh, LowpolyModelLibraryScript.get_matte_material(GOLD_LIVERY if is_diplomatic else livery_color), unit_scale)
	return root


static func create_military_fighter_actor(
	squadron_color: Color,
	era: int = 2,
	detail_high: bool = true,
	unit_scale: float = 1.0,
	include_inline_shadow: bool = false
) -> Node3D:
	var mesh: Mesh = ensure_meshes(detail_high).get("fighter_e%d" % clampi(era, 1, 3), null) as Mesh
	var root: Node3D = Node3D.new()
	root.name = "AirForceFighter3D"
	root.set_meta("aircraft_role", "military")
	if include_inline_shadow:
		_add_flat_shadow(root, mesh, Vector3(0.044, -0.090, 0.052), unit_scale * 0.92)
	var trail: MeshInstance3D = _add_mesh(root, _get_trail_mesh(), _make_streak_material(Color(0.92, 0.96, 1.0, 0.34)), unit_scale)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_mesh(root, mesh, LowpolyModelLibraryScript.get_matte_material(squadron_color), unit_scale)
	return root


static func create_aircraft_actor(
	body_color: Color,
	era: int = 1,
	is_diplomatic: bool = false,
	detail_high: bool = true,
	unit_scale: float = 1.0,
	is_commercial: bool = false,
	include_inline_shadow: bool = false
) -> Node3D:
	if is_diplomatic or is_commercial:
		return create_commercial_airliner_actor(body_color, is_diplomatic, detail_high, unit_scale, include_inline_shadow)
	return create_military_fighter_actor(body_color, era, detail_high, unit_scale, include_inline_shadow)


static func create_aircraft_shadow_actor(detail_high: bool = false, unit_scale: float = 1.0, is_airliner: bool = false, era: int = 2) -> Node3D:
	var c: Dictionary = ensure_meshes(detail_high)
	var root: Node3D = Node3D.new()
	_add_flat_shadow(root, c.get("airliner" if is_airliner else "fighter_e%d" % clampi(era, 1, 3), null) as Mesh, Vector3.ZERO, unit_scale * 0.94)
	return root


## Tanque com torre independente (nó TurretPivot gira no eixo Y).
static func create_tank_actor(armor_color: Color, detail_high: bool = true, unit_scale: float = 1.0, era: int = 2) -> Node3D:
	var c: Dictionary = ensure_meshes(detail_high)
	var prefix: String = "tank_e%d_" % clampi(era, 1, 3)
	var hull: Mesh = c.get(prefix + "hull", null) as Mesh
	var mat: ShaderMaterial = LowpolyModelLibraryScript.get_matte_material(armor_color)
	var root: Node3D = Node3D.new()
	root.name = "ArmoredTank3D"
	_add_flat_shadow(root, hull, Vector3(0.012, 0.0015, 0.014) * unit_scale, unit_scale * 1.05)
	_add_mesh(root, hull, mat, unit_scale)
	var pivot: Node3D = Node3D.new()
	pivot.name = "TurretPivot"
	_add_mesh(pivot, c.get(prefix + "turret", null) as Mesh, mat, unit_scale)
	root.add_child(pivot)
	return root


## Base aérea compacta usada quando o país não tem plano de instalações.
static func create_hangar_base(is_player: bool, detail_high: bool = true, unit_scale: float = 1.0) -> Node3D:
	var root: Node3D = create_airbase_runway_base(is_player, detail_high, unit_scale)
	root.name = "GarrisonHangarBase"
	return root


static func create_land_depot_base(is_player: bool, detail_high: bool = true, unit_scale: float = 1.0) -> Node3D:
	return _create_layered_base("LandDepot3D", "depot", is_player, detail_high, unit_scale)


static func create_airbase_runway_base(is_player: bool, detail_high: bool = true, unit_scale: float = 1.0) -> Node3D:
	return _create_layered_base("AirbaseRunway3D", "airbase", is_player, detail_high, unit_scale)


static func create_naval_shipyard_base(is_player: bool, detail_high: bool = true, unit_scale: float = 1.0) -> Node3D:
	return _create_layered_base("NavalBase3D", "shipyard", is_player, detail_high, unit_scale)


## Instalação de um lugar do plano ({kind, angle_rad, scale}). A escala do plano é a final: ela já foi
## conferida contra a fronteira, então não deve ser multiplicada nem limitada aqui.
static func create_facility(site: Dictionary, is_player: bool, detail_high: bool = true) -> Node3D:
	var kind: String = str(site.get("kind", "depot"))
	var node: Node3D = _create_layered_base(str((FACILITIES[kind] as Dictionary)["node"]), kind, is_player, detail_high, float(site.get("scale", 0.5)))
	node.rotation.y = float(site.get("angle_rad", 0.0))
	return node


static func get_facility_reach(site: Dictionary) -> float:
	return float((FACILITIES[str(site.get("kind", "depot"))] as Dictionary)["reach"]) * float(site.get("scale", 0.5))


## Ordem de exibição: uma base de cada família por vez, para que um limite menor ainda mostre variedade.
static func interleave_sites(plan: Dictionary) -> Array:
	var families: Array = [plan.get("depots", []), plan.get("airbases", []), plan.get("navals", []), plan.get("supports", [])]
	var out: Array = []
	var row: int = 0
	var added: bool = true
	while added:
		added = false
		for fam_v: Variant in families:
			var fam: Array = fam_v as Array
			if row < fam.size():
				out.append(fam[row])
				added = true
		row += 1
	return out


## Torre sobre plataforma redonda para microestados (não invade fronteiras).
static func create_compact_tactical_marker(is_player: bool, unit_scale: float = 0.25) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CompactTacticalMarker3D"
	_add_mesh(root, LowpolyModelLibraryScript.get_mesh(PACK, "marker"), _base_material(is_player), unit_scale * 0.5)
	return root


## Luz de sol única e quente para os dois mapas: volume definido sem estourar os telhados claros.
const SUN_ENERGY_PLAIN: float = 1.30
const SUN_ENERGY_SHADOWED: float = 0.38


static func configure_map_lighting(env: Environment, key: DirectionalLight3D, rim: DirectionalLight3D) -> void:
	env.ambient_light_color = Color("#C9D8EE")
	env.ambient_light_energy = 0.56
	key.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
	key.light_energy = SUN_ENERGY_PLAIN
	key.light_color = Color("#FFF1D8")
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 16.0
	key.shadow_bias = 0.02
	key.shadow_normal_bias = 0.4
	key.shadow_blur = 0.6
	key.shadow_opacity = 0.62
	rim.light_energy = 0.06


## Liga a sombra conforme o nível e compensa a energia: no renderizador Compatibility a luz com
## sombra é somada em um passe à parte e clareia muito mais. Os dois valores dão o mesmo brilho.
static func apply_sun_quality(key: DirectionalLight3D, tier: String) -> void:
	key.shadow_enabled = tier_uses_sun_shadow(tier)
	key.light_energy = SUN_ENERGY_SHADOWED if key.shadow_enabled else SUN_ENERGY_PLAIN


## Sombra solar em tempo real somente nos níveis alto e ultra.
static func tier_uses_sun_shadow(tier: String) -> bool:
	return tier == "high" or tier == "ultra"


static func _create_layered_base(node_name: String, prefix: String, is_player: bool, detail_high: bool, unit_scale: float) -> Node3D:
	var c: Dictionary = ensure_meshes(detail_high)
	var mat: ShaderMaterial = _base_material(is_player)
	var root: Node3D = Node3D.new()
	root.name = node_name
	root.scale = Vector3.ONE * unit_scale
	_add_mesh(root, c.get(prefix + "_core", null) as Mesh, mat, 1.0).name = "MacroCore"
	for layer: Array in [["RegionalLayer", "_regional"], ["TacticalLayer", "_tactical"]]:
		var node: Node3D = Node3D.new()
		node.name = str(layer[0])
		_add_mesh(node, c.get(prefix + str(layer[1]), null) as Mesh, mat, 1.0)
		root.add_child(node)
	return root


## side: 0 = jogador, 1 = outra nação (FacilityBatch3D.Side).
static func get_side_material(side: int) -> ShaderMaterial:
	return LowpolyModelLibraryScript.get_matte_material([PLAYER_BASE_COLOR, FOREIGN_BASE_COLOR][side] as Color)


static func _base_material(is_player: bool) -> ShaderMaterial:
	return LowpolyModelLibraryScript.get_matte_material(PLAYER_BASE_COLOR if is_player else FOREIGN_BASE_COLOR)


static func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, unit_scale: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = Vector3.ONE * unit_scale
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## Silhueta projetada no chão, usada em todos os níveis gráficos.
static func _add_flat_shadow(parent: Node3D, mesh: Mesh, offset: Vector3, unit_scale: float) -> void:
	if _shadow_mat == null:
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		_shadow_mat.albedo_color = Color(0.02, 0.04, 0.08, 0.34)
	var mi: MeshInstance3D = _add_mesh(parent, mesh, _shadow_mat, unit_scale)
	mi.position = offset
	mi.scale = Vector3(unit_scale, unit_scale * 0.02, unit_scale)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _make_streak_material(col: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = col
	return mat


## Duas faixas que somem para trás (+Z); a cor do vértice carrega a transparência.
static func _get_trail_mesh() -> ArrayMesh:
	if _trail_mesh == null:
		_trail_mesh = _build_streaks([[-0.022, 0.10, 0.0035, -0.026, 0.34, 0.006], [0.022, 0.10, 0.0035, 0.026, 0.34, 0.006]])
	return _trail_mesh


## Esteira em V a partir da popa mais a faixa central.
static func _get_wake_mesh() -> ArrayMesh:
	if _wake_mesh == null:
		_wake_mesh = _build_streaks([
			[0.0, 0.10, 0.014, 0.0, 0.30, 0.024],
			[-0.016, -0.02, 0.003, -0.062, 0.26, 0.009],
			[0.016, -0.02, 0.003, 0.062, 0.26, 0.009]
		])
	return _wake_mesh


## Cada faixa: [x0, z0, meia largura 0, x1, z1, meia largura 1].
static func _build_streaks(streaks: Array) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid: Color = Color.WHITE
	var clear: Color = Color(1.0, 1.0, 1.0, 0.0)
	for s_v: Variant in streaks:
		var s: Array = s_v as Array
		var a: Vector3 = Vector3(float(s[0]) - float(s[2]), 0.001, float(s[1]))
		var b: Vector3 = Vector3(float(s[0]) + float(s[2]), 0.001, float(s[1]))
		var c: Vector3 = Vector3(float(s[3]) + float(s[5]), 0.001, float(s[4]))
		var d: Vector3 = Vector3(float(s[3]) - float(s[5]), 0.001, float(s[4]))
		for pair: Array in [[a, solid], [b, solid], [c, clear], [a, solid], [c, clear], [d, clear]]:
			st.set_color(pair[1] as Color)
			st.set_normal(Vector3.UP)
			st.add_vertex(pair[0] as Vector3)
	return st.commit()
