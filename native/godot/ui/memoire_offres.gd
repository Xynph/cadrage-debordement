extends RefCounted
## Conditions de la dernière offre envoyée (rôle promis, prime, clause), gardées côté écran le temps d'une négociation : un
## rechargement en pleine discussion les reprend au lieu de les effacer. Le moteur ne garde de l'offre que son salaire et sa
## durée (échanges de l'affaire, discussion de prolongation) ; rien n'est écrit dans la carrière (rejeu inchangé). Fichier
## user://offres-en-cours.json, une seule carrière à la fois (graine de création), au plus MAX entrées.
const U = preload("res://ui/management_state.gd")
const FICHIER := "user://offres-en-cours.json"
const MAX := 40

static var _memoire: Variant = null

static func _carriere(app: Control) -> String:
	var id: Variant = U.career_identity(app.model) if app != null and app.get("model") is Dictionary else null
	return "" if id == null else str(id)

static func _tout() -> Dictionary:
	if _memoire is Dictionary: return _memoire
	_memoire = {}
	if FileAccess.file_exists(FICHIER):
		var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(FICHIER))
		if lu is Dictionary: _memoire = lu
	return _memoire

## Garde `valeurs` sous `cle` pour la carrière en cours (les autres carrières sont oubliées).
static func garder(app: Control, cle: String, valeurs: Dictionary) -> void:
	var carriere := _carriere(app)
	if carriere.is_empty(): return
	var tout := _tout()
	var c: Dictionary = tout.get(carriere, {}) if tout.get(carriere) is Dictionary else {}
	c.erase(cle)
	c[cle] = valeurs
	while c.size() > MAX: c.erase(c.keys()[0])
	_memoire = {carriere: c}
	var f := FileAccess.open(FICHIER, FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(_memoire))

## Valeurs gardées sous `cle` pour la carrière en cours ({} sinon).
static func lire(app: Control, cle: String) -> Dictionary:
	var carriere := _carriere(app)
	if carriere.is_empty(): return {}
	var c: Variant = _tout().get(carriere)
	var v: Variant = (c as Dictionary).get(cle) if c is Dictionary else null
	return v if v is Dictionary else {}
