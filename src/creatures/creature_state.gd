class_name CreatureState
extends RefCounted

const GenomeScript = preload("res://src/evolution/genome.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const ActionStateScript = preload("res://src/creatures/behavior/action_state.gd")
const MemoryStoreScript = preload("res://src/creatures/memory/memory_store.gd")

var id: int = 0
var position: Vector2 = Vector2.ZERO
var energy: float = 100.0
var thirst: float = 0.0
var age: float = 0.0
var hunger: float = 0.0
var tiredness: float = 0.0
var mood: float = 0.75
var anxiety: float = 0.10
var body_temperature: float = 22.0
var shelter: float = 0.0
var disease_remaining: float = 0.0
var immunity_remaining: float = 0.0
var health: float = 1.0
var resting: bool = false
var hidden_state: PackedFloat32Array = PackedFloat32Array()
var observations: PackedFloat32Array = PackedFloat32Array()
var neural_decision: Vector4 = Vector4.ZERO
var current_goal: BehaviorTypesScript.GoalId = BehaviorTypesScript.GoalId.NONE
var current_action: BehaviorTypesScript.ActionId = BehaviorTypesScript.ActionId.IDLE
var behavior_state: ActionStateScript = ActionStateScript.new()
var behavior_reevaluation_remaining: float = 0.0
var behavior_reevaluation_count: int = 0
var behavior_target_available: bool = false
var behavior_target_goal: BehaviorTypesScript.GoalId = BehaviorTypesScript.GoalId.NONE
var behavior_target_position: Vector2 = Vector2(-INF, -INF)
var behavior_target_creature_id: int = -1
var behavior_target_is_memory: bool = false
var behavior_target_memory_id: int = 0
var behavior_target_source: StringName = &"none"
var memory_store: MemoryStoreScript = MemoryStoreScript.new()
var memory: MemoryStoreScript:
	get:
		return memory_store
	set(value):
		memory_store = value if value != null else MemoryStoreScript.new()
var neural_initialized: bool = false
var neural_update_counter: int = 0
var brain_activity: float = 0.0
var pregnant: bool = false
var gestation_remaining: float = 0.0
var partner_id: int = -1
var generation: int = 0
var parent_a_id: int = -1
var parent_b_id: int = -1
var founder_id: int = -1
var lineage_id: int = 1
var branch_id: int = 1
var birth_step: int = 0
var ancestry_incomplete: bool = false
var ancestral_distance: float = 0.0
var water_obtained: float = 0.0
var movement_energy: float = 0.0
var distance_travelled: float = 0.0
var offspring_count: int = 0
var genome: GenomeScript = null
var reproduction_cooldown: float = 0.0
var wander_angle: float = 0.0
var last_movement: Vector2 = Vector2.ZERO
var navigation_stuck_seconds: float = 0.0
var navigation_repath_count: int = 0
var navigation_trace: Dictionary = {}
var attention_creature_id: int = -1
var attention_remaining: float = 0.0
var attention_cooldown: float = 0.0
var food_obtained: float = 0.0
var alive: bool = true
var spatial_bucket_index: int = -1

func _init(p_id: int, p_position: Vector2, p_genome: GenomeScript, p_generation: int = 0) -> void:
	id = p_id
	founder_id = p_id
	position = p_position
	genome = p_genome
	generation = p_generation
	hidden_state.resize(6)
	hidden_state.fill(0.0)
	observations.resize(16)
	observations.fill(0.0)

func get_energy_capacity() -> float:
	var size: float = genome.get_phenotype().body_size
	return 100.0 - 10.0 * (GenomeScript.PhenotypeScript.BODY_SIZE_MAX - size)
