extends Resource
class_name InventoryItem

@export var display_name := ""
@export var icon: Texture2D


func get_display_name() -> String:
	return display_name if not display_name.is_empty() else get_item_type()


func get_icon() -> Texture2D:
	return icon


func get_item_type() -> String:
	return "Item"


func get_tooltip() -> String:
	return ""
