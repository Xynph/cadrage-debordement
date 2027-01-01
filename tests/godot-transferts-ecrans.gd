extends SceneTree
## Écrans de transfert « un écran par offre » (décision de Léo du 29/11/2026), Godot réel + worker réel, carrière Monde :
## - liste « Affaires en cours » vide, puis une ligne par affaire (clic = page de l'étape) ;
## - dossier d'un joueur d'un autre club → « Faire une offre » → A1 : joueur, budget, fil, frise, cinq paliers ;
## - un clic sur un palier envoie l'offre : l'étape change (A2 réponse du club ou A3 contrat), le fil s'allonge ;
## - A2 : « demande au moins X » (dit par le club), écart ▲/▼, Revoir l'offre / Accepter sa demande / Abandonner ;
## - ← Retour et Échap (bouton de retour) ; rien d'exact ni de pourcentage avant d'agir ; noms de nœuds Transfert_<étape>_<id> ;
## - A3 : agent, demande, grille de cases cliquables (accueil du staff), propositions n/3, réaction en trois mots, rupture ;
## - A4 : récapitulatif visible avant le clic, un clic « Signer », état « Accord conclu », joueur arrivé selon la période, sorties ;
## - V1 : offre reçue (acheteur, montant, budget, effectif après, climat, période), Accepter / Demander plus / Refuser, états après ;
## - courrier portant un affaireId : « Ouvrir l'offre » mène à l'écran de l'affaire (profil préparé par le wrapper : CD_TRANSFERTS_ATTENDU).
## Imprime une ligne TRANSFERTS_ECRANS {checks, failures}. Captures : CD_TRANSFERTS_CAPTURES=<dossier>.
const Flow = preload("helpers/contextual_flow.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Compo = preload("res://ui/immersive08/components.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Jauges = preload("res://ui/immersive08/jauges_reglement.gd")
const ClubMail = preload("res://ui/club_mail.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_TRANSFERTS_CAPTURES")
var taille_capture := OS.get_environment("CD_TRANSFERTS_RESOLUTION")
var candidat := {}
var second := {}
var attendu: Variant = JSON.parse_string(OS.get_environment("CD_TRANSFERTS_ATTENDU")) if not OS.get_environment("CD_TRANSFERTS_ATTENDU").is_empty() else null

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

## Place vide sous le corps de la page (unités du cadre) : de son dernier bloc au pied (boutons en bas), ou -1 sans page.
func vide_bas() -> float:
	var cadre := app.root_content.find_child("RecrutementSubpage_*", true, false) as Control if is_instance_valid(app.root_content) else null
	if cadre == null: return -1.0
	var d := Compo.density
	var bas := 0.0
	for n: Node in cadre.get_children():
		if not n is Control or not (n as Control).visible: continue
		var c := n as Control
		if c.position.x < T.CORPS_X * d - 2.0 or c.position.y >= (T.pied_y() - 8.0) * d or c.size.x < 300.0 * d: continue
		bas = maxf(bas, (c.position.y + c.size.y) / d)
	return (T.pied_y() - 16.0) - bas

## Le corps de la page occupe la hauteur utile à 1280×720 comme à 2560×1440 : pas de grand vide au-dessus des boutons du pied.
## La page est redessinée à chaque taille (la hauteur mesurée est gardée par taille d'écran), puis la taille d'origine revient.
func remplit(nom: String, vide_max := 64.0) -> void:
	var origine := root.size
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = taille
		for i in 3:
			await settle()
			app._render()
			await wait_engine()
		var vide := vide_bas()
		print("VIDE_BAS %s %dx%d : %d (au plus %d)" % [nom, taille.x, taille.y, int(vide), int(vide_max)])
		check(vide >= 0.0 and vide <= vide_max, "%s à %d×%d : le corps occupe la hauteur (vide sous le dernier bloc : %d, au plus %d)" % [nom, taille.x, taille.y, int(vide), int(vide_max)])
	root.size = origine
	for i in 3:
		await settle()
		app._render()
		await wait_engine()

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
	# Profil préparé par le wrapper (offres de vente reçues, courrier) ou carrière neuve.
	if attendu == null: await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	choisir_candidat()
	# Sous-ensemble « remplissage » (tests/godot-transferts-remplissage.cjs) : seulement les pages Réponse du club, Offre reçue et
	# Vente conclue, pour mesurer que leur corps occupe la hauteur sans dépendre des autres parcours.
	if OS.get_environment("CD_TRANSFERTS_SOUS_ENSEMBLE") == "remplissage":
		etape("offre_seule"); await offre_seule()
		etape("reponse_du_club"); await reponse_du_club()
		etape("vente_reception"); await vente_reception()
		finish()
		return
	etape("liste_vide"); await liste_vide()
	etape("offre_depuis_le_dossier"); await offre_depuis_le_dossier()
	etape("reponse_du_club"); await reponse_du_club()
	etape("revoir_puis_accepter"); await revoir_puis_accepter()
	etape("contrat_rupture"); await contrat_rupture()
	etape("contrat_et_accord"); await contrat_et_accord()
	etape("liste_avec_affaire"); await liste_avec_affaire()
	etape("offres_recues_lien"); await offres_recues_lien()
	etape("retour_offre_recue"); await retour_offre_recue()
	etape("vente_depuis_courrier"); await vente_depuis_courrier()
	etape("fiche_vers_affaire"); await fiche_vers_affaire()
	etape("fiche_offres_recues"); await fiche_offres_recues()
	etape("vente_reception"); await vente_reception()
	etape("libre_retour_fiche"); await libre_retour_fiche()
	etape("libre_contrat_et_accord"); await libre_contrat_et_accord()
	etape("libre_rupture"); await libre_rupture()
	etape("abandon"); await abandon()
	etape("niveau_observe"); await niveau_observe()
	finish()

## Trace de progression (lue avec CD_TRANSFERTS_VERBOSE=1) : étape, contrôles faits, page ouverte.
func etape(nom: String) -> void:
	print("ETAPE %s · %d contrôles · page %s" % [nom, checks, page_kind()])

func finish() -> void:
	print("TRANSFERTS_ECRANS ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

## Attend la réponse du moteur à une proposition à l'agent : le compte des propositions monte, ou l'affaire change d'étape ou de statut.
## Sans minuterie : le moteur tourne et l'affaire est relue à chaque tour (jamais lue avant la réponse).
func attendre_proposition(id: String, n_avant: int, secondes := 60) -> Dictionary:
	var until := Time.get_ticks_msec() + secondes * 1000
	var a := affaire_de(id)
	while Time.get_ticks_msec() < until:
		a = affaire_de(id)
		if int(a.get("propositions", {}).get("n", 0)) > n_avant or str(a.get("statut", "")) != "a_traiter" or int(a.get("etape", 0)) != 3: break
		await wait_engine()
	return a

## Un joueur d'un autre club, de 50 000 à 70 000 € (budget de départ du décor : 250 000 €) : le plus cher disponible sans clause.
func choisir_candidat() -> void:
	var meilleur := {}
	for c: Variant in app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []):
		if not c is Dictionary or not bool(c.get("available", false)) or c.get("clause") != null: continue
		if c.get("releaseReason") != null and str(c.get("releaseReason")) != "": continue
		if int(c.get("fee", 0)) < 50000 or int(c.get("fee", 0)) > 70000: continue
		if meilleur.is_empty() or int(c.fee) > int(meilleur.fee): meilleur = c
	check(not meilleur.is_empty(), "Un joueur d'un autre club achetable dans le budget")
	candidat = meilleur
	# Second joueur (rupture avec l'agent) : un autre candidat achetable.
	for c: Variant in app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []):
		if not c is Dictionary or str(c.get("id", "")) == str(candidat.get("id", "")) or not bool(c.get("available", false)) or c.get("clause") != null: continue
		if c.get("releaseReason") != null and str(c.get("releaseReason")) != "": continue
		if int(c.get("fee", 0)) < 30000 or int(c.get("fee", 0)) > 70000: continue
		if second.is_empty() or int(c.fee) > int(second.fee): second = c
	check(not second.is_empty(), "Un second joueur d'un autre club achetable (rupture avec l'agent)")

func candidat_marche(id: String) -> Dictionary:
	for c: Variant in app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []):
		if c is Dictionary and str(c.get("id", "")) == id: return c
	return {}

## Un joueur observé par la commande du jeu montre sa lettre en colonne Niv. En dernier : le calendrier avance.
func niveau_observe() -> void:
	var id := ""
	for c: Variant in app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []):
		if c is Dictionary and c.get("knowledge", {}).get("stage", "") == "unobserved" and c.get("scouting", {}).get("available", false):
			id = str(c.id)
			break
	check(not id.is_empty(), "Un joueur d'un autre club observable")
	if id.is_empty(): return
	if not await command("observe_player", {"playerId": id, "confirmed": true, "context": candidat_marche(id).scouting.get("context", {})}): return
	for _jour in 22:
		await Flow.settle_club_meetings(app, self, check)
		if not candidat_marche(id).get("scouting", {}).get("pending", false):
			await command("snapshot")
			if candidat_marche(id).get("knowledge", {}).get("stage", "") != "unobserved": break
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			if not await Flow.play_to_result(app, self, check): return
		elif not await command("advance_day", {"fromDate": app.model.meta.calendarToday}): return
	check(candidat_marche(id).get("knowledge", {}).get("stage", "") == "observed", "Rapport d'observation reçu")
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(6)
	Pages.ouvrir(app, "interclub")
	await settle(10)
	var recherche := node("InterclubSearch") as LineEdit
	if recherche != null:
		recherche.text = str(candidat_marche(id).get("name", ""))
		recherche.text_changed.emit(recherche.text)
		await settle(6)
	# Variante C : la ligne peut être dans une section repliée ; la lettre est une pastille (méta « lettre »).
	for section: String in ["hors", "indispos"]:
		if node("InterclubDeplier_" + section) != null: await press("InterclubDeplier_" + section)
	await settle(6)
	var pastille := node("InterclubNiveau_" + id.validate_node_name())
	var lettre := str(pastille.get_meta("lettre", "")) if pastille != null else "ligne absente"
	check(pastille != null and lettre not in ["?", "—", ""], "Marché entre clubs : joueur observé = lettre en colonne Niv. (%s)" % lettre)

