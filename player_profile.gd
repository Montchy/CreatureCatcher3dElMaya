extends Node

var player_name : String = ""
var pending_peer: ENetMultiplayerPeer
var connection_message := ""
var server_address := str(ProjectSettings.get_setting("network/playtest/server_address", "")).strip_edges()
var pending_inventory: Variant = null
