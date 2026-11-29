extends RefCounted
## A1 · « Faire une offre au club » (achat d'un joueur sous contrat) : joueur et club vendeur, valeur estimée par le staff
## (pastille), autres clubs intéressés, période des mutations, budget, cinq paliers d'indemnité cliquables (un clic = l'offre
## part, jamais de bouton Confirmer ; chaque palier porte la pastille du staff et l'accueil attendu). Maquette opt-1 écran 1.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	var player_id := str(courant.get("player_id", ""))
	var seller_id := int(float(str(courant.get("seller_id", -1))))
	var a := T.affaire(app, str(courant.get("id", "")))
	if a.is_empty() and not player_id.is_empty(): a = T.affaire_du_joueur(app, player_id)
	if not a.is_empty():
		player_id = str(a.get("playerId", player_id))
		seller_id = int(float(str(a.get("clubId", seller_id))))
	var p := T.personne(app, player_id)
	var d := T.devis_offre(app, player_id, seller_id) if not player_id.is_empty() else {}
	# Identité en attendant le devis : ce que le marché sait du joueur.
	var joueur: Dictionary = d.get("joueur", {}) if d.get("joueur") is Dictionary else {"nom": p.get("name", "—"), "poste": p.get("pos", "—"), "age": p.get("age", "—"), "contratFin": p.get("contractEnd")}
	var club: Dictionary = d.get("club", {}) if d.get("club") is Dictionary else {"id": seller_id, "nom": p.get("club", "")}
	var paliers: Array = d.get("paliers", []) if d.get("paliers") is Array else []
	var rallonge := 0
	for palier: Variant in paliers:
		var r := int(palier.get("rallonge", 0))
		if r > 0 and (rallonge == 0 or r < rallonge): rallonge = r
	var zones := T.squelette(app, cadre, titre, "Faire une offre", 1, a, joueur, player_id, club.get("id", seller_id), str(club.get("nom", "")), "Agent", rallonge)
	var corps: Rect2 = zones.corps
	var pied_gauche := 0.0
	if d.is_empty():
		var erreur := str(app.last_error)
		if not erreur.is_empty() and not app.waiting: T.pastille(cadre, corps.position.x, corps.position.y + 8, erreur, Pieces.ROUGE, "warning", "Transfert_offre_refus")
		else: T.pastille(cadre, corps.position.x, corps.position.y + 8, "Estimation du staff", Pieces.BLEU, "clock", "Transfert_offre_attente")
	else:
		_lignes(app, cadre, corps, d, club)
		_paliers(app, cadre, Rect2(corps.position.x, corps.position.y + 332, corps.size.x, 300), d, player_id, seller_id)
	var abandon: Callable = (func(): T.envoyer(app, "affaire_abandonner", {"id": str(a.get("id", ""))})) if not a.is_empty() else func(): Pages.retour(app)
	pied_gauche = T.pied(app, cadre, "offre", func(): Pages.retour(app), abandon)
	cadre.set_meta("page", {"etape": "offre", "joueur": player_id, "paliers": paliers.size(), "pied": pied_gauche})

## Club vendeur, valeur du joueur, autres clubs intéressés, mutations.
static func _lignes(app: Control, cadre: Control, corps: Rect2, d: Dictionary, club: Dictionary) -> void:
	var fond := D.rect(cadre, Rect2(corps.position.x, corps.position.y, corps.size.x, 316), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_offre_lignes"
	var rangees := [["shield", "Club vendeur"], ["money", "Valeur du joueur"], ["people", "Autres clubs intéressés"], ["calendar", "Mutations"]]
	for i in rangees.size():
		var y := 8.0 + i * 76.0
		if i > 0: D.line(fond, Vector2(20, y), Vector2(corps.size.x - 20, y), Charte.FILET)
		var icone := C.icon(rangees[i][0], 22, Charte.IVOIRE_3)
		fond.add_child(icone)
		D.place(icone, Rect2(24, y + 27, 22, 22))
		T.legende(fond, 60, y + 44, rangees[i][1], 300)
	# Club vendeur : écusson, nom (fiche du club), classement.
	var vendeur := 8.0
	var x := 380.0
	x += T.club(app, fond, x, vendeur + 14, club.get("id"), str(club.get("nom", "—")), 48, 26, "Transfert_offre_vendeur") + 18
	var rang: Dictionary = T.classement(app, club.get("id"))
	if not rang.is_empty():
		var largeur := T.pastille(fond, x, vendeur + 21, "%de" % int(rang.rang) if int(rang.rang) > 1 else "1er", Pieces.BLEU, "trophy", "Transfert_offre_classement")
		x += largeur + 10
		T.pastille(fond, x, vendeur + 21, "%d pts" % int(rang.points), Charte.IVOIRE_2, "", "Transfert_offre_points")
	# Valeur : estimation du staff en pastille (jamais le prix).
	var valeur: Dictionary = d.get("valeur", {}) if d.get("valeur") is Dictionary else {}
	T.texte(fond, 380, 8 + 76 + 44, "Staff", Charte.IVOIRE_2, 19)
	T.pastille_valeur(fond, 450, 8 + 76 + 21, str(valeur.get("pastille", "")), "Transfert_offre_valeur")
	# Autres clubs intéressés.
	var rivaux: Array = d.get("rivaux", []) if d.get("rivaux") is Array else []
	var gauche := 380.0
	var y_rivaux := 8.0 + 2 * 76.0
	if rivaux.is_empty(): T.pastille(fond, gauche, y_rivaux + 21, "Aucun", Charte.IVOIRE_3, "", "Transfert_offre_rivaux_aucun")
	for rival: Variant in rivaux:
		gauche += T.club(app, fond, gauche, y_rivaux + 18, rival.get("clubId"), str(rival.get("club", "")), 40, 21, "Transfert_offre_rival_%s" % str(rival.get("clubId", ""))) + 26
	# Mutations : période et arrivée.
	var periode: Dictionary = d.get("periode", {}) if d.get("periode") is Dictionary else {}
	T.pastilles_periode(fond, 380, 8 + 3 * 76 + 21, periode, "Transfert_offre_periode")

## Cinq paliers d'indemnité : un clic sur un palier envoie l'offre.
static func _paliers(app: Control, cadre: Control, zone: Rect2, d: Dictionary, player_id: String, seller_id: int) -> void:
	var fond := D.rect(cadre, zone, Charte.BANDEAU_ENTETE, Charte.RAYON_CARTE)
	fond.name = "Transfert_offre_paliers"
	Kit.titre(fond, 24, 42, "Indemnité proposée", 24, 520)
	var prop: Dictionary = d.get("propositions", {"n": 0, "max": 3}) if d.get("propositions") is Dictionary else {"n": 0, "max": 3}
	T.propositions(fond, zone.size.x - 220, 12, int(prop.get("n", 0)), int(prop.get("max", 3)))
	var paliers: Array = d.get("paliers", [])
	var ecart := 16.0
	var largeur := (zone.size.x - 32.0 - ecart * float(paliers.size() - 1)) / float(maxi(1, paliers.size()))
	for i in paliers.size():
		var palier: Dictionary = paliers[i]
		var frais := int(palier.get("fee", 0))
		var action := func(): T.envoyer(app, "affaire_offre", {"playerId": player_id, "sellerId": seller_id, "fee": frais})
		var carte := T.carte_palier(fond, Rect2(16 + i * (largeur + ecart), 68, largeur, 216), T.argent(frais), "Transfert_offre_palier_%d" % i, str(palier.get("indemnite", "")), str(palier.get("accueil", "")), action, bool(palier.get("horsBudget", false)))
		carte.set_meta("fee", frais)
