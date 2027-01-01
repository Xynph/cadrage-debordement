extends RefCounted
## A2 · « Réponse du club » : le club contre-propose (« demande au moins X » : exact, c'est lui qui le dit), écart avec notre
## offre en ▲/▼ coloré, historique = le fil des échanges à gauche. Boutons : Accepter sa demande (étape suivante), Revoir
## l'offre (retour à l'étape 1), Abandonner. Offre refusée (insultante) : pastille rouge, seulement Revoir et Abandonner.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Ferme = preload("res://ui/ferme.gd")

## Dernière offre de notre côté : {montant, jour} ou {}.
static func notre_offre(a: Dictionary) -> Dictionary:
	var echanges: Array = a.get("echanges", []) if a.get("echanges") is Array else []
	for i in range(echanges.size() - 1, -1, -1):
		var e: Dictionary = echanges[i]
		# Indemnité seulement : un ancien accord rouvert garde aussi nos offres de salaire à l'agent (eur_sem).
		if str(e.get("de", "")) == "nous" and str(e.get("kind", "")) == "offre" and str(e.get("unite", "eur")) != "eur_sem": return e
	return {}

static func construire(app: Control, cadre: Control, titre: Label, courant: Dictionary) -> void:
	var a := T.affaire(app, str(courant.get("id", "")))
	if a.is_empty():
		T.page_vide(app, cadre, titre, courant, "Réponse du club", 2, "reponse")
		return
	var club: Dictionary = a.get("club", {}) if a.get("club") is Dictionary else {}
	var joueur: Dictionary = a.get("joueur", {}) if a.get("joueur") is Dictionary else {}
	var player_id := str(a.get("playerId", ""))
	var club_id: Variant = a.get("clubId", club.get("id"))
	var nom_club := str(club.get("nom", ""))
	var etape := int(a.get("etape", 2))
	var statut := str(a.get("statut", ""))
	var zones := T.squelette(app, cadre, titre, "Réponse du club", maxi(etape, 2) if statut != "refuse" else 2, a, joueur, player_id, club_id, nom_club)
	var corps: Rect2 = zones.corps
	# Affaire perdue : le fil se resserre, ceux qui jouent déjà à son poste prennent la place libre.
	if statut == "perdu":
		var fil := cadre.get_node_or_null("Transfert_commun_fil")
		if fil != null: fil.free()
		load("res://ui/immersive08/transfert_accord.gd")._colonne_gauche(app, cadre, a, joueur, nom_club, T.FIL.size.y + T.hauteur - T.HAUTEUR)
	var demande: Variant = club.get("demandeMin")
	var offre := notre_offre(a)
	# La place en plus d'un grand écran est partagée : carte de la demande (contenu centré) et rangées du contexte.
	# Tout le corps est occupé : 60 % de la place libre à la carte, le reste aux rangées du contexte (hauteurs du gabarit : 250 et 150).
	var libre := maxf(0.0, corps.size.y - (250.0 + 16.0 + 150.0))
	var haut_carte := 250.0 + roundf(libre * 0.6)
	# Affaire perdue : la place va au bandeau du rival.
	if statut == "perdu": haut_carte = 250.0
	var zone_bas := Rect2(corps.position.x, corps.position.y + haut_carte + 16.0, corps.size.x, 150.0 + libre - (haut_carte - 250.0))
	_demande(app, cadre, Rect2(corps.position.x, corps.position.y, corps.size.x, haut_carte), a, club_id, nom_club, demande, offre, statut)
	cadre.set_meta("page", {"etape": "reponse", "affaire": str(a.get("id", "")), "statut": statut, "rival": str(T.rival_de(a).get("statut", ""))})
	# Rival en lice : surenchérir (léger / fort) ou se retirer ; perdue : état fermé avec l'écusson du rival.
	if T.rival_en_lice(a): T.bandeau_rival(app, cadre, zone_bas, a, "reponse")
	elif statut == "perdu": T.ferme_perdu(app, cadre, zone_bas, a, "reponse")
	elif statut != "abandonne":
		# Autres clubs et période : lus dans le devis (consultation, rien n'est écrit).
		var d := T.devis_offre(app, player_id, int(float(str(club_id))))
		if not d.is_empty(): _contexte(app, cadre, zone_bas, d, str(a.get("id", "")))
	_pied(app, cadre, a, demande, statut, etape)