## « Affaires en cours » sans affaire : pastille « Aucune affaire », retour au recrutement.
func liste_vide() -> void:
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(10)
	shot("transferts-0-recrutement-entete")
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
		check(node("Transfert_affaires_marche") is Button and node("PisteLigne_0") != null, "Aucune affaire : pistes et bouton vers le marché entre clubs")
		for i in 4:
			var piste := node("PisteLigne_%d" % i)
			if piste == null: continue
			var fiche := T.personne(app, str(piste.get_meta("player_id", "")))
			if str(fiche.get("knowledge", {}).get("stage", "")) in ["observed", "deep"]: continue
			check(node("PisteNiveau_%d" % i) is Label and (node("PisteNiveau_%d" % i) as Label).text == "—", "Piste jamais observée : aucune note")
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
	# Marché entre clubs : « Faire une offre » principal sur chaque carte, l'ancien accord en lien discret mais présent.
	Pages.ouvrir(app, "interclub")
	await settle(10)
	# Colonne Niv. (accord de Léo via le directeur, 30/11) : la lettre du staff est lue sans la fiche du club vendeur, et le tri
	# par niveau change l'ordre des lignes.
	var ordre := func() -> Array:
		var ids: Array = []
		for ligne: Node in app.root_content.find_children("InterclubLigne_*", "Button", true, false): ids.append(str(ligne.get_meta("player_id", "")))
		return ids
	# Règle de Léo (09/12) : le niveau d'un joueur jamais observé reste inconnu (la lettre d'un joueur observé : niveau_observe).
	# Variante C (08/12) : la lettre est une pastille ronde du staff (méta « lettre »), « ? » quand le staff ne sait rien.
	var inconnus := 0
	var devines: Array = []
	for etiquette: Node in app.root_content.find_children("InterclubNiveau_*", "", true, false):
		var joueur := str(etiquette.get_parent().get_meta("player_id", ""))
		if str(candidat_marche(joueur).get("knowledge", {}).get("stage", "")) != "unobserved": continue
		inconnus += 1
		if str(etiquette.get_meta("lettre", "")) != "?": devines.append("%s %s" % [joueur, str(etiquette.get_meta("lettre", ""))])
	check(inconnus >= 1 and devines.is_empty(), "Marché entre clubs : jamais observé = « ? » en colonne Niv. (%d lignes, %s)" % [inconnus, str(devines.slice(0, 3))])
	var avant: Array = ordre.call()
	check(await press("InterclubTri_niveau"), "Marché entre clubs : en-tête Niv. cliquable")
	await settle(10)
	var apres: Array = ordre.call()
	check(not apres.is_empty() and apres != avant, "Marché entre clubs : le tri par niveau change l'ordre des lignes")
	# La carte du candidat (recherche par son nom) : joueur achetable, donc boutons actifs.
	var recherche := node("InterclubSearch") as LineEdit
	if recherche != null:
		recherche.text = str(candidat.get("name", ""))
		recherche.text_changed.emit(recherche.text)
		await settle(6)
	# Accord de Léo via le directeur, 30/11 : le lien discret « Proposer l'accord » (ancien devis qui doublait le flux A1-A4) est
	# retiré avec l'ancienne fenêtre ; « Faire une offre » reste le seul chemin d'achat, mêmes contrôles sur lui (présent, visible,
	# actif, contour marqué) et la cible de clic d'au moins 24 px.
	var principal: Button = null
	for bouton: Node in app.root_content.find_children("InterclubTransfertOffre", "Button", true, false):
		if str(bouton.get_meta("player_id", "")) == id: principal = bouton as Button
	check(principal != null and principal.is_visible_in_tree(), "Marché entre clubs : « Faire une offre » présent et visible")
	check(app.root_content.find_children("InterclubOffer", "Button", true, false).is_empty(), "Marché entre clubs : plus de devis « Proposer l'accord » en double")
	if principal != null:
		check(not principal.disabled, "Marché entre clubs : « Faire une offre » actif pour le candidat achetable")
		check(principal.size.y >= 24.0, "Marché entre clubs : « Faire une offre » ≥ 24 px (%d)" % int(principal.size.y))
		var contour := principal.get_theme_stylebox("normal") as StyleBoxFlat
		check(contour != null and contour.border_width_left >= 1 and contour.border_color.a > 0.5 and contour.bg_color.a > 0.5, "Marché entre clubs : contour marqué sur « Faire une offre »")
		# « Faire une offre » plus grand et plus marqué que les liens discrets de sa ligne (nom du joueur, nom du club), mêmes
		# seuils que l'ancien contrôle face au lien « Proposer l'accord » : plus haut et plus large, contour sur le principal, aucun
		# sur le lien. Le lien du club occupe toute sa colonne (zone de clic) : sa largeur comparée est celle de son texte.
		var cle := id.validate_node_name()
		for lien_nom in ["InterclubNom_" + cle, "InterclubClub_" + cle]:
			var lien := node(lien_nom) as Button
			check(lien != null and lien.is_visible_in_tree(), "Marché entre clubs : lien discret %s présent" % lien_nom)
			if lien == null: continue
			var largeur_lien := lien.size.x
			if lien_nom.begins_with("InterclubClub_"):
				var police := lien.get_theme_font("font")
				largeur_lien = police.get_string_size(lien.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lien.get_theme_font_size("font_size")).x if police != null else lien.size.x
				# Nom long sur deux lignes : rien n'est dessiné au-delà de la boîte du lien.
				if lien.autowrap_mode != TextServer.AUTOWRAP_OFF: largeur_lien = minf(largeur_lien, lien.size.x)
			check(principal.size.y > lien.size.y and principal.size.x > largeur_lien, "Marché entre clubs : « Faire une offre » plus grand que le lien discret %s (%s contre %s × %d)" % [lien_nom, str(principal.size), str(lien.size.y), int(largeur_lien)])
			var plat := lien.get_theme_stylebox("normal") as StyleBoxFlat
			check(plat == null or plat.border_width_left == 0, "Marché entre clubs : aucun contour sur le lien discret " + lien_nom)
	shot("transferts-0-marche-entre-clubs")
	check(Pages.ouvrir_dossier(app, "interclub", id), "Dossier du joueur d'un autre club ouvert")
	await settle(10)
	var faire := node("TransfertFaireUneOffre") as Button
	check(faire != null, "Bouton « Faire une offre » sur le dossier")
	# Un vrai bouton : forme pleine (fond de panneau), contour ivoire marqué, grand, dans la tête du dossier (près du nom).
	if faire != null:
		var forme := faire.get_theme_stylebox("normal") as StyleBoxFlat
		check(forme != null and forme.border_width_left >= 1 and forme.border_color.a > 0.5 and forme.bg_color.a > 0.5, "Bouton « Faire une offre » : forme et contour marqués")
		check(faire.size.y >= 30 and faire.size.x >= 160 and faire.is_visible_in_tree() and faire.get_global_rect().position.y < node("ProspectProfileTabs").get_global_rect().position.y, "Bouton « Faire une offre » : grand et dans la tête du dossier")
		check(faire.get_theme_font_size("font_size") >= 16, "Bouton « Faire une offre » : texte lisible")
		shot("transferts-0-dossier-bouton")
	if faire != null: faire.pressed.emit()
	await wait_engine()
	await attendre("Transfert_offre_paliers")
	check(page_kind() == "offre_club" and node("RecrutementSubpage_offre_club") != null, "« Faire une offre » → page A1")
	check(node("Transfert_commun_frise") != null and int(node("Transfert_commun_frise").get_meta("etape", 0)) == 1, "Frise : étape 1 en cours")
	check(node("Transfert_commun_frise_1") != null and str(node("Transfert_commun_frise_1").get_meta("etat", "")) == "courante" and str(node("Transfert_commun_frise_2").get_meta("etat", "")) == "suivante", "Frise : étape en cours pleine, suivantes grisées")
	check(node("Transfert_commun_joueur") != null and node("Transfert_commun_nom") != null, "Bandeau du joueur et nom cliquable")
	var vue_club := T.club_vue(app, candidat.get("clubId"), str(candidat.get("club", "")))
	check(vue_club.has("color") or vue_club.has("presentation") or vue_club.has("slug"), "Écusson : l'identité du club (couleurs, forme) vient du catalogue, pas des seules initiales")
	check(node("Transfert_commun_fil") != null, "Fil des échanges (colonne de gauche)")
	await attendre("Transfert_commun_niveau", 10)
	check(node("Transfert_commun_niveau") != null, "Bandeau du joueur : le niveau est une lettre du staff (la fiche du club vendeur est redemandée si elle manque), jamais « ? »")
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
## Ouvre la page A1 depuis le dossier du candidat (sans le parcours complet du marché entre clubs).
func offre_seule() -> void:
	if candidat.is_empty(): return
	check(Pages.ouvrir_dossier(app, "interclub", str(candidat.id)), "Dossier du joueur d'un autre club ouvert")
	await settle(10)
	var faire := node("TransfertFaireUneOffre") as Button
	check(faire != null, "Bouton « Faire une offre » sur le dossier")
	if faire != null: faire.pressed.emit()
	await wait_engine()
	await attendre("Transfert_offre_paliers")
	check(page_kind() == "offre_club", "« Faire une offre » → page A1")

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
	await remplit("transferts-2-reponse-club")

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
		# Le club a dit « au moins X » : le staff le sait, les paliers sous ce minimum sont « Mal parti » (jamais « Incertain »).
		var minimum: Variant = affaire_candidat().get("club", {}).get("demandeMin")
		if minimum != null:
			var sous := 0
			for i in 5:
				var carte := node("Transfert_offre_palier_%d_carte" % i)
				if carte != null and carte.has_meta("fee") and int(carte.get_meta("fee")) < int(minimum):
					sous += 1
					check(str(carte.get_meta("accueil", "")) == "mal", "Revoir l'offre : palier %d sous la demande du club = Mal parti (%s)" % [i, str(carte.get_meta("accueil", ""))])
			check(sous >= 1, "Revoir l'offre : au moins un palier sous la demande du club (%d)" % sous)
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
	var resume := node("Transfert_affaires_resume_" + id) as Label
	check(resume != null and not resume.text.is_empty(), "Ligne : résumé de l'affaire")
	check(resume != null and not (str(affaires[0].get("statut", "")) == "conclu" and resume.text == "Arrivé au club"), "Ligne : jamais « Arrivé au club » (l'écran Accord dit « Arrivée … »)")
	check(node("Transfert_affaires_filtre_sens_achat") != null and node("Transfert_affaires_filtre_etat_a_traiter") != null, "Filtres en pastilles")
	await press("Transfert_affaires_filtre_sens_venteLien")
	check(node("Transfert_affaires_ligne_" + id) == null, "Filtre Ventes : l'affaire d'achat disparaît")
	await press("Transfert_affaires_filtre_sens_tousLien")
	check(node("Transfert_affaires_ligne_" + id) != null, "Filtre Tous : l'affaire revient")
	shot("transferts-0-affaires")

