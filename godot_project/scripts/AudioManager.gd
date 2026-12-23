extends Node
## Zentraler AudioManager (Autoload) für 'Mendels Kreaturen'.
## Lädt alle prozeduralen WAV-Sounds, spielt dezente SFX & leise Labor-Wiesen-Atmosphäre
## und bietet einen 1-Klick-Mute-Schalter.

signal mute_changed(is_muted: bool)

var muted: bool = false
var _sfx_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _ambience_player: AudioStreamPlayer

const SFX_FILES := {
	"ui_click": "res://assets/audio/ui_click.wav",
	"select_pop": "res://assets/audio/select_pop.wav",
	"plush_bounce": "res://assets/audio/plush_bounce.wav",
	"egg_crack": "res://assets/audio/egg_crack.wav",
	"egg_hatch": "res://assets/audio/egg_hatch.wav",
	"predict_chime": "res://assets/audio/predict_chime.wav",
	"predict_correct": "res://assets/audio/predict_correct.wav",
	"star_jingle": "res://assets/audio/star_jingle.wav",
}

const AMBIENCE_PATH := "res://assets/audio/ambience_meadow_lab.wav"


func _ready() -> void:
	for key in SFX_FILES.keys():
		var path: String = SFX_FILES[key]
		if ResourceLoader.exists(path):
			_sfx_streams[key] = load(path)

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_sfx_players.append(p)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.volume_db = -18.0
	add_child(_ambience_player)

	if ResourceLoader.exists(AMBIENCE_PATH):
		var stream = load(AMBIENCE_PATH)
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		_ambience_player.stream = stream
		if not muted:
			_ambience_player.play()


func set_muted(value: bool) -> void:
	muted = value
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
	if _ambience_player:
		if muted and _ambience_player.playing:
			_ambience_player.stop()
		elif not muted and _ambience_player.stream != null and not _ambience_player.playing:
			_ambience_player.play()
	mute_changed.emit(muted)


func toggle_mute() -> void:
	set_muted(not muted)


func play_sfx(sfx_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.04) -> void:
	if muted:
		return
	if not _sfx_streams.has(sfx_name):
		return
	var player := _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	player.stream = _sfx_streams[sfx_name]
	player.volume_db = volume_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()
