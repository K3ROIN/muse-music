extends WorldEnvironment

@export_group("Target WorldEnvironment")
@export var target_world_environment: WorldEnvironment = null

@export_group("Beat Detection (จับจังหวะเสียงเพลงแบบนุ่มนวล)")
@export var audio_bus_name: String = "Master"
@export var beat_min_freq_hz: float = 20.0
@export var beat_max_freq_hz: float = 180.0
@export var min_db: float = 55.0
@export_range(0.0, 0.85, 0.02) var beat_threshold: float = 0.22
@export_range(0.4, 3.0, 0.1) var sensitivity: float = 1.25
## ความเร็วตอนแสงค่อยๆ เรืองขึ้นอย่างนุ่มนวล
@export var attack_speed: float = 8.5
## ความเร็วตอนแสงค่อยๆ จางลงอย่างละมุน
@export var decay_speed: float = 2.8

@export_group("Soft Glow Settings (ปรับความละมุนของแสง)")
@export_range(0.0, 0.8, 0.02) var sky_energy_pulse: float = 0.16
@export_range(0.0, 0.8, 0.02) var glow_intensity_pulse: float = 0.22
@export_range(0.0, 0.4, 0.01) var glow_bloom_pulse: float = 0.08
@export var pulse_fog_energy: bool = true
@export_range(0.0, 0.5, 0.02) var fog_energy_pulse: float = 0.12

var _spectrum: AudioEffectSpectrumAnalyzerInstance = null
var _world_env: WorldEnvironment = null
var _sky_material: ShaderMaterial = null

var _base_bg_energy: float = 1.0
var _base_glow_intensity: float = 0.5
var _base_glow_bloom: float = 0.2
var _base_fog_energy: float = 1.0
var _current_pulse: float = 0.0


func _ready() -> void:
	_bind_world_environment()
	_setup_spectrum_analyzer()


func _exit_tree() -> void:
	if _world_env != null and is_instance_valid(_world_env) and _world_env.environment != null:
		var env: Environment = _world_env.environment
		env.background_energy_multiplier = _base_bg_energy
		env.glow_intensity = _base_glow_intensity
		env.glow_bloom = _base_glow_bloom
		env.fog_light_energy = _base_fog_energy
	if _sky_material != null and is_instance_valid(_sky_material):
		_sky_material.set_shader_parameter("beat_pulse", 0.0)


func _find_world_environment() -> WorldEnvironment:
	if target_world_environment != null and is_instance_valid(target_world_environment):
		return target_world_environment
	if self is WorldEnvironment:
		return self as WorldEnvironment
	var parent_node: Node = get_parent()
	if parent_node != null:
		if parent_node is WorldEnvironment:
			return parent_node as WorldEnvironment
		var found: Node = parent_node.find_child("WorldEnvironment", true, false)
		if found is WorldEnvironment:
			return found as WorldEnvironment
	if get_tree() != null and get_tree().current_scene != null:
		var root_found: Node = get_tree().current_scene.find_child("WorldEnvironment", true, false)
		if root_found is WorldEnvironment:
			return root_found as WorldEnvironment
	return null


func _bind_world_environment() -> void:
	_world_env = _find_world_environment()
	if _world_env == null or _world_env.environment == null:
		return

	var env: Environment = _world_env.environment
	_base_bg_energy = env.background_energy_multiplier
	_base_glow_intensity = env.glow_intensity
	_base_glow_bloom = env.glow_bloom
	_base_fog_energy = env.fog_light_energy

	if env.sky != null and env.sky.sky_material is ShaderMaterial:
		_sky_material = env.sky.sky_material as ShaderMaterial


func _setup_spectrum_analyzer() -> void:
	var bus_idx: int = AudioServer.get_bus_index(audio_bus_name)
	if bus_idx == -1:
		bus_idx = AudioServer.get_bus_index("Master")
	if bus_idx == -1:
		return

	var analyzer_effect_idx: int = -1
	var effect_count: int = AudioServer.get_bus_effect_count(bus_idx)
	for i in range(effect_count):
		var eff: AudioEffect = AudioServer.get_bus_effect(bus_idx, i)
		if eff is AudioEffectSpectrumAnalyzer:
			analyzer_effect_idx = i
			break

	if analyzer_effect_idx == -1:
		var new_eff := AudioEffectSpectrumAnalyzer.new()
		new_eff.buffer_length = 0.1
		new_eff.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
		AudioServer.add_bus_effect(bus_idx, new_eff)
		analyzer_effect_idx = AudioServer.get_bus_effect_count(bus_idx) - 1

	var instance: AudioEffectInstance = AudioServer.get_bus_effect_instance(bus_idx, analyzer_effect_idx)
	_spectrum = instance as AudioEffectSpectrumAnalyzerInstance


func _process(delta: float) -> void:
	if _world_env == null or not is_instance_valid(_world_env) or _world_env.environment == null:
		_bind_world_environment()
		if _world_env == null or _world_env.environment == null:
			return

	if _spectrum == null:
		_setup_spectrum_analyzer()
		if _spectrum == null:
			return

	var mag_vec: Vector2 = _spectrum.get_magnitude_for_frequency_range(beat_min_freq_hz, beat_max_freq_hz)
	var mag: float = mag_vec.length()
	var db_norm: float = clampf((min_db + linear_to_db(maxf(mag, 0.00001))) / min_db, 0.0, 1.0)

	var gated: float = clampf((db_norm - beat_threshold) / maxf(0.05, 1.0 - beat_threshold), 0.0, 1.0)
	var target_pulse: float = clampf(pow(gated, 1.5) * sensitivity, 0.0, 1.0)

	var speed: float = attack_speed if target_pulse > _current_pulse else decay_speed
	_current_pulse = lerpf(_current_pulse, target_pulse, clampf(speed * delta, 0.0, 1.0))

	var env: Environment = _world_env.environment
	env.background_energy_multiplier = _base_bg_energy + (_current_pulse * sky_energy_pulse)

	if env.glow_enabled:
		env.glow_intensity = _base_glow_intensity + (_current_pulse * glow_intensity_pulse)
		env.glow_bloom = _base_glow_bloom + (_current_pulse * glow_bloom_pulse)

	if pulse_fog_energy and env.fog_enabled:
		env.fog_light_energy = _base_fog_energy + (_current_pulse * fog_energy_pulse)

	if _sky_material != null and is_instance_valid(_sky_material):
		_sky_material.set_shader_parameter("beat_pulse", _current_pulse)
