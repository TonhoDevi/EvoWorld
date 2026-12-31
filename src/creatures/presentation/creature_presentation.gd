class_name CreaturePresentation
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")

const IDLE: StringName = &"idle"
const OBSERVE: StringName = &"observe"
const WALK: StringName = &"walk"
const EAT: StringName = &"eat"
const DRINK: StringName = &"drink"
const REST: StringName = &"rest"
const SOCIAL: StringName = &"social"
const ESCAPE: StringName = &"escape"
const DEAD: StringName = &"dead"

static func describe(p_creature: CreatureStateScript) -> Dictionary:
	if p_creature == null or not p_creature.alive:
		return {
			"intent": DEAD,
			"label": "Morto",
			"symbol": "dead",
			"moving": false,
			"pace": 0.0,
			"attention_id": -1,
			"body_height": 0.05,
			"head_pitch": -0.5,
			"head_turn": 0.0,
			"tail_energy": 0.0,
		}

	var intent: StringName = IDLE
	var label: String = "Parado"
	var symbol: String = "idle"
	var moving: bool = p_creature.last_movement.length_squared() > 0.0004
	var pace: float = p_creature.last_movement.length()
	var attention_id: int = -1
	var body_height: float = 1.0
	var head_pitch: float = 0.0
	var head_turn: float = 0.0
	var tail_energy: float = 0.12

	if p_creature.attention_remaining > 0.0 and p_creature.attention_creature_id >= 0:
		return {
			"intent": SOCIAL,
			"label": "Observando indivíduo",
			"symbol": "social",
			"moving": false,
			"pace": 0.0,
			"attention_id": p_creature.attention_creature_id,
			"body_height": 0.96,
			"head_pitch": 0.14,
			"head_turn": 1.0,
			"tail_energy": 0.28,
			"goal": String(BehaviorTypesScript.goal_name(int(p_creature.current_goal))),
			"action": String(BehaviorTypesScript.action_name(int(p_creature.current_action))),
		}

	match p_creature.current_action:
		BehaviorTypesScript.ActionId.FLEE:
			intent = ESCAPE
			label = "Afastando"
			symbol = "escape"
			body_height = 0.82
			head_pitch = -0.08
			tail_energy = 0.68
		BehaviorTypesScript.ActionId.CONSUME:
			if p_creature.current_goal == BehaviorTypesScript.GoalId.SEEK_WATER:
				intent = DRINK
				label = "Bebendo"
				symbol = "water"
				body_height = 0.78
				head_pitch = -0.72
				tail_energy = 0.08
			else:
				intent = EAT
				label = "Comendo"
				symbol = "food"
				body_height = 0.84
				head_pitch = -0.58
				tail_energy = 0.10
			pace = 0.0
			moving = false
		BehaviorTypesScript.ActionId.REST:
			intent = REST
			label = "Descansando"
			symbol = "rest"
			body_height = 0.58
			head_pitch = -0.28
			tail_energy = 0.0
			pace = 0.0
			moving = false
		BehaviorTypesScript.ActionId.SOCIALIZE, \
		BehaviorTypesScript.ActionId.FOLLOW_PARTNER, \
		BehaviorTypesScript.ActionId.MATE, \
		BehaviorTypesScript.ActionId.CARE:
			intent = SOCIAL
			label = "Observando indivíduo"
			symbol = "social"
			attention_id = p_creature.behavior_target_creature_id
			body_height = 0.98
			head_pitch = 0.10
			head_turn = 1.0
			tail_energy = 0.34
		BehaviorTypesScript.ActionId.HIDE:
			intent = OBSERVE
			label = "Observando"
			symbol = "observe"
			body_height = 0.72
			head_pitch = 0.12
			head_turn = 0.55
			pace = 0.0
			moving = false
		BehaviorTypesScript.ActionId.EXPLORE:
			intent = WALK if moving else OBSERVE
			label = "Explorando" if moving else "Observando"
			symbol = "walk" if moving else "observe"
			body_height = 0.96
			head_turn = 0.82 if not moving else 0.35
			tail_energy = 0.28 if moving else 0.16
		BehaviorTypesScript.ActionId.SEEK, BehaviorTypesScript.ActionId.TRAVEL:
			intent = WALK
			label = "Caminhando"
			symbol = "walk"
			body_height = 0.94
			head_pitch = 0.04
			head_turn = 0.18
			tail_energy = 0.22
		_:
			intent = IDLE
			label = "Observando" if p_creature.anxiety < 0.5 else "Atento"
			symbol = "observe"
			body_height = 0.96 if p_creature.anxiety < 0.5 else 0.88
			head_turn = 0.65
			tail_energy = 0.14
			pace = 0.0
			moving = false

	return {
		"intent": intent,
		"label": label,
		"symbol": symbol,
		"moving": moving,
		"pace": clampf(pace, 0.0, 1.0),
		"attention_id": attention_id,
		"body_height": body_height,
		"head_pitch": head_pitch,
		"head_turn": head_turn,
		"tail_energy": tail_energy,
		"goal": String(BehaviorTypesScript.goal_name(int(p_creature.current_goal))),
		"action": String(BehaviorTypesScript.action_name(int(p_creature.current_action))),
	}

