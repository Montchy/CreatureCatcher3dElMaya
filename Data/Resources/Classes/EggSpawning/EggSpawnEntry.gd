@tool
extends Resource
class_name EggSpawnEntry

@export var egg_scene: PackedScene
@export_range(0.0, 100.0, 0.1, "or_greater") var weight := 100.0
