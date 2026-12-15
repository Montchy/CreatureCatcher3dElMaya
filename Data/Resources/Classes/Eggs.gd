extends Resource ## basically Scripable Objects in Unity
class_name egg_base

const EggEnums = preload("res://Data/Resources/Classes/Enums/modifications.gd")

@export_group("MainInfo")
@export var name : String
@export var index : int
@export var baseBreedingDurationInSec : int

@export_group("Size")
@export var baseSizeInCm : int
@export var maxSizeInCm : int

@export_group("Weight")
@export var weightBase : float

@export_group("Mods")
@export var modifications : Array[EggEnums.modifications] = []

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
