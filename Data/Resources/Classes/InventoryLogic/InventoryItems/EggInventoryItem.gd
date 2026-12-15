extends "res://Data/Resources/Classes/InventoryLogic/InventoryItems/InventoryItem.gd"
class_name EggInventoryItem

const EggData := preload("res://Data/Resources/Classes/Eggs.gd")

@export var egg: EggData
@export var size_cm := 0
@export var weight_kg := 0.0
@export var breeding_duration_sec := 0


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

	var mod_names := PackedStringArray()
	for modification in egg.modifications:
		var mod_name = EggData.EggEnums.modifications.find_key(modification)
		if mod_name != null:
			mod_names.append(str(mod_name))

	var lines := PackedStringArray([
		get_display_name(),
		"Tier-ID: %d" % egg.index,
		"Größe: %d cm (Basis: %d cm, Maximum: %d cm)" % [shown_size, egg.baseSizeInCm, egg.maxSizeInCm],
		"Gewicht: %.2f kg (Basis: %.2f kg)" % [shown_weight, egg.weightBase],
		"Brutzeit: %s (Basis: %s)" % [
			egg._breedingTime(shown_duration), egg._breedingTime(egg.baseBreedingDurationInSec)
		],
		"Modifikationen: %s" % ("Keine" if mod_names.is_empty() else ", ".join(mod_names)),
	])
	if not egg.description.strip_edges().is_empty():
		lines.append("")
		lines.append(egg.description.strip_edges())
	return "\n".join(lines)
