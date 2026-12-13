extends RefCounted
## « Déléguer le match » avant le coup d'envoi : règles de la sous-page (immersive08/avant_match_pages.gd), qui a remplacé
## l'ancienne fenêtre de confirmation. La composition suit le réglage de la feuille de match.
## En historique, elle suit le choix de délégation propre au match (decisions.delegation.matchLineup).
## Feuille incomplète (pilier de remplacement manquant...) : la page propose « Appeler un espoir : nom, âge, poste,
## note » (choix par défaut : le meilleur jeune du centre apte au poste, prêté pour ce match) ou « Jouer à 22 » quand la
## règle le permet (division fédérale) : begin_match { espoirs } ou { reducedBench }.
## Commandes : begin_match { delegated: true, composition } puis delegate (chaînées par app.queued_action).
const Feuille = preload("res://ui/feuille_match.gd")

## Prend le réglage de la carrière, ou le choix propre au match pour une ancienne sauvegarde.
static func composition_confiee(model: Dictionary) -> bool:
	var mode := str(model.get("meta", {}).get("feuilleMode", "historique"))
	if mode != "historique": return mode == "staff"
	var delegation: Variant = model.get("decisions", {}).get("delegation") if model.get("decisions") is Dictionary else null
	return not (delegation is Dictionary and delegation.get("matchLineup", true) == false)

## Le coup d'envoi puis la délégation du match : la seconde commande part dès la réponse de la première.
static func valider(app: Control, payload: Dictionary) -> void:
	if app.waiting or not app._live().is_empty() or not app.model.get("next") is Dictionary: return
	if Feuille.incomplete(app.model.get("meta", {})): return
	app.management_ui["avant_page"] = ""
	if app._command("begin_match", payload):
		app.queued_action = {"command": "delegate", "payload": {}, "target_route": ""}
