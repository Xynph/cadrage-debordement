extends RefCounted
## Préférences d'interface locales. Aucun état de carrière ni moteur sportif.
signal changed
const Atomic = preload("res://atomic_file.gd")
const AUTOMATIC_SCREEN := -1
const MAX_SCREEN_INDEX := 2147483647
const DEFAULTS := {"version":1,"volume":75,"reduced_motion":false,"quality":"balanced","camera":"tv","display_screen":AUTOMATIC_SCREEN,"stadium":"day","salary_period":"weekly","match_highlights":"dynamique","continue_messages":"importants","continue_injuries":"titulaires","autosave":"semaine","gabi_voice":true,"notation_affichage":"lettres"}
const OPTIONAL_KEYS := ["display_screen","stadium","salary_period","match_highlights","continue_messages","continue_injuries","autosave","gabi_voice","notation_affichage"]
## Anciens réglages retirés : encore lus sans erreur dans un fichier existant, puis ignorés (et effacés à la
## prochaine écriture). « Flux de Continuer » retiré le 16/11/2026 (décision de Léo : pas de niveaux).
const RETIRED_KEYS := ["continue_flow"]
## Fréquence de la sauvegarde complète de la carrière (lue par le moteur dans ce même fichier, native/engine/action-journal.cjs).
## Chaque décision est de toute façon notée aussitôt dans le journal d'actions ; la fermeture et « Sauvegarder » écrivent toujours tout.
const AUTOSAVE := ["jour","semaine","mois"]
## « Continuer » s'arrête aussi sur : nouveaux messages (importants, tous, aucun) et blessures (titulaires ou tout l'effectif).
## Niveau et Potentiel : en lettres (défaut) ou en étoiles, même information derrière (choix du 20/12/2026).
const NOTATION_AFFICHAGE := ["lettres","etoiles"]
const CONTINUE_MESSAGES := ["importants","tous","aucun"]
const CONTINUE_INJURIES := ["titulaires","effectif"]
## Rythme d'avancée de « Continuer » : Express (obligatoire et courriers à réponse seulement), Équilibré (par défaut, comportement historique), Complet.
const CONTINUE_RYTHMES := ["express","equilibre","complet"]
## Clé facultative (comme les panneaux de l'Effectif) : écrite seulement quand le manager règle le rythme, pour que les profils
## existants restent identiques et qu'un ancien jeu ne refuse pas le fichier. Absente = « equilibre ».
const RYTHME_KEY := "continue_rythme"
const RYTHME_DEFAUT := "equilibre"
## Échelle d'affichage des qualités (20/12/2026) : « 100 » (défaut) ou « 20 » (comme FM). Clé facultative, écrite seulement quand le manager règle
## l'échelle ; affichage seulement, le moteur garde 0-100 (ui/echelle_attributs.gd).
const ECHELLE_KEY := "attributs_echelle"
const ECHELLES := ["100","20"]
## Vue du direct : « complete » (défaut, plus d'infos) ou « terrain » (grand terrain, les deux XV sur les côtés). Clé
## facultative, écrite seulement quand le manager choisit ; affichage seulement.
const VUE_KEY := "vue_direct"
const VUES_DIRECT := ["complete","terrain"]
## Ce que le match montre : des temps forts choisis (« dynamique » par défaut) au match complet.
const MATCH_HIGHLIGHTS := ["aucun","resume","cles","etendus","dynamique","integral"]
## Anciennes clés ignorées à la lecture (jamais refusées, jamais réécrites) : l'introduction se joue toujours en entier.
const LEGACY_KEYS := ["intro"]
## Panneaux latéraux de l'Effectif (21/11/2026) : colonne dépliée ou rail replié, et chaque panneau ouvert ou fermé.
## Clé facultative, écrite seulement quand le manager touche aux panneaux (les profils existants restent identiques).
const PANNEAUX_KEY := "panneaux_effectif"
const PANNEAUX_DEFAULTS := {"replie":false,"xv":true,"semaine":true,"groupe":true}
const MAX_BYTES := 16 * 1024
var data: Dictionary = DEFAULTS.duplicate(true)
var last_error := ""
var _directory := ""
var _available := false

func _fail(message: String) -> bool:
	last_error = message
	return false