## « Offres reçues → » de l'entête du Recrutement (et le courrier « ventes » sans affaire) : le flux des affaires, jamais l'ancienne page.
## Plusieurs ventes ouvertes : la liste filtrée sur les ventes ; une seule : l'écran Offre reçue (V1).
func offres_recues_lien() -> void:
	var ouvertes: Array = T.affaires(app).filter(func(a: Variant): return a is Dictionary and T.vente(a) and str(a.get("statut", "")) in ["a_traiter", "en_attente", "reserve"])
	var attendue := "offre_recue" if ouvertes.size() == 1 else "affaires"
	for depart: String in ["entete", "courrier"]:
		Pages.fermer(app)
		await settle(10)
		if depart == "entete":
			var lien := node("OpenPlayerSales") as Button
			if lien == null and node("MarketShowAll") != null: await press("MarketShowAll")
			lien = node("OpenPlayerSales") as Button
			check(lien != null and lien.text.begins_with("Offres reçues"), "Entête du Recrutement : lien « Offres reçues → »")
			if lien == null: continue
			lien.pressed.emit()
		else:
			ClubMail.open_screen(app, "ventes", "")
		await wait_engine()
		await settle(10)
		check(page_kind() == attendue and page_kind() != "offres" and node("RecrutementSubpage_offres") == null, "Offres reçues (%s) : %s, pas l'ancienne page (%s)" % [depart, attendue, page_kind()])
		check(node("PlayerSales") == null or not node("PlayerSales").visible, "Offres reçues (%s) : aucune fenêtre" % depart)
		if attendue == "affaires":
			check(str(T.cache(app).get("sens", "")) == "vente", "Offres reçues (%s) : filtre Ventes actif" % depart)
			var toutes: Array = app.root_content.find_children("Transfert_affaires_ligne_*", "Button", true, false)
			check(toutes.size() >= mini(ouvertes.size(), 8), "Offres reçues (%s) : les ventes ouvertes sont listées (%d)" % [depart, toutes.size()])
			check(toutes.all(func(b: Node): return str(b.get_meta("affaire", "")).begins_with("v:")), "Offres reçues (%s) : uniquement des ventes" % depart)
			if depart == "entete": shot("transferts-0-offres-recues")
		else:
			check(node("Transfert_vente_accepter") != null, "Offres reçues (%s) : écran Offre reçue (V1)" % depart)
	Pages.fermer(app)
	await settle(6)
	T.cache(app)["sens"] = "tous"

## Retour de l'écran Offre reçue : d'où l'on vient. Depuis le Recrutement (entête), ← Retour et Échap reviennent au Recrutement ;
## depuis la liste des affaires, ils reviennent à la liste.
func retour_offre_recue() -> void:
	var ouvertes: Array = T.affaires(app).filter(func(a: Variant): return a is Dictionary and T.vente(a) and str(a.get("statut", "")) in ["a_traiter", "en_attente", "reserve"])
	if ouvertes.is_empty(): return
	for touche_echap: bool in [false, true]:
		Pages.fermer(app)
		await settle(10)
		T.ouvrir_affaire(app, ouvertes[0], T.origine(app))
		await wait_engine()
		await settle(10)
		check(page_kind() == "offre_recue", "Retour V1 (depuis le Recrutement) : l'écran Offre reçue est ouvert (%s)" % page_kind())
		var retour := node("RecrutementRetour") as Button
		check(retour != null and retour.text.contains("recrutement"), "Retour V1 (depuis le Recrutement) : le lien dit « Retour au recrutement »")
		if touche_echap:
			var touche := InputEventKey.new()
			touche.keycode = KEY_ESCAPE
			touche.physical_keycode = KEY_ESCAPE
			touche.pressed = true
			Input.parse_input_event(touche)
			await settle(10)
			touche.pressed = false
			Input.parse_input_event(touche)
		elif retour != null:
			retour.pressed.emit()
			await settle(10)
		check(page_kind().is_empty() and node("MarketScroll") != null, "Retour V1 (%s) : le Recrutement revient, pas la liste des affaires (%s)" % ["Échap" if touche_echap else "← Retour", page_kind()])
	# Depuis la liste : ← Retour revient à la liste.
	Pages.ouvrir(app, "affaires")
	await settle(10)
	T.ouvrir_affaire(app, ouvertes[0], {"kind": "affaires"})
	await wait_engine()
	await settle(10)
	var vers_liste := node("RecrutementRetour") as Button
	if vers_liste != null:
		vers_liste.pressed.emit()
		await settle(10)
	check(page_kind() == "affaires", "Retour V1 (depuis la liste) : la liste des affaires revient (%s)" % page_kind())
	Pages.fermer(app)
	await settle(6)

## Abandonner : l'affaire est abandonnée, retour à la liste.
func abandon() -> void:
	var a := affaire_candidat()
	if a.is_empty() or str(a.get("statut", "")) != "a_traiter": a = T.affaire_du_joueur(app, str(second.get("id", "")))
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

# --- A3 · Contrat avec l'agent, A4 · Accord -----------------------------------------------------------------------------------

## Dernière affaire d'achat d'un joueur (ouverte ou non).
func affaire_de(id: String) -> Dictionary:
	var trouvee := {}
	for a: Variant in T.affaires(app):
		if a is Dictionary and str(a.get("playerId", "")) == id and str(a.get("sens", "achat")) == "achat": trouvee = a
	return trouvee

## Discussion sujet par sujet (07/12/2026) : l'offre se compose (salaire réglé, durée en bouton) puis part par le seul
## bouton « Envoyer l'offre » (avant : un clic sur une case de la grille = envoi). Une « colonne » est un palier de salaire
## du devis du staff (meta « paliers » de la barre de réplique, même rang que l'ancienne grille).

## « Envoyer l'offre » s'il est actif (devis reçu, offre possible), sinon null.
func envoi_possible() -> Button:
	var bouton := node("Transfert_contrat_envoyer") as Button
	return bouton if bouton != null and not bouton.disabled and not bouton.is_queued_for_deletion() else null

func attendre_envoi(secondes := 15) -> Button:
	var until := Time.get_ticks_msec() + secondes * 1000
	while envoi_possible() == null and Time.get_ticks_msec() < until: await wait_engine()
	return envoi_possible()

## Salaire saisi comme le joueur : sujet Salaire, clic sur le montant, texte, Entrée (borné et ramené au pas par l'écran).
func regler_salaire(montant: int) -> bool:
	if node("Transfert_contrat_salaire_valeur") == null: await press("Transfert_contrat_sujet_salaireLien")
	var valeur := node("Transfert_contrat_salaire_valeur") as Button
	if valeur == null: return false
	valeur.pressed.emit()
	await process_frame
	var champ := node("Transfert_contrat_salaire_saisie") as LineEdit
	if champ == null: return false
	champ.text = str(montant)
	champ.text_submitted.emit(champ.text)
	await wait_engine()
	return true

## Première durée (1, 2 puis 3 saisons) avec laquelle l'offre peut partir, comme la première ligne cliquable de l'ancienne grille.
func duree_envoyable() -> bool:
	for duree in [1, 2, 3]:
		if not await press("Transfert_contrat_duree_%dLien" % duree): continue
		if await attendre_envoi(8) != null: return true
	return false

func paliers() -> Array:
	var barre := node("Transfert_contrat_grille")
	return barre.get_meta("paliers", []) if barre != null else []

