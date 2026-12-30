class_name FreeProposals
extends "res://scenes/ui/kit/era_modal.gd"
## Tratados que outros países oferecem ao jogador.

signal answered(proposal_id: String, accept: bool)
signal closed()

const FreeTextScript = preload("res://scenes/ui/free/free_text.gd")
const TERMS: Dictionary = {
	"non_aggression": "Nenhum dos dois ataca o outro por %s.",
	"trade_resources": "Recursos e $ 6M por turno durante %s.",
	"alliance": "Defesa em conjunto e mais pesquisa durante %s."
}


func show_list(state: RefCounted, audio_mgr: RefCounted = null) -> void:
	begin(3, audio_mgr)
	var list: Array = state.pending_ai_proposals
	header("Propostas", "%d esperando" % list.size() if not list.is_empty() else "", close)
	body.add_child(kit.gap(10.0))
	body.add_child(kit.rule())
	for p_v: Variant in list:
		var p: Dictionary = p_v as Dictionary
		var id: String = str(p.get("id", ""))
		body.add_child(kit.gap(16.0))
		body.add_child(kit.note(str(p.get("proposer_name", ""))))
		var t: Label = kit.head(FreeTextScript.treaty_name(p), 24.0)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(t)
		body.add_child(kit.gap(4.0))
		var terms: String = str(TERMS.get(str(p.get("type", "")), ""))
		var text: String = FreeTextScript.tidy(str(p.get("reason", ""))) if terms.is_empty() else terms % FreeTextScript.turns(int(p.get("duration_turns", 12)))
		body.add_child(kit.body(text))
		body.add_child(kit.gap(10.0))
		var h: HBoxContainer = kit.hbox(20.0)
		body.add_child(h)
		var ok: Button = kit.main_btn("AcceptProposal_%s" % id, "Aceitar", func() -> void: answered.emit(id, true), 18.0, 48.0)
		ok.custom_minimum_size.x = float(Kit.px(130.0))
		h.add_child(ok)
		h.add_child(kit.link("RefuseProposal_%s" % id, "Recusar", func() -> void: answered.emit(id, false)))
		body.add_child(kit.gap(16.0))
		body.add_child(kit.rule())
	body.add_child(kit.gap(12.0))
	body.add_child(kit.note("Nenhuma proposta agora. Outros países mandam ofertas com o passar dos turnos." if list.is_empty() else "Romper um tratado depois custa 30 de legitimidade."))
	finish()
	show_page()


func close() -> void:
	hide_page()
	closed.emit()


func handle_back() -> bool:
	close()
	return true
