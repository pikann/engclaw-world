## A plain screen to try the Local API: hold V to talk. The town replaces it (ENGC-347).
extends Control

var _api: LocalApi
var _log := RichTextLabel.new()
var _player := AudioStreamPlayer.new()
var _take := ""
var _held := false


func _ready() -> void:
	_log.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	_log.add_theme_font_size_override("normal_font_size", 22)
	_log.scroll_following = true
	add_child(_log)
	add_child(_player)
	_api = Connection.open(self)
	_say("Engclaw World, developer screen. Hold V and speak, then release.")
	var status := await _api.status()
	if status.ok:
		var source := "the fake server" if status.version == "fake" else "Engclaw " + str(status.version)
		_say("Connected to %s. Speech models: %s" % [source, status.models])
	else:
		_say("Not connected: %s" % status.error)


func _say(line: String) -> void:
	_log.add_text(line + "\n")
	print(line)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.physical_keycode != KEY_V or event.echo:
		return
	_held = event.pressed
	if event.pressed:
		_start()
	elif _take != "":
		_finish()


func _start() -> void:
	var started := await _api.start_take()
	if not started.ok:
		_say("Could not record: %s" % started.error)
		return
	_take = started.id
	_say("Listening…")
	# The key may have been let go while the microphone was opening.
	if not _held:
		_finish()


func _finish() -> void:
	var id := _take
	_take = ""
	var take := await _api.stop_take(id)
	if not take.ok:
		_say("Could not transcribe: %s" % take.error)
		return
	_say("You said: %s" % take.text)
	if take.text == "":
		return
	var result := await _api.score(id, take.text)
	if result.ok:
		_say("Score: %d" % result.score)
	var spoken := await _api.speak("You said: " + take.text)
	if spoken.ok:
		_player.stream = spoken.stream
		_player.play()
