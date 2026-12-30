@tool
extends Resource
class_name EggSpawnSection

const Entry := preload("res://Data/Resources/Classes/EggSpawning/EggSpawnEntry.gd")

@export var section_name := ""
@export var entries: Array[Entry] = []


func roll_egg_scene() -> PackedScene: 
	var total_weight := 0.0
	for entry in entries:
		if entry != null and entry.egg_scene != null and entry.weight > 0.0:
			total_weight += entry.weight
	if total_weight <= 0.0:
		return null

	var remaining := randf() * total_weight
	var last_scene: PackedScene
	for entry in entries:
		if entry == null or entry.egg_scene == null or entry.weight <= 0.0:
			continue
		last_scene = entry.egg_scene
		remaining -= entry.weight
		if remaining < 0.0:
			return last_scene
	return last_scene
	
	
