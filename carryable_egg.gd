extends Area3D

const EggData := preload("res://Data/Resources/Classes/Eggs.gd")

@export var egg_base_data: EggData
@export var floor_offset := 0.535

var carrier_id := 0
var spawn_position := Vector3.ZERO
var ground_position := Vector3.ZERO

var egg_name := ""
var egg_index := 0
var size_cm := 0
var weight_kg := 0.0
var breeding_duration_sec := 0


func _ready() -> void:
	ground_position = global_position


func roll_spawn_size() -> void:
	if egg_base_data == null:
		return

	egg_name = egg_base_data.name
	egg_index = egg_base_data.index

	if egg_base_data.baseSizeInCm <= 0 or egg_base_data.weightBase <= 0.0:
		push_error("Das Ei braucht eine positive Basisgröße und ein positives Basisgewicht.")
		return

	if egg_base_data.maxSizeInCm < egg_base_data.get_min_size_cm():
		push_error("Die Maximalgröße des Eis liegt unter der Mindestgröße.")
		return

	apply_spawn_size(egg_base_data.roll_size_cm())
	ground_position = global_position


func apply_spawn_size(new_size_cm: int) -> void:
	if egg_base_data == null or new_size_cm <= 0 or new_size_cm == size_cm:
		return

	egg_name = egg_base_data.name
	egg_index = egg_base_data.index
	size_cm = new_size_cm
	weight_kg = egg_base_data.get_weight_for_size(size_cm)
	breeding_duration_sec = egg_base_data.get_breeding_duration_for_weight(weight_kg)

	var size_multiplier := egg_base_data.get_size_multiplier(size_cm)
	scale *= size_multiplier
	var height_adjustment := floor_offset * (size_multiplier - 1.0)
	floor_offset *= size_multiplier
	global_position += Vector3.UP * height_adjustment

	print("%s | %d cm | %.2f kg | %d s Brutzeit" % [
		egg_name, size_cm, weight_kg, breeding_duration_sec
	])
