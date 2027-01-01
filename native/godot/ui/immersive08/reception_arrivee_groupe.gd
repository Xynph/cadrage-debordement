extends RefCounted
## Réception, arrivée dans un club : les fiches du groupe (effectif, vestiaire, contrats, santé, centre, saison, accueil,
## prédécesseur). Outils et aiguillage : reception_arrivee.gd.

static func hauteur(_type: String, _d: Dictionary) -> float: return 0.0

static func dessiner(_app: Control, _bloc: Control, _type: String, _d: Dictionary, _w: float) -> bool:
	return false
