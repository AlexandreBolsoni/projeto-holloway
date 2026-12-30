class_name FreeEvent
extends "res://scenes/ui/crisis_modal.gd"
## Acontecimentos do Modo Livre: do mundo, da história do país e as grandes reviravoltas.

signal choice_made(choice_id: String)

const FreeTextScript = preload("res://scenes/ui/free/free_text.gd")
## Efeito: [nome, em %, bom quando cai].
const FREE_EFFECTS: Dictionary = {
	"legitimacy": ["Legitimidade", false, false], "fear": ["Temor", false, true], "neighbor_tension": ["Tensão com o vizinho", false, true],
	"rival_tension": ["Tensão com o rival", false, true], "ally_tension": ["Tensão com o aliado", false, true], "global_tension_delta": ["Tensão mundial", false, true],
	"global_unrest_delta": ["Revolta nos territórios", false, true], "occupied_unrest_delta": ["Revolta nos territórios", false, true]
}
const FREE_SPECIAL: Dictionary = {
	"reduce_unrest": ["Acalma os territórios", 1], "cancel_ally_treaties": ["Fim dos tratados com o aliado", -1], "arms_sales_delta": ["Alimenta uma guerra", -1],
	"release_occupied": ["Liberta os territórios ocupados", 0], "last_bastion_surge": ["Tensão mundial vai a 95", -1]
}


func show_free_event(ev: Dictionary) -> void:
	var twist: bool = bool(ev.get("is_twist", false))
	var kicker: String = "Grande reviravolta" if twist else ("História do seu país" if bool(ev.get("is_storylet", false)) else FreeTextScript.tidy(str(ev.get("category", "Acontecimento"))))
	_start("free", str(ev.get("id", "")), 3, kicker, FreeTextScript.tidy(str(ev.get("title", "Acontecimento"))), FreeTextScript.tidy(str(ev.get("body", ev.get("description", "")))))
	_add_choices(ev.get("choices", []) as Array)
	_finish_event("crisis_alert" if twist else "turn_advance")


func _choose(ch_id: String) -> void:
	hide_page()
	choice_made.emit(ch_id)


func _effect_tags(choice: Dictionary) -> Array:
	var common: Dictionary = {}
	var extra: Array = []
	var effects: Dictionary = choice.get("effects", {}) as Dictionary
	for key: String in effects.keys():
		if FREE_SPECIAL.has(key):
			extra.append(FREE_SPECIAL[key])
		elif FREE_EFFECTS.has(key):
			var v: float = float(effects[key])
			var meta: Array = FREE_EFFECTS[key] as Array
			if not is_zero_approx(v):
				extra.append(["%s %s%s" % [str(meta[0]), "+" if v > 0.0 else "−", _num(absf(v))], 1 if (v > 0.0) != bool(meta[2]) else -1])
		else:
			common[key] = effects[key]
	return super._effect_tags({"effects": common}) + extra
