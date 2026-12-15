extends Resource ## basically Scripable Objects in Unity
class_name egg_base

const Modification := preload("res://Data/Resources/Classes/EggModification.gd")

@export_group("MainInfo")
@export var name : String
@export var index : int
@export var baseBreedingDurationInSec : int
@export_file("*.tscn") var placement_scene_path := ""

@export_group("Size")
@export var baseSizeInCm : int
@export var maxSizeInCm : int

@export_group("Weight")
@export var weightBase : float

@export_group("Mods")
@export var spawn_modifications: Array[Modification] = []
@export var apply_modifications: Array[Modification] = []

@export_group("MoneyGain")
@export var gainPerSecond : float

@export_group("Inventory")
@export var inventorySprite : Texture2D
@export_multiline var description: String

func get_min_size_cm() -> int:
	return ceili(baseSizeInCm * 0.7)


func roll_size_cm() -> int:
	return randi_range(get_min_size_cm(), maxSizeInCm)


func get_size_multiplier(size_cm: int) -> float:
	return float(size_cm) / float(baseSizeInCm)


func get_weight_for_size(size_cm: int) -> float:
	return weightBase * pow(get_size_multiplier(size_cm), 3.0)


func get_breeding_duration_for_weight(weight_kg: float) -> int:
	return roundi(baseBreedingDurationInSec * weight_kg / weightBase)


@warning_ignore("integer_division")
func _breedingTime(breedingDurationInSec : int) -> String:
	var stunden := breedingDurationInSec / 3600 
	var minuten := (breedingDurationInSec / 60) % 60
	return "%02d:%02d:%02d" % [stunden, minuten, breedingDurationInSec % 60]
	
func calculate_income(base_income: float, size_cm: float, base_size_cm: float) -> float:
	if base_size_cm <= 0.0:
		return 0.0

	return base_income * (size_cm / base_size_cm)


func get_spawn_pool(default_pool: Array[Modification]) -> Array[Modification]:
	return default_pool if spawn_modifications.is_empty() else spawn_modifications


func roll_spawn_modification_indices(default_pool: Array[Modification]) -> PackedInt32Array:
	var pool := get_spawn_pool(default_pool)
	var result := PackedInt32Array()
	for slot in pool.size():
		var modification := pool[slot]
		if modification == null:
			continue
		var chance := modification.spawn_chance
		if chance >= 100.0 or (chance > 0.0 and randf() * 100.0 < chance):
			result.append(slot)
	return result


func get_rolled_spawn_modifications(
	indices: PackedInt32Array, default_pool: Array[Modification]
) -> Array[Modification]:
	var pool := get_spawn_pool(default_pool)
	var result: Array[Modification] = []
	for slot in indices:
		if slot >= 0 and slot < pool.size() and pool[slot] != null:
			result.append(pool[slot])
	return result


func get_income_for_size(size_cm: float, rolled_modifications: Array[Modification] = []) -> float:
	var income := calculate_income(gainPerSecond, size_cm, baseSizeInCm)
	for modification in rolled_modifications + apply_modifications:
		if modification != null:
			income *= modification.income_multiplier
	return income