func _validated(candidate: Variant) -> Dictionary:
	if not candidate is Dictionary:
		_fail("Préférences refusées : champs absents ou inconnus. Le fichier original est conservé.")
		return {}
	for key in candidate:
		if key in RETIRED_KEYS: continue
		if not DEFAULTS.has(key) and key not in LEGACY_KEYS and key != PANNEAUX_KEY and key != RYTHME_KEY and key != ECHELLE_KEY and key != VUE_KEY:
			_fail("Préférences refusées : champ inconnu « %s ». Le fichier original est conservé." % key)
			return {}
	for key in DEFAULTS:
		if key not in OPTIONAL_KEYS and not candidate.has(key):
			_fail("Préférences refusées : champ absent « %s ». Le fichier original est conservé." % key)
			return {}
	var version: Variant = candidate.version
	if not (typeof(version) in [TYPE_INT,TYPE_FLOAT]) or version != 1:
		_fail("Version des préférences non prise en charge. Le fichier original est conservé.")
		return {}
	var volume: Variant = candidate.volume
	if not (typeof(volume) in [TYPE_INT,TYPE_FLOAT]) or not is_finite(float(volume)) or volume < 0 or volume > 100 or float(volume) != floor(float(volume)):
		_fail("Volume refusé : un entier entre 0 et 100 est attendu.")
		return {}
	if not candidate.reduced_motion is bool or not candidate.quality is String or not candidate.camera is String or not candidate.quality in ["economy","balanced","detail"] or not candidate.camera in ["tv","tactical","action"]:
		_fail("Préférences refusées : type ou choix invalide. Le fichier original est conservé.")
		return {}
	var screen: Variant = candidate.get("display_screen",AUTOMATIC_SCREEN)
	if not (typeof(screen) in [TYPE_INT,TYPE_FLOAT]) or not is_finite(float(screen)) or screen < AUTOMATIC_SCREEN or screen > MAX_SCREEN_INDEX or float(screen) != floor(float(screen)):
		_fail("Écran refusé : choisis Automatique ou un numéro d’écran valide.")
		return {}
	var stadium: Variant = candidate.get("stadium", DEFAULTS.stadium)
	if not stadium is String or stadium not in ["day","evening"]:
		_fail("Éclairage du stade refusé : choisis Jour ou Soirée.")
		return {}
	var salary_period: Variant = candidate.get("salary_period",DEFAULTS.salary_period)
	if not salary_period is String or salary_period not in ["weekly","monthly","annual"]:
		_fail("Affichage des salaires refusé : choisis Hebdomadaire, Mensuel ou Annuel.")
		return {}
	var match_highlights: Variant = candidate.get("match_highlights",DEFAULTS.match_highlights)
	if not match_highlights is String or match_highlights not in MATCH_HIGHLIGHTS:
		_fail("Niveau des temps forts refusé : choisis un niveau proposé pendant le match.")
		return {}
	var continue_messages: Variant = candidate.get("continue_messages",DEFAULTS.continue_messages)
	var continue_injuries: Variant = candidate.get("continue_injuries",DEFAULTS.continue_injuries)
	var continue_rythme: Variant = candidate.get(RYTHME_KEY,RYTHME_DEFAUT)
	if not continue_messages is String or continue_messages not in CONTINUE_MESSAGES or not continue_injuries is String or continue_injuries not in CONTINUE_INJURIES or not continue_rythme is String or continue_rythme not in CONTINUE_RYTHMES:
		_fail("Arrêts de « Continuer » refusés : choisis un réglage proposé.")
		return {}
	var autosave: Variant = candidate.get("autosave",DEFAULTS.autosave)
	if not autosave is String or autosave not in AUTOSAVE:
		_fail("Fréquence de sauvegarde refusée : choisis chaque jour, chaque semaine ou chaque mois.")
		return {}
	var gabi_voice: Variant = candidate.get("gabi_voice",DEFAULTS.gabi_voice)
	if not gabi_voice is bool:
		_fail("Voix de Gabi refusée : choisis Activée ou Coupée.")
		return {}
	var notation: Variant = candidate.get("notation_affichage",DEFAULTS.notation_affichage)
	if not notation is String or notation not in NOTATION_AFFICHAGE:
		_fail("Affichage du Niveau et du Potentiel refusé : choisis Lettres ou Étoiles.")
		return {}
	var sortie := {"version":1,"volume":int(volume),"reduced_motion":candidate.reduced_motion,"quality":candidate.quality,"camera":candidate.camera,"display_screen":int(screen),"stadium":stadium,"salary_period":salary_period,"match_highlights":match_highlights,"continue_messages":continue_messages,"continue_injuries":continue_injuries,"autosave":autosave,"gabi_voice":gabi_voice,"notation_affichage":notation}
	if candidate.has(RYTHME_KEY): sortie[RYTHME_KEY] = continue_rythme
	if candidate.has(ECHELLE_KEY):
		var echelle: Variant = candidate[ECHELLE_KEY]
		if not echelle is String or echelle not in ECHELLES:
			_fail("Échelle des qualités refusée : choisis Sur 100 ou Sur 20.")
			return {}
		sortie[ECHELLE_KEY] = echelle
	if candidate.has(VUE_KEY):
		var vue: Variant = candidate[VUE_KEY]
		if not vue is String or vue not in VUES_DIRECT:
			_fail("Vue du match refusée : choisis Complète ou Grand terrain.")
			return {}
		sortie[VUE_KEY] = vue
	if candidate.has(PANNEAUX_KEY):
		var panneaux: Variant = candidate[PANNEAUX_KEY]
		if not panneaux is Dictionary or panneaux.keys().any(func(k): return not PANNEAUX_DEFAULTS.has(k)) or panneaux.values().any(func(v): return not v is bool):
			_fail("Panneaux de l’effectif refusés : réglage inconnu.")
			return {}
		var propres: Dictionary = PANNEAUX_DEFAULTS.duplicate()
		propres.merge(panneaux, true)
		sortie[PANNEAUX_KEY] = propres
	return sortie

