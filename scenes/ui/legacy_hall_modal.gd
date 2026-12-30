class_name LegacyHallModal
extends "res://scenes/ui/kit/era_modal.gd"
## Sala de legado: finais dos dois modos, dossiês, museu de veículos e partidas jogadas.

signal closed()

const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")

const TABS: Array = [["endings", "Finais"], ["free_mode", "Modo Livre"], ["dossiers", "Dossiês"], ["museum", "Museu"], ["chronicle", "Partidas"]]
const TYPE_ICONS: Dictionary = {"tank": "forca_tanques", "aircraft": "forca_avioes", "helicopter": "forca_helis", "ship": "forca_navios"}

var _profile: Dictionary = {}
var _active_subtab: String = "endings"


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func open_modal(profile: Dictionary, audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_profile = profile.duplicate(true)
	_active_subtab = "endings"
	_rebuild()
	show_page()


func _close() -> void:
	hide_page()
	closed.emit()


func _rebuild() -> void:
	_scroll.scroll_vertical = 0
	begin(1, _audio_mgr)
	header("Sala de legado", "", _close)
	(body.find_child("PageBackButton", true, false) as Button).name = "LegacyCloseButton"
	body.add_child(kit.text_tabs(TABS, _active_subtab, func(id: String) -> void:
		_active_subtab = id
		_rebuild()
	, "LegacyTab_"))
	body.add_child(kit.gap(16.0))
	match _active_subtab:
		"endings":
			_build_endings(LegacyProfileManagerScript.ALL_ENDINGS_CATALOG, _profile.get("unlocked_endings", {}) as Dictionary, "LegacyEndingCard_", "finais da história")
		"free_mode":
			_build_endings(LegacyProfileManagerScript.get_free_mode_endings_catalog(), _profile.get("free_mode_unlocked_endings", {}) as Dictionary, "LegacyFreeEndingCard_", "finais do Modo Livre")
		"dossiers":
			_build_dossiers()
		"museum":
			_build_museum()
		_:
			_build_chronicle()
	finish()


func _build_endings(catalog: Array, unlocked: Dictionary, prefix: String, caption: String) -> void:
	var big: HBoxContainer = kit.big_stat("%d de %d" % [unlocked.size(), catalog.size()], caption)
	big.name = "LegacySummary"
	body.add_child(big)
	body.add_child(kit.gap(12.0))
	body.add_child(kit.rule())
	# Os já alcançados vêm primeiro.
	for pass_open: bool in [true, false]:
		for end_v: Variant in catalog:
			var meta: Dictionary = end_v as Dictionary
			var id: String = str(meta.get("id", ""))
			if unlocked.has(id) != pass_open:
				continue
			if pass_open:
				var rec: Dictionary = unlocked[id] as Dictionary
				var won: bool = bool(meta.get("is_victory", true))
				body.add_child(kit.icon_row(prefix + id, "certo" if won else "alerta", str(meta.get("title", id)), "Melhor partida: %.0f pontos, com %s" % [float(rec.get("best_score", 0.0)), str(rec.get("country_name", ""))], true, kit.accent if won else kit.danger))
			else:
				body.add_child(kit.icon_row(prefix + id, "cadeado", _mystery(meta), plain(str(meta.get("counterfactual_hint", "E se você tentasse outra estratégia?"))), false))


## "Final I · O Trono Planetário" vira só "O Trono Planetário".
static func _mystery(meta: Dictionary) -> String:
	var t: String = str(meta.get("mystery_title", "Final secreto"))
	return t.get_slice(" · ", 1) if t.contains(" · ") else t


func _build_dossiers() -> void:
	var have: Array = _profile.get("declassified_dossiers", []) as Array
	var all: Array = LegacyProfileManagerScript.DECLASSIFIED_DOSSIERS
	body.add_child(kit.big_stat("%d de %d" % [have.size(), all.size()], "dossiês abertos"))
	body.add_child(kit.gap(6.0))
	body.add_child(kit.note("Cada partida terminada abre um. Ele dá uma vantagem no começo da próxima."))
	body.add_child(kit.gap(12.0))
	body.add_child(kit.rule())
	for pass_open: bool in [true, false]:
		for d_v: Variant in all:
			var d: Dictionary = d_v as Dictionary
			var id: String = str(d.get("id", ""))
			if have.has(id) != pass_open:
				continue
			body.add_child(kit.icon_row("LegacyDossier_%s" % id, "certo" if pass_open else "cadeado", str(d.get("title", id)) if pass_open else "Dossiê fechado", plain(str(d.get("bonus_summary", ""))) if pass_open else "Termine mais uma partida", pass_open))


func _build_museum() -> void:
	var museum: Array = _profile.get("vehicle_museum", []) as Array
	body.add_child(kit.big_stat(str(museum.size()), "veículo no museu" if museum.size() == 1 else "veículos no museu"))
	body.add_child(kit.gap(12.0))
	if museum.is_empty():
		body.add_child(kit.note("Projete na Oficina e termine uma partida. Seus melhores veículos ficam guardados aqui."))
		return
	body.add_child(kit.rule())
	for v_v: Variant in museum:
		var v: Dictionary = v_v as Dictionary
		var b: Button = kit.icon_row("LegacyVehicle", str(TYPE_ICONS.get(str(v.get("vehicle_type", "tank")), "forca_tanques")), str(v.get("name", "Protótipo")), "%s, %d feitos" % [str(v.get("country_name", "")), int(v.get("units_built", 0))], true)
		body.add_child(b)
		var val: Label = kit.head("%.0f" % float(v.get("power_rating", 0.0)), 20.0)
		val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.get_node("RowBox").get_child(0).add_child(val)


func _build_chronicle() -> void:
	var total: int = int(_profile.get("total_campaigns_finished", 0))
	var wins: int = int(_profile.get("total_victories", 0))
	body.add_child(kit.stats([[str(total), "partidas"], [str(wins), "vitórias", kit.accent], [str(maxi(0, total - wins)), "derrotas"]], 34.0))
	body.add_child(kit.gap(12.0))
	body.add_child(kit.rule())
	var story: Array = _profile.get("campaign_chronicles", []) as Array
	var free: Array = _profile.get("free_mode_chronicles", []) as Array
	if story.is_empty() and free.is_empty():
		body.add_child(kit.gap(14.0))
		body.add_child(kit.note("Nenhuma partida terminada ainda."))
	_add_games(story)
	if not free.is_empty():
		body.add_child(kit.section("Modo Livre"))
		_add_games(free.slice(0, 6))
	var top: int = int(_profile.get("highest_mastery_unlocked", 0))
	if top > 0:
		body.add_child(kit.section("Maestria", "%d de 10" % top))
		for lvl: int in range(1, DifficultyConfigScript.MAX_MASTERY_LEVEL + 1):
			var info: Dictionary = DifficultyConfigScript.get_mastery_tier_info(lvl)
			var open: bool = lvl <= top
			body.add_child(kit.icon_row("LegacyMastery_%d" % lvl, "certo" if open else "cadeado", str(info.get("label", "Maestria")) if open else "Maestria %d" % lvl, plain(str(info.get("summary", ""))) if open else "Vença na maestria %d" % (lvl - 1), open))


func _add_games(list: Array) -> void:
	for g_v: Variant in list:
		var g: Dictionary = g_v as Dictionary
		body.add_child(kit.row("LegacyGame", str(g.get("ending_title", "")), "%s, %d turnos" % [str(g.get("country_name", "")), int(g.get("turns", 0))], "%.0f" % float(g.get("score", 0.0))))
