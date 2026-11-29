extends RefCounted
## V1 · « Offre reçue » (vente d'un de nos joueurs) : squelette enregistré (titre, bandeaux, fil, retour) ; le contenu
## (montant, ce qui revient au budget, effectif après, accepter / demander plus / refuser) vient à la vague suivante.
const T = preload("res://ui/immersive08/transfert_kit.gd")

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	T.page_vide(app, cadre, titre, courant, "Offre reçue", 1, "vente", T.ETAPES_VENTE)
