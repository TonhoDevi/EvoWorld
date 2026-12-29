extends SceneTree

const ExperimentRunnerScript = preload("res://src/metrics/experiment_runner.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var runner: ExperimentRunnerScript = ExperimentRunnerScript.new()
	var seed: int = 2026
	var evolved: Dictionary = runner.run_seed(seed, 1, true, 20)
	var baseline: Dictionary = runner.run_seed(seed, 1, false, 20)

	print("EvoWorld experiment runner")
	print("Seed: ", seed)
	print("Evolved: ", evolved)
	print("Baseline: ", baseline)
	quit(0)
