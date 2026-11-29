extends RefCounted
## A4 · « Accord » : squelette enregistré (titre, bandeaux, fil, retour) ; le récapitulatif et la signature viennent à la
## vague suivante.
const T = preload("res://ui/immersive08/transfert_kit.gd")

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	T.page_vide(app, cadre, titre, courant, "Accord", 4, "accord")
