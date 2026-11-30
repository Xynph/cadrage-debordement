extends RefCounted
## Courriers OBLIGATOIRES (décision de Léo via le directeur, 30/11/2026) : tant qu'un courrier exige une action avant d'avancer,
## « Continuer » est remplacé, au même endroit et à la même taille, par un bouton ROUGE « ACTION À FAIRE » ; un clic ou Espace
## ouvre ce courrier (le plus ancien d'abord), AUCUNE avance n'est possible (Continuer, Espace, Ctrl+J, commandes d'avance) tant
## que l'action n'est pas faite ; le bouton Continuer revient dès que le courrier est traité.
##
## Une action = {"type": String, "id": String, "ouvrir": "reception" | "rendez_vous"} : `id` est l'identifiant du courrier en
## Réception ("reception") ; "rendez_vous" rouvre la scène du rendez-vous obligatoire du moteur.
##
## BRANCHER UN NOUVEAU TYPE D'ACTION OBLIGATOIRE EN UNE LIGNE : l'ajouter à `TYPES` (son identifiant) et faire rendre ses actions
## par `_trouver` (une branche `match`). Ex. conférence de presse obligatoire (invitation presse, sans accès libre) : `conference`
## ci-dessous rend [] tant que le moteur ne la signale pas ; il suffit d'y lire l'invitation en attente
## ([{"type": "conference", "id": "invitation:<id>", "ouvrir": "reception"}]).
const TYPES := ["rendez_vous", "selection", "conference"]

## Actions obligatoires en attente dans le modèle, la plus ancienne d'abord ([] = Continuer disponible).
static func en_attente(model: Dictionary) -> Array:
	var out: Array = []
	for type: String in TYPES: out.append_array(_trouver(type, model))
	return out

static func _trouver(type: String, model: Dictionary) -> Array:
	match type:
		# Rendez-vous obligatoire du club (point médical, direction) : le moteur refuse d'avancer tant qu'il n'est pas clos.
		"rendez_vous":
			var reunions: Variant = model.get("clubLife", {}).get("clubMeetings")
			var out: Array = []
			if reunions is Dictionary:
				if reunions.get("scene") is Dictionary: out.append({"type": type, "id": str(reunions.scene.get("id", "")), "ouvrir": "rendez_vous"})
				if reunions.get("queue") is Array:
					for reunion: Variant in reunions.queue:
						if reunion is Dictionary: out.append({"type": type, "id": str(reunion.get("id", "")), "ouvrir": "rendez_vous"})
			return out
		# Courrier de match de sélection du jour (carrière de sélectionneur) : le match se prépare depuis la Réception.
		"selection":
			var Immersive = load("res://ui/immersive08/shell.gd")
			var match_du_jour: Dictionary = Immersive.Selections.current_fixture(model)
			return [] if match_du_jour.is_empty() else [{"type": type, "id": "international:match-day/" + str(match_du_jour.get("id", "")), "ouvrir": "reception"}]
		# Conférence de presse obligatoire : à brancher quand le moteur la signalera (voir l'en-tête).
		"conference":
			return []
	return []

## Ouvre l'action la plus ancienne (sans rien avancer). Rend vrai quand quelque chose a été ouvert.
static func ouvrir(app: Control, model: Dictionary) -> bool:
	var actions := en_attente(model)
	if actions.is_empty(): return false
	var action: Dictionary = actions[0]
	if str(action.ouvrir) == "rendez_vous":
		var directeur: Variant = app.get("contextual_director")
		if is_instance_valid(directeur): directeur.render_if_needed()
	else:
		app._reset_reception(str(action.id))
		app._navigate("Réception", false)
	return true
