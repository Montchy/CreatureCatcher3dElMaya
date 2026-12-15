extends CanvasLayer
class_name Inventory

const ItemData := preload("res://Data/Resources/Classes/InventoryLogic/InventoryItems/InventoryItem.gd")

@export var starting_items: Array[ItemData] = []

var _items: Array[ItemData] = []

@onready var panel: PanelContainer = $InventoryPanel
@onready var item_list: ItemList = $InventoryPanel/Margin/Content/Items
@onready var empty_label: Label = $InventoryPanel/Margin/Content/EmptyLabel


func _ready() -> void:
	for item in starting_items:
		if item != null:
			_items.append(item)
	$ToggleButton.pressed.connect(_toggle_panel)
	$InventoryPanel/Margin/Content/Header/CloseButton.pressed.connect(_toggle_panel)
	_refresh_list()


func set_active(active: bool) -> void:
	visible = active
	set_process_unhandled_key_input(active)
	if not active:
		panel.hide()


func add_item(item: ItemData) -> void:
	if item == null:
		return
	_items.append(item)
	_refresh_list()


func remove_item(item: ItemData) -> bool:
	var index := _items.find(item)
	if index == -1:
		return false
	_items.remove_at(index)
	_refresh_list()
	return true


func restore_items(items: Array) -> void:
	_items.assign(items)
	_refresh_list()


func get_items() -> Array[ItemData]:
	return _items.duplicate()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_I and event.pressed and not event.echo:
		_toggle_panel()
		get_viewport().set_input_as_handled()


func _toggle_panel() -> void:
	panel.visible = not panel.visible


func _refresh_list() -> void:
	item_list.clear()
	for item in _items:
		var row_text := "%s  ·  %s" % [item.get_display_name(), item.get_item_type()]
		var row := item_list.add_item(row_text, item.get_icon())
		var tooltip := item.get_tooltip()
		if not tooltip.is_empty():
			item_list.set_item_tooltip(row, tooltip)
	empty_label.visible = _items.is_empty()
	item_list.visible = not _items.is_empty()