## Offre au palier `colonne` (première durée possible) : prête à partir ; renvoie « Envoyer l'offre » ou null.
func composer(colonne: int) -> Button:
	await wait_engine()
	var p := paliers()
	if colonne >= p.size() or not await regler_salaire(int(p[colonne])): return null
	if not await duree_envoyable(): return null
	return envoi_possible()

## Compose puis envoie ; attend la nouvelle page (le devis se redemande après chaque réponse).
func proposer(colonne: int) -> bool:
	var bouton := await composer(colonne)
	if bouton == null: return false
	bouton.pressed.emit()
	await wait_engine()
	if page_kind() == "contrat_agent": await attendre("Transfert_contrat_grille", 8)
	return true

## Fenêtres d'erreur (AcceptDialog) visibles : textes, pour le message d'échec.
func dialogues_visibles() -> Array:
	var sortie: Array = []
	for n: Node in root.find_children("*", "AcceptDialog", true, false):
		if (n as Window).visible: sortie.append(str((n as AcceptDialog).dialog_text).left(80))
	return sortie

## Double clic rapide (deux appuis à une image d'écart) sur « Envoyer l'offre » : une seule proposition part, aucune
## fenêtre « Une décision est déjà en cours », la page reste celle du contrat ou passe à l'étape suivante.
func double_clic(colonne: int, player_id: String, n_avant: int) -> void:
	var bouton := await composer(colonne)
	check(bouton != null, "Double clic : offre prête à partir")
	if bouton == null: return
	var nom := str(bouton.name)
	bouton.pressed.emit()
	await process_frame
	var encore := node(nom) as Button
	if encore == null and is_instance_valid(bouton): encore = bouton
	if encore != null: encore.pressed.emit()
	for i in 4: await process_frame
	var dlg := dialogues_visibles()
	await wait_engine()
	dlg.append_array(dialogues_visibles())
	check(dlg.is_empty(), "Double clic rapide sur « Envoyer l'offre » : aucune fenêtre d'erreur · " + str(dlg))
	var n_apres := int(affaire_de(player_id).get("propositions", {}).get("n", 0))
	check(n_apres == n_avant + 1, "Double clic rapide : une seule proposition envoyée (%d → %d)" % [n_avant, n_apres])
	if page_kind() == "contrat_agent": await attendre("Transfert_contrat_grille", 8)
	check(page_kind() in ["contrat_agent", "accord"] and (node("Transfert_contrat_grille") != null or node("RecrutementSubpage_accord") != null or str(affaire_de(player_id).get("statut", "")) == "refuse"), "Double clic rapide : page cohérente (%s)" % page_kind())

## L'offre la plus mal accueillie par le staff : le salaire le plus bas permis (saisie sous le plancher, ramenée au
## minimum du moteur), sur la durée la plus mal accueillie (« Mal parti » d'abord) : la plus susceptible d'être refusée.
func composer_la_pire() -> Button:
	await wait_engine()
	if not await regler_salaire(1): return null
	await attendre_envoi(8)
	var rang := {"mal": 0, "incertain": 1, "bon": 2}
	var pire := -1
	var pire_rang := 99
	for duree in [1, 2, 3]:
		var b := node("Transfert_contrat_duree_%d" % duree)
		if b == null or node("Transfert_contrat_duree_%dLien" % duree) == null: continue
		var r := int(rang.get(str(b.get_meta("accueil", "bon")), 2))
		if r < pire_rang:
			pire_rang = r
			pire = duree
	if pire > 0: await press("Transfert_contrat_duree_%dLien" % pire)
	return await attendre_envoi(8)

func proposer_la_pire() -> bool:
	var bouton := await composer_la_pire()
	if bouton == null: return false
	bouton.pressed.emit()
	await wait_engine()
	if page_kind() == "contrat_agent": await attendre("Transfert_contrat_grille", 8)
	return true

## Joueur d'un autre club → « Faire une offre » → le palier le plus généreux dans le budget → (accepter sa demande) → A3.
func jusqu_au_contrat(c: Dictionary) -> bool:
	var id := str(c.id)
	check(Pages.ouvrir_dossier(app, "interclub", id), "Dossier du second joueur ouvert")
	await settle(10)
	var faire := node("TransfertFaireUneOffre") as Button
	if faire == null: return false
	faire.pressed.emit()
	await wait_engine()
	await attendre("Transfert_offre_paliers")
	var dernier := 4
	while dernier >= 0 and node("Transfert_offre_palier_%d" % dernier) == null: dernier -= 1
	if dernier < 0: return false
	await press("Transfert_offre_palier_%d" % dernier)
	if page_kind() == "reponse_club" and node("Transfert_reponse_accepter") != null: await press("Transfert_reponse_accepter")
	return page_kind() == "contrat_agent"

## Rupture : trois propositions basses ; l'agent finit par se fâcher (ou accepte) ; l'état est lisible et la sortie existe.
func contrat_rupture() -> void:
	if second.is_empty(): return
	if page_kind() != "affaires": Pages.ouvrir(app, "affaires")
	await settle(6)
	var arrive := await jusqu_au_contrat(second)
	check(arrive, "Second joueur : accord du club, page A3 (%s)" % page_kind())
	if not arrive: return
	await attendre("Transfert_contrat_grille")
	var id := str(second.id)
	print("ETAPE   paliers du second : %s · demande %s" % [str(paliers()), str(affaire_de(id).get("agent", {}))])
	for tour in 3:
		if page_kind() != "contrat_agent" or node("Transfert_contrat_grille") == null: break
		var n_avant := int(affaire_de(id).get("propositions", {}).get("n", 0))
		check(await proposer_la_pire(), "Proposition basse %d : composée puis envoyée" % (tour + 1))
		var a := await attendre_proposition(id, n_avant)
		check(int(a.get("propositions", {}).get("n", 0)) == n_avant + 1, "Proposition comptée (%d)" % (n_avant + 1))
		if str(a.get("statut", "")) == "a_traiter" and int(a.get("etape", 0)) == 3:
			check(str(a.get("reaction", "")) in ["satisfait", "reserve", "agace"], "Réaction de l'agent tirée du moteur (%s)" % str(a.get("reaction", "")))
			var lumiere := node("Transfert_contrat_reaction_%s" % str(a.reaction)) as Control
			check(lumiere != null and bool(lumiere.get_meta("allumee", false)), "La réaction de l'agent est allumée en pastille")
			check(node("Transfert_contrat_agent_humeur") != null, "Visage de l'agent : pastille d'humeur")
			check(node("Transfert_commun_fil_montant_%d" % (2 * (tour + 1) - 1)) != null, "Le fil s'allonge à chaque proposition")
			sans_effet_exact("A3 · après la proposition %d" % (tour + 1))
			if tour == 0: shot("transferts-3-contrat-reponse")
		else: break
	var fin := affaire_de(id)
	print("ETAPE   second : statut %s · propositions %s · réaction %s" % [str(fin.get("statut", "")), str(fin.get("propositions", {})), str(fin.get("reaction", ""))])
	if str(fin.get("statut", "")) == "refuse":
		check(page_kind() == "contrat_agent" and node("Transfert_contrat_ferme_etat") != null, "Rupture : état lisible sur la page")
		check(str(fin.get("reaction", "")) == "agace" and node("Transfert_contrat_ferme_reaction") != null, "Rupture : agent agacé")
		check(node("Transfert_contrat_grille") == null and node("Transfert_contrat_envoyer") == null, "Rupture : plus de réglage ni d'envoi")
		check(node("Transfert_contrat_abandonner") == null and node("Transfert_contrat_retour") != null, "Rupture : sortie par Retour")
		shot("transferts-3-contrat-rupture")
		check(await press("RecrutementRetour") and page_kind() == "dossier", "Rupture : ← Retour mène au dossier d'où l'offre est partie (%s)" % page_kind())
	else:
		# L'agent a accepté un salaire bas : accord de principe (A4), jamais signé ici ; Abandonner libère l'affaire.
		check(page_kind() == "accord" and node("Transfert_accord_signer") != null, "Second joueur : accord de principe à signer (%s)" % page_kind())
		check(await press("Transfert_accord_abandonner") and page_kind() == "affaires" and str(affaire_de(id).get("statut", "")) == "abandonne", "Abandonner à l'étape A4 : affaire abandonnée")

