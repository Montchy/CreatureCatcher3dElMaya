extends Node

signal sunrise

const LIGHT_UPDATE_INTERVAL := 0.1
const CLOCK_SYNC_INTERVAL := 10.0
const SUNRISE := 0.25
const SUNSET := 0.75

const GameSettings := preload("res://Data/Resources/GameManager.tres")

var day_duration: float = GameSettings.day_duration
var night_duration: float = GameSettings.night_duration

var day_fraction := SUNRISE
var is_day := true
var remaining_seconds := 0.0

var _cloud_clock := 0.0
var _time_until_update := 0.0
var _time_until_sync := CLOCK_SYNC_INTERVAL
var _server_unix_time := 0.0
var _server_sample_tick := 0
var _synced_day_duration := 0.0
var _synced_night_duration := 0.0
var _cycle_length := 0.0
var _cycle_number := 0

@onready var sky = $"../WorldEnvironment"
@onready var day_timer: Label = $ClockOverlay/DayTimer
@onready var _render_sky := DisplayServer.get_name() != "headless"


func _ready() -> void:
	_update_clock()


func _process(delta: float) -> void:
	_cloud_clock += delta
	_time_until_sync -= delta
	_time_until_update -= delta
	if _time_until_update > 0.0:
		return

	_time_until_update = LIGHT_UPDATE_INTERVAL
	_update_clock()

	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and multiplayer.is_server():
		if _time_until_sync <= 0.0 or day_duration != _synced_day_duration or night_duration != _synced_night_duration:
			_time_until_sync = CLOCK_SYNC_INTERVAL
			_synced_day_duration = day_duration
			_synced_night_duration = night_duration
			if not multiplayer.get_peers().is_empty():
				_receive_clock.rpc(Time.get_unix_time_from_system(), day_duration, night_duration)


func send_clock_to(peer_id: int) -> void:
	_receive_clock.rpc_id(peer_id, Time.get_unix_time_from_system(), day_duration, night_duration)


@rpc("authority", "call_remote", "reliable")
func _receive_clock(server_unix_time: float, server_day: float, server_night: float) -> void:
	_server_unix_time = server_unix_time
	_server_sample_tick = Time.get_ticks_msec()
	day_duration = server_day
	night_duration = server_night
	_update_clock()


func _update_clock() -> void:
	var timestamp := Time.get_unix_time_from_system()
	if _server_unix_time > 0.0:
		timestamp = _server_unix_time + float(Time.get_ticks_msec() - _server_sample_tick) / 1000.0

	_set_time_from_unix(timestamp)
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
