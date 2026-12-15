extends "res://Data/Resources/Classes/InventoryLogic/InventoryItems/InventoryItem.gd"
class_name CreatureInventoryItem

const EggItem := preload("res://Data/Resources/Classes/InventoryLogic/InventoryItems/EggInventoryItem.gd")
const Modification := preload("res://Data/Resources/Classes/EggModification.gd")

@export var creature_id := 0
@export var size_cm := 0
@export var weight_kg := 0.0
@export var income_per_second := 0.0
@export var modifications: Array[Modification] = []
@export var creature_scene: PackedScene
@export var creature_sprite: Texture2D


static func from_egg_item(egg_item: EggItem) -> CreatureInventoryItem:
	if egg_item == null or egg_item.egg == null:
		return null

	var data := egg_item.egg
	var creature := CreatureInventoryItem.new()
	creature.creature_id = data.index
	creature.display_name = data.name
	creature.icon = egg_item.get_icon()
	var has_rolled_size := egg_item.size_cm > 0
	creature.size_cm = egg_item.size_cm if has_rolled_size else data.baseSizeInCm
	creature.weight_kg = egg_item.weight_kg if has_rolled_size else data.weightBase
	creature.modifications = egg_item.rolled_spawn_modifications + data.apply_modifications
	creature.income_per_second = data.get_income_for_size(creature.size_cm, egg_item.rolled_spawn_modifications)
	return creature


func get_item_type() -> String:
	return "Creature"


func get_tooltip() -> String:
	var names := PackedStringArray()
	for modification in modifications:
		if modification != null:
			names.append(modification.display_name)
	return "%s\nTier-ID: %d\nGröße: %d cm\nGewicht: %.2f kg\nEinkommen im Gehege: %.2f Münzen/s\nModifikationen: %s" % [
		get_display_name(), creature_id, size_cm, weight_kg, income_per_second,
		"Keine" if names.is_empty() else ", ".join(names)
	]
