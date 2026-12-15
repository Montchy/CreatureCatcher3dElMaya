extends Resource ## basically Scripable Objects in Unity
class_name egg_base

const EggEnums = preload("res://Data/Resources/Classes/Enums/modifications.gd")

@export var name : String
@export var index : int
@export var breedingDurationInSec : int

@export var weightBase : float
@export var weightMax  : float

@export var modifications : Array[EggEnums.modifications] = []
@export var baseSizeInCm : int

@export var inventorySprite : Texture2D
@export_multiline var description: String

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


@warning_ignore("integer_division")
func _breedingTime() -> String:
	var stunden := breedingDurationInSec / 3600 
	var minuten := (breedingDurationInSec / 60) % 60
	return "%02d:%02d:%02d" % [stunden, minuten, breedingDurationInSec % 60]
