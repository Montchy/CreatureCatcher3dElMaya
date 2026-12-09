extends Area3D

@export var floor_offset := 0.535

var carrier_id := 0
var ground_position := Vector3.ZERO


func _ready() -> void:
	ground_position = global_position
