extends RefCounted
## « Comme la semaine dernière » : un clic reprend la feuille et l'entraînement de la semaine passée (moteur :
## clubLife.memeSemaine et commande meme_semaine, native/engine/meme-semaine.cjs). Aucun état ici : l'écran qui pose le bouton
## demande seulement s'il est là (`visible`) et s'il agit (`possible`). Carrière sans historique (premier tour) : pas de bouton.
const LIBELLE := "Comme la semaine dernière"
const ICONE := "renew"
const ID := "MemeSemaine"

static func donnees(app: Control) -> Dictionary:
	var vie: Variant = app.model.get("clubLife", {})
	var d: Variant = vie.get("memeSemaine") if vie is Dictionary else null
	return d if d is Dictionary else {}

## Le moteur connaît une semaine passée à reprendre (jamais au premier tour, ni hors carrière Monde).
static func visible(app: Control) -> bool:
	var d := donnees(app)
	return not d.is_empty() and d.get("raison") != "aucune"

## Reprise possible maintenant : pas pendant un match, ni avant la saison, ni après.
static func possible(app: Control) -> bool:
	return visible(app) and bool(donnees(app).get("disponible", false)) and app._live().is_empty()

static func agir(app: Control) -> void:
	if possible(app): app._command("meme_semaine")
