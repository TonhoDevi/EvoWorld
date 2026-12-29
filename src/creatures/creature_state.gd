class_name CreatureState
extends RefCounted

const GenomeScript = preload("res://src/evolution/genome.gd")

var id: int = 0
var position: Vector2 = Vector2.ZERO
var energy: float = 100.0
var thirst: float = 0.0
var age: float = 0.0
var generation: int = 0
var genome: GenomeScript = null
var reproduction_cooldown: float = 0.0
var wander_angle: float = 0.0
var last_movement: Vector2 = Vector2.ZERO
var food_obtained: float = 0.0
var alive: bool = true

func _init(p_id: int, p_position: Vector2, p_genome: GenomeScript, p_generation: int = 0) -> void:
	id = p_id
	position = p_position
	genome = p_genome
	generation = p_generation
