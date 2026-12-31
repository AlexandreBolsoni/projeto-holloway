class_name AboutLicensesModal
extends "res://scenes/ui/kit/era_modal.gd"
## Sobre o jogo: versão, privacidade, ficção, licenças e créditos. Tudo pode ser lido sem internet.

signal modal_closed()
signal privacy_url_opened(url: String)

const TitleScreenScript = preload("res://scenes/ui/title_screen.gd")

const PRIVACY_POLICY_URL: String = "https://alexandrebolsoni.github.io/projeto-holloway/privacy-policy/"

const OPEN_SOURCE_LICENSES: Array = [
	{"name": "Godot Engine", "license": "Licença MIT", "notice": "Motor do jogo. Copyright (c) 2014-present Godot Engine contributors; Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur. Distribuído sob a licença MIT (opensource.org/licenses/MIT)."},
	{"name": "Phosphor Icons", "license": "Licença MIT", "notice": "Parte dos ícones da tela. Copyright (c) 2020 Phosphor Icons. Distribuído sob a licença MIT."},
	{"name": "Natural Earth", "license": "Domínio Público", "notice": "Contornos dos continentes e fronteiras de referência. Dados liberados em Domínio Público (naturalearthdata.com)."},
	{"name": "Inter, Barlow Condensed, Rajdhani e JetBrains Mono", "license": "SIL Open Font License 1.1 (OFL)", "notice": "Letras usadas nos títulos, textos e números. Distribuídas sob a licença SIL OFL 1.1."}
]

const PRIVACY_SUMMARY_ITEMS: Array = [
	["Sem internet", "O jogo é 100% offline. Não pede conexão, conta, login nem cadastro."],
	["Sem coleta de dados", "Não guardamos seu nome, e-mail, localização nem nada do seu aparelho."],
	["Sem anúncios", "Não há propaganda, rastreadores nem medição de uso."],
	["Tudo fica com você", "Partidas, ajustes e sala de legado ficam só neste aparelho."],
	["Você apaga quando quiser", "Pelos ajustes do jogo ou desinstalando o aplicativo."]
]

var _era: int = 1


func open_modal(audio_mgr: RefCounted = null, era: int = 1) -> void:
	_audio_mgr = audio_mgr
	_era = clampi(era, 1, 3)
	open_page("")
	show_page()


func close_modal() -> void:
	if not visible:
		return
	hide_page()
	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "click")
	modal_closed.emit()


func get_privacy_policy_url() -> String:
	return PRIVACY_POLICY_URL


func open_privacy_policy_online() -> bool:
	privacy_url_opened.emit(PRIVACY_POLICY_URL)
	if DisplayServer.get_name() == "headless":
		return true
	var ok: bool = OS.shell_open(PRIVACY_POLICY_URL) == OK
	_message = "Aberta no navegador." if ok else "Não deu para abrir o navegador. Endereço: %s" % PRIVACY_POLICY_URL
	_rebuild()
	return ok


func _rebuild() -> void:
	begin(_era, _audio_mgr)
	match page:
		"privacy":
			header("Privacidade", "", func() -> void: open_page(""))
			for it: Array in PRIVACY_SUMMARY_ITEMS:
				_topic(str(it[0]), str(it[1]))
			body.add_child(kit.gap(20.0))
			body.add_child(kit.link("OpenPrivacyPolicyButton", "Ler a versão completa na internet", func() -> void: open_privacy_policy_online()))
		"licenses":
			header("Licenças", "", func() -> void: open_page(""))
			for lic_v: Variant in OPEN_SOURCE_LICENSES:
				var lic: Dictionary = lic_v as Dictionary
				_topic(str(lic["name"]), str(lic["notice"]), str(lic["license"]))
		"credits":
			header("Créditos", "", func() -> void: open_page(""))
			_topic("Criação e desenvolvimento", TitleScreenScript.DEVELOPER_CREDITS.replace("Desenvolvido por ", ""))
			_topic("Motor do jogo", "Godot Engine")
		_:
			header("Sobre", "", close_modal)
			(body.find_child("PageBackButton", true, false) as Button).name = "CloseAboutLicensesButton"
			body.add_child(kit.gap(10.0))
			var logo: TextureRect = BrandMarkScript.picture("logo_flat", 150.0)
			logo.name = "AboutLogo"
			logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			body.add_child(logo)
			body.add_child(kit.gap(12.0))
			var ver: Label = kit.note("Projeto Holloway, versão %s" % TitleScreenScript.APP_VERSION_LABEL.trim_prefix("v"), 15.0)
			ver.name = "AppVersionLabel"
			body.add_child(ver)
			_topic("Privacidade", "O jogo funciona sem internet, não tem anúncios e não coleta nenhum dado seu.")
			_topic("Ficção", "É uma história alternativa. Governos, pessoas e eventos são inventados.")
			body.add_child(kit.gap(22.0))
			body.add_child(kit.rule())
			body.add_child(kit.row("AboutPage_privacy", "Política de privacidade", "", "", func() -> void: open_page("privacy")))
			body.add_child(kit.row("AboutPage_licenses", "Licenças", "Letras, mapa e programas usados", "", func() -> void: open_page("licenses")))
			body.add_child(kit.row("AboutPage_credits", "Créditos", "", "", func() -> void: open_page("credits")))
	finish()


func _topic(title: String, text: String, side: String = "") -> void:
	body.add_child(kit.gap(20.0))
	var t: Label = kit.head(title, 23.0)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	if not side.is_empty():
		body.add_child(Kit.label(side, 14.0, kit.accent))
	body.add_child(kit.body(text))
