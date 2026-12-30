class_name CurrencyFormatter
extends RefCounted
## Escala Financeira Macroeconômica Nacional:
## - 1.0 unidade interna do Tesouro = $ 1 Milhão ($ 1M).
## - Frações abaixo de 1.0 exibem milhares (ex.: 0.5 -> "$ 500 mil").
## - Valores >= 1000.0 exibem bilhões (ex.: 1250.0 -> "$ 1,25B").


static func fmt(amount_millions: float, show_sign: bool = false, force_int_millions: bool = false) -> String:
	if absf(amount_millions) < 0.05:
		return "+$ 0" if show_sign and amount_millions > 0.0 else "$ 0"

	var sign_prefix: String = ""
	if amount_millions < 0.0:
		sign_prefix = "-"
	elif show_sign:
		sign_prefix = "+"

	var abs_val: float = absf(amount_millions)

	if abs_val < 1.0:
		var thousands: int = maxi(1, int(roundf(abs_val * 100.0)) * 10)
		return "%s$ %d mil" % [sign_prefix, thousands]

	if abs_val >= 1000.0:
		var billions: float = abs_val / 1000.0
		var b_str: String = ("%.2f" % billions).replace(".", ",")
		return "%s$ %sB" % [sign_prefix, b_str]

	var rounded_tenth: float = roundf(abs_val * 10.0) / 10.0
	if force_int_millions or is_equal_approx(rounded_tenth, roundf(rounded_tenth)):
		return "%s$ %dM" % [sign_prefix, int(roundf(rounded_tenth))]

	var m_str: String = ("%.1f" % rounded_tenth).replace(".", ",")
	return "%s$ %sM" % [sign_prefix, m_str]


## Número com uma casa e vírgula, como se escreve em português ("+2,5").
static func dec(value: float, show_sign: bool = false) -> String:
	return (("%+.1f" if show_sign else "%.1f") % value).replace(".", ",")


static func fmt_rate(amount_millions: float, show_sign: bool = true) -> String:
	return "%s/T" % fmt(amount_millions, show_sign, false)
