extends Node

var _muted: bool = false
var _bgm_started: bool = false

var _bgm_player: AudioStreamPlayer
var _sfx_hover: AudioStreamPlayer
var _sfx_ui: AudioStreamPlayer
var _sfx_place: AudioStreamPlayer
var _sfx_score: AudioStreamPlayer
var _sfx_win: AudioStreamPlayer

var _last_hover_msec: int = 0


func _ready() -> void:
	_bgm_player = _make_player("res://assets/audio/bgm_studio.mp3", -16.0)
	if _bgm_player.stream is AudioStreamMP3:
		var mp3: AudioStreamMP3 = _bgm_player.stream as AudioStreamMP3
		mp3.loop = true
	_bgm_player.finished.connect(_on_bgm_finished)

	_sfx_hover = _make_player("res://assets/audio/sfx_hover.wav", -14.0)
	_sfx_ui = _make_player("res://assets/audio/sfx_ui.wav", -8.0)
	_sfx_place = _make_player("res://assets/audio/sfx_place.wav", -4.0)
	_sfx_score = _make_player("res://assets/audio/sfx_score.wav", -4.0)
	_sfx_win = _make_player("res://assets/audio/sfx_win.wav", -3.0)

	_start_bgm_deferred()


func _make_player(stream_path: String, volume_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.autoplay = false
	p.volume_db = volume_db
	if ResourceLoader.exists(stream_path):
		p.stream = load(stream_path)
	add_child(p)
	return p


func _start_bgm_deferred() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if not _muted and _bgm_player.stream != null and not _bgm_player.playing:
		_bgm_player.play()
		_bgm_started = true


func _input(event: InputEvent) -> void:
	if _muted:
		return
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
		if event.is_pressed() and _bgm_player != null and _bgm_player.stream != null and not _bgm_player.playing:
			_bgm_player.play()
			_bgm_started = true


func _on_bgm_finished() -> void:
	if not _muted and _bgm_player != null and _bgm_player.stream != null:
		_bgm_player.play()


func is_muted() -> bool:
	return _muted


func set_muted(muted: bool) -> void:
	_muted = muted
	if _muted:
		if _bgm_player != null and _bgm_player.playing:
			_bgm_player.stop()
	else:
		if _bgm_player != null and _bgm_player.stream != null and not _bgm_player.playing:
			_bgm_player.play()
			_bgm_started = true


func toggle_mute() -> bool:
	set_muted(not _muted)
	if not _muted:
		play_ui()
	return _muted


func play_hover() -> void:
	if _muted or _sfx_hover == null or _sfx_hover.stream == null:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_hover_msec < 55:
		return
	_last_hover_msec = now
	_sfx_hover.pitch_scale = randf_range(0.96, 1.05)
	_sfx_hover.play()


func play_ui() -> void:
	if _muted or _sfx_ui == null or _sfx_ui.stream == null:
		return
	_sfx_ui.pitch_scale = randf_range(0.97, 1.03)
	_sfx_ui.play()


func play_place() -> void:
	if _muted or _sfx_place == null or _sfx_place.stream == null:
		return
	_sfx_place.pitch_scale = randf_range(0.94, 1.06)
	_sfx_place.play()


func play_score(combo_count: int = 1) -> void:
	if _muted or _sfx_score == null or _sfx_score.stream == null:
		return
	_sfx_score.pitch_scale = 1.0 if combo_count <= 1 else 1.12
	_sfx_score.play()


func play_win() -> void:
	if _muted or _sfx_win == null or _sfx_win.stream == null:
		return
	_sfx_win.pitch_scale = 1.0
	_sfx_win.play()
