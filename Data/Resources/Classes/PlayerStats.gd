extends Resource
class_name PlayerStats

@export_range(1, 1000, 1, "or_greater") var catcher_rank := 1
@export_range(0.0, 1000.0, 0.1, "or_greater") var strength := 1.0

@export_group("Laufrad")
@export var running_wheel := ""
@export_range(0, 1000, 1, "or_greater") var running_wheel_rank := 0

@export_group("Hantel")
@export var dumbbell := ""
@export_range(0, 1000, 1, "or_greater") var dumbbell_rank := 0