func load_profile(directory: String) -> bool:
	_available = false
	if not directory.is_absolute_path() or directory.begins_with("user://") or directory.begins_with("res://"):
		return _fail("Préférences indisponibles : un dossier absolu est requis. Aucun autre dossier ne sera utilisé.")
	_directory = directory.simplify_path()
	if not DirAccess.dir_exists_absolute(_directory):
		var made := DirAccess.make_dir_recursive_absolute(_directory)
		if made != OK: return _fail("Dossier des préférences inaccessible. Vérifie son emplacement et les droits d’accès.")
	if not DirAccess.dir_exists_absolute(_directory): return _fail("Dossier des préférences inaccessible : ce chemin ne désigne pas un dossier.")
	var path := _directory.path_join("interface.json")
	var candidate: Dictionary = DEFAULTS.duplicate(true)
	if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		var file := FileAccess.open(path,FileAccess.READ)
		if file == null: return _fail("Lecture des préférences impossible. Vérifie les droits d’accès ; le fichier original est conservé.")
		if file.get_length() > MAX_BYTES:
			file.close()
			return _fail("Préférences trop volumineuses : 16 Kio maximum. Le fichier original est conservé.")
		var content := file.get_as_text()
		var read_error := file.get_error(); file.close()
		if read_error != OK and read_error != ERR_FILE_EOF: return _fail("Lecture des préférences interrompue. Le fichier original est conservé.")
		var parser := JSON.new()
		if parser.parse(content) != OK: return _fail("Réglages illisibles. Le fichier original est conservé.")
		candidate = _validated(parser.data)
		if candidate.is_empty(): return false
	data = candidate
	preload("res://ui/salary_display.gd").configure(str(data.salary_period))
	preload("res://ui/notation_staff.gd").configurer(str(data.get("notation_affichage", "lettres")))
	preload("res://ui/echelle_attributs.gd").configure(str(data.get(ECHELLE_KEY, "100")))
	_available = true
	last_error = ""
	apply_audio()
	_apply_screen()
	changed.emit()
	return true

func _save(candidate: Dictionary) -> bool:
	if not _available:
		if last_error.is_empty(): last_error = "Préférences non chargées : aucun dossier de repli ne sera utilisé."
		return false
	var path := _directory.path_join("interface.json")
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file == null: return _fail("Écriture du fichier temporaire refusée. Vérifie le dossier et les droits d’accès. Les réglages précédents sont conservés.")
	file.store_string(JSON.stringify(candidate,"  ") + "\n")
	file.flush()
	var written := file.get_error(); file.close()
	if written != OK:
		DirAccess.remove_absolute(temporary)
		return _fail("Écriture des préférences interrompue. Vérifie le stockage et l’espace disponible. Les réglages précédents sont conservés.")
	# Même dossier / même volume : ne jamais supprimer l'original avant rename.
	var replacement_error := Atomic.replace_staged(temporary,path)
	if not replacement_error.is_empty():
		DirAccess.remove_absolute(temporary)
		return _fail("Enregistrement des préférences impossible : " + replacement_error + " Les réglages précédents et le fichier original sont conservés.")
	var screen_changed: bool = data.display_screen != candidate.display_screen
	data = candidate
	preload("res://ui/salary_display.gd").configure(str(data.salary_period))
	preload("res://ui/notation_staff.gd").configurer(str(data.get("notation_affichage", "lettres")))
	preload("res://ui/echelle_attributs.gd").configure(str(data.get(ECHELLE_KEY, "100")))
	last_error = ""
	apply_audio()
	if screen_changed: _apply_screen()
	changed.emit()
	return true

func set_value(key: String, value: Variant) -> bool:
	if not _available:
		return _fail(last_error if not last_error.is_empty() else "Préférences non chargées : aucun dossier de repli ne sera utilisé.")
	if key == "version" or (not DEFAULTS.has(key) and key != PANNEAUX_KEY and key != RYTHME_KEY and key != ECHELLE_KEY and key != VUE_KEY): return _fail("Préférence inconnue : « %s »." % key)
	var candidate := data.duplicate(true)
	candidate[key] = value
	var normalized := _validated(candidate)
	if normalized.is_empty(): return false
	return _save(normalized)

func reset_defaults() -> bool:
	return _save(DEFAULTS.duplicate(true))

func effective_camera() -> String:
	return "tactical" if data.reduced_motion else str(data.camera)

func apply_audio() -> void:
	var master := AudioServer.get_bus_index("Master")
	if master >= 0:
		# Respecter le mute de réception/de l'application ; ne jamais toucher à Gabi.
		AudioServer.set_bus_volume_linear(master,float(data.volume)/100.0)

func _apply_screen() -> void:
	var screen: int = data.display_screen
	# Automatique et écran débranché conservent l'écran choisi au lancement.
	if screen >= 0 and DisplayServer.get_name() != "headless" and screen < DisplayServer.get_screen_count():
		DisplayServer.window_set_current_screen(screen)
