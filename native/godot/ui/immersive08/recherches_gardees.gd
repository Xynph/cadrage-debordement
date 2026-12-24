extends RefCounted
## Recherches gardées : filtres et tri, rappelés d'un clic, supprimés d'un clic. Trois familles, chacune dans son fichier du
## profil, commun aux carrières (la sauvegarde et le rejeu n'en dépendent pas) : le Recrutement (`recherches-recrutement.json`,
## famille par défaut), les listes de l'Effectif (`recherches-effectif.json`) et les Statistiques (`recherches-statistiques.json`).
## Absent, illisible ou abîmé : aucune recherche gardée. Écrit seulement sur un clic. Rangée de pastilles : gardees_rangee.gd.
const Listes = preload("res://ui/immersive08/listes_joueurs.gd")
const FICHIER := "recherches-recrutement.json"
const VERSION := 1
const MAX := 8
const META := "recherches_gardees"
const EFFECTIF := "effectif"
const STATS := "stats"
## Fichier du profil et mémoire de l'application, par famille ; les critères de l'Effectif et des Statistiques sont les
## clés de leur état de lecture, avec leur valeur « rien de choisi ».
const FAMILLES := {
	"": {"fichier": FICHIER, "meta": META},
	EFFECTIF: {"fichier": "recherches-effectif.json", "meta": "recherches_gardees_effectif",
		"criteres": {"search": "", "family": "Tous", "position": "Tous", "poste_groupe": "", "available": "Tous", "contract": "Tous", "sort": "Poste", "descending": false}},
	STATS: {"fichier": "recherches-statistiques.json", "meta": "recherches_gardees_stats", "max": 4,
		"criteres": {"stats_vue": "joueurs", "stats_colonnes": ["points", "essais", "plaquages"], "stats_paire": 0, "stats_tri": "points"}},
}
## Critères d'une recherche et leur valeur « rien de choisi ».
const CRITERES := {"search": "", "source": "", "position": "Tous", "poste_groupe": "", "age_filter": "Tous", "budget_filter": "Toutes",
	"available": "Tous", "observation": "Toutes", "releve_origine": "Toutes", "releve_besoins": "Tous", "releve_suivis": "Tous",
	"sort": "Poste", "descending": false}
const TRIS := {"Prime": "Prime à la signature", "Avis": "Observation"}

## Critères lus dans l'état du Recrutement (ou dans le fichier), complétés et ramenés à ce que la source sait filtrer.
static func criteres(etat: Dictionary, famille: String = "") -> Dictionary:
	if not famille.is_empty(): return _criteres_liste(etat, famille)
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

## Nombre de recherches gardées au plus : huit, quatre aux Statistiques (une seule rangée, à côté des sous-onglets).
static func maximum(famille: String = "") -> int:
	return int(FAMILLES[famille].get("max", MAX))

## Effectif et Statistiques : chaque critère ramené à son type ; ce que la vue ne montre pas est remis à « rien de choisi ».
static func _criteres_liste(etat: Dictionary, famille: String) -> Dictionary:
	var modele: Dictionary = FAMILLES[famille].criteres
	var c := {}
	for cle: String in modele:
		var valeur: Variant = etat.get(cle, modele[cle])
		# Le fichier JSON rend les entiers en flottants.
		if modele[cle] is int and valeur is float and valeur == floorf(valeur): valeur = int(valeur)
		if typeof(valeur) != typeof(modele[cle]): valeur = modele[cle]
		c[cle] = valeur.duplicate() if valeur is Array else valeur
	if famille == EFFECTIF:
		c.search = str(c.search).strip_edges().left(60)
		if c.sort == "Note au poste": c.sort = modele.sort
	else:
		if not str(c.stats_vue) in ["joueurs", "clubs", "saison"]: c.stats_vue = modele.stats_vue
		if c.stats_colonnes.size() != 3 or c.stats_vue != "joueurs": c.stats_colonnes = modele.stats_colonnes.duplicate()
		if c.stats_vue != "clubs": c.stats_paire = modele.stats_paire
		if c.stats_vue != "saison": c.stats_tri = modele.stats_tri
	return c

static func vierge(c: Dictionary, famille: String = "") -> bool:
	return c == (CRITERES if famille.is_empty() else FAMILLES[famille].criteres)

static func liste(app: Control, famille: String = "") -> Array:
	var cle_meta := str(FAMILLES[famille].meta)
	if app.has_meta(cle_meta): return app.get_meta(cle_meta)
	var recherches: Array = []
	var chemin := _chemin(app, famille)
	if not chemin.is_empty() and FileAccess.file_exists(chemin):
		var lecture := JSON.new()
		if lecture.parse(FileAccess.get_file_as_string(chemin)) == OK and lecture.data is Dictionary and int(lecture.data.get("version", 0)) == VERSION and lecture.data.get("recherches") is Array:
			for lue: Variant in lecture.data.recherches:
				if not lue is Dictionary: continue
				var c := criteres(lue, famille)
				if not vierge(c, famille) and not recherches.has(c) and recherches.size() < maximum(famille): recherches.append(c)
	app.set_meta(cle_meta, recherches)
	return recherches

