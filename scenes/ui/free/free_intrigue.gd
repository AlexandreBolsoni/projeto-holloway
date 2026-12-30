class_name FreeIntrigue
extends "res://scenes/ui/kit/era_modal.gd"
## Bastidores: escolha dois países e uma operação para aproximar ou afastar os dois.

signal operation_requested(country_a: String, country_b: String, operation_id: String)
signal closed()

const FreeTextScript = preload("res://scenes/ui/free/free_text.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const IntrigueSystemScript = preload("res://core/free_mode/intrigue_system.gd")

## Nome e o que faz cada operação, em uma frase.
const TEXTS: Dictionary = {
	"rapprochement": ["Conversa de aproximação", "Baixa a tensão entre os dois em 10. Você ganha 4 de legitimidade."],
	"peace_mediation": ["Mediação de paz", "Baixa a tensão em 18 ou encerra a guerra entre eles. Você ganha 8 de legitimidade."],
	"diplomatic_whisper": ["Espalhar suspeitas", "Sobe a tensão entre os dois em 16. Chance de 16% de descobrirem você."],
	"false_flag": ["Bandeira falsa", "Sobe a tensão em 28. Chance de 34% de descobrirem, e aí os dois se unem contra você."],
	"covert_arms_support": ["Vender armas em segredo", "O primeiro país ganha uma divisão e você recebe $ 28M. Sobe a tensão em 14."],
	"stabilizing_intervention": ["Intervenção militar", "Entra no segundo país com metade da punição. Ele precisa estar em guerra ou sob tensão de 65 ou mais."]
}

var _st: RefCounted
var _a: String = ""
var _b: String = ""
var _op: String = ""


func show_for(state: RefCounted, audio_mgr: RefCounted = null) -> void:
	_st = state
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	for i: int in range(2):
		var cur: String = _a if i == 0 else _b
		if not state.nations.has(cur) or cur == state.player_country_id or (i == 1 and cur == _a):
			for c: String in (["sen", "esp", "mar", "fra"] if i == 0 else ["esp", "fra", "sen", "mar"]):
				if c != state.player_country_id and state.nations.has(c) and (i == 0 or c != _a):
					cur = c
					break
		if i == 0:
			_a = cur
		else:
			_b = cur
	if _op.is_empty():
		_op = str((IntrigueSystemScript.get_operations()[0] as Dictionary)["id"])
	open_page("")
	show_page()


func show_message(msg: String) -> void:
	set_message(FreeTextScript.tidy(msg))
	_rebuild()


func close() -> void:
	hide_page()
	closed.emit()


func handle_back() -> bool:
	if page.is_empty():
		close()
	else:
		open_page("")
	return true


func _rebuild() -> void:
	if _st == null:
		return
	begin(3, _audio_mgr)
	if page.is_empty():
		_build_plan()
	else:
		_build_picker(page == "a")
	finish()


func _build_plan() -> void:
	header("Bastidores", "%s em caixa" % money(float((_st.nations.get(_st.player_country_id, {}) as Dictionary).get("treasury", 0.0))), close)
	body.add_child(kit.gap(8.0))
	body.add_child(kit.note("Você age em segredo na relação entre dois outros países."))
	body.add_child(kit.gap(10.0))
	body.add_child(kit.rule())
	body.add_child(kit.row("IntrigueCountryA", "Primeiro país", "", _st.get_nation_name(_a), func() -> void: open_page("a")))
	body.add_child(kit.row("IntrigueCountryB", "Segundo país", "", _st.get_nation_name(_b), func() -> void: open_page("b")))
	var fav: Dictionary = TreatySystemScript.compute_favorability(_st, _a, _b)
	var tension: float = float(fav.get("tension", 12.0))
	var hot: bool = tension >= 70.0
	body.add_child(kit.gap(16.0))
	body.add_child(kit.bar_row("Tensão", tension, 100.0, kit.danger if hot else kit.accent))
	var rel: Label = kit.note("Os dois estão em guerra." if bool(fav.get("at_war", false)) else "Confiança entre os dois: %.0f%%. A partir de 78 de tensão, pode começar uma guerra." % float(fav.get("score", 50.0)))
	rel.name = "FreeIntrigueFavorabilityLabel"
	body.add_child(rel)
	body.add_child(kit.section("O que fazer"))
	var chosen: Dictionary = {}
	for o_v: Variant in IntrigueSystemScript.get_operations():
		var o: Dictionary = o_v as Dictionary
		var id: String = str(o["id"])
		if id == _op:
			chosen = o
		var txt: Array = TEXTS.get(id, [str(o["label"]), plain(FreeTextScript.tidy(str(o["description"])))]) as Array
		body.add_child(kit.pick_row("IntrigueOp_%s" % id, str(txt[0]), str(txt[1]), money(float(o["cost_treasury"])), id == _op, func() -> void:
			_op = id
			_message = ""
			_rebuild()
		))
	if not chosen.is_empty():
		footer.add_child(kit.price_btn("IntrigueRunButton", "Agir agora", money(float(chosen["cost_treasury"])), func() -> void: operation_requested.emit(_a, _b, _op)))


func _build_picker(first: bool) -> void:
	header("Primeiro país" if first else "Segundo país", "", func() -> void: open_page(""))
	body.add_child(kit.gap(8.0))
	body.add_child(kit.rule())
	var ids: Array = _st.nations.keys()
	ids.sort_custom(func(x: Variant, y: Variant) -> bool: return _st.get_nation_name(str(x)).naturalnocasecmp_to(_st.get_nation_name(str(y))) < 0)
	for id_v: Variant in ids:
		var id: String = str(id_v)
		if id == _st.player_country_id or id == (_b if first else _a):
			continue
		body.add_child(kit.pick_row("IntriguePick_%s" % id, _st.get_nation_name(id), "", "", id == (_a if first else _b), func() -> void:
			if first:
				_a = id
			else:
				_b = id
			open_page("")
		))
