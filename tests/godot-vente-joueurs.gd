extends SceneTree
## Vente de joueurs dans le vrai jeu (profil préparé par tests/godot-vente-joueurs.cjs, vrai moteur), fenêtre 1280×720 :
## Recrutement → « Offres reçues » (bouton OpenPlayerSales), boîte PlayerSales (SalesWindow, SaleOffer_*, SaleAccept,
## SaleAcceptReason, SalePending_*), confirmation SaleConfirmation (libellé = action, focus sur Annuler ; SaleConfirmCash,
## SaleConfirmSquad, SaleConfirmBudget), fiche joueur onglet Contrat (PlayerSalePanel, PlayerSaleStatus, PlayerSaleReason,
## PlayerSaleToggle, PlayerSaleOffers), Effectif (ProfileSaleStatus, ProfileSaleToggle, ProfileSaleOffers) et lien du
## courrier « offre_transfert » (écran « ventes »). Textes ≥ 13 px, aucun chevauchement.
const G = preload("res://ui/carnet_skin.gd")
const ClubMail = preload("res://ui/club_mail.gd")
## Plancher de lisibilité de la nouvelle direction artistique : 12 px réels (brief du 19/11/2026).
const TAILLE_MIN := 12
var app: Control
var sortie := OS.get_environment("CD_VENTE_OUTPUT")
var attendu: Dictionary = {}
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func capturer(nom: String) -> void:
	await poser(14)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join(nom)) == OK, "capture " + nom)

func noeud(parent: Node, nom: String) -> Node:
	return parent.find_child(nom, true, false) if parent != null else null

## Tous les textes (Label, Button) d'un sous-arbre, séparés par un espace.
func textes_de(parent: Node) -> String:
	if parent == null: return ""
	var morceaux := PackedStringArray()
	for n in [parent] + parent.find_children("*", "Label", true, false) + parent.find_children("*", "Button", true, false):
		if n is Label: morceaux.append((n as Label).text)
		elif n is Button: morceaux.append((n as Button).text)
	return " ".join(morceaux)

func texte(parent: Node, nom: String) -> String:
	var n := noeud(parent, nom)
	if n is Label: return (n as Label).text
	if n is Button: return (n as Button).text
	return ""

func taille(control: Control) -> int:
	return control.get_theme_font_size("font_size")

## Tous les textes visibles d'un sous-arbre font au moins TAILLE_MIN px.
## `ecussons` : écrans refaits (accord de Léo via le directeur, 30/11) dont les écussons de club portent des initiales à 8 px par
## construction (tenue_club.ecusson, nœud « ClubCrestRecolored ») : seules ces initiales d'écusson ne comptent pas comme texte à lire.
func textes_lisibles(parent: Node, contexte: String, ecussons := false) -> void:
	var petits: Array[String] = []
	for n in parent.find_children("*", "Label", true, false) + parent.find_children("*", "Button", true, false):
		var c := n as Control
		if c == null or not c.is_visible_in_tree() or (c is Label and (c as Label).text.is_empty()) or (c is Button and (c as Button).text.is_empty()): continue
		if ecussons and c is Label and c.get_parent() != null and str(c.get_parent().name) == "ClubCrestRecolored": continue
		if taille(c) < TAILLE_MIN: petits.append("%s «%s» (%d px)" % [c.name, (c as Label).text if c is Label else (c as Button).text, taille(c)])
	verifier(petits.is_empty(), contexte + " : textes sous %d px : %s" % [TAILLE_MIN, ", ".join(petits)])

## Rectangles sans chevauchement deux à deux, tous dans le cadre.
func sans_chevauchement(cadre: Control, noms: Array, contexte: String) -> void:
	var rects: Array = []
	for nom: String in noms:
		var c := noeud(cadre, nom) as Control
		if c == null or not c.is_visible_in_tree(): continue
		var r := c.get_global_rect()
		verifier(cadre.get_global_rect().grow(1.0).encloses(r), "%s : %s dans son cadre (%s ⊂ %s)" % [contexte, nom, str(r), str(cadre.get_global_rect())])
		for autre: Array in rects:
			verifier(not (autre[1] as Rect2).grow(-1.0).intersects(r.grow(-1.0)), "%s : %s ne chevauche pas %s" % [contexte, nom, autre[0]])
		rects.append([nom, r])

