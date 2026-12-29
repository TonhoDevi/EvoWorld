extends SceneTree

const ExperimentRunnerScript = preload("res://src/metrics/experiment_runner.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var runner: ExperimentRunnerScript = ExperimentRunnerScript.new()
	var seeds: Array[int] = [4242, 777, 2026]
	var steps: int = 1

	print("EvoWorld evolution assay")
	print("Steps per seed: ", steps)

	var evolved_food: float = 0.0
	var baseline_food: float = 0.0
	var evolved_births: int = 0
	var baseline_births: int = 0

	for seed in seeds:
		var evolved: Dictionary = runner.run_seed(seed, steps, true, 20)
		var baseline: Dictionary = runner.run_seed(seed, steps, false, 20)

		evolved_food += float(evolved.get("food_obtained", 0.0))
		baseline_food += float(baseline.get("food_obtained", 0.0))
		evolved_births += int(evolved.get("births", 0))
		baseline_births += int(baseline.get("births", 0))

		print(
			"Seed %d | evolved pop=%d births=%d food=%.2f gen=%d | baseline pop=%d births=%d food=%.2f gen=%d"
			% [
				seed,
				evolved.get("population", 0),
				evolved.get("births", 0),
				evolved.get("food_obtained", 0.0),
				evolved.get("max_generation", 0),
				baseline.get("population", 0),
				baseline.get("births", 0),
				baseline.get("food_obtained", 0.0),
				baseline.get("max_generation", 0),
			]
		)

	var mean_evolved_food: float = evolved_food / float(seeds.size())
	var mean_baseline_food: float = baseline_food / float(seeds.size())
	var food_gain: float = (
		((mean_evolved_food - mean_baseline_food) / maxf(mean_baseline_food, 0.001)) * 100.0
	)

	print(
		"Mean | evolved food=%.2f births=%d | baseline food=%.2f births=%d | food gain=%+.1f%%"
		% [
			mean_evolved_food,
			evolved_births,
			mean_baseline_food,
			baseline_births,
			food_gain,
		]
	)
	print("Conclusion: measured only; do not infer intelligence or guaranteed evolution.")
	quit(0)
