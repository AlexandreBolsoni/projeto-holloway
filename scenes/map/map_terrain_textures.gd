class_name MapTerrainTextures
extends RefCounted
## Escolhe e carrega as imagens de terreno do mapa conforme o nível gráfico (História e Livre).
## Cada nível só mantém na memória as imagens que desenha.

const ResourceCacheScript = preload("res://core/resource_cache.gd")

const BASE_PATH: String = "res://assets/map/world_base_neutral.png"
const RELIEF_PATH: String = "res://assets/map/world_relief.png"
const RELIEF_WEST_PATH: String = "res://assets/map/world_relief_w.png"
const RELIEF_EAST_PATH: String = "res://assets/map/world_relief_e.png"
const DEPTH_PATH: String = "res://assets/map/world_depth.png"
const CLOUD_PATH: String = "res://assets/map/cloud_layer.png"


## Parâmetro do shader -> imagem ("" = nenhuma) para o nível 0 (leve), 1 (médio) ou 2 (alto e ultra).
static func get_texture_paths(fx_quality: int) -> Dictionary:
	return {
		"relief_tex": RELIEF_WEST_PATH if fx_quality >= 2 else RELIEF_PATH,
		"relief_east_tex": RELIEF_EAST_PATH if fx_quality >= 2 else "",
		"depth_tex": DEPTH_PATH if fx_quality >= 1 else "",
		"cloud_tex": CLOUD_PATH if fx_quality >= 1 else ""
	}


static func apply(mat: ShaderMaterial, fx_quality: int) -> void:
	var paths: Dictionary = get_texture_paths(fx_quality)
	for param: String in paths:
		var path: String = str(paths[param])
		mat.set_shader_parameter(param, null if path.is_empty() else ResourceCacheScript.get_texture(path))
	for path: String in [RELIEF_PATH, RELIEF_WEST_PATH, RELIEF_EAST_PATH, DEPTH_PATH, CLOUD_PATH]:
		if not paths.values().has(path):
			ResourceCacheScript.release_texture(path)
	mat.set_shader_parameter("relief_split", fx_quality >= 2)
	mat.set_shader_parameter("cloud_strength", [0.0, 0.8, 1.0][clampi(fx_quality, 0, 2)])
	mat.set_shader_parameter("near_simple", fx_quality <= 0)
	mat.set_shader_parameter("map_fx_quality", fx_quality)
