extends Node

signal sunrise

const LIGHT_UPDATE_INTERVAL := 0.1
const CLOCK_SYNC_INTERVAL := 10.0
const SUNRISE := 0.25
const SUNSET := 0.75

const GameSettings := preload("res://Data/Resources/GameManager.tres")
const GameSettingsType := preload("res://Data/Resources/Classes/GameManager.gd")

var day_duration: float = GameSettings.day_duration
var night_duration: float = GameSettings.night_duration

var night_breeding_multiplier: float = GameSettings.night_breeding_multiplier
var _breeding_clock_offset := 0.0
var _clock_settings_dirty := false

var day_fraction := SUNRISE
var is_day := true
var remaining_seconds := 0.0

var _cloud_clock := 0.0
var _time_until_update := 0.0
var _time_until_sync := CLOCK_SYNC_INTERVAL
var _server_unix_time := 0.0
var _server_sample_tick := 0
var _cycle_length := 0.0
var _cycle_number := 0
var _settings_path := ""
var _settings_contents := ""
var _time_until_settings_check := 0.0

@onready var sky = $"../WorldEnvironment"
@onready var day_timer: Label = $ClockOverlay/DayTimer
@onready var _render_sky := DisplayServer.get_name() != "headless"


func _ready() -> void:
	_settings_path = OS.get_environment("PLAYTEST_SETTINGS_PATH")
	if _settings_path.is_empty() and OS.has_feature("editor"):
		_settings_path = GameSettings.resource_path

	_reload_clock_settings()
	_update_clock()


func _process(delta: float) -> void:
	_time_until_settings_check -= delta
	if _time_until_settings_check <= 0.0 and multiplayer.is_server():
		_time_until_settings_check = 1.0
		_reload_clock_settings()

	_cloud_clock += delta
	_time_until_sync -= delta
	_time_until_update -= delta
	if _time_until_update > 0.0:
		return

	_time_until_update = LIGHT_UPDATE_INTERVAL
	_update_clock()

	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and multiplayer.is_server():
		if _time_until_sync <= 0.0 or _clock_settings_dirty:
			_time_until_sync = CLOCK_SYNC_INTERVAL
			_clock_settings_dirty = false
			if not multiplayer.get_peers().is_empty():
				_receive_clock.rpc(Time.get_unix_time_from_system(), day_duration, night_duration,
					night_breeding_multiplier, _breeding_clock_offset)


func _reload_clock_settings() -> void:
	if _settings_path.is_empty() or not FileAccess.file_exists(_settings_path):
		return

	var contents := FileAccess.get_file_as_string(_settings_path)
	if contents.is_empty() or contents == _settings_contents:
		return

	var settings := ResourceLoader.load(_settings_path, "", ResourceLoader.CACHE_MODE_IGNORE) as GameSettingsType
	if settings == null:
		return

	var timestamp := get_world_timestamp()
	var breeding_time := _breeding_time_at(timestamp)
	_settings_contents = contents
	day_duration = settings.day_duration
	night_duration = settings.night_duration
	night_breeding_multiplier = maxf(1.0, settings.night_breeding_multiplier)
	# Preserve accumulated breeding progress when live settings change.
	_breeding_clock_offset += breeding_time - _breeding_time_at(timestamp)
	_clock_settings_dirty = true
	print("[Weltzeit] Tag: %.1f s | Nacht: %.1f s" % [day_duration, night_duration])


func send_clock_to(peer_id: int) -> void:
	_receive_clock.rpc_id(peer_id, Time.get_unix_time_from_system(), day_duration, night_duration,
		night_breeding_multiplier, _breeding_clock_offset)


@rpc("authority", "call_remote", "reliable")
func _receive_clock(
	server_unix_time: float, server_day: float, server_night: float,
	server_multiplier: float, server_breeding_offset: float
) -> void:
	_server_unix_time = server_unix_time
	_server_sample_tick = Time.get_ticks_msec()
	day_duration = server_day
	night_duration = server_night
	night_breeding_multiplier = server_multiplier
	_breeding_clock_offset = server_breeding_offset
	_update_clock()


func get_world_timestamp() -> float:
	if _server_unix_time > 0.0:
		return _server_unix_time + float(Time.get_ticks_msec() - _server_sample_tick) / 1000.0
	return Time.get_unix_time_from_system()


func get_breeding_timestamp() -> float:
	return _breeding_time_at(get_world_timestamp())


func is_night_breeding_boost_active() -> bool:
	return not is_day and night_breeding_multiplier > 1.0


func _breeding_time_at(timestamp: float) -> float:
	var day_seconds := maxf(day_duration, 1.0)
	var night_seconds := maxf(night_duration, 1.0)
	var cycle_seconds := day_seconds + night_seconds
	var completed_cycles := floorf(timestamp / cycle_seconds)
	var current_night_seconds := maxf(0.0, fposmod(timestamp, cycle_seconds) - day_seconds)
	var total_night_seconds := completed_cycles * night_seconds + current_night_seconds
	return timestamp + total_night_seconds * (night_breeding_multiplier - 1.0) + _breeding_clock_offset


func _update_clock() -> void:
	_set_time_from_unix(get_world_timestamp())
	if _render_sky:
		sky.apply_time(day_fraction, _cloud_clock)
		_update_day_timer()


func _set_time_from_unix(timestamp: float) -> void:
	var day_seconds := maxf(day_duration, 1.0)
	var night_seconds := maxf(night_duration, 1.0)
	var cycle_length := day_seconds + night_seconds
	var cycle_number := floori(timestamp / cycle_length)
	var reached_sunrise := cycle_length == _cycle_length and cycle_number > _cycle_number
	_cycle_length = cycle_length
	_cycle_number = cycle_number
	var elapsed := fposmod(timestamp, cycle_length)
	is_day = elapsed < day_seconds
	if is_day:
		day_fraction = lerpf(SUNRISE, SUNSET, elapsed / day_seconds)
		remaining_seconds = day_seconds - elapsed
	else:
		var night_elapsed := elapsed - day_seconds
		day_fraction = fposmod(lerpf(SUNSET, 1.0 + SUNRISE, night_elapsed / night_seconds), 1.0)
		remaining_seconds = night_seconds - night_elapsed

	if reached_sunrise:
		sunrise.emit()


@warning_ignore("integer_division")
func _update_day_timer() -> void:
	var seconds_left := ceili(remaining_seconds)
	var caption := "Sonnenuntergang" if is_day else "Sonnenaufgang"
	var countdown := "%s in %02d:%02d" % [caption, seconds_left / 60, seconds_left % 60]
	if day_timer.text != countdown:
		day_timer.text = countdown
