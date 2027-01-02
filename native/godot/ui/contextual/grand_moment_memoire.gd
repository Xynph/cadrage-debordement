extends RefCounted
## Grands moments (titre, montée, finale) : lequel jouer maintenant, et lesquels l'ont déjà été. `model.grandsMoments` vient du
## moteur (native/engine/grands-moments.cjs). Un moment se joue une seule fois, le jour où il arrive ; noté dans la mémoire
## d'affichage du profil (reception_memoire.gd), hors sauvegarde et journal. Mémoire coupée : noté pour la session.
const Memoire = preload("res://ui/immersive08/reception_memoire.gd")
const Entree = preload("res://ui/entree_page.gd")
## Au-delà, un moment retrouvé en ouvrant une vieille carrière ne se joue plus tout seul.
const FRAICHEUR_JOURS := 21

## Suites et captures lancées avec --script : aucune scène d'elle-même, sauf demande.
static var forcer := false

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
		if not app.has_meta("grands_moments_vus"): app.set_meta("grands_moments_vus", {})
		return app.get_meta("grands_moments_vus")
	if not carriere.get("moments") is Dictionary: carriere.moments = {}
	return carriere.moments

static func _jours(a: String, b: String) -> int:
	if a.length() < 10 or b.length() < 10: return 9999
	return int((Time.get_unix_time_from_datetime_string(b.left(10)) - Time.get_unix_time_from_datetime_string(a.left(10))) / 86400)

static func _frais(app: Control, fiche: Dictionary) -> bool:
	var jour := _aujourd_hui(app)
	# Montée constatée au passage de saison : tout le premier mois de la nouvelle saison.
	if int(fiche.get("saison", 0)) < int(app.model.get("meta", {}).get("season", 0)): return jour.substr(5, 2) == "07"
	return _jours(str(fiche.get("date", "")), jour) <= FRAICHEUR_JOURS

## Le moment à jouer maintenant, {} sinon. Vu un jour qui n'a pas encore eu lieu (sauvegarde plus ancienne rechargée) : à rejouer.
static func attend(app: Control) -> Dictionary:
	if app == null or not jouable(): return {}
	for fiche: Variant in _liste(app, "actuels"):
		if not fiche is Dictionary or not _frais(app, fiche): continue
		var vus := _vus(app)
		var cle := str(fiche.get("cle", ""))
		if not vus.has(cle) or str(vus[cle]) > _aujourd_hui(app): return fiche
	return {}

static func noter(app: Control, fiche: Dictionary) -> void:
	_vus(app)[str(fiche.get("cle", ""))] = _aujourd_hui(app)
	Memoire._ecrire(Memoire._memoire(app))

## La fiche d'un beau moment de la mémoire du club (ligne de Club › Histoire › Souvenirs), {} si ce n'est ni un titre ni une montée.
static func souvenir(app: Control, ligne: Dictionary) -> Dictionary:
	if not str(ligne.get("genre", "")) in ["titre", "montee"]: return {}
	for fiche: Variant in _liste(app, "passes"):
		if not fiche is Dictionary or not fiche.get("souvenir") is Dictionary: continue
		var s: Dictionary = fiche.souvenir
		if str(s.get("genre", "")) == str(ligne.genre) and str(s.get("date", "")) == str(ligne.get("date", "")): return fiche
	return {}