## A3 puis A4 du premier joueur : proposition médiane, puis la plus haute, accord, récapitulatif, signature, état conclu.
func contrat_et_accord() -> void:
	if candidat.is_empty(): return
	var id := str(candidat.id)
	var a := affaire_de(id)
	if a.is_empty() or str(a.get("statut", "")) != "a_traiter": return
	T.ouvrir_affaire(app, a)
	await settle(10)
	if page_kind() == "contrat_agent": await attendre("Transfert_contrat_grille")
	if page_kind() == "contrat_agent":
		check(node("Transfert_contrat_agent_nom") != null and node("Transfert_contrat_agent_visage") != null, "A3 : l'agent (visage et nom)")
		check(node("Transfert_contrat_demande_salaire") != null and node("Transfert_contrat_demande_saisons") != null, "A3 : sa demande, salaire et saisons")
		# Discussion sujet par sujet : un salaire réglable (cinq paliers du staff en repères) et un bouton par durée.
		await attendre_envoi(10)
		var barre := node("Transfert_contrat_grille")
		var saisons_devis: Array = barre.get_meta("saisons", []) if barre != null else []
		var boutons_duree := saisons_devis.filter(func(s): return node("Transfert_contrat_duree_%dLien" % int(s)) != null)
		check(paliers().size() == 5 and not saisons_devis.is_empty() and boutons_duree.size() == saisons_devis.size() and node("Transfert_contrat_salaire_valeur") != null, "A3 : salaire réglable (5 paliers du staff), un bouton par durée (%s · %s)" % [str(paliers()), str(saisons_devis)])
		# L'estimation du staff (Bon accueil / Incertain / Mal parti) suit le salaire affiché, pour chaque durée et sur le réglage.
		var accueils := saisons_devis.filter(func(s): return str(node("Transfert_contrat_duree_%d" % int(s)).get_meta("accueil", "")) in ["bon", "incertain", "mal"] if node("Transfert_contrat_duree_%d" % int(s)) != null else false)
		check(accueils.size() == saisons_devis.size() and (str(node("Transfert_contrat_salaire").get_meta("accueil", "")) in ["bon", "incertain", "mal"] or node("Transfert_contrat_hors_plafond") != null), "A3 : chaque durée porte l'accueil du staff")
		check(node("Transfert_contrat_propositions") != null and int(node("Transfert_contrat_propositions").get_meta("n", -1)) == 0 and int(node("Transfert_contrat_propositions").get_meta("max", 0)) == 3, "A3 : propositions 0 sur 3")
		for r in ["satisfait", "reserve", "agace"]: check(node("Transfert_contrat_reaction_" + r) != null and not bool(node("Transfert_contrat_reaction_" + r).get_meta("allumee", true)), "A3 : réaction « %s » éteinte avant la première proposition" % r)
		# Marge et repère seulement dans un championnat à plafond (jauges réglementaires).
		var plafonne := Jauges.a_masse(Jauges.donnees(app))
		check(node("Transfert_contrat_masse_montant") != null and node("Transfert_contrat_masse_barre") != null and (node("Transfert_contrat_masse_marge") != null) == plafonne, "A3 : masse salariale, barre et marge")
		check(node("Transfert_contrat_abandonner") != null and node("Transfert_contrat_retour") != null, "A3 : Retour et Abandonner")
		check(node("Transfert_contrat_confirmer") == null, "A3 : aucun bouton Confirmer")
		sans_effet_exact("A3 · avant d'agir")
		shot("transferts-3-contrat-debut")
		# Deux colonnes : la médiane, puis la plus haute, jusqu'à l'accord (3 propositions au plus).
		for colonne in [2, 4, 4]:
			if page_kind() != "contrat_agent" or node("Transfert_contrat_grille") == null: break
			var n_avant := int(affaire_de(id).get("propositions", {}).get("n", 0))
			check(await proposer(colonne), "A3 : l'offre composée part par « Envoyer l'offre »")
			var en_cours := await attendre_proposition(id, n_avant)
			if str(en_cours.get("statut", "")) == "a_traiter" and int(en_cours.get("etape", 0)) == 3:
				# La réponse du moteur est reçue : la réaction est l'un des trois mots, et lui seul est allumé en pastille.
				var reaction := str(en_cours.get("reaction")) if en_cours.get("reaction") != null else ""
				check(reaction in ["satisfait", "reserve", "agace"], "A3 : réaction de l'agent tirée du moteur après la réponse (« %s ») · %s" % [reaction, JSON.stringify(en_cours).left(500)])
				await attendre("Transfert_contrat_reaction_" + reaction, 10)
				var allumee := node("Transfert_contrat_reaction_%s" % reaction) as Control
				check(allumee != null and bool(allumee.get_meta("allumee", false)), "A3 : réaction « %s » allumée après la proposition" % reaction)
				for autre in ["satisfait", "reserve", "agace"]:
					if autre != reaction: check(node("Transfert_contrat_reaction_" + autre) != null and not bool(node("Transfert_contrat_reaction_" + autre).get_meta("allumee", true)), "A3 : réaction « %s » éteinte, seule « %s » est allumée" % [autre, reaction])
				shot("transferts-3-contrat-" + reaction)
	var apres := affaire_de(id)
	print("ETAPE   premier : statut %s · étape %s · propositions %s · réaction %s · page %s" % [str(apres.get("statut", "")), str(apres.get("etape", "")), str(apres.get("propositions", {})), str(apres.get("reaction", "")), page_kind()])
	if str(apres.get("statut", "")) == "refuse":
		check(node("Transfert_contrat_ferme_etat") != null, "Premier joueur : rupture lisible")
		return
	check(page_kind() == "accord" and node("RecrutementSubpage_accord") != null, "A4 : l'accord de principe suit l'accord de l'agent (%s)" % page_kind())
	var accord: Dictionary = apres.get("accord", {}) if apres.get("accord") is Dictionary else {}
	check(not accord.is_empty() and int(apres.get("etape", 0)) == 4, "A4 : étape 4, accord rempli")
	if accord.is_empty() or page_kind() != "accord": return
	# Récapitulatif de l'enjeu visible AVANT le clic.
	check(node("Transfert_accord_recap") != null and node("Transfert_accord_bandeau") != null and not bool(node("Transfert_accord_bandeau").get_meta("conclu", true)), "A4 : récapitulatif avant signature")
	check((node("Transfert_accord_indemnite") as Label).text == T.argent(accord.get("indemnite", 0)), "A4 : indemnité")
	check(node("Transfert_accord_salaire") != null and node("Transfert_accord_saisons") != null and node("Transfert_accord_arrivee") != null, "A4 : salaire, saisons, arrivée")
	check((node("Transfert_accord_budget_apres") as Label).text == T.argent(accord.get("budgetApres", 0)), "A4 : budget après")
	check(node("Transfert_accord_masse_apres") != null and node("Transfert_accord_effectif_apres") != null, "A4 : masse salariale et effectif après")
	check(node("Transfert_accord_signer") != null and node("Transfert_accord_confirmer") == null, "A4 : un seul bouton « Signer », jamais de Confirmer")
	check(node("Transfert_commun_frise") != null and int(node("Transfert_commun_frise").get_meta("etape", 0)) == 4, "A4 : frise à l'étape 4")
	sans_effet_exact("A4 · avant signature")
	shot("transferts-4-accord-avant")
	await remplit("transferts-4-accord-avant")
	var effectif_avant: int = (app.model.get("squad", []) as Array).size()
	check(await press("Transfert_accord_signer"), "A4 : un clic = signature")
	var signee := affaire_de(id)
	check(str(signee.get("statut", "")) == "conclu", "Affaire conclue · " + str(signee.get("statut", "")))
	check(page_kind() == "accord" and node("Transfert_accord_bandeau") != null and bool(node("Transfert_accord_bandeau").get_meta("conclu", false)), "A4 : l'écran devient « Accord conclu »")
	check(node("Transfert_accord_etat") != null and node("Transfert_accord_budget_delta") != null and node("Transfert_accord_masse_delta") != null and node("Transfert_accord_effectif_delta") != null, "A4 conclu : ▲/▼ du budget, de la masse et de l'effectif")
	var conclue: Dictionary = signee.get("accord", {}) if signee.get("accord") is Dictionary else {}
	var immediate := str(conclue.get("arrivee", "")) == "immediate"
	var effectif_apres: int = (app.model.get("squad", []) as Array).size()
	check(T.notre_joueur(app, id) == immediate and effectif_apres == effectif_avant + (1 if immediate else 0), "Joueur arrivé selon la période (%s : effectif %d → %d)" % [str(conclue.get("arrivee", "")), effectif_avant, effectif_apres])
	check(node("Transfert_accord_signer") == null and node("Transfert_accord_fiche") != null and node("Transfert_accord_recrutement") != null, "A4 conclu : Voir la fiche et Retour au recrutement")
	sans_effet_exact("A4 · conclu")
	shot("transferts-4-accord-conclu")
	await remplit("transferts-4-accord-conclu")
	check(await press("Transfert_accord_recrutement") and page_kind().is_empty(), "A4 conclu : Retour au recrutement")

# --- Joueur libre (affaire libre, 30/11/2026) : Contrat puis Accord, sans club ni rivaux -------------------------------------------

## Piste du marché (joueur sans club) disponible, sans affaire, la moins chère (prime à la signature dans le budget).
func joueur_libre(exclus: Array = []) -> Dictionary:
	var meilleur := {}
	for m: Variant in app.model.get("market", []):
		if not m is Dictionary or not bool(m.get("available", false)) or str(m.get("id", "")) in exclus: continue
		if not T.affaire_du_joueur(app, str(m.id)).is_empty() or T.notre_joueur(app, str(m.id)): continue
		# Demande d'au moins 2 000 € par semaine : sinon tous les paliers tombent au plancher (une seule colonne de salaires).
		if int(m.get("salary", 0)) < 2000: continue
		if meilleur.is_empty() or int(m.get("fee", 0)) < int(meilleur.get("fee", 0)): meilleur = m
	return meilleur

## Rôle à promettre : celui que la hiérarchie lui donne, sinon le premier que le club peut tenir.
func role_libre() -> String:
	for role in ["titulaire", "rotation", "espoir", "appoint"]:
		if node("Transfert_contrat_role_attendu") != null and node("Transfert_contrat_role_%sLien" % role) != null:
			var drapeau := node("Transfert_contrat_role_attendu")
			var pilule := node("Transfert_contrat_role_" + role)
			if pilule != null and absf(drapeau.position.x - (pilule.position.x + pilule.size.x + 6.0)) < 2.0: return role
	for role in ["rotation", "titulaire", "espoir", "appoint"]:
		if node("Transfert_contrat_role_%sLien" % role) != null: return role
	return ""

var libre_signe := ""