static func _demande(app: Control, cadre: Control, zone: Rect2, a: Dictionary, club_id: Variant, nom_club: String, demande: Variant, offre: Dictionary, statut: String) -> void:
	var carte := D.rect(cadre, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "Transfert_reponse_demande"
	var fond := Control.new()
	fond.mouse_filter = Control.MOUSE_FILTER_PASS
	carte.add_child(fond)
	D.place(fond, Rect2(0, (zone.size.y - 250.0) / 2.0, zone.size.x, 250))
	T.ecusson(app, fond, Rect2(28, 62, 128, 128), club_id, nom_club)
	var prop: Dictionary = a.get("propositions", {"n": 0, "max": 3}) if a.get("propositions") is Dictionary else {"n": 0, "max": 3}
	T.propositions(fond, 28, 14, int(prop.get("n", 0)), int(prop.get("max", 3)), "Transfert_reponse_propositions")
	var disponible := int(Budget.data(app.model).get("disponible", 0))
	var x_offre := 760.0
	if statut == "abandonne":
		T.legende(fond, 184, 76, nom_club, 700)
		T.pastille(fond, 184, 100, str(T.MOT_STATUT.abandonne), Charte.IVOIRE_3, "glyphe:×", "Transfert_reponse_refus")
	elif demande != null and statut != "refuse":
		T.legende(fond, 184, 76, "%s demande au moins" % nom_club, 700)
		var montant_demande := T.chiffre(fond, 184, 176, T.argent(demande), Pieces.ORANGE, 92, 720)
		montant_demande.name = "Transfert_reponse_demande_montant"
	elif not T.rival_de(a).is_empty() and statut != "refuse":
		# Le club a accepté notre offre, puis un rival a surgi.
		T.legende(fond, 184, 76, nom_club, 700)
		T.pastille(fond, 184, 100, "Acceptée", Pieces.VERT, "check", "Transfert_reponse_acceptee")
	else:
		T.legende(fond, 184, 76, nom_club, 700)
		T.pastille(fond, 184, 100, "Offre refusée", Pieces.ROUGE, "glyphe:×", "Transfert_reponse_refus")
	# Notre offre, écart, reste.
	var offre_montant := int(offre.get("montant", 0)) if not offre.is_empty() else 0
	T.legende(fond, x_offre, 76, "Notre offre", 220)
	T.chiffre(fond, x_offre, 124, T.argent(offre_montant), Charte.IVOIRE, 44, 280).name = "Transfert_reponse_offre"
	T.texte(fond, x_offre, 160, T.date_courte(offre.get("jour")), Charte.IVOIRE_3, 18, 200)
	if demande != null and statut != "refuse":
		var ecart := int(demande) - offre_montant
		T.legende(fond, x_offre + 280, 76, "Écart", 220)
		var pour_cent := roundi(100.0 * float(ecart) / float(offre_montant)) if offre_montant > 0 else 0
		T.chiffre(fond, x_offre + 280, 124, ("▼ " if ecart > 0 else "▲ ") + T.argent(absi(ecart)), Charte.PERTE if ecart > 0 else Charte.GAIN, 44, 300).name = "Transfert_reponse_ecart"
		T.texte(fond, x_offre + 280, 160, "%s%d %%" % ["+" if ecart > 0 else "−", absi(pour_cent)], Charte.PERTE if ecart > 0 else Charte.GAIN, 19, 200, HORIZONTAL_ALIGNMENT_LEFT, 700)
		T.legende(fond, x_offre + 560, 76, "Reste si accepté", 260)
		var reste := disponible - int(demande)
		T.chiffre(fond, x_offre + 560, 124, T.argent(reste), Charte.GAIN if reste >= 0 else Charte.PERTE, 44, 300).name = "Transfert_reponse_reste"
		T.texte(fond, x_offre + 560, 160, "sur " + T.argent(disponible), Charte.IVOIRE_3, 18, 260)

static func _contexte(app: Control, cadre: Control, zone: Rect2, d: Dictionary, id: String) -> void:
	var fond := D.rect(cadre, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	fond.name = "Transfert_reponse_contexte"
	var rangees := [["people", "Autres clubs intéressés"], ["calendar", "Transferts"]]
	var pas := (zone.size.y - 10.0) / rangees.size()
	var centre := (pas - 70.0) / 2.0
	for i in rangees.size():
		var y := 6.0 + i * pas
		if i > 0: D.line(fond, Vector2(24, y), Vector2(zone.size.x - 24, y), Charte.FILET)
		var icone := C.icon(rangees[i][0], 22, Charte.IVOIRE_3)
		fond.add_child(icone)
		D.place(icone, Rect2(24, y + centre + 24, 22, 22))
		T.legende(fond, 60, y + centre + 42, rangees[i][1], 300)
	T.embuscade(app, fond, 380, 17 + centre, d, "reponse")
	T.pastilles_periode(fond, 380, pas + centre + 24, d.get("periode", {}) if d.get("periode") is Dictionary else {}, "Transfert_reponse_periode")

static func _pied(app: Control, cadre: Control, a: Dictionary, demande: Variant, statut: String, etape: int) -> void:
	var id := str(a.get("id", ""))
	var prop: Dictionary = a.get("propositions", {"n": 0, "max": 3}) if a.get("propositions") is Dictionary else {"n": 0, "max": 3}
	if statut in ["perdu", "abandonne"]:
		T.pied(app, cadre, "reponse", func(): Pages.retour(app))
		if statut == "perdu": T.chercher_un_autre(app, cadre, a, "reponse")
		return
	# Rival en lice : seules les surenchères (bandeau) et « Se retirer » ; offre, demande et revoir attendent.
	if T.rival_en_lice(a):
		T.pied(app, cadre, "reponse", func(): Pages.retour(app), func(): T.envoyer(app, "affaire_abandonner", {"id": id}), "Se retirer")
		return
	var gauche := T.pied(app, cadre, "reponse", func(): Pages.retour(app), func(): T.envoyer(app, "affaire_abandonner", {"id": id}))
	if etape >= 3 or statut == "conclu":
		T.action(cadre, Rect2(gauche - 340, T.pied_y(), 320, 52), "Suivre l’affaire", "Transfert_reponse_suite", func(): T.ouvrir_affaire(app, a), true)
		return
	gauche -= 20
	if demande != null and statut != "refuse":
		gauche -= 520
		T.action(cadre, Rect2(gauche, T.pied_y(), 520, 52), "✓ Accepter sa demande · " + T.argent(demande), "Transfert_reponse_accepter", func(): T.envoyer(app, "affaire_accepter_demande", {"id": id}), true)
		gauche -= 20
	gauche -= 300
	var revoir := T.action(cadre, Rect2(gauche, T.pied_y(), 300, 52), "← Revoir l’offre", "Transfert_reponse_revoir", func(): T.ouvrir(app, "offre_club", {"id": id, "player_id": str(a.get("playerId", "")), "seller_id": int(float(str(a.get("clubId", -1))))}))
	Ferme.si(revoir, int(prop.get("n", 0)) >= int(prop.get("max", 3)), "quota")
