class_name EraModal
extends "res://scenes/ui/kit/era_page.gd"
## Tela cheia que abre por cima do jogo ou do menu: configurações, legado, desafio, relatórios.


func _ready() -> void:
	super._ready()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Mostra a tela já dentro da área segura do aparelho.
func show_page() -> void:
	fit_safe_area()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func hide_page() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func fit_safe_area() -> void:
	var h: float = HollowayThemeScript.get_viewport_height_for(self)
	_col.offset_top = HollowayThemeScript.get_safe_area_top_inset(h)
	_col.offset_bottom = -HollowayThemeScript.get_safe_area_bottom_inset(h)


## Devolve true quando havia uma tela de dentro aberta para fechar.
func handle_back() -> bool:
	if page.is_empty():
		return false
	open_page("")
	return true


func open_page(page_id: String) -> void:
	page = page_id
	_message = ""
	_rebuild()


func _rebuild() -> void:
	pass


## Deixa em português corrido os sinais que os textos do jogo usam.
static func plain(text: String) -> String:
	var t: String = text
	for pair: Array in [["(?:>=|≥)\\s*([\\d.,]+%?)", "de $1 ou mais"], ["<=\\s*([\\d.,]+%?)", "de até $1"], ["(\\d%?)\\+ ", "$1 ou mais "], ["<\\s*([\\d.,]+%?)", "abaixo de $1"]]:
		var re: RegEx = RegEx.create_from_string(str(pair[0]))
		t = re.sub(t, str(pair[1]), true)
	return t.replace(" & ", " e ").replace("Tensão de ", "tensão de ")