## Retour depuis la fiche (vérificateurs du 30/11) : fiche complète d'un joueur libre (route Recrutement) → « Approcher le
## joueur » → écran Contrat ; « ← Retour » puis Échap ramènent à CETTE fiche, jamais au tableau du Recrutement.
func libre_retour_fiche() -> void:
	var m := joueur_libre()
	# Accord de Léo via le directeur, 30/11 : plus de sortie silencieuse, aucune piste libre = échec explicite.
	if m.is_empty():
		check(false, "Retour fiche : une piste libre du marché disponible")
		return
	var id := str(m.id)
	var Fiche: Script = load("res://ui/immersive08/fiche_page.gd")
	for touche_echap: bool in [false, true]:
		Pages.fermer(app)
		await settle(6)
		check(app.navigation_controller.open_entity({"kind": "market", "id": id}), "Retour fiche : fiche complète du joueur libre ouverte")
		await wait_engine()
		await settle(10)
		check(str(Fiche.actuelle(app).get("joueur", {}).get("id", "")) == id, "Retour fiche : la fiche du joueur libre est affichée")
		check(await press("OfferRecruitment"), "Retour fiche : « Approcher le joueur » cliquable sur la fiche")
		await attendre("Transfert_contrat_grille")
		check(page_kind() == "contrat_agent", "Retour fiche : l'écran Contrat est ouvert (%s)" % page_kind())
		var lien := node("RecrutementRetour") as Button
		check(lien != null and lien.text.contains("fiche"), "Retour fiche : le lien dit « Retour à la fiche » (%s)" % (lien.text if lien != null else "absent"))
		if touche_echap:
			var touche := InputEventKey.new()
			touche.keycode = KEY_ESCAPE
			touche.physical_keycode = KEY_ESCAPE
			touche.pressed = true
			Input.parse_input_event(touche)
			await settle(10)
			touche.pressed = false
			Input.parse_input_event(touche)
		elif lien != null:
			lien.pressed.emit()
		await wait_engine()
		await settle(10)
		check(page_kind().is_empty() and str(Fiche.actuelle(app).get("joueur", {}).get("id", "")) == id, "Retour fiche (%s) : la fiche du joueur revient, pas le tableau (%s, fiche %s)" % ["Échap" if touche_echap else "← Retour", page_kind(), str(app.management_ui.get("fiche_joueur"))])
		shot("transferts-libre-retour-fiche-" + ("echap" if touche_echap else "lien"))
	app.management_ui.erase("fiche_joueur")
	Pages.fermer(app)
	await settle(6)
	# « Faire une offre » depuis le Marché entre clubs : le lien dit la vraie destination, et Échap y ramène.
	var cid := ""
	for c: Variant in app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []):
		var pid := str(c.get("playerId", c.get("id", ""))) if c is Dictionary else ""
		if not pid.is_empty() and bool(c.get("available", false)) and T.affaire_du_joueur(app, pid).is_empty() and not T.candidat_interclub(app, pid).is_empty(): cid = pid; break
	check(not cid.is_empty(), "Retour marché : un joueur d'un autre club disponible")
	if cid.is_empty(): return
	Pages.ouvrir(app, "interclub")
	await settle(10)
	T.approcher(app, cid, {"kind": "interclub"})
	await wait_engine()
	await settle(10)
	var lien_m := node("RecrutementRetour") as Button
	check(lien_m != null and lien_m.text.contains("marché entre clubs"), "Retour marché : le lien dit « Retour au marché entre clubs » (%s)" % (lien_m.text if lien_m != null else "absent"))
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.physical_keycode = KEY_ESCAPE
	echap.pressed = true
	Input.parse_input_event(echap)
	await settle(10)
	echap.pressed = false
	Input.parse_input_event(echap)
	await wait_engine()
	await settle(10)
	check(page_kind() == "interclub", "Retour marché (Échap) : le Marché entre clubs revient, comme le dit le lien (%s)" % page_kind())
	Pages.fermer(app)
	await settle(6)

## Reprise de la géométrie « recrutement » de small-window-contracts.gd (accord de Léo via le directeur, 30/11) : l'offre au
## joueur libre est l'écran Contrat ; la page entière tient dans la fenêtre (à 1 px près, même seuil) aux cinq tailles de
## l'ancien contrôle, et les pièces de l'offre (rôles, prime, clause, grille, retour) restent dans la fenêtre.
func libre_geometrie() -> void:
	var taille_initiale := root.size
	for resolution in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1440,900),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size = resolution
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(resolution)
		app._render()
		await settle(10)
		await wait_engine()
		var vue := Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size)).grow(1)
		var page := node("RecrutementSubpage_contrat_agent")
		check(page != null and vue.encloses(page.get_global_rect()), "Libre : écran Contrat dans la fenêtre %s (%s)" % [str(resolution), str(page.get_global_rect()) if page != null else "absent"])
		for id in ["Transfert_contrat_role_rotation", "Transfert_contrat_sujet_prime", "Transfert_contrat_recap_prime", "Transfert_contrat_recap_clause", "Transfert_contrat_grille", "Transfert_contrat_envoyer", "Transfert_contrat_retour"]:
			var piece := node(id)
			check(piece != null and vue.encloses(piece.get_global_rect()), "Libre : %s dans la fenêtre %s" % [id, str(resolution)])
	root.size = taille_initiale
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille_initiale)
	app._render()
	await settle(10)
	await wait_engine()

func libre_contrat_et_accord() -> void:
	var m := joueur_libre()
	check(not m.is_empty(), "Libre : une piste disponible sur le marché")
	if m.is_empty(): return
	var id := str(m.id)
	T.approcher(app, id)
	await wait_engine()
	await attendre("Transfert_contrat_grille")
	check(page_kind() == "contrat_agent", "Libre : « Approcher le joueur » ouvre le Contrat avec l'agent (%s)" % page_kind())
	check(T.affaire_du_joueur(app, id).is_empty(), "Libre : aucune affaire avant la première proposition")
	var frise := node("Transfert_commun_frise")
	if frise == null: frise = app.find_child("Transfert_commun_frise", true, false) as Control
	check(frise != null and frise.find_child("Transfert_commun_frise_2", true, false) != null and frise.find_child("Transfert_commun_frise_3", true, false) == null and int(frise.get_meta("etape", 0)) == 1, "Libre : frise à 2 étapes (Contrat, Accord)")
	check(node("Transfert_commun_libre") != null and node("Transfert_commun_club") == null, "Libre : pastille « Libre » à la place du club")
	for role in ["titulaire", "rotation", "espoir", "appoint"]: check(node("Transfert_contrat_role_" + role) != null, "Libre : rôle promis proposé · " + role)
	# Discussion sujet par sujet : prime et clause sont des sujets (rangée Sujets) et des lignes du récapitulatif.
	check(node("Transfert_contrat_sujet_primeLien") != null and node("Transfert_contrat_recap_prime") != null, "Libre : prime à la signature proposée (sujet et récapitulatif)")
	check(node("Transfert_contrat_sujet_clauseLien") != null and node("Transfert_contrat_recap_clause") != null, "Libre : clause proposée (sujet et récapitulatif)")
	check(node("Transfert_contrat_abandonner") == null and node("Transfert_contrat_retour") != null, "Libre : rien à abandonner tant qu'aucune proposition n'est partie")
	check(node("Transfert_contrat_confirmer") == null, "Libre : aucun bouton Confirmer")
	check(envoi_possible() == null and node("Transfert_contrat_envoyer") != null, "Libre : rôle à promettre avant toute proposition (« Envoyer l'offre » grisé)")
	sans_effet_exact("Libre · contrat avant d'agir")
	shot("transferts-libre-contrat-debut")
	await libre_geometrie()
	var role := role_libre()
	check(not role.is_empty() and await press("Transfert_contrat_role_%sLien" % role), "Libre : un clic promet le rôle (%s)" % role)
	check(await attendre_envoi() != null, "Libre : offre possible une fois le rôle promis · " + noms())
	# Prime (+ un pas) et clause (« Sans » → premier montant) : sujets choisis, réglages − / +, l'offre entière les porte.
	check(await press("Transfert_contrat_sujet_primeLien") and await press("Transfert_contrat_prime_plus"), "Libre : un clic augmente la prime")
	if node("Transfert_contrat_sujet_clauseLien") != null: check(await press("Transfert_contrat_sujet_clauseLien") and await press("Transfert_contrat_clause_plus"), "Libre : un clic choisit une clause")
	await attendre_envoi()
	var envoi_prevu: Dictionary = node("Transfert_contrat_envoyer").get_meta("envoi", {}) if node("Transfert_contrat_envoyer") != null else {}
	check(str(envoi_prevu.get("role", "")) == role and int(envoi_prevu.get("prime", 0)) > 0 and (node("Transfert_contrat_sujet_clauseLien") == null or int(envoi_prevu.get("clauseMontant", 0)) > 0), "Libre : rôle, prime et clause dans l'offre entière · " + JSON.stringify(envoi_prevu))
	var haute := paliers().size() - 1
	check(haute >= 0, "Libre : paliers du staff connus une fois le rôle promis · " + noms())
	shot("transferts-libre-contrat-conditions")
	var affaire_id := ""
	var premier := true
	for colonne in [haute, haute, haute]:
		if page_kind() != "contrat_agent" or node("Transfert_contrat_grille") == null: break
		var n_avant := int(affaire_de(id).get("propositions", {}).get("n", 0))
		if premier: await double_clic(colonne, id, n_avant)
		else: check(await proposer(colonne), "Libre : l'offre composée part par « Envoyer l'offre »")
		premier = false
		var en_cours := affaire_de(id)
		var until := Time.get_ticks_msec() + 30000
		while (en_cours.is_empty() or (int(en_cours.get("propositions", {}).get("n", 0)) <= n_avant and str(en_cours.get("statut", "")) == "a_traiter" and int(en_cours.get("etape", 0)) == 3)) and Time.get_ticks_msec() < until:
			await wait_engine()
			en_cours = affaire_de(id)
		check(bool(en_cours.get("libre", false)) and int(float(str(en_cours.get("clubId", 0)))) == -1, "Libre : la première proposition crée l'affaire libre · " + JSON.stringify(en_cours).left(300))
		affaire_id = str(en_cours.get("id", ""))
	var a := affaire_de(id)
	if str(a.get("statut", "")) != "a_traiter" or int(a.get("etape", 0)) != 4:
		check(str(a.get("statut", "")) == "refuse", "Libre : accord ou rupture après 3 propositions hautes (%s)" % str(a.get("statut", "")))
		return
	check(page_kind() == "accord" and node("RecrutementSubpage_accord") != null, "Libre : l'accord suit l'accord de l'agent (%s)" % page_kind())
	var accord: Dictionary = a.get("accord", {}) if a.get("accord") is Dictionary else {}
	check(node("Transfert_accord_recap") != null and bool(node("Transfert_accord_recap").get_meta("libre", false)), "Libre A4 : récapitulatif d'un joueur libre")
	check(node("Transfert_accord_vendeur") == null and app.root_content.find_children("Transfert_accord_ecart*", "", true, false).is_empty(), "Libre A4 : ni club vendeur ni clubs écartés")
	check((node("Transfert_accord_indemnite") as Label).text == T.argent(accord.get("indemnite", 0)), "Libre A4 : prime à la signature")
	check(not textes().any(func(t: String): return t.to_lower().contains("indemnit")), "Libre A4 : « Prime », jamais « indemnité »")
	check(node("Transfert_commun_libre") != null, "Libre A4 : pastille « Libre »")
	check(str(accord.get("arrivee", "")) == "immediate", "Libre A4 : arrivée immédiate")
	sans_effet_exact("Libre · accord avant signature")
	shot("transferts-libre-accord-avant")
	check(await press("Transfert_accord_signer"), "Libre A4 : un clic = signature")
	var signee := affaire_de(id)
	check(str(signee.get("statut", "")) == "conclu" and T.notre_joueur(app, id), "Libre : affaire conclue, joueur dans l'effectif (%s)" % str(signee.get("statut", "")))
	check(node("Transfert_accord_bandeau") != null and bool(node("Transfert_accord_bandeau").get_meta("conclu", false)), "Libre : « Accord conclu »")
	shot("transferts-libre-accord-conclu")
	libre_signe = id
	# Affaires en cours : la ligne porte la pastille « Libre ».
	Pages.ouvrir(app, "affaires")
	await settle(8)
	check(node("Transfert_affaires_libre_" + affaire_id.validate_node_name()) != null, "Affaires en cours : pastille « Libre » sur la ligne")
	await press("RecrutementRetour")

