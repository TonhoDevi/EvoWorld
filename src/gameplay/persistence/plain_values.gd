extends RefCounted

# Checagem de tipos para dados que voltam do JSON. Todo número do JSON chega como
# float, então um inteiro válido pode ser int ou float integral; bool, texto e
# NaN/Infinito nunca valem como número.

const MAX_SAFE_INT: int = 9007199254740992

static func is_int(p_value: Variant, p_min: int = 0, p_max: int = MAX_SAFE_INT) -> bool:
	var number: int = 0
	match typeof(p_value):
		TYPE_INT:
			number = p_value
		TYPE_FLOAT:
			var real: float = p_value
			if not is_finite(real) or real != floorf(real) or absf(real) > float(MAX_SAFE_INT):
				return false
			number = int(real)
		_:
			return false
	return number >= p_min and number <= p_max

static func is_number(p_value: Variant) -> bool:
	match typeof(p_value):
		TYPE_INT:
			return true
		TYPE_FLOAT:
			return is_finite(float(p_value))
	return false

static func is_string(p_value: Variant, p_max_length: int = 128) -> bool:
	return typeof(p_value) == TYPE_STRING and (p_value as String).length() <= p_max_length

# Primeira chave exigida que falta ("" quando todas existem).
static func missing_key(p_data: Dictionary, p_keys: Array) -> String:
	for key: Variant in p_keys:
		if not p_data.has(key):
			return str(key)
	return ""
