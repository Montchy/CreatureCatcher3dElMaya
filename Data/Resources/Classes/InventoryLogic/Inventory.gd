extends CanvasLayer
class_name Inventory

signal profile_requested
signal items_changed
signal selection_changed

const Stats := preload("res://Data/Resources/Classes/PlayerStats.gd")
const ItemData := preload("res://Data/Resources/Classes/InventoryLogic/InventoryItems/InventoryItem.gd")
const CreatureItem := preload("res://Data/Resources/Classes/InventoryLogic/InventoryItems/CreatureInventoryItem.gd")

@export var starting_items: Array[ItemData] = []

@export var starting_creatures: Array[CreatureItem] = []

var _items: Array[ItemData] = []
var _creatures: Array[CreatureItem] = []
enum Tab { ITEMS, CREATURES, PROFILE }

var _selected_tab := Tab.ITEMS
var _selected_item: ItemData
var item_revision := 0

@onready var panel: PanelContainer = $InventoryPanel
@onready var item_list: ItemList = $InventoryPanel/Margin/Content/Items
@onready var empty_label: Label = $InventoryPanel/Margin/Content/EmptyLabel
@onready var profile_label: Label = $InventoryPanel/Margin/Content/Profile


func _ready() -> void:
	for item in starting_items:
		if item != null:
			_items.append(item)
	for creature in starting_creatures:
		if creature != null:
			_creatures.append(creature)
	item_list.item_selected.connect(_on_inventory_item_selected)
	$ToggleButton.pressed.connect(_toggle_panel)
	$InventoryPanel/Margin/Content/Tabs/ItemsTab.pressed.connect(_select_tab.bind(Tab.ITEMS))
	$InventoryPanel/Margin/Content/Tabs/CreaturesTab.pressed.connect(_select_tab.bind(Tab.CREATURES))
	$InventoryPanel/Margin/Content/Tabs/ProfileTab.pressed.connect(_select_tab.bind(Tab.PROFILE))
	$InventoryPanel/Margin/Content/Header/CloseButton.pressed.connect(_toggle_panel)
	_refresh_list()


func set_active(active: bool) -> void:
	visible = active
	set_process_unhandled_key_input(active)
	if not active:
		panel.hide()

func deselect_item() -> void:
	_selected_item = null
	_refresh_list()

func add_item(item: ItemData) -> void:
	if item == null:
		return
	_items.append(item)
	items_changed.emit()
	item_revision += 1
	_refresh_list()


func remove_item(item: ItemData) -> bool:
	var index := _items.find(item)
	if index == -1:
		return false
	_items.remove_at(index)
	item_revision += 1
	items_changed.emit()
	if _selected_item == item:
		_selected_item = null
	_refresh_list()
	return true


func restore_items(items: Array) -> void:
	_items.assign(items)
	items_changed.emit()
	_selected_item = null
	item_revision += 1
	_refresh_list()


func _on_inventory_item_selected(index: int) -> void:
	if _selected_tab == Tab.ITEMS:
		_selected_item = _items[index]
		selection_changed.emit()


func select_item(item: ItemData) -> void:
	if not _items.has(item):
		return
	_selected_item = item
	_select_tab(Tab.ITEMS)


func get_drag_item(position: Vector2) -> ItemData:
	if _selected_tab != Tab.ITEMS:
		return null
	var index := item_list.get_item_at_position(position, true)
	return _items[index] if index >= 0 else null


func get_selected_item_index() -> int:
	if _selected_tab == Tab.ITEMS and _selected_item != null:
		return _items.find(_selected_item)
	return -1


func get_items() -> Array[ItemData]:
	return _items.duplicate()


func add_creature(creature: CreatureItem) -> void:
	if creature != null:
		_creatures.append(creature)
		_refresh_list()


func get_creatures() -> Array[CreatureItem]:
	return _creatures.duplicate()


func restore_creatures(creatures: Array) -> void:
	_creatures.assign(creatures)
	_refresh_list()


func set_money(amount: float) -> void:
	$InventoryPanel/Margin/Content/Balance.text = "Münzen: %.2f" % amount


func show_player_profile(player_tag: String, online_tag: String, speed: float, stats: Stats) -> void:
	profile_label.text = "\n".join(PackedStringArray([
		"PlayerTag: %s" % player_tag,
		"Online Tag: %s" % online_tag,
		"Catcher-Rang: %d" % stats.catcher_rank,
		"Geschwindigkeit: %.2f m/s" % speed,
		"Laufrad: %s  ·  Rang %d" % [
			"Keins" if stats.running_wheel.is_empty() else stats.running_wheel, stats.running_wheel_rank
		],
		"Stärke: %.2f" % stats.strength,
		"Hantel: %s  ·  Rang %d" % [
			"Keine" if stats.dumbbell.is_empty() else stats.dumbbell, stats.dumbbell_rank
		],
	]))


func _select_tab(tab: Tab) -> void:
	_selected_tab = tab
	if tab == Tab.PROFILE:
		profile_requested.emit()
	_refresh_list()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_I and event.pressed and not event.echo:
		_toggle_panel()
		get_viewport().set_input_as_handled()


func _toggle_panel() -> void:
	panel.visible = not panel.visible


func _refresh_list() -> void:
	selection_changed.emit()
	item_list.clear()
	profile_label.visible = _selected_tab == Tab.PROFILE
	if profile_label.visible:
		empty_label.hide()
		item_list.hide()
		return

	var show_creatures := _selected_tab == Tab.CREATURES
	var visible_items: Array = _creatures if show_creatures else _items
	for item: ItemData in visible_items:
		var row_text := "%s  ·  %s" % [item.get_display_name(), item.get_item_type()]
		var row := item_list.add_item(row_text, item.get_icon())
		var tooltip := item.get_tooltip()
		if not tooltip.is_empty():
			item_list.set_item_tooltip(row, tooltip)
	var selected_index := get_selected_item_index()
	if selected_index >= 0:
		item_list.select(selected_index)
	empty_label.text = "Keine Creatures" if show_creatures else "Keine Gegenstände"
	empty_label.visible = visible_items.is_empty()
	item_list.visible = not visible_items.is_empty()
