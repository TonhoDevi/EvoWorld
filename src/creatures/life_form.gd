class_name LifeForm
extends RefCounted

enum Kind {
	MAMMAL,
	REPTILE,
	BIRD,
}

static func normalize(p_value: Variant) -> int:
	match str(p_value).to_lower():
		"reptile":
			return Kind.REPTILE
		"bird":
			return Kind.BIRD
		"mammal":
			return Kind.MAMMAL
	if p_value is int or p_value is float:
		return clampi(int(p_value), Kind.MAMMAL, Kind.BIRD)
	return Kind.MAMMAL

static func key(p_value: Variant) -> String:
	match normalize(p_value):
		Kind.REPTILE:
			return "reptile"
		Kind.BIRD:
			return "bird"
		_:
			return "mammal"

static func label(p_value: Variant) -> String:
	match normalize(p_value):
		Kind.REPTILE:
			return "Réptil"
		Kind.BIRD:
			return "Ave"
		_:
			return "Mamífero"

