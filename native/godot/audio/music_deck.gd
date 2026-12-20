extends Node
## Lecteur de la liste de lecture partagée (menus et Bureau, bus Musique) : une piste après l'autre en ordre
## aléatoire sans jamais rejouer la même deux fois de suite, fondu enchaîné de FADE_S entre pistes, pause,
## suivant, précédent, pistes écartées (gardées dans le dossier du profil). Aucun visuel ici.
## Les réglages (volume, case Musique), l'écran (jamais en match), la voix de Gabi et les jingles sont posés
## par soundscape.gd ; musique coupée ou écran interdit = fondu puis pause, la piste reprend où elle en était.
signal track_changed(id: String, title: String)
signal state_changed
const Playlist = preload("res://audio/music_playlist.gd")
const FADE_S := 1.5
const HOLD_FADE_S := 0.8
const EXCLUDED_FILE := "musique-ecartees.json"
var enabled := false
var allowed := true
var voice := false
var jingle := false
var user_paused := false
var shuffle := true
var _players: Array[AudioStreamPlayer] = []
var _gain: Array[float] = [0.0, 0.0]
var _cur := 0
var _current := ""
var _master := 0.0
var _queue: Array[String] = []
var _history: Array[String] = []
var _excluded: Array[String] = []
var _directory := ""
var _rng := RandomNumberGenerator.new()
var _streams: Dictionary = {}
var _last_played := ""

func setup(bus: String) -> void:
	for index in 2:
		var player := AudioStreamPlayer.new()
		player.name = "MusicDeck" + str(index)
		player.bus = bus
		add_child(player)
		_players.append(player)
	_rng.randomize()

func players() -> Array:
	return _players

func shutdown() -> void:
	set_process(false)
	for player in _players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	_streams.clear()
	_current = ""

## Dossier du profil (celui de sound.json) : lit la liste des pistes écartées.
func set_directory(directory: String) -> void:
	_directory = directory
	_excluded.clear()
	var path := directory.path_join(EXCLUDED_FILE)
	if not directory.is_empty() and FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and parsed.get("ecartees") is Array:
			for id in parsed.ecartees:
				if typeof(id) == TYPE_STRING and not str(id) in _excluded:
					_excluded.append(str(id))
	_queue.clear()
	state_changed.emit()

func tracks() -> Array:
	var result: Array = []
	for track: Dictionary in Playlist.TRACKS:
		result.append({"id": track.id, "title": track.title, "seconds": track.seconds, "excluded": str(track.id) in _excluded})
	return result

func title_of(id: String) -> String:
	for track: Dictionary in Playlist.TRACKS:
		if track.id == id:
			return str(track.title)
	return ""

func current() -> Dictionary:
	return {"id": _current, "title": title_of(_current), "paused": user_paused, "count": Playlist.TRACKS.size() - _excluded.size()}

func is_paused() -> bool:
	return user_paused

func toggle_pause() -> void:
	user_paused = not user_paused
	state_changed.emit()

func set_shuffle(value: bool) -> void:
	shuffle = value
	_queue.clear()
	state_changed.emit()

## Piste suivante tout de suite, en fondu enchaîné.
func next() -> void:
	if _current != "":
		_history.append(_current)
		while _history.size() > 40:
			_history.pop_front()
	var id := _pick()
	if id != "":
		_start(id)

## Piste précédente (celle d'avant dans l'écoute) ; la piste en cours repart en tête de file.
func previous() -> void:
	if _history.is_empty():
		return
	var id: String = _history.pop_back()
	if _current != "":
		_queue.push_front(_current)
	_start(id)

func excluded() -> Array[String]:
	return _excluded

## Écarte une piste : elle ne passe plus (gardé dans le profil). Si c'est la piste en cours, la suivante démarre.
func exclude(id: String) -> bool:
	if title_of(id).is_empty() or id in _excluded:
		return false
	_excluded.append(id)
	_queue.erase(id)
	_history.erase(id)
	_save_excluded()
	if id == _current:
		var id_next := _pick()
		if id_next != "":
			_start(id_next)
		else:
			_players[_cur].stop()
			_current = ""
	state_changed.emit()
	return true

