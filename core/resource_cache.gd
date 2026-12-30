class_name ResourceCache
extends RefCounted
## Cache Centralizado de Recursos (Instância Única Compartilhada):
## - Evita chamadas repetitivas de load() em loops de construção de UI e miniaturas 3D.
## - Permite limpar caches descartáveis em cenários de baixa memória.

static var _textures: Dictionary = {}
static var _fonts: Dictionary = {}
static var _shaders: Dictionary = {}


static func get_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _textures.has(path):
		var cached: Variant = _textures[path]
		if cached is Texture2D:
			return cached as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_textures[path] = tex
	return tex


## Solta uma textura do cache; a memória volta quando ninguém mais a usa.
static func release_texture(path: String) -> void:
	_textures.erase(path)


static func get_font(path: String) -> Font:
	if path.is_empty():
		return null
	if _fonts.has(path):
		var cached: Variant = _fonts[path]
		if cached is Font:
			return cached as Font
	if not ResourceLoader.exists(path):
		return null
	var f: Font = load(path) as Font
	if f != null:
		_fonts[path] = f
	return f


static func get_shader(path: String) -> Shader:
	if path.is_empty():
		return null
	if _shaders.has(path):
		var cached: Variant = _shaders[path]
		if cached is Shader:
			return cached as Shader
	if not ResourceLoader.exists(path):
		return null
	var sh: Shader = load(path) as Shader
	if sh != null:
		_shaders[path] = sh
	return sh


static func get_cache_stats() -> Dictionary:
	return {
		"textures": _textures.size(),
		"fonts": _fonts.size(),
		"shaders": _shaders.size()
	}


static func clear_all() -> void:
	_textures.clear()
	_fonts.clear()
	_shaders.clear()
