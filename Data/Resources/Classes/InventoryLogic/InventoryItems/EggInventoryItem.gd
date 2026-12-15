extends "res://Data/Resources/Classes/InventoryLogic/InventoryItems/InventoryItem.gd"
class_name EggInventoryItem

const EggData := preload("res://Data/Resources/Classes/Eggs.gd")

@export var egg: EggData
@export_storage var source_scene_path := ""
@export var size_cm := 0
@export var weight_kg := 0.0
@export var breeding_duration_sec := 0
@export_storage var rolled_spawn_modifications: Array[EggData.Modification] = []


func get_display_name() -> String:
	if display_name.is_empty() and egg != null and not egg.name.is_empty():
		return egg.name
	return super.get_display_name()


func get_icon() -> Texture2D:
	if icon == null and egg != null:
		return egg.inventorySprite
	return super.get_icon()


func get_item_type() -> String:
	return "Ei"


func get_tooltip() -> String:
	if egg == null:
		return ""

	var has_spawn_values := size_cm > 0
	var shown_size := size_cm if has_spawn_values else egg.baseSizeInCm
	var shown_weight := weight_kg if has_spawn_values else egg.weightBase
	var shown_duration := breeding_duration_sec if has_spawn_values else egg.baseBreedingDurationInSec
	var income := egg.get_income_for_size(shown_size, rolled_spawn_modifications)



	var lines := PackedStringArray([
		get_display_name(),
		"Tier-ID: %d" % egg.index,
		"Größe: %d cm (Basis: %d cm, Maximum: %d cm)" % [shown_size, egg.baseSizeInCm, egg.maxSizeInCm],
		"Gewicht: %.2f kg (Basis: %.2f kg)" % [shown_weight, egg.weightBase],
		"Brutzeit: %s (Basis: %s)" % [
			egg._breedingTime(shown_duration), egg._breedingTime(egg.baseBreedingDurationInSec)
		],
		"Einkommen nach dem Schlüpfen: %.2f Münzen/s (Basis: %.2f)" % [income, egg.gainPerSecond],
		"Spawn Modifications: %s" % _format_modifications(rolled_spawn_modifications),
		"Apply Modifications: %s" % _format_modifications(egg.apply_modifications),
	])
	if not egg.description.strip_edges().is_empty():
		lines.append("")
		lines.append(egg.description.strip_edges())
	return "\n".join(lines)


func _format_modifications(modifications: Array[EggData.Modification]) -> String:
	var names := PackedStringArray()
	for modification in modifications:
		if modification == null:
			continue
		var label := modification.display_name.strip_edges()
		names.append("%s (×%.2f, %.1f%%)" % [
			"Unbenannt" if label.is_empty() else label, modification.income_multiplier, modification.spawn_chance
		])
	return "Keine" if names.is_empty() else ", ".join(names)