func executer() -> void:
	attendu = JSON.parse_string(OS.get_environment("CD_VENTE_ATTENDU"))
	# CD_VENTE_SIZE (« 1920x1080 ») : autre taille de fenêtre pour les captures ; 1280×720 par défaut.
	var demande := OS.get_environment("CD_VENTE_SIZE").split("x")
	root.size = Vector2i(int(demande[0]), int(demande[1])) if demande.size() == 2 and int(demande[0]) > 0 else Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	var offre: Dictionary = attendu.offre
	var fauche: Dictionary = attendu.fauche
	var accord: Dictionary = attendu.accord
	var n_offres := int(attendu.offres)
	verifier((app.model.get("sales", {}).get("offers", []) as Array).size() == n_offres, "offres lues par Godot = moteur (%d)" % n_offres)

	# 1. Recrutement : accès « Offres reçues · n ».
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement"); await poser(20)
	var acces := noeud(app, "OpenPlayerSales") as Button
	verifier(acces != null and acces.is_visible_in_tree(), "bouton « Offres reçues » visible dans Recrutement")
	if acces != null:
		verifier(acces.text.begins_with("Offres reçues · %d" % n_offres), "libellé : « %s »" % acces.text)
		verifier(taille(acces) >= TAILLE_MIN, "bouton Offres reçues lisible (%d px)" % taille(acces))
		var page := noeud(app, "CarnetMarket") as Control
		if page != null: sans_chevauchement(page, ["OpenPlayerSales", "OpenRegenScouting", "OpenInterclubMarket", "MarketTab0", "RecruitmentTransferBudget"], "Recrutement")
	await capturer("vente-recrutement.png")

	# 2. Le lien « Offres reçues → » mène au flux des affaires (liste filtrée sur les ventes, ou l'écran Offre reçue s'il n'y en a qu'une) ;
	# l'ancienne page des offres n'est plus un chemin normal : elle reste appelable, et ses contrôles sont rejoués dessus.
	if acces != null:
		acces.pressed.emit()
		await poser(12)
		var page_ouverte := str(app.management_ui.get("recrutement_page", {}).get("kind", ""))
		verifier(page_ouverte in ["affaires", "offre_recue"] and noeud(app, "RecrutementSubpage_offres") == null, "« Offres reçues → » : flux des affaires (%s)" % page_ouverte)
		load("res://ui/immersive08/recruitment_pages.gd").fermer(app)
		await poser(6)
	# 2 bis. Écran « Offre reçue » (V1) de chaque offre : montant, acheteur, échéance, période des mutations et date d'effet,
	# ce que la vente rend au budget, effectif après, réponses (Accepter, Demander plus, Refuser), raison écrite d'un blocage.
	# Accord de Léo via le directeur, 30/11 : la fenêtre « Offres reçues » (PlayerSales : cartes SaleOffer_*, SalesWindow, SaleAccept,
	# SaleCounter*, SaleDecline, SaleAcceptReason, SalePending_*, confirmation SaleConfirmation) est supprimée ; mêmes contrôles
	# rejoués sur l'écran refait (noms Transfert_vente_*). Retirés : la confirmation en deux temps (plus de bouton Confirmer : un clic
	# répond, voir godot-transferts-ecrans.gd) dont les lignes caisse / effectif / budget sont lues AVANT le clic (Transfert_vente_caisse,
	# _effectif_apres, _budget_apres), et la ligne « vente en attente » (SalePending_*), qui n'existe plus que sur la fiche du joueur
	# (PlayerSaleStatus « Vente en attente : départ pour », contrôlé plus bas, § 4).
	var Kit = load("res://ui/immersive08/transfert_kit.gd")
	var Pages = load("res://ui/immersive08/recruitment_pages.gd")
	var affaire_offre: Dictionary = Kit.affaire(app, "v:" + str(offre.id))
	verifier(not affaire_offre.is_empty(), "offre « %s » dans les affaires" % str(offre.id))
	if not affaire_offre.is_empty():
		Kit.ouvrir_affaire(app, affaire_offre, {"kind": "affaires"})
		await poser(14)
		verifier(str(app.management_ui.get("recrutement_page", {}).get("kind", "")) == "offre_recue" and noeud(app, "RecrutementSubpage_offre_recue") != null, "« Offres reçues » : écran Offre reçue (sous-page du Recrutement)")
		var boite := noeud(app, "PlayerSales") as AcceptDialog
		verifier(boite == null or not boite.visible, "« Offres reçues » : aucune fenêtre")
		var mutations := textes_de(noeud(app, "Transfert_vente_mutations")) + " " + textes_de(noeud(app, "Transfert_vente_depart"))
		verifier(mutations.contains("1er juil") and not mutations.contains("1er mai"), "effet au changement de saison écrit : " + mutations)
		var montant := noeud(app, "Transfert_vente_offre") as Label
		verifier(montant != null and montant.text == Kit.argent(offre.fee), "montant : " + (montant.text if montant != null else "absent"))
		verifier(textes_de(noeud(app, "Transfert_vente_acheteur")).contains(str(offre.buyer)), "acheteur : " + textes_de(noeud(app, "Transfert_vente_acheteur")))
		var oui := noeud(app, "Transfert_vente_accepter") as Button
		verifier(oui != null and not oui.disabled, "« Accepter » disponible")
		verifier(noeud(app, "Transfert_vente_echeance") != null, "échéance de l'offre")
		for pct in [5, 10, 15]: verifier(noeud(app, "Transfert_vente_plus_%d" % pct) != null, "« Demander +%d %% »" % pct)
		verifier(noeud(app, "Transfert_vente_refuser") != null, "« Refuser »")
		# Mêmes valeurs exactes que l'ancienne confirmation, lues AVANT le clic : caisse + montant de l'offre (tout de suite ;
		# départ au 1er juillet contrôlé plus haut), effectif après la vente = offre.squadAfter du moteur, budget de transferts
		# après = disponible du budget du moteur + part rendue par l'offre (offre.budgetReturn).
		var caisse := textes_de(noeud(app, "Transfert_vente_caisse"))
		var effectif_apres := noeud(app, "Transfert_vente_effectif_apres") as Label
		var budget_apres := noeud(app, "Transfert_vente_budget_apres") as Label
		var disponible := int(load("res://ui/immersive08/transfert_vente.gd").instantane(app).disponible)
		var budget_attendu: String = Kit.argent(disponible + int(offre.get("budgetReturn", 0)))
		verifier(caisse.contains("+" + Kit.argent(offre.fee)) and effectif_apres != null and offre.has("squadAfter") and effectif_apres.text == str(int(offre.squadAfter)) and budget_apres != null and budget_apres.text == budget_attendu, "caisse, effectif après et budget lus avant de répondre (caisse « %s », effectif %s / %s, budget %s / %s)" % [caisse, effectif_apres.text if effectif_apres != null else "—", str(offre.get("squadAfter", "—")), budget_apres.text if budget_apres != null else "—", budget_attendu])
		verifier(noeud(app, "Transfert_vente_confirmer") == null, "aucun bouton Confirmer : un clic répond")
		textes_lisibles(noeud(app, "RecrutementSubpage_offre_recue"), "écran Offre reçue", true)
		await capturer("vente-offres.png")
		Pages.fermer(app)
		await poser(6)
	var affaire_fauche: Dictionary = Kit.affaire(app, "v:" + str(fauche.id))
	verifier(not affaire_fauche.is_empty(), "offre bloquée « %s » dans les affaires" % str(fauche.id))
	if not affaire_fauche.is_empty():
		Kit.ouvrir_affaire(app, affaire_fauche, {"kind": "affaires"})
		await poser(14)
		var bloque := noeud(app, "Transfert_vente_accepter") as Button
		verifier(bloque != null and bloque.disabled, "« Accepter » grisé quand l’acheteur n’a plus les moyens")
		var pastille_bloque := noeud(app, "Transfert_vente_bloque") as Control
		verifier(pastille_bloque != null and pastille_bloque.tooltip_text == str(fauche.accept.reason), "raison écrite en clair : « %s »" % (pastille_bloque.tooltip_text if pastille_bloque != null else "absente"))
		Pages.fermer(app)
		await poser(6)

	# 4. Fiche joueur, onglet Contrat : carte « Marché des transferts ».
	app.selected_player = str(attendu.propose)
	app.management_ui.immersive_player_tab = 3
	# _navigate("Effectif") revient à la liste : la fiche complète s'ouvre ensuite (comme « Ouvrir la fiche joueur »).
	app._navigate("Effectif"); await poser(10)
	app.set_meta("immersive08_full_player", true)
	app._render(); await poser(20)
	var panneau := noeud(app, "PlayerSalePanel") as Control
	verifier(panneau != null and panneau.is_visible_in_tree(), "carte Marché des transferts sur la fiche")
	if panneau != null:
		verifier(texte(panneau, "PlayerSaleStatus").begins_with("Offre reçue"), "état de vente : " + texte(panneau, "PlayerSaleStatus"))
		verifier(texte(panneau, "PlayerSaleToggle") == "Liste des transferts", "bouton : " + texte(panneau, "PlayerSaleToggle"))
		verifier(texte(panneau, "PlayerSaleOffers").begins_with("Offres reçues"), "accès aux offres depuis la fiche")
		sans_chevauchement(panneau, ["PlayerSaleStatus", "PlayerSaleReason", "PlayerSaleToggle", "PlayerSaleOffers"], "fiche")
		textes_lisibles(panneau, "fiche · marché")
		# Disponibilité (idée 18) : petite fenêtre avec la phrase de l'agent ; liste des transferts cochée, prêt avec sa raison.
		(noeud(panneau, "PlayerSaleToggle") as Button).pressed.emit(); await poser(6)
		var dispo := noeud(app, "NegoDispo") as Control
		verifier(dispo != null and dispo.is_visible_in_tree(), "Disponibilité : petite fenêtre ouverte")
		if dispo != null:
			verifier(noeud(dispo, "NegoDispoPhraseTexte") != null and texte(dispo, "NegoDispoPhraseTexte") == "Il sait qu’il est sur le marché.", "Disponibilité : phrase de l'agent (" + texte(dispo, "NegoDispoPhraseTexte") + ")")
			for cle in ["garde", "liste", "pret"]: verifier(noeud(dispo, "NegoDispoChoix_" + cle) != null, "Disponibilité : ligne " + cle)
			verifier(noeud(noeud(dispo, "NegoDispoChoix_liste"), "NegoDispoActif") != null, "Disponibilité : liste des transferts cochée")
			verifier(noeud(dispo, "NegoDispoChoixLien_garde") != null and noeud(dispo, "NegoDispoChoixLien_liste") == null, "Disponibilité : « Pas disponible » cliquable, choix actuel sans clic")
			verifier(noeud(dispo, "NegoDispoConfirmer") == null, "Disponibilité : clic = appliqué, pas de bouton Confirmer")
			await capturer("vente-disponibilite.png")
			verifier(load("res://ui/petite_fenetre.gd").fermer_derniere(self), "Disponibilité : Échap ferme la petite fenêtre")
			await poser(4)
	await capturer("vente-fiche.png")
	app.selected_player = str(attendu.recrue)
	app._render(); await poser(16)
	panneau = noeud(app, "PlayerSalePanel") as Control
	if panneau != null:
		verifier(noeud(panneau, "PlayerSaleReason") == null, "aucune phrase explicative de blocage sous l'état de vente (règle : pas de phrase à l'écran)")
		verifier((noeud(panneau, "PlayerSaleToggle") as Button).disabled, "« Disponibilité » grisé pour une recrue (ni vente ni prêt)")
		sans_chevauchement(panneau, ["PlayerSaleStatus", "PlayerSaleReason", "PlayerSaleToggle", "PlayerSaleOffers"], "fiche recrue")
	await capturer("vente-fiche-recrue.png")
	app.selected_player = str(attendu.enAttente)
	app._render(); await poser(16)
	panneau = noeud(app, "PlayerSalePanel") as Control
	if panneau != null:
		verifier(texte(panneau, "PlayerSaleStatus").begins_with("Vente en attente : départ pour"), "vente en attente sur la fiche : " + texte(panneau, "PlayerSaleStatus"))
		verifier((noeud(panneau, "PlayerSaleToggle") as Button).disabled, "pas de remise en vente d’un joueur déjà vendu")
	await capturer("vente-fiche-accord.png")

	# 5. Effectif : depuis la fiche complète (#1013), la ligne du joueur ouvre directement sa fiche, qui porte l'état
	# de vente et ses boutons (plus de dossier « joueur choisi » dans la liste).
	app.set_meta("immersive08_full_player", false)
	app.selected_player = str(attendu.propose)
	app._navigate("Effectif"); await poser(20)
	# Liste de l'Effectif : pastille « En vente » (icône + mot) sur le joueur proposé, cliquable vers l'onglet Contrat de la fiche.
	var liste := noeud(app, "SquadPlayer" + str(attendu.propose).replace(":", "_")) as Control
	var pastille := noeud(liste, "RosterEnVente") as Label
	verifier(pastille != null and pastille.is_visible_in_tree() and pastille.text == "En vente", "pastille « En vente » dans la liste de l’Effectif")
	if pastille != null:
		verifier(taille(pastille) >= TAILLE_MIN, "pastille « En vente » lisible (%d px)" % taille(pastille))
		verifier(pastille.get_theme_color("font_color").is_equal_approx(Color("5b9bd5")), "pastille « En vente » : bleu de la charte")
	var lien_vente := noeud(liste, "RosterEnVenteLien_" + str(attendu.propose).validate_node_name()) as Button
	verifier(lien_vente != null, "pastille « En vente » cliquable")
	await capturer("vente-effectif.png")
	if lien_vente != null:
		lien_vente.pressed.emit(); await poser(20)
		verifier(app.selected_player == str(attendu.propose) and int(app.management_ui.get("immersive_player_tab", 0)) == 3, "clic sur « En vente » : fiche du joueur, onglet Contrat")
		verifier(noeud(app, "PlayerSalePanel") != null, "clic sur « En vente » : partie vente / offres de la fiche")
		app.set_meta("immersive08_full_player", false)
		app._navigate("Effectif"); await poser(20)
	var ligne := noeud(app, "SquadPlayer" + str(attendu.propose).replace(":", "_")) as Button
	verifier(ligne != null and ligne.is_visible_in_tree() and not ligne.disabled, "Effectif : ligne du joueur proposé, cliquable")
	if ligne != null:
		ligne.pressed.emit(); await poser(20)
		var etat := noeud(app, "PlayerSalePanel") as Control
		verifier(etat != null and etat.is_visible_in_tree(), "Effectif : la ligne ouvre la fiche avec l’état de vente")
		if etat != null:
			verifier(texte(etat, "PlayerSaleStatus").begins_with("Offre reçue"), "Effectif → fiche : " + texte(etat, "PlayerSaleStatus"))
			var bascule := noeud(etat, "PlayerSaleToggle") as Button
			verifier(bascule != null and bascule.is_visible_in_tree() and not bascule.disabled and bascule.text == "Liste des transferts", "Effectif → fiche : bouton Disponibilité")
			var offres := noeud(etat, "PlayerSaleOffers") as Button
			verifier(offres != null and offres.is_visible_in_tree() and not offres.disabled, "Effectif → fiche : accès aux offres")
			textes_lisibles(etat, "Effectif → fiche · marché")

	# 6. Courrier « offre_transfert » : « Ouvrir · Offres reçues » mène à Recrutement et ouvre la boîte.
	var courrier: Dictionary = {}
	for mail: Dictionary in ClubMail.mails(app.model):
		if str(mail.get("type", "")) == "offre_transfert": courrier = mail
	verifier(not courrier.is_empty(), "courrier « offre_transfert » en Réception")
	verifier(str(courrier.get("nature", "")) == "info" and not bool(courrier.get("arret", true)), "courrier d’information, sans arrêt de « Continuer »")
	verifier(ClubMail.caption(str(courrier.get("ecran", ""))) == "Ouvrir · Offres reçues", "lien : " + ClubMail.caption(str(courrier.get("ecran", ""))))
	if not courrier.is_empty() and DisplayServer.get_name() != "headless":
		app._reset_reception(str(courrier.id))
		app._navigate("Réception", false); await poser(20)
		await capturer("vente-courrier.png")
	ClubMail.open_screen(app, str(courrier.get("ecran", "")), "")
	await poser(24)
	verifier(app.route == "Recrutement", "le lien ouvre Recrutement (route %s)" % str(app.route))
	var rouverte := noeud(app, "PlayerSales") as AcceptDialog
	var page_courrier := str(app.management_ui.get("recrutement_page", {}).get("kind", ""))
	verifier((rouverte == null or not rouverte.visible) and page_courrier in ["affaires", "offre_recue"] and noeud(app, "RecrutementSubpage_offres") == null, "le lien ouvre le flux des affaires (%s)" % page_courrier)
	app._navigate("Composition"); await poser(20)
	await capturer("vente-composition.png")

	print("VENTE ", JSON.stringify({"controles": controles, "failures": echecs, "offres": n_offres}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
