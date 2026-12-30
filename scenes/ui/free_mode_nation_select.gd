class_name FreeModeNationSelect
extends "res://scenes/ui/kit/era_modal.gd"
## Novo jogo do Modo Livre: lista dos 40 países, separada por continente.

signal start_free_mode_requested(country_id: String, with_prologue: bool)
signal back_requested()

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")

const REGIONS: Array = [["all", "Todos"], ["americas", "Américas"], ["europe", "Europa"], ["africa", "África"], ["eurasia", "Eurásia"], ["asia_oceania", "Ásia"]]
const ARCHETYPES: Dictionary = {
	"peacemaker": "Busca a paz", "opportunist": "Aproveita as brechas", "regional_protector": "Protege a região", "pragmatist": "Negocia com todos"
}

var _nations: Array = []
var _region: String = "all"
var _expanded_id: String = "bra"


func open_selector(audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	if _nations.is_empty():
		_nations = FreeModeStateScript.load_nations_catalog()
	_rebuild()
	show_page()


func _rebuild() -> void:
	var keep: int = _scroll.scroll_vertical
	begin(2)
	header("Escolha seu país", "%d países" % _nations.size(), func() -> void: back_requested.emit())
	(body.find_child("PageBackButton", true, false) as Button).name = "FreeModeBackButton"
	body.add_child(kit.gap(6.0))
	body.add_child(kit.text_tabs(REGIONS, _region, func(id: String) -> void:
		_region = id
		_scroll.scroll_vertical = 0
		_rebuild()
	, "RegionFilter_"))
	body.add_child(kit.rule())
	var chosen: Dictionary = {}
	for n_v: Variant in _nations:
		var n: Dictionary = n_v as Dictionary
		var cid: String = str(n.get("id", ""))
		if cid == _expanded_id:
			chosen = n
		if _region != "all" and str(n.get("region", "")) != _region:
			continue
		var ss: Dictionary = n.get("starting_stats", {}) as Dictionary
		body.add_child(kit.pick_row("FreeNationCard_%s" % cid, str(n.get("name", cid)), str(ARCHETYPES.get(str(n.get("archetype", "")), "")), money(float(ss.get("treasury", 0.0))), cid == _expanded_id, func() -> void:
			_expanded_id = cid
			_rebuild()
		))
	if not chosen.is_empty():
		var id: String = _expanded_id
		var st: Dictionary = chosen.get("starting_stats", {}) as Dictionary
		footer.add_child(kit.note(str(chosen.get("description", ""))))
		footer.add_child(kit.gap(6.0))
		footer.add_child(kit.stats([
			["%.0f" % float(st.get("industry", 0.0)), "indústria"], ["%.0f" % float(st.get("research", 0.0)), "pesquisa"],
			["%.0f" % float(st.get("health", 0.0)), "saúde"], [str(int(st.get("divisions", 0))), "divisões"]
		], 20.0))
		footer.add_child(kit.gap(10.0))
		footer.add_child(kit.price_btn("StartFreePrologue_%s" % id, "Começar", str(chosen.get("name", "")), func() -> void: start_free_mode_requested.emit(id, true)))
		var quick: Button = kit.link("StartFreeDirect_%s" % id, "Pular a eleição", func() -> void: start_free_mode_requested.emit(id, false))
		quick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		footer.add_child(quick)
	foot_gap = 18.0
	finish()
	_scroll.scroll_vertical = keep
