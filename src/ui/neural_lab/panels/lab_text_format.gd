extends RefCounted

const NeuralLabSnapshotScript = preload(
	"res://src/ui/neural_lab/neural_lab_snapshot.gd"
)

static func identity_text(p_identity: Dictionary) -> String:
	if not bool(p_identity.get("available", false)):
		return "No creature snapshot · paused observation"
	return (
		"Creature " + str(p_identity.get("id", "?"))
		+ " · generation " + str(p_identity.get("generation", "?"))
		+ " · position " + position_text(p_identity.get("position", null))
		+ " · " + ("alive" if bool(p_identity.get("alive", false)) else "dead")
		+ " · snapshot is read-only"
	)

static func traits_text(p_title: String, p_raw: Variant) -> String:
	var traits: Array = p_raw as Array if p_raw is Array else []
	if traits.is_empty():
		return p_title + "\nno observation"
	var lines: Array[String] = [p_title]
	for trait_raw: Variant in traits:
		var trait_entry: Dictionary = trait_raw as Dictionary
		lines.append(
			"- %s: %s" % [
				str(trait_entry.get(
					"label",
					trait_entry.get("id", "trait")
				)),
				entry_value_text(trait_entry, 3),
			]
		)
	return "\n".join(lines)

static func trait_array_inline(p_raw: Variant) -> String:
	var traits: Array = p_raw as Array if p_raw is Array else []
	if traits.is_empty():
		return "no observation"
	var parts: Array[String] = []
	for item_raw: Variant in traits:
		if item_raw is Dictionary:
			var item: Dictionary = item_raw as Dictionary
			parts.append(
				str(item.get("label", item.get("id", "trait")))
				+ " " + entry_value_text(item, 2)
			)
		else:
			parts.append(str(item_raw))
	return ", ".join(parts)

static func hysteresis_text(p_hysteresis: Dictionary) -> String:
	if not bool(p_hysteresis.get("observation_available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	var active: Variant = p_hysteresis.get("active", null)
	var active_text: String = (
		"active"
		if active is bool and bool(active)
		else "inactive"
	)
	return (
		active_text
		+ " · bonus "
		+ NeuralLabSnapshotScript.format_number(
			p_hysteresis.get("bonus", null),
			2
		)
	)

static func commitment_text(p_commitment: Dictionary) -> String:
	if not bool(p_commitment.get("observation_available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	return (
		(
			"active"
			if bool(p_commitment.get("active", false))
			else "inactive"
		)
		+ " · goal "
		+ NeuralLabSnapshotScript.format_number(
			p_commitment.get("goal_remaining", null),
			2
		) + "s · action "
		+ NeuralLabSnapshotScript.format_number(
			p_commitment.get("action_remaining", null),
			2
		) + "s"
	)

static func target_text(p_target: Dictionary) -> String:
	if not bool(p_target.get("observation_available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	if not bool(p_target.get("active", false)):
		return "none (no active target)"
	return (
		str(p_target.get("label", "target"))
		+ " at " + position_text(p_target.get("position", null))
		+ " · source " + str(p_target.get(
			"source",
			NeuralLabSnapshotScript.NO_OBSERVATION
		))
		+ (
			" · memory #" + str(p_target.get("memory_id"))
			if p_target.get("memory_id", null) != null
			else ""
		)
	)

static func territory_text(p_territory: Dictionary) -> String:
	if not bool(p_territory.get("observation_available", false)):
		return str(p_territory.get("status", "no observation"))
	return (
		"anchor " + position_text(p_territory.get("anchor", null))
		+ " · radius " + NeuralLabSnapshotScript.format_number(
			p_territory.get("radius", null),
			2
		)
		+ " · confidence " + NeuralLabSnapshotScript.format_number(
			p_territory.get("confidence", null),
			2
		)
		+ " · claim " + NeuralLabSnapshotScript.format_number(
			p_territory.get("claim_strength", null),
			2
		)
		+ " · familiarity " + NeuralLabSnapshotScript.format_number(
			p_territory.get("familiarity", null),
			2
		)
	)

static func named_entry_text(p_entry: Dictionary) -> String:
	if not bool(p_entry.get("available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	return str(p_entry.get("name", NeuralLabSnapshotScript.NO_OBSERVATION))

static func numeric_entry_text(
	p_entry: Dictionary,
	p_decimals: int
) -> String:
	if not bool(p_entry.get("available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	return NeuralLabSnapshotScript.format_number(
		p_entry.get("value", null),
		p_decimals
	)

static func available_field_text(
	p_data: Dictionary,
	p_field: String
) -> String:
	if not bool(p_data.get("observation_available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	var value: String = str(
		p_data.get(p_field, NeuralLabSnapshotScript.NO_OBSERVATION)
	).strip_edges()
	return (
		value
		if not value.is_empty() and value != NeuralLabSnapshotScript.NO_OBSERVATION
		else NeuralLabSnapshotScript.NO_OBSERVATION
	)

static func entry_value_text(
	p_entry: Dictionary,
	p_decimals: int
) -> String:
	return (
		NeuralLabSnapshotScript.format_number(
			p_entry.get("value", null),
			p_decimals
		)
		if bool(p_entry.get("available", false))
		else NeuralLabSnapshotScript.NO_OBSERVATION
	)

static func position_text(p_raw: Variant) -> String:
	if not p_raw is Array:
		return NeuralLabSnapshotScript.NO_OBSERVATION
	var coordinates: Array = p_raw as Array
	if (
		coordinates.size() != 2
		or not (
			(coordinates[0] is int or coordinates[0] is float)
			and (coordinates[1] is int or coordinates[1] is float)
		)
	):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	return "(%s, %s)" % [
		NeuralLabSnapshotScript.format_number(coordinates[0], 2),
		NeuralLabSnapshotScript.format_number(coordinates[1], 2),
	]
