class_name DayCycle
extends RefCounted

enum Weather {
	CLEAR,
	CLOUDY,
	RAIN,
	DROUGHT,
}

var phase: float = 0.25
var duration_seconds: float = 180.0
var elapsed_seconds: float = 45.0
var weather: Weather = Weather.CLEAR
var weather_timer: float = 60.0
var temperature_offset: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init(p_seed: int = 4242, p_duration_seconds: float = 180.0) -> void:
	_rng.seed = p_seed
	duration_seconds = clampf(p_duration_seconds, 30.0, 3600.0)
	weather = Weather.CLEAR
	weather_timer = 60.0

func set_duration_seconds(p_duration_seconds: float) -> void:
	duration_seconds = clampf(p_duration_seconds, 30.0, 3600.0)

func set_weather(p_weather: Weather) -> void:
	weather = p_weather

func step(delta: float) -> void:
	var effective_delta: float = maxf(delta, 0.0)
	elapsed_seconds += effective_delta
	if elapsed_seconds >= duration_seconds:
		elapsed_seconds = fmod(elapsed_seconds, duration_seconds)
	phase = elapsed_seconds / duration_seconds

	weather_timer -= effective_delta
	if weather_timer <= 0.0:
		weather_timer = _rng.randf_range(45.0, 90.0)
		if _rng.randf() < 0.28:
			weather = Weather.RAIN
		elif _rng.randf() < 0.18:
			weather = Weather.DROUGHT
		elif _rng.randf() < 0.35:
			weather = Weather.CLOUDY
		else:
			weather = Weather.CLEAR

func get_daylight() -> float:
	return clampf(sin(phase * TAU - PI * 0.5) * 0.5 + 0.5, 0.12, 1.0)

func get_temperature(p_regional_offset: float = 0.0) -> float:
	var daytime_temperature: float = -6.0 + get_daylight() * 18.0
	var weather_temperature: float = 0.0
	match weather:
		Weather.RAIN:
			weather_temperature = -4.0
		Weather.DROUGHT:
			weather_temperature = 7.0
		Weather.CLOUDY:
			weather_temperature = -1.0
		Weather.CLEAR:
			weather_temperature = 1.0
	return 22.0 + daytime_temperature + weather_temperature + p_regional_offset + temperature_offset

func get_rainfall() -> float:
	match weather:
		Weather.RAIN:
			return 1.8
		Weather.CLOUDY:
			return 1.12
		Weather.DROUGHT:
			return 0.25
		Weather.CLEAR:
			return 1.0
	return 1.0