func include(id: String) -> bool:
	if not id in _excluded:
		return false
	_excluded.erase(id)
	_queue.clear()
	_save_excluded()
	state_changed.emit()
	return true

func _save_excluded() -> void:
	if _directory.is_empty():
		return
	var path := _directory.path_join(EXCLUDED_FILE)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"version": 1, "ecartees": _excluded}) + "\n")
	file.close()
	DirAccess.rename_absolute(temporary, path)

func _refill() -> void:
	var ids: Array[String] = []
	for track: Dictionary in Playlist.TRACKS:
		if not str(track.id) in _excluded:
			ids.append(str(track.id))
	if shuffle:
		for index in range(ids.size() - 1, 0, -1):
			var other := _rng.randi_range(0, index)
			var swap := ids[index]
			ids[index] = ids[other]
			ids[other] = swap
	elif not _last_played.is_empty() and _last_played in ids:
		var at := ids.find(_last_played)
		ids = ids.slice(at + 1) + ids.slice(0, at + 1)
	if ids.size() > 1 and ids[0] == _last_played:
		var first := ids[0]
		ids[0] = ids[ids.size() - 1]
		ids[ids.size() - 1] = first
	_queue = ids

func _pick() -> String:
	if _queue.is_empty():
		_refill()
	if _queue.is_empty():
		return ""
	return _queue.pop_front()

func _stream(id: String) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	for track: Dictionary in Playlist.TRACKS:
		if track.id == id:
			var path := "res://audio/assets/" + str(track.file)
			var stream: AudioStream = AudioStreamOggVorbis.load_from_file(path) if FileAccess.file_exists(path) else ResourceLoader.load(path) as AudioStream
			if stream != null:
				while _streams.size() >= 3:
					_streams.erase(_streams.keys()[0])
				_streams[id] = stream
			return stream
	return null

func _start(id: String) -> void:
	var stream := _stream(id)
	if stream == null:
		return
	var first := _current == "" or not _players[_cur].playing
	var old := _cur
	_cur = 1 - _cur if not first else _cur
	var player := _players[_cur]
	player.stop()
	player.stream = stream
	player.stream_paused = false
	_gain[_cur] = 1.0 if first else 0.0
	player.play()
	_current = id
	_last_played = id
	track_changed.emit(id, title_of(id))
	state_changed.emit()
	if not first and old != _cur:
		_gain[old] = minf(_gain[old], 1.0)

func _process(delta: float) -> void:
	if _players.is_empty():
		return
	for player in _players:
		if not is_instance_valid(player):
			return
	var wanted := enabled and allowed and not jingle and not user_paused
	if wanted:
		for player in _players:
			player.stream_paused = false
	var target := 1.0 if wanted and not voice else 0.0
	_master = move_toward(_master, target, delta / (FADE_S if target > _master else HOLD_FADE_S))
	if not wanted and _master <= 0.0:
		for player in _players:
			if player.playing:
				player.stream_paused = true
	if wanted and _current == "":
		var id := _pick()
		if id != "":
			_start(id)
	if wanted and _current != "":
		var player := _players[_cur]
		var length := player.stream.get_length() if player.stream != null else 0.0
		if not player.playing:
			next()
		elif length > 0.0 and length - player.get_playback_position() <= FADE_S:
			next()
	for index in 2:
		var goal := 1.0 if index == _cur else 0.0
		_gain[index] = move_toward(_gain[index], goal, delta / FADE_S)
		var player := _players[index]
		if index != _cur and _gain[index] <= 0.0 and player.playing:
			player.stop()
		player.volume_db = linear_to_db(_master * _gain[index]) if _master * _gain[index] > 0.0 else -80.0
