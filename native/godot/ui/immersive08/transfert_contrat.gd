extends RefCounted
## A3 · « Contrat avec l'agent » : squelette enregistré (titre, bandeaux, fil, retour) ; le contenu (demande de l'agent,
## durées, paliers de salaire, réaction en trois mots, masse salariale) vient à la vague suivante.
const T = preload("res://ui/immersive08/transfert_kit.gd")

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	T.page_vide(app, cadre, titre, courant, "Contrat avec l’agent", 3, "contrat")
