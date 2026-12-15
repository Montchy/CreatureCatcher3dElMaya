extends WorldEnvironment

const DAY_AMBIENT := Color(0.83, 0.90, 1.0)
const NIGHT_AMBIENT := Color(0.50, 0.61, 0.86)
const DAY_SUN := Color(1.0, 0.95, 0.85)
const LOW_SUN := Color(1.0, 0.72, 0.54)

@onready var sunlight: DirectionalLight3D = $"../DirectionalLight3D"
@onready var sky_material := environment.sky.sky_material as ShaderMaterial


func apply_time(day_fraction: float, cloud_clock: float) -> void:
	var angle := day_fraction * TAU - PI * 0.5
	var horizontal := cos(angle)
	var sun_direction := Vector3(horizontal * 0.82, sin(angle), -horizontal * 0.5723635)
	sky_material.set_shader_parameter("sun_direction", sun_direction)
	sky_material.set_shader_parameter("cloud_clock", cloud_clock)

	var daylight := smoothstep(-0.15, 0.24, sun_direction.y)
	sunlight.look_at_from_position(sunlight.global_position, sunlight.global_position - sun_direction,
		Vector3.FORWARD)
	sunlight.light_color = LOW_SUN.lerp(DAY_SUN, smoothstep(0.0, 0.58, sun_direction.y))
	sunlight.light_energy = smoothstep(0.01, 0.32, sun_direction.y) * 0.95
	environment.ambient_light_color = NIGHT_AMBIENT.lerp(DAY_AMBIENT, daylight)
	environment.ambient_light_energy = lerpf(0.50, 0.76, daylight)
