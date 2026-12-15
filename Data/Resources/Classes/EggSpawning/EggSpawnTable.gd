@tool
extends Resource
class_name EggSpawnTable

const Section := preload("res://Data/Resources/Classes/EggSpawning/EggSpawnSection.gd")

@export var sections: Array[Section] = []


func get_section(section_name: String) -> Section:
	if section_name.is_empty():
		return null
	for section in sections:
		if section != null and section.section_name == section_name:
			return section
	return null
