extends RefCounted
## Qui mène le prochain match : « moi » (défaut) ou « staff » (choix de Léo du 10/12/2026). Gardé dans
## `choix-match.json` du dossier des données, à côté des réglages : ni la sauvegarde de la carrière ni le moteur n'en
## dépendent. Rien n'est simulé d'avance : le choix n'agit qu'au bouton de l'avant-match, et il ne vaut que pour la
## rencontre où il a été fait. Fichier absent ou illisible : « moi ».
const Memoire = preload("res://ui/immersive08/reception_memoire.gd")
const Atomic = preload("res://atomic_file.gd")
const FICHIER := "choix-match.json"
const VERSION := 1
const META := "choix_match"

static func qui(app: Control) -> String:
	var rencontre := _rencontre(app.model)
	return "staff" if not rencontre.is_empty() and str(_memoire(app).carrieres.get(_carriere(app.model), "")) == rencontre else "moi"

static func choisir(app: Control, qui_mene: String) -> void:
	var rencontre := _rencontre(app.model)
	if rencontre.is_empty(): return
	var memoire := _memoire(app)
	if qui_mene == "staff": memoire.carrieres[_carriere(app.model)] = rencontre
	else: memoire.carrieres.erase(_carriere(app.model))
	_ecrire(memoire)

static func _carriere(model: Dictionary) -> String:
	var club: Dictionary = model.get("club") if model.get("club") is Dictionary else {}
	return "%s:%s" % [Memoire.cle_carriere(model), str(club.get("id", ""))]

static func _rencontre(model: Dictionary) -> String:
	var next: Variant = model.get("next")
	if not next is Dictionary or next.is_empty(): return ""
	return "|".join([next.get("id", ""), next.get("date", ""), next.get("home", {}).get("id", ""), next.get("away", {}).get("id", "")].map(func(v: Variant): return str(v)))

## {dossier, carrieres} : lu une fois par dossier, gardé sur l'application.
static func _memoire(app: Control) -> Dictionary:
	var dossier := str(app.model.get("meta", {}).get("dataDir", ""))
	if app.has_meta(META) and app.get_meta(META).dossier == dossier: return app.get_meta(META)
	var memoire := {"dossier": dossier, "carrieres": {}}
	var chemin := dossier.path_join(FICHIER)
	if not dossier.is_empty() and FileAccess.file_exists(chemin):
		var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		if lu is Dictionary and int(lu.get("version", 0)) == VERSION and lu.get("carrieres") is Dictionary: memoire.carrieres = lu.carrieres
	app.set_meta(META, memoire)
	return memoire

## Fichier temporaire puis remplacement ; écriture refusée : le choix reste valable jusqu'à la fermeture du jeu.
static func _ecrire(memoire: Dictionary) -> void:
	if str(memoire.dossier).is_empty(): return
	var chemin := str(memoire.dossier).path_join(FICHIER)
	var sortie := FileAccess.open(chemin + ".tmp", FileAccess.WRITE)
	if sortie == null: return
	sortie.store_string(JSON.stringify({"version": VERSION, "carrieres": memoire.carrieres}))
	sortie.close()
	var erreur := Atomic.replace_staged(chemin + ".tmp", chemin)
	if not erreur.is_empty():
		DirAccess.remove_absolute(chemin + ".tmp")
		push_warning("Choix « qui mène le match » non enregistré : " + erreur)
