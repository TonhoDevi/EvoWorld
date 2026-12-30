class_name CreatureState
extends RefCounted

const GenomeScript = preload("res://src/evolution/genome.gd")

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
var neural_initialized: bool = false
var neural_update_counter: int = 0
var brain_activity: float = 0.0
var pregnant: bool = false
var gestation_remaining: float = 0.0
var partner_id: int = -1
var generation: int = 0
var genome: GenomeScript = null
var reproduction_cooldown: float = 0.0
var wander_angle: float = 0.0
var last_movement: Vector2 = Vector2.ZERO
var food_obtained: float = 0.0
var alive: bool = true
var spatial_bucket_index: int = -1

func _init(p_id: int, p_position: Vector2, p_genome: GenomeScript, p_generation: int = 0) -> void:
	id = p_id
	position = p_position
	genome = p_genome
	generation = p_generation
	hidden_state.resize(6)
	hidden_state.fill(0.0)
	observations.resize(16)
	observations.fill(0.0)