## Rupture avec l'agent (propositions les plus basses) : le joueur est fermé jusqu'au lendemain (D4), en pastille.
func libre_rupture() -> void:
	var m := joueur_libre([libre_signe])
	# Accord de Léo via le directeur, 30/11 : plus de sortie silencieuse ; chaque cas manquant est un échec explicite, pour que
	# la pastille « Fermé jusqu'à demain » soit toujours contrôlée (3 propositions au plus, patience ≤ 3 : la rupture est sûre).
	if m.is_empty():
		check(false, "Libre rupture : une deuxième piste libre du marché disponible")
		return
	var id := str(m.id)
	T.approcher(app, id)
	await wait_engine()
	await attendre("Transfert_contrat_grille")
	var role := role_libre()
	if role.is_empty() or not await press("Transfert_contrat_role_%sLien" % role):
		check(false, "Libre rupture : un rôle promis cliquable (%s)" % role)
		return
	await attendre_envoi()
	for tour in 3:
		if page_kind() != "contrat_agent" or node("Transfert_contrat_grille") == null: break
		check(await proposer_la_pire(), "Libre rupture : proposition basse %d" % (tour + 1))
		await wait_engine()
	var fin := affaire_de(id)
	print("ETAPE   libre rupture : statut %s · propositions %s" % [str(fin.get("statut", "")), str(fin.get("propositions", {}))])
	if str(fin.get("statut", "")) != "refuse":
		check(false, "Libre rupture : l'agent rompt après les propositions basses (statut %s)" % str(fin.get("statut", "")))
		return
	check(node("Transfert_contrat_ferme_etat") != null and node("Transfert_contrat_refus_ferme") != null, "Libre rupture : « Fermé jusqu'à demain » en pastille")
	shot("transferts-libre-rupture")
	# Nouvelle approche le même jour : la page s'ouvre, le refus « fermé » en pastille, aucune case cliquable.
	Pages.fermer(app)
	await settle(4)
	T.approcher(app, id)
	await wait_engine()
	await attendre("Transfert_contrat_refus_ferme", 15)
	check(node("Transfert_contrat_refus_ferme") != null and envoi_possible() == null, "Libre rupture : nouvelle approche fermée jusqu'au lendemain")

# --- V1 · Offre reçue ---------------------------------------------------------------------------------------------------------

func offre_attendue(cle: String) -> Dictionary:
	if attendu == null: return {}
	for o: Variant in (attendu as Dictionary).get("offres", []):
		if o is Dictionary and str(o.get("id", "")) == cle: return o
	return {}

func affaire_vente(cle: String) -> Dictionary:
	return T.affaire(app, "v:" + cle)

func ouvrir_vente(cle: String) -> void:
	var a := affaire_vente(cle)
	check(not a.is_empty(), "Affaire de vente « %s » dans la liste" % cle)
	if a.is_empty(): return
	T.ouvrir_affaire(app, a, {"kind": "affaires"})
	await wait_engine()
	await settle(10)

## Courrier portant l'id d'une affaire : « Ouvrir l'offre » mène à l'écran de l'offre, pas à la liste des ventes.
func vente_depuis_courrier() -> void:
	if attendu == null: return
	var mails: Array = app.model.get("clubLife", {}).get("clubMail", {}).get("mails", [])
	var porte := mails.filter(func(m: Variant): return m is Dictionary and str(m.get("affaireId", "")) == "v:godot-offre")
	check(not porte.is_empty(), "Courrier d'offre : il porte l'id de l'affaire")
	check(ClubMail.caption("ventes", "v:godot-offre") == "Ouvrir l’offre" and ClubMail.caption("affaire", "a1") == "Ouvrir l’affaire" and ClubMail.route_of("affaire") == "Recrutement", "Courrier : libellés et route de l'affaire")
	ClubMail.open_screen(app, "ventes", "", "v:godot-offre")
	await wait_engine()
	await settle(10)
	check(page_kind() == "offre_recue" and node("RecrutementSubpage_offre_recue") != null, "Courrier → écran de l'offre (%s)" % page_kind())
	check(str(app.management_ui.get("recrutement_page", {}).get("id", "")) == "v:godot-offre", "Courrier : l'offre du courrier, pas une autre")
	Pages.fermer(app)
	await settle(6)

## Fiche du joueur : la pastille « Affaire · … » ouvre l'écran de l'affaire (ici la vente d'un de nos joueurs).
func fiche_vers_affaire() -> void:
	if attendu == null: return
	var a := affaire_vente("godot-offre")
	var joueur := str(a.get("playerId", ""))
	check(not joueur.is_empty(), "Affaire de vente : le joueur concerné est connu")
	if joueur.is_empty(): return
	check(app.navigation_controller.open_entity({"kind": "player", "id": joueur}), "Fiche du joueur de l'offre ouverte")
	await wait_engine()
	await settle(10)
	var pastille := node("FicheAffaireTransfert") as Control
	check(pastille != null and pastille.is_visible_in_tree(), "Fiche joueur : pastille « Affaire · … » visible")
	var lien := node("FicheAffaireTransfertLien") as Button
	check(lien != null, "Fiche joueur : la pastille d'affaire est cliquable")
	if lien == null: return
	lien.pressed.emit()
	await wait_engine()
	await settle(10)
	check(page_kind() == "offre_recue" and str(app.management_ui.get("recrutement_page", {}).get("id", "")) == "v:godot-offre", "Pastille d'affaire → écran de l'affaire (%s)" % page_kind())
	Pages.fermer(app)
	await settle(6)

## Fiche du joueur : « Offres reçues » ouvre le flux des affaires (l'écran Offre reçue de CE joueur), jamais l'ancienne fenêtre.
func fiche_offres_recues() -> void:
	if attendu == null: return
	var a := affaire_vente("godot-offre")
	var joueur := str(a.get("playerId", ""))
	if joueur.is_empty(): return
	# Le bouton est sur l'onglet Contrat de la fiche (carte « Marché des transferts »).
	app.management_ui.immersive_player_tab = 3
	check(app.navigation_controller.open_entity({"kind": "player", "id": joueur}), "Fiche (Offres reçues) : fiche du joueur ouverte")
	await wait_engine()
	await settle(10)
	var bouton := node("PlayerSaleOffers") as Button
	check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled and bouton.text.begins_with("Offres reçues"), "Fiche : bouton « Offres reçues » visible")
	if bouton == null: return
	shot("transferts-0-fiche-offres-recues")
	bouton.pressed.emit()
	await wait_engine()
	await settle(10)
	check(page_kind() == "offre_recue" and str(app.management_ui.get("recrutement_page", {}).get("id", "")) == "v:godot-offre", "Fiche → Offres reçues : l'écran Offre reçue de ce joueur (%s)" % page_kind())
	check(node("RecrutementSubpage_offres") == null and (node("PlayerSales") == null or not node("PlayerSales").visible), "Fiche → Offres reçues : ni ancienne page ni fenêtre")
	shot("transferts-0-fiche-offres-recues-ecran")
	Pages.fermer(app)
	await settle(6)

