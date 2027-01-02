extends RefCounted
## Le tout premier match d'une carrière (02/01/2027) : il s'ouvre en « Grand terrain » tant que le manager n'a choisi
## aucune vue (un choix enregistré passe toujours devant), et le choix se garde au soir du match (premier_soir.gd).
## Posé à la création par l'écran (entry_screens.gd) dans le profil du guide : les carrières en cours n'y voient rien.
## Affichage seulement : rien ne part vers le moteur.

const CLE := "premier_match"
const VUE := "vue_direct"

static func _profil(app: Object) -> Object:
	var coach: Variant = app.get("coach") if app != null else null
	return coach.profile if coach is Object and is_instance_valid(coach) and coach.get("profile") != null else null

## Nouvelle carrière créée à l'écran : son premier match se montre en grand si aucune vue n'a encore été choisie.
static func armer(app: Object) -> void:
	var profil := _profil(app)
	if profil == null: return
	profil.data[CLE] = true
	profil.save_profile(profil.data)

## Aucun match du club, amical compris, avant aujourd'hui cette saison.
static func premier_de_la_saison(model: Dictionary, officiels_seuls := false) -> bool:
	var jour := str(model.get("meta", {}).get("calendarToday", ""))
	for liste: String in (["calendar"] if officiels_seuls else ["calendar", "amicaux"]):
		var matchs: Variant = model.get(liste)
		if not matchs is Array: continue
		for m: Variant in matchs:
			if m is Dictionary and bool(m.get("played", false)) and str(m.get("date", "")) != jour: return false
	return true

static func en_attente(app: Object) -> bool:
	var profil := _profil(app)
	if profil == null or not bool(profil.data.get(CLE, false)): return false
	var modele: Variant = app.get("model")
	return modele is Dictionary and int(modele.get("meta", {}).get("season", 1)) <= 1 and premier_de_la_saison(modele)

## Vue du direct : le choix enregistré, sinon le grand terrain au tout premier match, sinon la vue ordinaire.
static func grand_terrain(app: Object, reglages: Variant) -> bool:
	if reglages != null and reglages.data.has(VUE): return str(reglages.data[VUE]) == "terrain"
	return en_attente(app)
