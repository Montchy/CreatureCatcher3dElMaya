@tool
extends Resource
class_name GameManager

const EggData := preload("res://Data/Resources/Classes/Eggs.gd")
const EggMod := preload("res://Data/Resources/Classes/EggModification.gd")
const SpawnTable := preload("res://Data/Resources/Classes/EggSpawning/EggSpawnTable.gd")

@export_group("Weltzeit")
@export_range(1.0, 3600.0, 1.0, "or_greater", "suffix:s") var day_duration := 150.0
@export_range(1.0, 3600.0, 1.0, "or_greater", "suffix:s") var night_duration := 150.0

@export_group("Eier")
@export var egg_types: Array[EggData] = []
@export var egg_spawn_table: SpawnTable

@export_group("Spawn Modifications", "spawn_")
@export var spawn_modifications: Array[EggMod] = []
@export_group("Apply Modifications", "apply_")
@export var apply_modifications: Array[EggMod] = []
