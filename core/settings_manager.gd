class_name SettingsManager
extends RefCounted

const DEFAULT_SETTINGS_PATH: String = "user://settings.json"
const ALL_ADVISOR_SCREENS: Array[String] = ["candidacy", "map", "cabinet", "country", "workshop"]

var graphics_quality: String = "high" # "standard" | "high" | "ultra"
var music_volume: float = 0.65
var sfx_volume: float = 0.85
var voice_volume: float = 0.90
var master_muted: bool = false
var advisor_enabled: bool = true
var seen_advisor_screens: Array[String] = []


func to_dict() -> Dictionary:
	var seen_copy: Array = []
	for s: String in seen_advisor_screens:
		seen_copy.append(s)
	return {
		"graphics_quality": graphics_quality,
		"music_volume": roundf(clampf(music_volume, 0.0, 1.0) * 100.0) / 100.0,
		"sfx_volume": roundf(clampf(sfx_volume, 0.0, 1.0) * 100.0) / 100.0,
		"voice_volume": roundf(clampf(voice_volume, 0.0, 1.0) * 100.0) / 100.0,
		"master_muted": master_muted,
		"advisor_enabled": advisor_enabled,
		"seen_advisor_screens": seen_copy
	}


func apply_dict(data: Dictionary) -> void:
	var q: String = str(data.get("graphics_quality", "high"))
	graphics_quality = q if q in ["standard", "high", "ultra"] else "high"
	music_volume = clampf(float(data.get("music_volume", 0.65)), 0.0, 1.0)
	sfx_volume = clampf(float(data.get("sfx_volume", 0.85)), 0.0, 1.0)
	voice_volume = clampf(float(data.get("voice_volume", 0.90)), 0.0, 1.0)
	master_muted = bool(data.get("master_muted", false))
	advisor_enabled = bool(data.get("advisor_enabled", true))
	seen_advisor_screens.clear()
	var raw_seen: Variant = data.get("seen_advisor_screens", [])
	if typeof(raw_seen) == TYPE_ARRAY:
		for item: Variant in (raw_seen as Array):
			var sid: String = str(item)
			if not sid.is_empty() and not seen_advisor_screens.has(sid):
				seen_advisor_screens.append(sid)


func load_settings(path: String = DEFAULT_SETTINGS_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": true, "existed": false}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "message": "Falha ao ler configurações em %s" % path}
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "message": "JSON inválido em %s" % path}
	apply_dict(parsed as Dictionary)
	return {"ok": true, "existed": true}


func save_settings(path: String = DEFAULT_SETTINGS_PATH) -> Dictionary:
	var base_dir: String = path.get_base_dir()
	if not base_dir.is_empty() and base_dir != "user:":
		var abs_dir: String = ProjectSettings.globalize_path(base_dir)
		DirAccess.make_dir_recursive_absolute(abs_dir)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "message": "Falha ao salvar configurações em %s" % path}
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.flush()
	f.close()
	return {"ok": true, "path": path}


func get_graphics_specs() -> Dictionary:
	match graphics_quality:
		"standard":
			return {"scale": 1.0, "msaa": 0, "label": "Padrão (1.0×)"}
		"ultra":
			return {"scale": 2.0, "msaa": 2, "label": "Ultra 2K/4K (2.0× + MSAA 4×)"}
		_:
			return {"scale": 1.5, "msaa": 1, "label": "Alta (1.5× + MSAA 2×)"}


func should_show_advisor(screen_id: String) -> bool:
	return advisor_enabled and not seen_advisor_screens.has(screen_id)


func mark_advisor_seen(screen_id: String, path: String = DEFAULT_SETTINGS_PATH) -> void:
	if screen_id.is_empty():
		return
	if not seen_advisor_screens.has(screen_id):
		seen_advisor_screens.append(screen_id)
		save_settings(path)


func skip_all_advisor_tips(path: String = DEFAULT_SETTINGS_PATH) -> void:
	for sid: String in ALL_ADVISOR_SCREENS:
		if not seen_advisor_screens.has(sid):
			seen_advisor_screens.append(sid)
	save_settings(path)


func reset_advisor_tips(path: String = DEFAULT_SETTINGS_PATH) -> void:
	seen_advisor_screens.clear()
	advisor_enabled = true
	save_settings(path)


func reset_for_new_career(path: String = DEFAULT_SETTINGS_PATH) -> void:
	seen_advisor_screens.clear()
	advisor_enabled = true
	save_settings(path)