static func garder(app: Control, etat: Dictionary, famille: String = "") -> void:
	var recherches := liste(app, famille)
	var c := criteres(etat, famille)
	if vierge(c, famille) or recherches.has(c) or recherches.size() >= maximum(famille): return
	recherches.append(c)
	_ecrire(app, recherches, famille)

static func supprimer(app: Control, index: int, famille: String = "") -> void:
	var recherches := liste(app, famille)
	if index < 0 or index >= recherches.size(): return
	recherches.remove_at(index)
	_ecrire(app, recherches, famille)

## Rappel : onglet « Recherche », filtres et tri de la recherche gardée (les autres réglages de lecture sont conservés).
## Effectif : même onglet, liste du début. Statistiques : première page. Les miroirs de l'application
## (`roster_filter`, `roster_sort`) sont remis par l'écran qui rappelle.
static func appliquer(etat: Dictionary, c: Dictionary, famille: String = "") -> void:
	etat.merge(criteres(c, famille), true)
	if famille == EFFECTIF:
		etat.merge({"scroll": 0, "caret": 0, "selection_from": -1, "selection_to": -1}, true)
	elif famille == STATS:
		etat.merge({"stats_page": 0}, true)
	else:
		etat.merge({"immersive_tab": 1, "followed": false, "navigation_id": "", "position_libre": true, "page": 0, "scroll": 0,
			"caret": 0, "selection_from": -1, "selection_to": -1}, true)

## Mots d'une recherche : ce qui est filtré, puis le tri (▼ décroissant, ▲ croissant).
static func libelle(c: Dictionary, famille: String = "", court: bool = false) -> String:
	if famille == EFFECTIF: return _libelle_effectif(c)
	if famille == STATS: return _libelle_stats(c, court)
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

static func _libelle_effectif(c: Dictionary) -> String:
	var modele: Dictionary = FAMILLES[EFFECTIF].criteres
	var mots: Array[String] = []
	if not str(c.search).is_empty(): mots.append("« %s »" % c.search)
	if c.position != "Tous": mots.append(str(c.position))
	for groupe: Array in Listes.GROUPES:
		if str(groupe[0]) == str(c.poste_groupe): mots.append(str(groupe[1]))
	for cle: String in ["family", "available", "contract"]:
		if c[cle] != modele[cle]: mots.append(str(c[cle]))
	if c.sort != modele.sort or c.descending != modele.descending:
		mots.append(("▼ " if c.descending else "▲ ") + str(c.sort))
	return " · ".join(mots)

## Statistiques : la vue, puis ce qu'elle montre (famille de classements, paire d'axes, tri de la liste).
static func _libelle_stats(c: Dictionary, court: bool = false) -> String:
	var stats = load("res://ui/immersive08/competition_statistiques.gd")
	var mots: Array[String] = []
	for v: Array in stats.VUES:
		if v[0] == c.stats_vue and not court: mots.append(str(v[1]))
	if c.stats_vue == "joueurs":
		var nom := ""
		for f: Array in stats.FAMILLES:
			if f[2] == c.stats_colonnes: nom = str(f[1])
		if nom.is_empty():
			var noms: Array[String] = []
			for cle: String in c.stats_colonnes:
				for j: Array in stats.JOUEUR:
					if j[0] == cle: noms.append(str(j[1]))
			nom = ", ".join(noms)
		mots.append(nom)
	elif c.stats_vue == "clubs":
		mots.append(str(stats.PAIRES[clampi(int(c.stats_paire), 0, stats.PAIRES.size() - 1)][0]))
	else:
		for j: Array in stats.JOUEUR:
			if j[0] == c.stats_tri: mots.append(str(j[1]))
	return " · ".join(mots)

static func _chemin(app: Control, famille: String = "") -> String:
	var dossier := str(app.call("_profile_path")) if app.has_method("_profile_path") else ""
	return "" if dossier.is_empty() else dossier.path_join(str(FAMILLES[famille].fichier))

## Fichier temporaire puis remplacement.
static func _ecrire(app: Control, recherches: Array, famille: String = "") -> void:
	var chemin := _chemin(app, famille)
	if chemin.is_empty(): return
	var sortie := FileAccess.open(chemin + ".tmp", FileAccess.WRITE)
	if sortie == null: return
	sortie.store_string(JSON.stringify({"version": VERSION, "recherches": recherches}))
	sortie.close()
	DirAccess.rename_absolute(chemin + ".tmp", chemin)