## Trois offres : accepter, demander plus puis accepter, acceptation bloquée puis refuser.
func vente_reception() -> void:
	if attendu == null: return
	# 1. Offre acceptable : lecture complète avant le clic, puis « demander plus ».
	await ouvrir_vente("godot-offre")
	var offre := offre_attendue("godot-offre")
	check(page_kind() == "offre_recue", "V1 ouverte (%s)" % page_kind())
	check(node("Transfert_commun_frise_3") != null and node("Transfert_commun_frise_4") == null and int(node("Transfert_commun_frise").get_meta("etape", 0)) == 1, "V1 : frise à trois étapes, étape 1")
	check(node("Transfert_vente_acheteur") != null, "V1 : club acheteur")
	check(node("Transfert_vente_offre") != null and (node("Transfert_vente_offre") as Label).text == T.argent(offre.get("fee", 0)), "V1 : montant de l'offre")
	check(node("Transfert_vente_jugement") != null and node("Transfert_vente_echeance") != null and node("Transfert_vente_origine") != null, "V1 : jugement du staff, échéance, origine")
	# Valeurs exactes lues avant le clic : caisse + montant de l'offre, budget après = disponible réel
	# après la vente (budgetAfter), effectif après = effectif actuel − 1 (et squadAfter du moteur quand l'offre le porte), ▼ 1.
	var Vente: Script = load("res://ui/immersive08/transfert_vente.gd")
	var disponible_v1 := int(Vente.instantane(app).disponible)
	# Offre du moteur (vente en cours de l'affaire) : c’est elle qui porte le disponible après la vente (budgetAfter).
	var offre_moteur: Dictionary = Vente.offre_de(app, affaire_vente("godot-offre"))
	var budget_v1 := node("Transfert_vente_budget_apres") as Label
	var caisse_v1 := ""
	var caisse_noeud := node("Transfert_vente_caisse")
	if caisse_noeud != null:
		for n: Node in [caisse_noeud] + caisse_noeud.find_children("*", "Label", true, false):
			if n is Label: caisse_v1 += (n as Label).text + " "
	check(not offre_moteur.is_empty() and budget_v1 != null and budget_v1.text == T.argent(int(offre_moteur.get("budgetAfter", -1))) and caisse_v1.contains("+" + T.argent(offre.get("fee", 0))), "V1 : ce qui revient au budget (%s, %s ; disponible %d + %s)" % [budget_v1.text if budget_v1 != null else "—", caisse_v1, disponible_v1, str(offre_moteur.get("budgetAfter", "—"))])
	var effectif_v1 := node("Transfert_vente_effectif_apres") as Label
	var effectif_attendu := int(offre_moteur.get("squadAfter", app.model.squad.size() - 1))
	check(effectif_v1 != null and effectif_v1.text == str(effectif_attendu) and effectif_attendu == app.model.squad.size() - 1 and node("Transfert_vente_effectif_delta") != null and (node("Transfert_vente_effectif_delta") as Label).text == "▼ 1", "V1 : effectif après (▼ 1) : %s / %d" % [effectif_v1.text if effectif_v1 != null else "—", effectif_attendu])
	check(node("Transfert_vente_vestiaire") != null and node("Transfert_vente_supporters") != null and node("Transfert_vente_president") != null, "V1 : vestiaire, supporters, président en pastilles")
	check(node("Transfert_vente_mutations") != null and node("Transfert_vente_depart") != null, "V1 : période des mutations et date d'effet")
	check(node("Transfert_vente_accepter") != null and not (node("Transfert_vente_accepter") as Button).disabled and node("Transfert_vente_refuser") != null, "V1 : Accepter et Refuser")
	for pct in [5, 10, 15]:
		check(node("Transfert_vente_plus_%d" % pct) != null and node("Transfert_vente_plus_%d_accueil" % pct) != null, "V1 : « Demander plus » +%d %%, accueil du staff" % pct)
	check(node("Transfert_vente_confirmer") == null, "V1 : aucun bouton Confirmer")
	sans_effet_exact("V1 · avant d'agir", true)
	shot("transferts-5-offre-recue")
	await remplit("transferts-5-offre-recue")
	# Échap = ← Retour (raccourci du jeu) : retour à la liste des affaires, puis l'offre se rouvre.
	var touche := InputEventKey.new()
	touche.keycode = KEY_ESCAPE
	touche.physical_keycode = KEY_ESCAPE
	touche.pressed = true
	Input.parse_input_event(touche)
	await settle(8)
	check(page_kind() == "affaires", "V1 : Échap revient à la liste des affaires (%s)" % page_kind())
	touche.pressed = false
	Input.parse_input_event(touche)
	await ouvrir_vente("godot-offre")
	check(await press("Transfert_vente_plus_5"), "V1 : un clic sur +5 % envoie la demande")
	var echange := affaire_vente("godot-offre")
	check(str(echange.get("statut", "")) in ["a_traiter", "refuse"] and (echange.get("echanges", []) as Array).size() >= 3, "V1 : le fil s'allonge (demande puis réponse de l'acheteur)")
	var bandeau := node("Transfert_vente_bandeau") as Control
	check(bandeau != null and str(bandeau.get_meta("etat", "")) in ["relevee", "retiree"], "V1 : « Il relève » ou « Il se retire » (%s)" % (str(bandeau.get_meta("etat", "")) if bandeau != null else "aucun bandeau"))
	shot("transferts-5-offre-releve")
	if bandeau != null and str(bandeau.get_meta("etat", "")) == "relevee":
		check(node("Transfert_vente_offre_delta") != null, "V1 relevée : ▲ du montant")
		check(node("Transfert_vente_plus_5") == null, "V1 relevée : plus de nouvelle demande")
		check(await press("Transfert_vente_accepter"), "V1 relevée : Accepter")
	var reglee := str(affaire_vente("godot-offre").get("statut", ""))
	print("ETAPE   vente godot-offre : %s" % reglee)
	check(reglee in ["conclu", "refuse"], "V1 : l'offre est réglée (%s)" % reglee)
	if reglee == "conclu":
		check(str(node("Transfert_vente_bandeau").get_meta("etat", "")) == "conclue" and node("Transfert_vente_budget_delta") != null and node("Transfert_vente_effectif_delta") != null or str(node("Transfert_vente_bandeau").get_meta("etat", "")) == "conclue", "V1 conclue : bandeau vert")
		check(int(node("Transfert_commun_frise").get_meta("etape", 0)) == 4 and str(node("Transfert_commun_frise_3").get_meta("etat", "")) == "fait", "V1 conclue : frise toute cochée")
		check(node("Transfert_vente_accepter") == null and node("Transfert_vente_recrutement") != null, "V1 conclue : sortie vers le recrutement")
		sans_effet_exact("V1 · conclue", true)
		shot("transferts-5-vente-conclue")
		await remplit("transferts-5-vente-conclue")
	check(await press("RecrutementRetour"), "V1 : ← Retour")
	# 2. Offre dont l'acheteur n'a plus les moyens : Accepter grisé avec sa pastille ; Refuser.
	await ouvrir_vente("godot-fauche")
	var bloque := node("Transfert_vente_accepter") as Button
	check(bloque != null and bloque.disabled and node("Transfert_vente_bloque") != null, "V1 : acceptation bloquée (grisée, pastille)")
	check(await press("Transfert_vente_refuser"), "V1 : un clic sur Refuser")
	check(str(affaire_vente("godot-fauche").get("statut", "")) == "refuse", "V1 : offre refusée")
	var refus := node("Transfert_vente_bandeau") as Control
	check(refus != null and str(refus.get_meta("etat", "")) == "refusee" and node("Transfert_vente_affaires") != null, "V1 refusée : état lisible et sortie")
	var aucun := node("Transfert_vente_budget_aucun") as Label
	check(aucun != null and aucun.text == "—", "V1 refusée : « Reviendra au budget » dit « — », jamais vide")
	check(node("Transfert_commun_frise_2") != null and str(node("Transfert_commun_frise_2").get_meta("etat", "")) == "courante", "V1 refusée : la page est à l'étape 2")
	shot("transferts-5-offre-refusee")
	# 3. Offre spontanée : un clic sur Accepter = vente conclue.
	await ouvrir_vente("godot-spontanee")
	if node("Transfert_vente_accepter") != null and not (node("Transfert_vente_accepter") as Button).disabled:
		check(await press("Transfert_vente_accepter"), "V1 : Accepter en un clic")
		check(str(affaire_vente("godot-spontanee").get("statut", "")) == "conclu", "V1 : vente conclue en un clic")
	# La liste des affaires montre l'achat et les ventes.
	Pages.ouvrir(app, "affaires")
	await settle(10)
	check(node("Transfert_affaires_filtre_sens_vente") != null, "Liste : ventes et achats dans la même liste")
	var ligne_refusee := node("Transfert_affaires_ligne_" + "v:godot-fauche".validate_node_name())
	var etape_liste := ligne_refusee.find_child("Transfert_affaires_etape_2", true, false) if ligne_refusee != null else null
	check(etape_liste != null and str(etape_liste.get_meta("etat", "")) == "courante", "Liste : vente refusée à l'étape 2, comme sa page")
	shot("transferts-0-affaires-achat-vente")
	check(await press("RecrutementRetour") and page_kind().is_empty(), "← Retour : la liste du recrutement")
