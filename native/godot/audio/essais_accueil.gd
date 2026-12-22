extends Node
## Essais audibles de l'accueil de Gabi (ui/accueil_gabi.gd) : quelques secondes de son, sur les vrais canaux du jeu
## (Interface, Stade, et Musique quand la liste de lecture existe), donc au volume réglé par le joueur.
## Lecteurs propres : jamais ceux du match ni de la liste de lecture. Aucun son quand une sortie est absente.
signal fini(id: String)

const DOSSIER := "res://audio/assets/"
const SIFFLETS := ["referee-whistle.wav", "crowd-whistle.wav"]
## Séquence « Match » : murmure de foule, clameur d'essai, coup de sifflet (secondes depuis le départ).
const T_ESSAI := 1.5
const T_SIFFLET := 3.7
const T_FIN_MATCH := 5.6
const DUREE_MUSIQUE := 8.0
const DUREE_EFFETS := 0.7

var courant := ""
var titre_musique := ""
var _t := 0.0
var _joue_essai := false
var _joue_sifflet := false
var _soundscape: Node
var _foule: AudioStreamPlayer
var _cri: AudioStreamPlayer
var _sifflet: AudioStreamPlayer
var _musique: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _clics := 0
var _bureau_en_pause := false  ## la musique du Bureau est suspendue le temps de l'essai, puis reprise

func setup(soundscape: Node) -> void:
	_soundscape = soundscape
	name = "EssaisAccueil"
	_foule = _lecteur("Foule", "Stade")
	_cri = _lecteur("Clameur", "Stade")
	_sifflet = _lecteur("Sifflet", "Stade")
	_musique = _lecteur("Musique", "Musique")
	_rng.randomize()

func _lecteur(nom: String, bus: String) -> AudioStreamPlayer:
	var lecteur := AudioStreamPlayer.new()
	lecteur.name = nom
	lecteur.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	add_child(lecteur)
	return lecteur

static func _flux(fichier: String) -> AudioStream:
	var chemin := DOSSIER + fichier
	if ResourceLoader.exists(chemin): return load(chemin) as AudioStream
	if FileAccess.file_exists(chemin): return AudioStreamWAV.load_from_file(chemin)
	return null

## La liste de lecture existe (PR de la musique) : bus Musique et liste de pistes.
func musique_disponible() -> bool:
	return AudioServer.get_bus_index("Musique") >= 0 and ResourceLoader.exists("res://audio/music_playlist.gd")

func en_cours() -> bool:
	return not courant.is_empty()

func arreter() -> void:
	if courant.is_empty(): return
	for lecteur: AudioStreamPlayer in [_foule, _cri, _sifflet, _musique]:
		if is_instance_valid(lecteur): lecteur.stop()
	var id := courant
	courant = ""
	titre_musique = ""
	_reprendre_bureau()
	set_process(false)
	fini.emit(id)

func essai_effets() -> bool:
	arreter()
	if not is_instance_valid(_soundscape) or not _soundscape.has_method("play_interface"): return false
	courant = "effets"
	_t = 0.0
	_clics = 0
	set_process(true)
	return true

func essai_match() -> bool:
	arreter()
	var foule := _flux("stadium-bed.wav")
	if foule == null: return false
	_foule.stream = foule
	_foule.volume_db = -3.0
	_foule.play()
	_t = 0.0
	_joue_essai = false
	_joue_sifflet = false
	courant = "match"
	set_process(true)
	return true

## Quelques secondes d'une piste tirée au hasard dans la liste de lecture ; rend son titre ("" : rien à écouter).
func essai_musique() -> String:
	arreter()
	if not musique_disponible(): return ""
	var pistes: Array = load("res://audio/music_playlist.gd").TRACKS
	if pistes.is_empty(): return ""
	var piste: Dictionary = pistes[_rng.randi_range(0, pistes.size() - 1)]
	var chemin := "res://audio/assets/" + str(piste.file)
	var flux: AudioStream = AudioStreamOggVorbis.load_from_file(chemin) if FileAccess.file_exists(chemin) else load(chemin) as AudioStream
	if flux == null: return ""
	_suspendre_bureau()
	_musique.stream = flux
	_musique.volume_db = -40.0
	_musique.play()
	titre_musique = str(piste.title)
	_t = 0.0
	courant = "musique"
	set_process(true)
	return titre_musique

func _deck() -> Node:
	return _soundscape.music() if _soundscape != null and is_instance_valid(_soundscape) and _soundscape.has_method("music") else null

func _suspendre_bureau() -> void:
	var deck := _deck()
	if deck != null and not deck.is_paused():
		deck.toggle_pause()
		_bureau_en_pause = true

func _reprendre_bureau() -> void:
	if not _bureau_en_pause: return
	_bureau_en_pause = false
	var deck := _deck()
	if deck != null and deck.is_paused(): deck.toggle_pause()

func _process(delta: float) -> void:
	_t += delta
	match courant:
		"effets":
			# Deux clics espacés, au volume du canal Interface.
			if _clics == 0 or (_clics == 1 and _t >= 0.3):
				_soundscape.play_interface()
				_clics += 1
			elif _t >= DUREE_EFFETS: arreter()
		"match":
			if not _joue_essai and _t >= T_ESSAI:
				_joue_essai = true
				var cri := _flux("stadium-try.wav")
				if cri != null:
					_cri.stream = cri
					_cri.play()
			if not _joue_sifflet and _t >= T_SIFFLET:
				_joue_sifflet = true
				for fichier in SIFFLETS:
					var flux := _flux(fichier)
					if flux != null:
						_sifflet.stream = flux
						_sifflet.play()
						break
			if _t >= T_FIN_MATCH: arreter()
		"musique":
			# Fondu d'entrée d'une seconde, fondu de sortie d'une seconde avant la fin.
			var entree := clampf(_t / 1.0, 0.0, 1.0)
			var sortie := clampf((DUREE_MUSIQUE - _t) / 1.0, 0.0, 1.0)
			_musique.volume_db = linear_to_db(maxf(0.001, minf(entree, sortie)))
			if _t >= DUREE_MUSIQUE: arreter()
		_:
			set_process(false)
