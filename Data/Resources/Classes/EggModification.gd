extends Resource
class_name EggModification

@export var display_name := ""
@export_range(0.0, 100.0, 0.1, "suffix:%") var spawn_chance: float = 0.0
@export_range(0.0, 100.0, 0.01, "or_greater") var income_multiplier := 1.0
