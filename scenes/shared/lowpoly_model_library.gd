class_name LowpolyModelLibrary
extends RefCounted
## Acesso às malhas low-poly geradas no Blender (tools/blender/build_models.py) e ao material fosco comum.
## Cada GLB é aberto uma única vez; malhas e materiais ficam em cache.

const MODELS_DIR: String = "res://assets/models/"
const MATTE_SHADER: Shader = preload("res://scenes/shared/lowpoly_matte.gdshader")

static var _packs: Dictionary = {}
static var _materials: Dictionary = {}
static var _mounts: Dictionary = {}


## Dicionário nome -> ArrayMesh de um pacote (ex.: "map_set", "workshop_tanks").
static func get_pack(pack_name: String) -> Dictionary:
	if _packs.has(pack_name):
		return _packs[pack_name] as Dictionary
	var out: Dictionary = {}
	var packed: PackedScene = load(MODELS_DIR + pack_name + ".glb") as PackedScene
	if packed == null:
		push_error("LowpolyModelLibrary: pacote de modelos ausente: %s" % pack_name)
		return out
	var root: Node = packed.instantiate()
	for mi_v: Node in root.find_children("*", "MeshInstance3D", true, false):
		out[str(mi_v.name)] = (mi_v as MeshInstance3D).mesh
	root.free()
	_packs[pack_name] = out
	return out


static func get_mesh(pack_name: String, mesh_name: String) -> Mesh:
	return get_pack(pack_name).get(mesh_name, null) as Mesh


## Pontos de encaixe (torre, motor, canhões...) de cada chassi, fuselagem e casco.
static func get_mounts(part_id: String) -> Dictionary:
	if _mounts.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MODELS_DIR + "mounts.json"))
		if parsed is Dictionary:
			_mounts = parsed as Dictionary
		else:
			push_error("LowpolyModelLibrary: mounts.json ausente ou inválido")
	return _mounts.get(part_id, {}) as Dictionary


static func get_matte_material(faction_color: Color) -> ShaderMaterial:
	var key: String = faction_color.to_html(false)
	if not _materials.has(key):
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = MATTE_SHADER
		mat.set_shader_parameter("faction_color", faction_color)
		_materials[key] = mat
	return _materials[key] as ShaderMaterial


static func count_tris(mesh: Mesh) -> int:
	var total: int = 0
	if mesh == null:
		return 0
	for s: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(s)
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		@warning_ignore("integer_division")
		total += ((idx as PackedInt32Array).size() if idx is PackedInt32Array else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return total
