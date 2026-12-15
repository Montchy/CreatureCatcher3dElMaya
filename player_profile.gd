extends Node

var player_name : String = ""
var pending_peer: ENetMultiplayerPeer
var connection_message := ""
var server_address := str(ProjectSettings.get_setting("network/playtest/server_address", "")).strip_edges()
var pending_player_state: Dictionary = {}
var offline_plot_path := NodePath()
var offline_breeding_eggs: Array[Dictionary] = []
