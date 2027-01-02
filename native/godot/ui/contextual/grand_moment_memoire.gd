extends RefCounted
## Grands moments (titre, montée, finale) : lequel jouer maintenant, et lesquels l'ont déjà été. `model.grandsMoments` vient du
## moteur (native/engine/grands-moments.cjs). Un moment se joue une seule fois, le jour où il arrive ; noté une fois l'écran souvenir atteint (jeu fermé avant : il revient), dans la mémoire
## d'affichage du profil (reception_memoire.gd), hors sauvegarde et journal. Carrière sans graine : rangée à part, par mode et club.
## Mémoire coupée : noté pour la session, et seuls les moments des derniers jours se jouent.
const Memoire = preload("res://ui/immersive08/reception_memoire.gd")
const Entree = preload("res://ui/entree_page.gd")
const Saison = preload("res://ui/season_label.gd")
## Suites et captures lancées avec --script : aucune scène d'elle-même, sauf demande.
static var forcer := false
const JOURS_SANS_MEMOIRE := 3

static func jouable() -> bool:
	return forcer or not Entree.sous_script() and OS.get_environment("CD_GODOT_QA_CAPTURES").is_empty()

static func _liste(app: Control, cle: String) -> Array:
	var g: Variant = app.model.get("grandsMoments")
	return g.get(cle, []) if g is Dictionary and g.get(cle) is Array else []

static func _aujourd_hui(app: Control) -> String:
	return str(app.model.get("meta", {}).get("calendarToday", "")).left(10)

static func _vus(app: Control) -> Dictionary:
	var carriere: Dictionary = Memoire._carriere(app)
	if carriere.is_empty():
		var memoire: Dictionary = Memoire._memoire(app)
		if not memoire.is_empty():
			var donnees: Dictionary = memoire.donnees
			if not donnees.get("moments_sans_graine") is Dictionary: donnees.moments_sans_graine = {}
			var club := "%s:%s" % [str(app.model.get("meta", {}).get("mode", "")), str(app.model.club.get("id", ""))]
			if not donnees.moments_sans_graine.get(club) is Dictionary: donnees.moments_sans_graine[club] = {}
			return donnees.moments_sans_graine[club]
		if not app.has_meta("grands_moments_vus"): app.set_meta("grands_moments_vus", {})
		return app.get_meta("grands_moments_vus")
	if not carriere.get("moments") is Dictionary: carriere.moments = {}
	return carriere.moments

## Le moment à jouer maintenant, {} sinon. Une sauvegarde plus ancienne rechargée oublie ce qui n'a pas encore eu lieu : la date
## est passée devant nous, ou le moment vu aujourd'hui n'existe plus (le match est à rejouer).
static func attend(app: Control) -> Dictionary:
	if app == null or not jouable() or not app.model.get("club") is Dictionary: return {}
	var vus := _vus(app)
	var jour := _aujourd_hui(app)
	var actuels := _liste(app, "actuels").filter(func(f: Variant) -> bool: return f is Dictionary)
	var cles := actuels.map(func(f: Dictionary) -> String: return str(f.get("cle", "")))
	for cle: String in vus.keys():
		if str(vus[cle]) > jour or str(vus[cle]) == jour and not cle in cles: vus.erase(cle)
	var sans_memoire: bool = Memoire._memoire(app).is_empty()
	for fiche: Dictionary in actuels:
		if not vus.has(str(fiche.get("cle", ""))) and not (sans_memoire and _ancien(str(fiche.get("date", "")), jour)): return fiche
	return {}

static func _ancien(date: String, jour: String) -> bool:
	if date.length() != 10 or jour.length() != 10: return false
	return Time.get_unix_time_from_datetime_string(jour) - Time.get_unix_time_from_datetime_string(date) > JOURS_SANS_MEMOIRE * 86400

static func noter(app: Control, fiche: Dictionary) -> void:
	_vus(app)[str(fiche.get("cle", ""))] = _aujourd_hui(app)
	Memoire._ecrire(Memoire._memoire(app))

## Finales perdues à revoir, sous la forme d'une ligne de Club › Histoire › Souvenirs.
static func finales_perdues(app: Control) -> Array:
	var lignes: Array = []
	for fiche: Variant in _liste(app, "passes"):
		if not fiche is Dictionary or str(fiche.get("genre", "")) != "finale_perdue": continue
		var saison := int(fiche.get("saison", 1))
		var date := str(fiche.get("date", ""))
		lignes.append({"saison": saison, "date": date if date.length() == 10 else "%d-06-01" % (Saison.start_year + saison), "sans_jour": date.length() != 10, "genre": "finale",
			"libelle": "Finale perdue · " + nom_competition(app, fiche.get("competition")), "adversaire": fiche.get("adversaire"), "pour": fiche.get("pour"), "contre": fiche.get("contre"), "joueur": null, "fiche": fiche})
	return lignes

## Nom d'une compétition tel que le jeu l'écrit ailleurs.
static func nom_competition(app: Control, c: Variant) -> String:
	if not c is Dictionary: return ""
	for l: Variant in app.model.get("leagues", []):
		if l is Dictionary and str(l.get("id", "")) == str(c.get("id", "")): return str(l.get("name", ""))
	return str(c.get("nom", ""))

## La fiche d'un beau moment de la mémoire du club (ligne de Club › Histoire › Souvenirs), {} si ce n'est ni un titre ni une montée.
static func souvenir(app: Control, ligne: Dictionary) -> Dictionary:
	if ligne.get("fiche") is Dictionary: return ligne.fiche
	if not str(ligne.get("genre", "")) in ["titre", "montee"]: return {}
	for fiche: Variant in _liste(app, "passes"):
		if not fiche is Dictionary or not fiche.get("souvenir") is Dictionary: continue
		var s: Dictionary = fiche.souvenir
		if str(s.get("genre", "")) == str(ligne.genre) and str(s.get("date", "")) == str(ligne.get("date", "")): return fiche
	return {}
