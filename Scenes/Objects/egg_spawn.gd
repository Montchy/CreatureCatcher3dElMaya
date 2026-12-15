@tool
extends Marker3D

const GameSettings := preload("res://Data/Resources/GameManager.tres")

@export var section_name := "Farm"


func _enter_tree() -> void:
	if not Engine.is_editor_hint():
		add_to_group("egg_spawn_points")


func _ready() -> void:
	if not Engine.is_editor_hint():
		$Placeholder.hide()


func _validate_property(property: Dictionary) -> void:
	if property.name != "section_name" or GameSettings.egg_spawn_table == null:
		return

	var choices := PackedStringArray()
	for section in GameSettings.egg_spawn_table.sections:
		if section != null and not section.section_name.is_empty() and not section.section_name in choices:
			choices.append(section.section_name)
	if not choices.is_empty():
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(choices)


func roll_egg_scene() -> PackedScene:
	var table = GameSettings.egg_spawn_table
	if table == null:
		push_warning("In GameManager.tres ist keine Ei-Spawn-Tabelle eingestellt.")
		return null
	var section = table.get_section(section_name)
	if section == null:
		push_warning("Ei-Spawnpunkt ohne gültiges Abteil: " + section_name)
		return null
	return section.roll_egg_scene()
