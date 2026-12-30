extends HBoxContainer

signal held_item_changed(item: InventoryItem)

var _held_item: InventoryItem

@export_range(1, 9) var slot_count := 5

var _slots: Array[InventoryItem] = []
@onready var _inventory: Inventory = get_parent()


func _ready() -> void:
	# The inventory initializes its ItemList after its children are ready.
	_inventory.ready.connect(_setup)


func _setup() -> void:
	_inventory.item_list.set_drag_forwarding(_drag_item, Callable(), Callable())
	_inventory.items_changed.connect(_remove_missing_items)
	_inventory.selection_changed.connect(_refresh)
	_slots.resize(slot_count)
	for index in slot_count:
		var button := Button.new()
		button.name = "Slot%d" % (index + 1)
		button.custom_minimum_size = Vector2(62, 62)
		button.focus_mode = Control.FOCUS_NONE
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.clip_text = true
		button.toggle_mode = true
		button.pressed.connect(_select.bind(index))
		button.gui_input.connect(_handle_slot_input.bind(index))
		button.set_drag_forwarding(_drag_slot.bind(index), _can_drop, _drop.bind(index))
		add_child(button)
	_refresh()


func _drag_item(position: Vector2) -> Variant:
	return _drag(_inventory.get_drag_item(position), _inventory.item_list)


func _drag_slot(_position: Vector2, index: int) -> Variant:
	return _drag(_slots[index], get_child(index))


func _drag(item: InventoryItem, source: Control) -> Variant:
	if item == null:
		return null
	var preview := Button.new()
	preview.text = item.get_display_name()
	preview.icon = item.get_icon()
	preview.expand_icon = true
	preview.custom_minimum_size = Vector2(120, 46)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	source.set_drag_preview(preview)
	return item


func _can_drop(_position: Vector2, data: Variant) -> bool:
	return data is InventoryItem and _inventory.get_items().has(data)


func _drop(position: Vector2, data: Variant, index: int) -> void:
	if not _can_drop(position, data):
		return
	var previous := _slots.find(data)
	if previous >= 0:
		_slots[previous] = _slots[index]
	_slots[index] = data
	_refresh()


func _handle_slot_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_slots[index] = null
		_refresh()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var index: int = event.keycode - KEY_1
	if index >= 0 and index < _slots.size():
		_select(index)
		get_viewport().set_input_as_handled()


func _select(index: int) -> void:
	if _slots[index] != null:
		_inventory.select_item(_slots[index])
	else:
		_inventory.deselect_item()


func _remove_missing_items() -> void:
	var items := _inventory.get_items()
	for index in _slots.size():
		if not items.has(_slots[index]):
			_slots[index] = null
	_refresh()


func _refresh() -> void:
	var selected := _inventory.get_selected_item_index()
	var items := _inventory.get_items()
	var current: InventoryItem = items[selected] if selected >= 0 else null
	if not _slots.has(current):
		current = null
	if current != _held_item:
		_held_item = current
		held_item_changed.emit(current)
	for index in _slots.size():
		var button := get_child(index) as Button
		var item := _slots[index]
		button.icon = item.get_icon() if item else null
		button.text = str(index + 1)
		if item and not button.icon:
			button.text += "\n" + item.get_display_name().left(7)
		button.tooltip_text = item.get_tooltip() if item else ""
		if item and button.tooltip_text.is_empty():
			button.tooltip_text = item.get_display_name()
		button.set_pressed_no_signal(selected >= 0 and items[selected] == item)
