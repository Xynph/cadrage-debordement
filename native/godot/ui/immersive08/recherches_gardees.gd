extends RefCounted
## Recherches de recrues gardées (Recrutement) : filtres et tri, rappelés d'un clic, supprimés d'un clic. Fichier à part du
## profil, `recherches-recrutement.json`, commun aux carrières : la sauvegarde et le rejeu n'en dépendent pas. Absent,
## illisible ou abîmé : aucune recherche gardée. Écrit seulement sur un clic.
const Listes = preload("res://ui/immersive08/listes_joueurs.gd")
const FICHIER := "recherches-recrutement.json"
const VERSION := 1
const MAX := 8
const META := "recherches_gardees"
## Critères d'une recherche et leur valeur « rien de choisi ».
const CRITERES := {"search": "", "source": "", "position": "Tous", "poste_groupe": "", "age_filter": "Tous", "budget_filter": "Toutes",
	"available": "Tous", "observation": "Toutes", "releve_origine": "Toutes", "releve_besoins": "Tous", "releve_suivis": "Tous",
	"sort": "Poste", "descending": false}
const TRIS := {"Prime": "Indemnité", "Avis": "Observation"}

## Critères lus dans l'état du Recrutement (ou dans le fichier), complétés et ramenés à ce que la source sait filtrer.
static func criteres(etat: Dictionary) -> Dictionary:
	var c := {}
	for cle: String in CRITERES:
		var valeur: Variant = etat.get(cle, CRITERES[cle])
		if typeof(valeur) != typeof(CRITERES[cle]): valeur = CRITERES[cle]
		c[cle] = valeur
	c.search = str(c.search).strip_edges().left(60)
	if c.source == "releve": c.budget_filter = CRITERES.budget_filter
	else:
		c.source = ""
		for cle: String in ["releve_origine", "releve_besoins", "releve_suivis"]: c[cle] = CRITERES[cle]
	return c

static func vierge(c: Dictionary) -> bool:
	return c == CRITERES

static func liste(app: Control) -> Array:
	if app.has_meta(META): return app.get_meta(META)
	var recherches: Array = []
	var chemin := _chemin(app)
	if not chemin.is_empty() and FileAccess.file_exists(chemin):
		var lecture := JSON.new()
		if lecture.parse(FileAccess.get_file_as_string(chemin)) == OK and lecture.data is Dictionary and int(lecture.data.get("version", 0)) == VERSION and lecture.data.get("recherches") is Array:
			for lue: Variant in lecture.data.recherches:
				if not lue is Dictionary: continue
				var c := criteres(lue)
				if not vierge(c) and not recherches.has(c) and recherches.size() < MAX: recherches.append(c)
	app.set_meta(META, recherches)
	return recherches

static func garder(app: Control, etat: Dictionary) -> void:
	var recherches := liste(app)
	var c := criteres(etat)
	if vierge(c) or recherches.has(c) or recherches.size() >= MAX: return
	recherches.append(c)
	_ecrire(app, recherches)

static func supprimer(app: Control, index: int) -> void:
	var recherches := liste(app)
	if index < 0 or index >= recherches.size(): return
	recherches.remove_at(index)
	_ecrire(app, recherches)

## Rappel : onglet « Recherche », filtres et tri de la recherche gardée (les autres réglages de lecture sont conservés).
static func appliquer(etat: Dictionary, c: Dictionary) -> void:
	etat.merge(criteres(c), true)
	etat.merge({"immersive_tab": 1, "followed": false, "navigation_id": "", "position_libre": true, "page": 0, "scroll": 0,
		"caret": 0, "selection_from": -1, "selection_to": -1}, true)

## Mots d'une recherche : ce qui est filtré, puis le tri (▼ décroissant, ▲ croissant).
static func libelle(c: Dictionary) -> String:
	var mots: Array[String] = []
	if not str(c.search).is_empty(): mots.append("« %s »" % c.search)
	if c.source == "releve": mots.append("Relève")
	if c.position != "Tous": mots.append(str(c.position))
	for groupe: Array in Listes.GROUPES:
		if str(groupe[0]) == str(c.poste_groupe): mots.append(str(groupe[1]))
	for cle: String in ["age_filter", "budget_filter", "available", "observation", "releve_origine"]:
		if c[cle] != CRITERES[cle]: mots.append("Bloqués" if c[cle] == "Indisponibles" else str(c[cle]))
	if c.releve_besoins != CRITERES.releve_besoins: mots.append("Besoins")
	if c.releve_suivis != CRITERES.releve_suivis: mots.append("Suivis")
	if c.sort != CRITERES.sort or c.descending != CRITERES.descending:
		mots.append(("▼ " if c.descending else "▲ ") + str(TRIS.get(c.sort, c.sort)))
	return " · ".join(mots)

static func _chemin(app: Control) -> String:
	var dossier := str(app.call("_profile_path")) if app.has_method("_profile_path") else ""
	return "" if dossier.is_empty() else dossier.path_join(FICHIER)

## Fichier temporaire puis remplacement.
static func _ecrire(app: Control, recherches: Array) -> void:
	var chemin := _chemin(app)
	if chemin.is_empty(): return
	var sortie := FileAccess.open(chemin + ".tmp", FileAccess.WRITE)
	if sortie == null: return
	sortie.store_string(JSON.stringify({"version": VERSION, "recherches": recherches}))
	sortie.close()
	DirAccess.rename_absolute(chemin + ".tmp", chemin)
