extends Area3D

const EggData := preload("res://Data/Resources/Classes/Eggs.gd")

@export var egg_base_data: EggData
@export var floor_offset := 0.535

var carrier_id := 0
var ground_position := Vector3.ZERO

var egg_name := ""
var egg_index := 0
var size_cm := 0
var weight_kg := 0.0
var breeding_duration_sec := 0
var spawn_modification_indices := PackedInt32Array()
var breeding_ready_at := 0.0

var _breeding_clock: Callable
var _breeding_boost_active: Callable
var _breeding_label: Label3D


func _ready() -> void:
	ground_position = global_position
	set_process(false)


func start_breeding(ready_at: float, clock: Callable, boost_active: Callable) -> void:
	breeding_ready_at = ready_at
	_breeding_clock = clock
	_breeding_boost_active = boost_active

	if DisplayServer.get_name() == "headless":
		return

	_breeding_label = Label3D.new()
	_breeding_label.name = "BreedingCountdown"
	_breeding_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_breeding_label.font_size = 34
	_breeding_label.outline_size = 7
	_breeding_label.pixel_size = 0.006
	var label_height := 1.15
	for child in get_children():
		var mesh := child as MeshInstance3D
		if mesh != null:
			var bounds := mesh.transform * mesh.get_aabb()
			label_height = bounds.end.y + 0.2
			break
	_breeding_label.position.y = label_height
	add_child(_breeding_label)
	set_process(true)
	_update_breeding_label()


func _process(_delta: float) -> void:
	_update_breeding_label()


@warning_ignore("integer_division")
func _update_breeding_label() -> void:
	var now: float = _breeding_clock.call()
	var seconds_left := maxi(0, ceili(breeding_ready_at - now))
	var text := "Ausgebrütet · E öffnen" if seconds_left == 0 else "%02d:%02d" % [
		seconds_left / 60, seconds_left % 60
	]
	if _breeding_label.text != text:
		_breeding_label.text = text
	var boosted: bool = seconds_left > 0 and _breeding_boost_active.call()
	var color := Color.PALE_GREEN if boosted else Color.WHITE
	if _breeding_label.modulate != color:
		_breeding_label.modulate = color


func roll_spawn_size() -> void:
	if egg_base_data == null:
		return

	egg_name = egg_base_data.name
	egg_index = egg_base_data.index

	if egg_base_data.baseSizeInCm <= 0 or egg_base_data.weightBase <= 0.0:
		push_error("Das Ei braucht eine positive Basisgröße und ein positives Basisgewicht.")
		return

	if egg_base_data.maxSizeInCm < egg_base_data.get_min_size_cm():
		push_error("Die Maximalgröße des Eis liegt unter der Mindestgröße.")
		return

	apply_spawn_size(egg_base_data.roll_size_cm())
	ground_position = global_position


func apply_spawn_size(new_size_cm: int) -> void:
	if egg_base_data == null or new_size_cm <= 0 or new_size_cm == size_cm:
		return

	egg_name = egg_base_data.name
	egg_index = egg_base_data.index
	size_cm = new_size_cm
	weight_kg = egg_base_data.get_weight_for_size(size_cm)
	breeding_duration_sec = egg_base_data.get_breeding_duration_for_weight(weight_kg)

	var size_multiplier := egg_base_data.get_size_multiplier(size_cm)
	scale *= size_multiplier
	var height_adjustment := floor_offset * (size_multiplier - 1.0)
	floor_offset *= size_multiplier
	global_position += Vector3.UP * height_adjustment
