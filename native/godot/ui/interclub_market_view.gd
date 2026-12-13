extends RefCounted
## Marché entre clubs : la page est construite par immersive08/marche_entre_clubs.gd (liste à lignes, 30/11/2026). L'ancienne
## fenêtre (champs à saisir, devis « Proposer l'accord », clôture d'enchère, confirmation du pré-contrat) est retirée : l'achat
## passe par les écrans de transfert (« Faire une offre »), le pré-contrat par un clic direct dans la page.
## Restent ici les points d'entrée et la forme récente, utilisés ailleurs.
const G = preload("res://ui/carnet_skin.gd")

## Accès de l'ancien écran Recrutement générique (onglet « Travail du staff »).
static func entry(owner_app: Control, parent: Container) -> Button:
	var button := G.button("NÉGOCIER ENTRE CLUBS →", func(): open(owner_app))
	button.name = "OpenInterclubMarket"
	parent.add_child(button)
	return button

## Ouvre la page du marché ; `args` : {club_id} ou {nom} pour filtrer la liste à l'entrée.
static func open(owner_app: Control, args: Dictionary = {}) -> void:
	load("res://ui/immersive08/recruitment_pages.gd").ouvrir(owner_app, "interclub", args)

## Forme compacte du moteur (`forme` : [note × 10, semaine, id adversaire, points pour, points contre] par match) →
## {matchs: [{note, semaine, adversaire, adversaireId, scorePour, scoreContre}]} ; {} sans match noté.
static func forme_recente(person: Dictionary, noms: Dictionary) -> Dictionary:
	var source: Variant = person.get("forme")
	if not source is Array or (source as Array).is_empty(): return {}
	var matchs: Array = []
	for m: Variant in source:
		if not m is Array or (m as Array).is_empty(): continue
		var o := {"note": float(m[0]) / 10.0}
		if (m as Array).size() >= 5 and m[2] != null:
			o.semaine = m[1]
			o.adversaireId = int(m[2])
			o.adversaire = str(noms.get(int(m[2]), ""))
			o.scorePour = m[3]
			o.scoreContre = m[4]
		matchs.append(o)
	return {"matchs": matchs} if not matchs.is_empty() else {}
