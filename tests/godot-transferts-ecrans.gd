extends SceneTree
## Écrans de transfert « un écran par offre » (décision de Léo du 29/11/2026), Godot réel + worker réel, carrière Monde :
## - liste « Affaires en cours » vide, puis une ligne par affaire (clic = page de l'étape) ;
## - dossier d'un joueur d'un autre club → « Faire une offre » → A1 : joueur, budget, fil, frise, cinq paliers ;
## - un clic sur un palier envoie l'offre : l'étape change (A2 réponse du club ou A3 contrat), le fil s'allonge ;
## - A2 : « demande au moins X » (dit par le club), écart ▲/▼, Revoir l'offre / Accepter sa demande / Abandonner ;
## - ← Retour et Échap (bouton de retour) ; rien d'exact ni de pourcentage avant d'agir ; noms de nœuds Transfert_<étape>_<id>.
## Imprime une ligne TRANSFERTS_ECRANS {checks, failures}. Captures : CD_TRANSFERTS_CAPTURES=<dossier>.
const Flow = preload("helpers/contextual_flow.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_TRANSFERTS_CAPTURES")
var taille_capture := OS.get_environment("CD_TRANSFERTS_RESOLUTION")
var candidat := {}

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

## Attend un nœud : le devis (consultation du moteur) est demandé à l'ouverture de la page et la réponse la redessine.
func attendre(nom: String, secondes := 30) -> void:
	var until := Time.get_ticks_msec() + secondes * 1000
	while node(nom) == null and Time.get_ticks_msec() < until: await wait_engine()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await wait_engine()
	return app.bridge.last_response_ok

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func shot(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	check(root.get_texture().get_image().save_png(capture_dir.path_join("%s-%s.png" % [name, taille_capture])) == OK, "Capture " + name)

## Noms des nœuds de transfert de la page (aide au diagnostic des messages d'échec).
func noms() -> String:
	var page := node("RecrutementSubpage_" + page_kind())
	if page == null: return "(pas de page " + page_kind() + ")"
	return ",".join(page.find_children("Transfert_*", "", true, false).map(func(n: Node): return str(n.name).trim_prefix("Transfert_")))

func affaire_candidat() -> Dictionary:
	return T.affaire_du_joueur(app, str(candidat.get("id", "")))

func page_kind() -> String:
	var etat: Variant = app.management_ui.get("recrutement_page")
	return str(etat.get("kind", "")) if etat is Dictionary else ""

func press(name: String) -> bool:
	var bouton := node(name) as Button
	if bouton == null or bouton.disabled: return false
	bouton.pressed.emit()
	await wait_engine()
	return true

## Textes visibles de la page (étiquettes, pastilles, boutons) : sert à vérifier qu'aucun effet exact n'est dit avant d'agir.
func textes() -> Array:
	var sortie: Array = []
	var page := node("RecrutementSubpage_" + page_kind())
	if page == null: return sortie
	for n: Node in [page] + page.find_children("*", "", true, false):
		if n is Label and (n as Label).is_visible_in_tree(): sortie.append((n as Label).text)
		if n is Button and (n as Button).is_visible_in_tree(): sortie.append((n as Button).text)
	return sortie

## Le pourcentage d'écart (A2) est calculé sur deux montants que le club vient de dire : il reste permis ; jamais un pourcentage de chances.
func sans_effet_exact(contexte: String, pourcentage_permis := false) -> void:
	var interdit := RegEx.create_from_string("(?i)chance|probab|minimum|plancher|patience" if pourcentage_permis else "(?i)%|chance|probab|minimum|plancher|patience")
	var fautifs: Array = textes().filter(func(t: String): return interdit.search(t) != null)
	check(fautifs.is_empty(), "Rien d'exact avant d'agir · %s · %s" % [contexte, str(fautifs.slice(0, 3))])

func run() -> void:
	var largeur := 2560 if taille_capture == "2560" else 1920 if taille_capture == "1920" else 1280 if taille_capture == "1280" else 1920
	var hauteur := {1280: 720, 1920: 1080, 2560: 1440}[largeur] as int
	root.size = Vector2i(largeur, hauteur)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	choisir_candidat()
	await liste_vide()
	await offre_depuis_le_dossier()
	await reponse_du_club()
	await revoir_puis_accepter()
	await liste_avec_affaire()
	await abandon()
	finish()

func finish() -> void:
	print("TRANSFERTS_ECRANS ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

## Un joueur d'un autre club, achetable dans le budget de départ (70 000 €) : le moins cher disponible sans clause.
func choisir_candidat() -> void:
	var meilleur := {}
	for c: Variant in app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []):
		if not c is Dictionary or not bool(c.get("available", false)) or c.get("clause") != null: continue
		if c.get("releaseReason") != null and str(c.get("releaseReason")) != "": continue
		if int(c.get("fee", 0)) < 50000 or int(c.get("fee", 0)) > 70000: continue
		if meilleur.is_empty() or int(c.fee) > int(meilleur.fee): meilleur = c
	check(not meilleur.is_empty(), "Un joueur d'un autre club achetable dans le budget")
	candidat = meilleur

## « Affaires en cours » sans affaire : pastille « Aucune affaire », retour au recrutement.
func liste_vide() -> void:
	app._navigate("Recrutement", false)
	await settle(10)
	var lien := node("OpenTransferAffairs") as Button
	if lien == null and node("MarketShowAll") != null: await press("MarketShowAll")
	lien = node("OpenTransferAffairs") as Button
	check(lien != null, "Lien « Affaires en cours » dans l'entête du Recrutement")
	if lien != null: lien.pressed.emit()
	else: Pages.ouvrir(app, "affaires")
	await settle(10)
	check(page_kind() == "affaires" and node("RecrutementSubpage_affaires") != null, "Page Affaires en cours ouverte")
	check(node("Transfert_commun_budget") != null, "Bandeau du budget de transferts")
	var existantes := T.affaires(app)
	if existantes.is_empty():
		check(node("Transfert_affaires_vide") != null and node("Transfert_affaires_vide_pastille") != null, "Aucune affaire : pastille dédiée")
		shot("transferts-0-affaires-vide")
	else:
		# Offre reçue pour un de nos joueurs : une affaire de vente existe déjà (3 étapes, page V1).
		var vente := existantes[0] as Dictionary
		var ligne := node("Transfert_affaires_ligne_%s" % str(vente.get("id", "")).validate_node_name()) as Button
		check(ligne != null, "Offre reçue : une ligne dans la liste")
		shot("transferts-0-affaires-vente")
		if ligne != null:
			ligne.pressed.emit()
			await wait_engine()
			check(page_kind() == "offre_recue" and node("RecrutementSubpage_offre_recue") != null, "Clic sur une vente : page V1 (%s)" % page_kind())
			check(node("Transfert_commun_frise_3") != null and node("Transfert_commun_frise_4") == null, "Vente : frise à trois étapes")
			shot("transferts-5-offre-recue")
			check(await press("RecrutementRetour") and page_kind() == "affaires", "V1 ← Retour : la liste des affaires")
	check(await press("RecrutementRetour") and page_kind().is_empty(), "← Retour : la liste du recrutement")

## Dossier du joueur → « Faire une offre » → A1 avec ses cinq paliers.
func offre_depuis_le_dossier() -> void:
	if candidat.is_empty(): return
	var id := str(candidat.id)
	check(Pages.ouvrir_dossier(app, "interclub", id), "Dossier du joueur d'un autre club ouvert")
	await settle(10)
	var faire := node("TransfertFaireUneOffre") as Button
	check(faire != null, "Bouton « Faire une offre » sur le dossier")
	if faire != null: faire.pressed.emit()
	await wait_engine()
	await attendre("Transfert_offre_paliers")
	check(page_kind() == "offre_club" and node("RecrutementSubpage_offre_club") != null, "« Faire une offre » → page A1")
	check(node("Transfert_commun_frise") != null and int(node("Transfert_commun_frise").get_meta("etape", 0)) == 1, "Frise : étape 1 en cours")
	check(node("Transfert_commun_frise_1") != null and str(node("Transfert_commun_frise_1").get_meta("etat", "")) == "courante" and str(node("Transfert_commun_frise_2").get_meta("etat", "")) == "suivante", "Frise : étape en cours pleine, suivantes grisées")
	check(node("Transfert_commun_joueur") != null and node("Transfert_commun_nom") != null, "Bandeau du joueur et nom cliquable")
	check(node("Transfert_commun_fil") != null, "Fil des échanges (colonne de gauche)")
	check(node("Transfert_commun_budget_enveloppe") != null and node("Transfert_commun_budget_disponible") != null, "Budget : enveloppe et disponible")
	var paliers := 0
	var cliquables := 0
	for i in 5:
		if node("Transfert_offre_palier_%d_carte" % i) != null:
			paliers += 1
			check(node("Transfert_offre_palier_%d_indemnite" % i) != null, "Palier %d : pastille du staff" % i)
			var hors := node("Transfert_offre_palier_%d_hors_budget" % i) != null
			check(hors != (node("Transfert_offre_palier_%d_accueil" % i) != null), "Palier %d : accueil ou hors budget, pas les deux" % i)
			check(hors == (node("Transfert_offre_palier_%d" % i) == null), "Palier %d : cliquable seulement dans le budget" % i)
			if node("Transfert_offre_palier_%d" % i) != null: cliquables += 1
	check(paliers >= 3 and paliers <= 5, "Trois à cinq paliers affichés (%d) : les montants égaux sont fondus" % paliers)
	check(cliquables >= 1, "Au moins un palier cliquable dans le budget (%d)" % cliquables)
	check(node("Transfert_offre_valeur") != null and node("Transfert_offre_vendeur") != null, "Club vendeur et valeur du joueur (pastille)")
	check(node("Transfert_offre_periode") != null or node("Transfert_offre_periodeMutations") != null, "Période des mutations en pastille")
	check(node("Transfert_commun_propositions") != null and int(node("Transfert_commun_propositions").get_meta("max", 0)) == 3, "Propositions 0 sur 3")
	sans_effet_exact("A1")
	check(node("Transfert_offre_retour") != null and node("Transfert_offre_abandonner") != null, "Retour et Abandonner présents")
	shot("transferts-1-offre-club")

## Un clic sur le palier le plus bas : l'offre part, l'étape change. Si le club accepte tout de suite (étape 3), on tente
## les joueurs suivants du marché jusqu'à une contre-proposition.
func reponse_du_club() -> void:
	if candidat.is_empty() or page_kind() != "offre_club": return
	var premier := 0
	while premier < 4 and node("Transfert_offre_palier_%d" % premier) == null: premier += 1
	check(await press("Transfert_offre_palier_%d" % premier), "Clic sur le palier %d : l'offre part" % premier)
	check(page_kind() in ["reponse_club", "contrat_agent"], "La page suit l'affaire (%s)" % page_kind())
	if page_kind() == "reponse_club": await attendre("Transfert_reponse_contexte")
	var affaires: Array = [affaire_candidat()]
	check(not affaires[0].is_empty() and int(affaires[0].get("etape", 0)) >= 1 and (affaires[0].get("echanges", []) as Array).size() >= 1, "Une affaire créée avec son fil d'échanges · " + JSON.stringify(affaires).left(300))
	if page_kind() != "reponse_club": return
	check(node("RecrutementSubpage_reponse_club") != null, "Page A2 · réponse du club")
	check(node("Transfert_reponse_demande") != null and node("Transfert_reponse_offre") != null, "Notre offre et la réponse du club")
	var statut := str(affaires[0].get("statut", ""))
	if node("Transfert_reponse_demande_montant") != null:
		var demande: Variant = affaires[0].get("club", {}).get("demandeMin")
		check(demande != null and (node("Transfert_reponse_demande_montant") as Label).text == T.argent(demande), "« Demande au moins X » : le montant dit par le club")
		check(node("Transfert_reponse_ecart") != null and node("Transfert_reponse_reste") != null, "Écart avec notre offre et reste au budget")
		check(node("Transfert_reponse_accepter") != null, "Accepter sa demande")
	else:
		check(statut == "refuse" and node("Transfert_reponse_refus") != null, "Offre refusée : pastille rouge")
	check(node("Transfert_reponse_revoir") != null and node("Transfert_reponse_abandonner") != null, "Revoir l'offre et Abandonner")
	check(node("Transfert_commun_fil_montant_1") != null, "Le fil s'allonge : deux échanges")
	sans_effet_exact("A2", true)
	shot("transferts-2-reponse-club")

## Revoir l'offre : retour à A1 avec le fil gardé ; palier le plus généreux ; puis, si besoin, « Accepter sa demande ».
func revoir_puis_accepter() -> void:
	if page_kind() != "reponse_club": return
	if node("Transfert_reponse_revoir") != null and not (node("Transfert_reponse_revoir") as Button).disabled:
		check(await press("Transfert_reponse_revoir") and page_kind() == "offre_club", "Revoir l'offre → page A1")
		await wait_engine()
		await attendre("Transfert_offre_paliers")
		check(node("Transfert_commun_fil_montant_1") != null, "A1 rouvert : le fil des échanges est gardé")
		shot("transferts-1-offre-club-revoir")
		check(node("Transfert_offre_palier_0_carte") != null and node("Transfert_offre_palier_2_carte") != null, "Paliers du devis de l'affaire")
		check(await press("RecrutementRetour") and page_kind() == "affaires", "← Retour : la liste des affaires")
		var ligne_achat := node("Transfert_affaires_ligne_%s" % str(affaire_candidat().get("id", "")).validate_node_name()) as Button
		check(ligne_achat != null, "Une ligne par affaire")
		if ligne_achat != null:
			ligne_achat.pressed.emit()
			await wait_engine()
		check(page_kind() in ["reponse_club", "contrat_agent"], "Clic sur la ligne : page de l'étape (%s)" % page_kind())
	if page_kind() == "reponse_club" and node("Transfert_reponse_accepter") != null:
		check(await press("Transfert_reponse_accepter"), "Accepter sa demande")
		check(page_kind() == "contrat_agent", "Accord du club : étape 3 · contrat avec l'agent (%s)" % page_kind())
	if page_kind() == "contrat_agent":
		check(node("RecrutementSubpage_contrat_agent") != null and node("Transfert_commun_frise") != null and int(node("Transfert_commun_frise").get_meta("etape", 0)) == 3, "A3 : squelette et frise à l'étape 3")
		check(str(node("Transfert_commun_frise_1").get_meta("etat", "")) == "fait" and str(node("Transfert_commun_frise_3").get_meta("etat", "")) == "courante", "Frise : étapes faites cochées")
		shot("transferts-3-contrat-agent")

## Liste : une ligne par affaire (sens, étape, état), puis retour au recrutement.
func liste_avec_affaire() -> void:
	var affaires: Array = [affaire_candidat()]
	if affaires[0].is_empty(): return
	Pages.ouvrir(app, "affaires")
	await settle(10)
	var id := str(affaires[0].get("id", "")).validate_node_name()
	check(node("Transfert_affaires_ligne_" + id) != null, "Liste : ligne de l'affaire")
	check(node("Transfert_affaires_sens_" + id) != null and node("Transfert_affaires_etat_" + id) != null and node("Transfert_affaires_etape_1") != null, "Ligne : sens, étape en pastilles, état")
	check(node("Transfert_affaires_nom_" + id) != null, "Ligne : nom du joueur cliquable")
	check(node("Transfert_affaires_filtre_sens_achat") != null and node("Transfert_affaires_filtre_etat_a_traiter") != null, "Filtres en pastilles")
	await press("Transfert_affaires_filtre_sens_venteLien")
	check(node("Transfert_affaires_ligne_" + id) == null, "Filtre Ventes : l'affaire d'achat disparaît")
	await press("Transfert_affaires_filtre_sens_tousLien")
	check(node("Transfert_affaires_ligne_" + id) != null, "Filtre Tous : l'affaire revient")
	shot("transferts-0-affaires")

## Abandonner : l'affaire est abandonnée, retour à la liste.
func abandon() -> void:
	var a := affaire_candidat()
	if a.is_empty(): return
	T.ouvrir_affaire(app, a)
	await settle(10)
	var boutons: Array = app.root_content.find_children("Transfert_*_abandonner", "Button", true, false)
	var bouton: Variant = boutons[0] if not boutons.is_empty() else null
	check(bouton != null, "Abandonner toujours présent")
	if bouton != null:
		(bouton as Button).pressed.emit()
		await wait_engine()
		check(page_kind() == "affaires", "Abandon : retour à la liste des affaires")
		var apres := T.affaire(app, str(a.get("id", "")))
		check(str(apres.get("statut", "")) == "abandonne", "Affaire abandonnée · " + JSON.stringify(apres).left(300))
		check(T.affaire_du_joueur(app, str(candidat.get("id", ""))).is_empty(), "Plus d'affaire ouverte pour ce joueur")
