class_name TestAssert
extends RefCounted

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []


func assert_true(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s" % message)


func assert_false(condition: bool, message: String) -> void:
	assert_true(not condition, message)


func assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s (esperado=%s, obtido=%s)" % [message, str(expected), str(actual)])


func assert_near(actual: float, expected: float, eps: float, message: String) -> void:
	if absf(actual - expected) <= eps:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s (esperado=%.4f±%.4f, obtido=%.4f)" % [message, expected, eps, actual])


func assert_contains(haystack: String, needle: String, message: String) -> void:
	if haystack.to_lower().find(needle.to_lower()) != -1:
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s (substring '%s' não encontrada em '%s')" % [message, needle, haystack])


func assert_deep_eq(actual: Variant, expected: Variant, message: String) -> void:
	if _deep_equal(actual, expected):
		passed += 1
	else:
		failed += 1
		failures.append("FAIL: %s (estruturas divergentes)" % message)


static func _deep_equal(a: Variant, b: Variant) -> bool:
	var ta: int = typeof(a)
	var tb: int = typeof(b)
	if (ta == TYPE_INT or ta == TYPE_FLOAT) and (tb == TYPE_INT or tb == TYPE_FLOAT):
		return absf(float(a) - float(b)) <= 0.0001
	if ta != tb:
		return false
	if ta == TYPE_DICTIONARY:
		var da: Dictionary = a as Dictionary
		var db: Dictionary = b as Dictionary
		if da.size() != db.size():
			return false
		for k: Variant in da.keys():
			if not db.has(k):
				return false
			if not _deep_equal(da[k], db[k]):
				return false
		return true
	if ta == TYPE_ARRAY:
		var aa: Array = a as Array
		var ab: Array = b as Array
		if aa.size() != ab.size():
			return false
		for i: int in range(aa.size()):
			if not _deep_equal(aa[i], ab[i]):
				return false
		return true
	return a == b
