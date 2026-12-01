class_name MarketSystem
extends RefCounted
## Mercado Global de Recursos (Minério, Petróleo e Alimentos):
## Exibe países exportadores, aplica desconto aliado e bloqueia inimigos em guerra ou embargo hostil.

const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const GameStateScript = preload("res://core/game_state.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")

const LOT_AMOUNT: float = 12.0
const MIN_EXPORTER_OUTPUT: float = 6.0


static func get_resource_label_pt(resource_key: String) -> String:
	match resource_key:
		"ore":
			return "Minério"
		"oil":
			return "Petróleo"
		"food":
			return "Alimentos"
		_:
			return resource_key


static func list_offers(
	state: RefCounted,
	catalog: RefCounted,
	resource_key: String
) -> Array:
	var offers: Array = []
	if state == null or catalog == null:
		return offers
	if not ["ore", "oil", "food"].has(resource_key):
		return offers

	for cid: String in state.ai_nations.keys():
		var c_def: Dictionary = catalog.get_country(cid)
		if c_def.is_empty():
			continue
		var out_dict: Dictionary = c_def.get("resource_output", {}) as Dictionary
		var base_out: float = float(out_dict.get(resource_key, 0.0))
		if base_out < MIN_EXPORTER_OUTPUT:
			continue

		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var rel: float = float(ai.get("relation_with_player", 0.0))
		var ai_bloc: String = str(ai.get("bloc", "non_aligned"))
		var at_war: bool = DiplomacySystemScript.has_active_front_against(state, cid)
		var hostile_embargo: bool = rel <= -45.0
		var coal_dict: Dictionary = state.anti_hegemony_coalition as Dictionary
		var coal_members: Array = coal_dict.get("members", []) as Array
		var coalition_embargo: bool = bool(coal_dict.get("active", false)) and coal_members.has(cid)
		var ultimatum_embargo: bool = bool(state.embargoed_by_countries.get(cid, false))
		var blocked: bool = at_war or hostile_embargo or coalition_embargo or ultimatum_embargo

		var same_bloc: bool = state.player_bloc != "non_aligned" and ai_bloc == state.player_bloc
		var price: float = 20.0
		var tier_label: String = "COTAÇÃO PADRÃO"
		if blocked:
			price = 32.0 if coalition_embargo else 28.0
			if at_war:
				tier_label = "BLOQUEADO · GUERRA"
			elif ultimatum_embargo:
				tier_label = "BLOQUEADO · ULTIMATO DE EMBARGO"
			elif coalition_embargo:
				tier_label = "BLOQUEADO · COALIZÃO ANTI-HEGEMÔNICA"
			else:
				tier_label = "BLOQUEADO · EMBARGO"
		elif same_bloc or rel >= 35.0:
			price = 14.0
			tier_label = "PARCEIRO ALIADO (-30%)"
		elif rel >= 15.0:
			price = 17.0
			tier_label = "NAÇÃO AMIGÁVEL (-15%)"
		elif rel <= -20.0:
			price = 25.0
			tier_label = "ÁGIO DE TENSÃO (+25%)"

		var mastery_price_mult: float = float(DifficultyConfigScript.get_mastery_modifiers(int(state.mastery_level)).get("market_price_mult", 1.0))
		if mastery_price_mult > 1.0:
			price = roundf(price * mastery_price_mult * 10.0) / 10.0

		var purchase_key: String = "%s:%s" % [cid, resource_key]
		var already_bought: bool = bool(state.market_purchases_this_turn.get(purchase_key, false))

		offers.append({
			"country_id": cid,
			"country_name": str(c_def.get("name", cid.to_upper())),
			"bloc": ai_bloc,
			"resource_key": resource_key,
			"base_output": base_out,
			"lot_amount": LOT_AMOUNT,
			"price": price,
			"relation": rel,
			"at_war": at_war,
			"embargo": hostile_embargo,
			"blocked": blocked,
			"already_bought_this_turn": already_bought,
			"tier_label": tier_label
		})

	offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ba: bool = bool(a.get("blocked", false))
		var bb: bool = bool(b.get("blocked", false))
		if ba != bb:
			return not ba
		var pa: float = float(a.get("price", 20.0))
		var pb: float = float(b.get("price", 20.0))
		if absf(pa - pb) > 0.01:
			return pa < pb
		return float(a.get("base_output", 0.0)) > float(b.get("base_output", 0.0))
	)
	return offers


static func buy_resource_lot(
	state: RefCounted,
	catalog: RefCounted,
	seller_id: String,
	resource_key: String
) -> Dictionary:
	var offers: Array = list_offers(state, catalog, resource_key)
	var chosen: Dictionary = {}
	for off_var: Variant in offers:
		var off: Dictionary = off_var as Dictionary
		if str(off.get("country_id", "")) == seller_id:
			chosen = off
			break

	if chosen.is_empty():
		return {"ok": false, "message": "País selecionado não exporta %s em escala comercial." % get_resource_label_pt(resource_key)}

	var seller_name: String = str(chosen.get("country_name", seller_id.to_upper()))
	if bool(chosen.get("blocked", false)):
		var reason: String = "guerra aberta" if bool(chosen.get("at_war", false)) else "embargo diplomático hostil"
		return {
			"ok": false,
			"blocked": true,
			"message": "Venda BLOQUEADA: %s suspendeu remessas por %s." % [seller_name, reason]
		}

	var purchase_key: String = "%s:%s" % [seller_id, resource_key]
	if bool(state.market_purchases_this_turn.get(purchase_key, false)):
		return {
			"ok": false,
			"message": "%s já entregou a cota comercial de %s deste trimestre." % [seller_name, get_resource_label_pt(resource_key)]
		}

	var price: float = float(chosen.get("price", 20.0))
	var treasury: float = float(state.nation.get("treasury", 0.0))
	if treasury < price:
		return {
			"ok": false,
			"message": "Caixa insuficiente para importar de %s (custo: %s)." % [seller_name, CurrencyFormatterScript.fmt(price)]
		}

	state.nation["treasury"] = roundf((treasury - price) * 10.0) / 10.0
	var stock: Dictionary = (state.nation.get("stockpile", {}) as Dictionary).duplicate(true)
	stock[resource_key] = roundf((float(stock.get(resource_key, 0.0)) + LOT_AMOUNT) * 10.0) / 10.0
	state.nation["stockpile"] = stock
	state.market_purchases_this_turn[purchase_key] = true

	if state.ai_nations.has(seller_id):
		var ai: Dictionary = (state.ai_nations[seller_id] as Dictionary).duplicate(true)
		var nr: float = clampf(roundf((float(ai.get("relation_with_player", 0.0)) + 3.0) * 10.0) / 10.0, -100.0, 100.0)
		ai["relation_with_player"] = nr
		ai["stance"] = GameStateScript.relation_to_stance(nr)
		state.ai_nations[seller_id] = ai

	return {
		"ok": true,
		"price": price,
		"lot_amount": LOT_AMOUNT,
		"resource_key": resource_key,
		"seller_id": seller_id,
		"message": "Importado +%.0f %s de %s por %s (+3 Relação comercial)." % [
			LOT_AMOUNT,
			get_resource_label_pt(resource_key),
			seller_name,
			CurrencyFormatterScript.fmt(price)
		]
	}
