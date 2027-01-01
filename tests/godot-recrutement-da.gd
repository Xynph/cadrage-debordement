extends SceneTree
## Recrutement, direction artistique « Besoins en tête » + « Ce que coûte l'offre » (choix de Léo du 19/11/2026), Godot réel +
## worker réel, carrière Monde :
## - plus de fiche fixe à droite : le tableau prend la largeur ; clic sur un nom = fiche complète, survol = mini-fiche ;
## - aucune couleur or dans l'écran (l'or est réservé à Continuer, dans la coque) ;
## - le bloc « Ce que coûte l'offre » suit la piste choisie et porte la seule action principale (OfferRecruitment) ;
## - relève, marché entre clubs, offres reçues, missions et offre au joueur sont des sous-pages (retour + Échap), jamais des fenêtres ;
## - tout ce qui ressemble à un lien ou à un bouton de l'écran change d'écran ou agit : aucune petite fenêtre ouverte.
## Imprime une ligne RECRUTEMENT_DA {checks, failures}. Captures (rendu graphique) : CD_RECRUTEMENT_DA_CAPTURES=<dossier>.
const Flow = preload("helpers/contextual_flow.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Charte = preload("res://ui/charte.gd")
const Listes = preload("res://ui/immersive08/listes_joueurs.gd")
const G = preload("res://ui/game_skin.gd")
const Salary = preload("res://ui/salary_display.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_RECRUTEMENT_DA_CAPTURES")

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

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await wait_engine()
	return app.bridge.last_response_ok

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func shot(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	check(root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png")) == OK, "Capture " + name)

func windows() -> Array:
	return app.find_children("*", "Window", true, false).filter(func(w: Node) -> bool: return (w as Window).visible)

func close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < .01 and absf(a.g - b.g) < .01 and absf(a.b - b.b) < .01

func gold_on(control: Control) -> bool:
	var tones: Array[Color] = []
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		if control.has_theme_color_override(key): tones.append(control.get_theme_color(key))
	for key in ["normal", "hover", "pressed", "focus", "disabled", "panel"]:
		if control.has_theme_stylebox_override(key):
			var box := control.get_theme_stylebox(key) as StyleBoxFlat
			if box != null: tones.append_array([box.bg_color, box.border_color])
	for tone in tones:
		for reference: Color in [Charte.OR, Charte.OR_VIF]:
			if close(tone, reference) and tone.a > .05: return true
	return false

func page_kind() -> String:
	var etat: Variant = app.management_ui.get("recrutement_page")
	return str(etat.get("kind", "")) if etat is Dictionary else ""

func press(name: String) -> bool:
	var bouton := node(name) as Button
	if bouton == null or bouton.disabled: return false
	bouton.pressed.emit()
	await settle(10)
	return true

func back_to_list() -> void:
	var retour := node("RecrutementRetour") as Button
	check(retour != null, "Sous-page : lien « Retour au recrutement »")
	if retour != null: retour.pressed.emit()
	await settle(8)
	check(page_kind().is_empty() and node("MarketScroll") != null, "Retour : la liste du recrutement revient")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(10)
	await layout()
	await besoins_sans_chevauchement()
	await bas_du_tableau()
	await tuiles_cliquables()
	await names_open_sheets()
	await colors()
	await needs_and_sort()
	await listes()
	await subpages()
	await recherche_ciblee()
	await dossier_page()
	await observation_confirmation()
	await observation_ligne()
	await offer_page()
	shot("recrutement-1920x1080")
	await budgets_entiers()
	finish()

func finish() -> void:
	print("RECRUTEMENT_DA ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

## Carte « Budgets » : chaque libellé et chaque montant entiers, 12 px au moins, sans se toucher, dans leur ligne et leur carte,
## avec les montants de la carrière puis avec une masse salariale très longue.
func budgets_entiers() -> void:
	# Un club dont le championnat a un plafond salarial : le club 102 n’en a pas, la ligne « Masse salariale » y est absente.
	await command("new_career", {"mode": "world-champ", "club": 7, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	app.management_ui.market.immersive_tab = 6
	app.management_ui.erase("recrutement_page")
	app._navigate("Recrutement", false)
	await wait_engine()
	check(node("BasePage") != null, "Base des joueurs ouverte")
	if node("BasePage") == null: return
	check(app.model.clubLife.has("jauges") and app.model.clubLife.jauges.seasons[0].get("cap") != null, "Club à plafond salarial")
	if not app.model.clubLife.has("jauges"): return
	var taille_avant: Vector2i = root.size
	var saison: Dictionary = app.model.clubLife.jauges.seasons[0]
	var vrais := [saison.wageBill, saison.cap]
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		await settle()
		for montants: Array in [vrais, [112400000, 115000000]]:
			var cas := "%d×%d · %s" % [taille.x, taille.y, "montant long" if montants != vrais else "montant de la carrière"]
			saison = app.model.clubLife.jauges.seasons[0]
			saison.wageBill = montants[0]
			saison.cap = montants[1]
			app._render(false)
			await settle()
			var carte := node("BaseBudgets")
			check(carte != null and node("BaseMassePlafond") != null, "Carte Budgets avec la masse salariale · " + cas)
			if carte == null or node("BaseMassePlafond") == null: continue
			var bas_precedent := carte.get_global_rect().position.y
			for id: String in ["BaseTresorerie", "BaseSalairesLibres", "BaseMassePlafond"]:
				var ligne := node(id)
				if ligne == null: continue
				var cadre := ligne.get_global_rect()
				check(cadre.position.y >= bas_precedent - 1.0 and carte.get_global_rect().grow(1).encloses(cadre), "%s : ligne à sa place dans la carte · %s" % [id, cas])
				bas_precedent = cadre.end.y
				var zones: Array[Rect2] = []
				for l: Label in [ligne.get_meta("mot"), ligne.get_meta("valeur")]:
					var corps := l.get_theme_font_size("font_size")
					var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps)
					check(voulu.x <= l.size.x + .5 and voulu.y <= l.size.y + .5, "« %s » entier (%d×%d pour %d×%d) · %s" % [l.text, voulu.x, voulu.y, l.size.x, l.size.y, cas])
					check(corps * l.get_global_transform_with_canvas().get_scale().y >= 11.99, "« %s » : 12 px au moins · %s" % [l.text, cas])
					check(cadre.grow(1).encloses(l.get_global_rect()), "« %s » dans sa ligne · %s" % [l.text, cas])
					zones.append(l.get_global_rect())
				check(not zones[0].intersects(zones[1]), "%s : libellé et montant ne se touchent pas · %s" % [id, cas])
			check(node("BaseCartes").get_global_rect().end.y <= node("BasePage").get_global_rect().end.y + 1.0, "Colonne de gauche dans la page · " + cas)
	saison = app.model.clubLife.jauges.seasons[0]
	saison.wageBill = vrais[0]
	saison.cap = vrais[1]
	root.size = taille_avant
	app._render(false)
	await settle()

## Fin de défilement : la dernière ligne est entièrement visible, à l'écart des coins arrondis du panneau.
func bas_du_tableau() -> void:
	var defile := node("MarketScroll") as ScrollContainer
	var panneau := node("ImmersiveMarketTable") as Control
	check(defile != null and panneau != null, "Tableau défilant présent")
	if defile == null or panneau == null: return
	await settle(30)
	defile.scroll_vertical = int(defile.get_v_scroll_bar().max_value)
	await settle(6)
	var lignes: Array[Control] = []
	for enfant in node("ImmersiveMarketRows").get_children():
		if enfant is Control and str(enfant.name).begins_with("MarketPlayer_"): lignes.append(enfant)
	check(not lignes.is_empty(), "Le tableau a des lignes")
	if lignes.is_empty(): return
	lignes.sort_custom(func(a: Control, b: Control) -> bool: return a.global_position.y < b.global_position.y)
	var derniere: Rect2 = (lignes.back() as Control).get_global_rect()
	var fenetre := defile.get_global_rect()
	check(derniere.end.y <= fenetre.end.y + .5 and derniere.position.y >= fenetre.position.y - .5, "Fin de défilement : la dernière ligne est entièrement visible (%s dans %s)" % [derniere, fenetre])
	check(panneau.get_global_rect().end.y - derniere.end.y >= 13.0, "Fin de défilement : la dernière ligne reste loin des coins arrondis du panneau (%d px)" % roundi(panneau.get_global_rect().end.y - derniere.end.y))
	defile.scroll_vertical = 0
	await settle(4)

## Mise en page : plus de panneau fixe, tableau pleine largeur, budget, besoins, coût de l'offre.
func layout() -> void:
	check(node("CarnetMarket") != null, "Écran Recrutement ouvert")
	check(node("RecruitmentProfile") == null and node("RecruitmentProfilePanel") == null, "Plus de fiche fixe à droite")
	var table := node("ImmersiveMarketTable") as Control
	check(table != null and table.size.x >= app.root_content.size.x * .6, "Le tableau prend toute la largeur")
	check(node("MarketScroll") != null and node("MarketSort_Niveau") != null and node("MarketSort_Nom") != null, "Tableau triable")
	check(node("MarketNeed_0") != null, "Besoin n° 1 en tête, cliquable")
	# L'écran arrive filtré sur le poste du besoin n° 1. Depuis le barème V3 des notes, le besoin n° 1 du club 102 est
	# un poste sans aucune piste sur le marché (demi d'ouverture, alors que les pistes initiales sont des premières
	# lignes) : l'écran le dit et propose « Voir tout le marché », que le manager suit ici comme en jeu.
	if app.root_content.find_children("MarketPlayer_*", "Button", true, false).is_empty() and not (app.model.get("market", []) as Array).is_empty():
		var tout := node("MarketShowAll") as Button
		check(tout != null, "Besoin n° 1 sans piste : lien « Voir tout le marché »")
		if tout != null:
			tout.pressed.emit()
			await settle(10)
	check(node("RecruitmentCost") != null and node("OfferRecruitment") != null, "Bloc « Ce que coûte l'offre » et action principale")
	check(node("RecruitmentTransferBudget") != null, "Budget de transferts visible")
	var lignes: Array = app.root_content.find_children("MarketPlayer_*", "Button", true, false)
	check(not lignes.is_empty(), "Des pistes sont listées")
	if lignes.size() >= 2:
		var suivante := lignes[1] as Button
		var avant := str(app.management_ui.market.get("player_id", ""))
		var id_attendu := str(suivante.get_meta("player_id"))
		var nom_attendu := str(suivante.accessibility_name).split(",")[0].to_lower()
		suivante.pressed.emit()
		await settle(8)
		check(str(app.management_ui.market.get("player_id", "")) == id_attendu, "Clic sur une ligne : la piste choisie change")
		check(avant != str(app.management_ui.market.get("player_id", "")), "La sélection a bougé")
		var nom := node("RecruitmentCostName") as Label
		check(nom != null and nom.text.to_lower().contains(nom_attendu), "Le bloc de coût suit la piste choisie")
	check(windows().is_empty(), "Aucune fenêtre ouverte sur la liste")

## Chaque tuile et pastille de l'écran mène à l'écran pertinent (jamais de fenêtre) : on clique, on vérifie l'arrivée.
## Élément → destination : budget (alloué, engagé, restant) → Finances › Transferts ; « N pistes » du bandeau → liste filtrée
## sur le poste ; « N suivie » → onglet Joueurs suivis ; « N fin » → Effectif trié par échéance ; pastille du marché →
## onglet Recherche ; salaire et durée → offre au joueur ; masse salariale → Finances › Salaires ; observation → confirmation.
func tuiles_cliquables() -> void:
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(10)
	for budget in ["RecruitmentTransferBudget", "RecruitmentBudgetAllocated", "RecruitmentBudgetSpent"]:
		var tuile := node(budget) as Button
		if tuile == null: continue
		tuile.pressed.emit()
		await settle(10)
		check(app.route == "Finances" and str(app.management_ui.get("immersive08_finance_tab", "")) == "transfers", "Tuile budget « %s » → Finances › Transferts (%s)" % [budget, app.route])
		# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
		app.management_ui.market.immersive_tab = 0
		app._navigate("Recrutement", false)
		await settle(10)
	var pastille := node("RecruitmentWindowLien") as Button
	if pastille != null:
		app.management_ui.market.immersive_tab = 0
		pastille.pressed.emit()
		await settle(8)
		check(int(app.management_ui.market.get("immersive_tab", -1)) == 1, "Pastille du marché → onglet Recherche")
		app.management_ui.market.immersive_tab = 0
		app._navigate("Recrutement", false)
		await settle(8)
	for nom in ["MarketNeedFollowed_0", "MarketNeedFollowed_1", "MarketNeedFollowed_2"]:
		var suivie := node(nom + "Lien") as Button
		if suivie == null: continue
		suivie.pressed.emit()
		await settle(8)
		check(int(app.management_ui.market.get("immersive_tab", -1)) == 2, "Pastille « suivie » (%s) → Joueurs suivis" % nom)
		app.management_ui.market.immersive_tab = 0
		app.management_ui.market.followed = false
		app._navigate("Recrutement", false)
		await settle(8)
		break
	for nom in ["MarketPriorityStock", "MarketNeedStock_1", "MarketNeedStock_2"]:
		var pistes := node(nom + "Lien") as Button
		if pistes == null: continue
		pistes.pressed.emit()
		await settle(8)
		check(windows().is_empty() and node("CarnetMarket") != null, "Pastille « pistes » (%s) → liste du poste, sans fenêtre" % nom)
		# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
		app.management_ui.market.immersive_tab = 0
		app._navigate("Recrutement", false)
		await settle(8)
		break
	# Bloc de coût : salaire et durée → offre ; masse salariale → Finances › Salaires.
	# Un clic pendant une requête du moteur est gardé et ouvert à la réponse (navigation_controller) : sur la CI lente,
	# il faut attendre le moteur au repos avant et après chaque clic, sinon l'ouverture différée détourne la suite.
	await wait_engine()
	var salaire := node("RecruitmentCostSalaryLien") as Button
	if salaire != null:
		salaire.pressed.emit()
		await wait_engine()
		# Accord de Léo via le directeur, 30/11 : l'offre au joueur est la sous-page « Contrat avec l'agent ».
		check(node("RecrutementSubpage_contrat_agent") != null or app.find_child("RecrutementSubpage_contrat_agent", true, false) != null, "Tuile salaire → offre au joueur (sous-page)")
		# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
		app.management_ui.market.immersive_tab = 0
		app._navigate("Recrutement", false)
		await wait_engine()
	var masse := node("RecruitmentCostPayrollLien") as Button
	if masse != null:
		masse.pressed.emit()
		await wait_engine()
		check(app.route == "Finances" and str(app.management_ui.get("immersive08_finance_tab", "")) == "wages", "Tuile masse salariale → Finances › Salaires (%s)" % app.route)
		# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
		app.management_ui.market.immersive_tab = 0
		app._navigate("Recrutement", false)
		await wait_engine()
	check(windows().is_empty(), "Aucune fenêtre ouverte par les tuiles et pastilles")

## Clic sur le nom = fiche complète ; survol du nom ou du portrait = rien ; carte joueur seulement par le « i » (0,5 s) ;
## jamais de fenêtre. Accord de Léo via le directeur, 30/11 : la valeur attendue au survol devient « rien ».
func names_open_sheets() -> void:
	var noms: Array = app.root_content.find_children("MarketEntity_*", "Button", true, false)
	check(not noms.is_empty(), "Chaque nom de piste est un lien")
	if noms.is_empty(): return
	var lien := noms[0] as Button
	var carte = load("res://ui/carte_joueur_survol.gd")
	var portraits: Array = app.root_content.find_children("MarketPortrait_*", "Button", true, false)
	check(not lien.has_meta("carte_info") and portraits.all(func(p: Button): return not p.has_meta("carte_joueur")) and lien.has_meta("carte_joueur") and carte.montrer(app, str(lien.get_meta("carte_joueur")), "market", lien) != null, "Survol du nom et du portrait : rien (carte par le « i » ou focus + I seulement)")
	carte.cacher(app)
	await settle(3)
	check(carte.actuelle(app) == null, "La souris part : la carte disparaît")
	var infos: Array = app.root_content.find_children("CarteJoueurInfo_*", "Control", true, false)
	check(not infos.is_empty() and infos.all(func(i: Control): return i.has_meta("carte_info")) and not lien.has_meta("carte_info"), "Un « i » suit chaque nom (seul à ouvrir la carte, pas le nom)")
	lien.pressed.emit()
	await settle(10)
	check(app.management_ui.get("fiche_joueur") is Dictionary, "Clic sur le nom : fiche complète de la piste")
	check(windows().is_empty(), "La fiche s'ouvre en écran, pas en fenêtre")
	var retour := app.root_content.find_child("PlayerBackToSquad", true, false) as Button
	if retour != null: retour.pressed.emit()
	else: app.management_ui.erase("fiche_joueur"); app._navigate("Recrutement", false)
	await settle(10)
	check(node("CarnetMarket") != null and node("MarketScroll") != null, "Retour de la fiche : la liste du recrutement")

## Aucun or (réservé à Continuer, dans la coque) dans l'écran ; chaque bouton est nommé et actif ou grisé avec sa raison.
func colors() -> void:
	var page := node("CarnetMarket")
	var dores := 0
	for control in page.find_children("*", "Control", true, false):
		if gold_on(control as Control):
			dores += 1
			printerr("OR sur ", control.get_path())
	check(dores == 0, "Aucune couleur or dans l'écran Recrutement (%d)" % dores)

## Les accès longs sont des sous-pages : retour, Échap, jamais de fenêtre.
func subpages() -> void:
	# Accord de Léo via le directeur, 30/11 (D7) : la relève n'est plus une sous-page mais la source « Relève » du tableau ;
	# mêmes contrôles (accès cliquable, aucune fenêtre, contenu dans la page, retour à la liste du marché).
	var releve := await press("OpenRegenScouting")
	check(releve, "Accès « OpenRegenScouting » cliquable")
	check(page_kind().is_empty() and str(app.management_ui.market.get("source", "")) == "releve", "« OpenRegenScouting » ouvre la source Relève du tableau")
	check(windows().is_empty(), "« OpenRegenScouting » : aucune fenêtre ouverte")
	var source_active := node("OpenRegenScouting") as Button
	check(source_active != null and source_active.accessibility_name.ends_with("· actif") and node("MarketScroll") != null and node("ReleveOrigine_0") != null, "« releve » : contenu dans la page")
	check(await press("MarketSourcePlayers") and str(app.management_ui.market.get("source", "")).is_empty() and node("MarketScroll") != null, "Retour : la liste du recrutement revient")
	for acces in [["OpenInterclubMarket", "interclub"], ["OpenPlayerSales", "affaires"]]:
		var ouvert := await press(str(acces[0]))
		check(ouvert, "Accès « %s » cliquable" % acces[0])
		if not ouvert: continue
		# « Offres reçues » mène au flux des affaires : la liste, ou directement l'écran de l'offre quand il n'y en a qu'une.
		var attendues: Array = ["affaires", "offre_recue"] if str(acces[1]) == "affaires" else [str(acces[1])]
		check(page_kind() in attendues, "« %s » ouvre la sous-page %s" % [acces[0], acces[1]])
		check(windows().is_empty(), "« %s » : aucune fenêtre ouverte" % acces[0])
		# Les écrans de transfert (affaires, offre reçue) sont construits dans la page même ; les autres adoptent une ancienne vue (RecrutementAdopte).
		# Accord de Léo via le directeur, 30/11 : le marché entre clubs est construit dans la page (liste à lignes), plus adopté.
		var contenu := node("RecrutementSubpage_" + page_kind()) if page_kind() in ["affaires", "offre_recue", "interclub"] else node("RecrutementAdopte")
		check(node("RecrutementSubpageTitle") != null and contenu != null and contenu.get_child_count() > 0, "« %s » : contenu dans la page" % acces[1])
		# Le lien de retour est aussi la cible d'Échap (raccourcis_clavier.gd).
		await back_to_list()
	# Accord de Léo via le directeur, 30/11 : l'accès « Mission » (OpenScoutMission) ne mène plus à la sous-page « missions »
	# (supprimée) mais à la Recherche ciblée : petite fenêtre visuelle, ni sous-page ni fenêtre d'ancien style.
	var mission := await press("OpenScoutMission")
	check(mission, "Accès « OpenScoutMission » cliquable")
	check(page_kind().is_empty() and app.find_child("RechercheCibleeFenetre", true, false) != null, "« OpenScoutMission » ouvre la Recherche ciblée (%s)" % page_kind())
	check(windows().is_empty(), "« OpenScoutMission » : aucune fenêtre ouverte")
	load("res://ui/immersive08/fenetre_visuelle.gd").fermer(app, "RechercheCibleeFenetre")
	await settle(6)

## Recherche ciblée (idée FM27 n° 26, option B) : une page en petite fenêtre ; liste = joueurs déjà observés seulement ;
## chaque clic s'applique ; « Envoyer le recruteur · 5 000 € » débite et lance la recherche (pastille « en cours »).
func recherche_ciblee() -> void:
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(10)
	var ouvert := await press("RechercheCibleeOuvrir")
	check(ouvert, "Lien « Recherche ciblée » cliquable")
	var fenetre := app.find_child("RechercheCibleeFenetre", true, false)
	check(fenetre != null, "Recherche ciblée : petite fenêtre ouverte")
	if fenetre == null: return
	var donnees: Dictionary = app.model.get("clubLife", {}).get("rechercheCiblee", {})
	var observes := {}
	for x: Dictionary in donnees.get("connus", []):
		check(str(x.get("suivi", "")) in ["observed", "deep"], "Liste : joueur observé seulement")
		observes[str(x.id)] = true
	var lignes: Array = fenetre.find_children("RecherchePisteOuvrir_*", "Button", true, false)
	check(lignes.size() <= observes.size(), "Liste : aucune ligne sans joueur observé (%d / %d)" % [lignes.size(), observes.size()])
	check(fenetre.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "?" or l.text.contains("★")).is_empty(), "Ni « ? » ni étoile dans la recherche")
	# Décision de Léo du 24/11 : note au poste (pistes, notre meilleur au poste), note du rôle et potentiel en lettres du
	# staff E- à S+ ; seuils des critères en lettres ; aucun chiffre de note.
	var lettres_valides: Array = (load("res://ui/notation_staff.gd") as Script).get_script_constant_map().get("LETTRES", [])
	var est_lettre := func(t: String) -> bool: return not t.is_empty() and Array(t.split("/")).all(func(l: String) -> bool: return l in lettres_valides)
	var notes: Array = []
	for motif in ["RecherchePisteNote_*", "RecherchePosteNous_*", "RecherchePistePot_*", "RecherchePisteRole_*"]:
		notes += fenetre.find_children(motif, "", true, false).map(func(n: Node) -> String: return str(n.get_meta("lettre", "")))
	check(not fenetre.find_children("RecherchePosteNous_*", "", true, false).is_empty(), "Notre meilleur au poste : lettre sur le terrain")
	check(notes.all(func(t: String) -> bool: return est_lettre.call(t)), "Recherche : notes en lettres du staff (%s)" % str(notes.slice(0, 6)))
	var chiffres: Array = []
	for l: Label in fenetre.find_children("*", "Label", true, false):
		if l.text.begins_with("≥") and not est_lettre.call(l.text.trim_prefix("≥").strip_edges()): chiffres.append(l.text)
	for motif in ["RecherchePisteNote_*", "RecherchePosteNous_*", "RecherchePistePot_*", "RecherchePisteRole_*"]:
		for n: Node in fenetre.find_children(motif, "", true, false):
			for l: Label in n.find_children("*", "Label", true, false):
				if not est_lettre.call(l.text): chiffres.append(l.text)
	check(chiffres.is_empty(), "Recherche : ni note ni seuil chiffrés (%s)" % str(chiffres.slice(0, 4)))
	var bouton := app.find_child("RechercheLancer", true, false) as Button
	check(bouton != null and bouton.disabled, "Envoi impossible tant qu'aucun poste n'est choisi")
	var poste := app.find_child("RecherchePosteChoisir_8", true, false) as Button
	check(poste != null, "Poste cliquable sur le terrain")
	if poste == null: return
	poste.pressed.emit(); await settle(6)
	var etat: Dictionary = app.management_ui.recherche_ciblee
	check(int(etat.poste) == 8, "Clic sur un poste : choisi tout de suite")
	var role := app.find_child("RechercheRoleChoisir_1", true, false) as Button
	check(role != null, "Rôles du poste en pastilles")
	if role != null: role.pressed.emit(); await settle(6)
	check(not str(etat.role).is_empty(), "Clic sur un rôle : appliqué tout de suite")
	var prio := app.find_child("RecherchePrioriteChoisir_prioritaire", true, false) as Button
	if prio != null: prio.pressed.emit(); await settle(6)
	check(str(etat.priorite) == "prioritaire", "Clic sur une priorité : appliquée tout de suite")
	await command("export")
	var avant: Dictionary = JSON.parse_string(app.model.meta.exportText).state
	var caisse := float(avant.clubs[int(avant.club)].cash)
	bouton = app.find_child("RechercheLancer", true, false) as Button
	check(bouton != null and not bouton.disabled and bouton.text.contains("5 000"), "Envoyer le recruteur · 5 000 € (%s · %s)" % [bouton.text if bouton != null else "absent", JSON.stringify(app.model.get("clubLife", {}).get("rechercheCiblee", {}).get("disponible"))])
	if bouton == null or bouton.disabled: return
	bouton.pressed.emit()
	await wait_engine()
	await command("export")
	var apres: Dictionary = JSON.parse_string(app.model.meta.exportText).state
	check(is_equal_approx(caisse - float(apres.clubs[int(apres.club)].cash), 5000.0), "5 000 € débités à l'envoi")
	# La recherche « comme FM » a sa propre file dans la sauvegarde.
	var mission: Dictionary = (apres.rechercheFM.recherches as Array).back()
	check(mission.get("cible") is Dictionary and int(mission.cible.position) == 12 and str(mission.cible.priority) == "prioritaire" and str(mission.cible.role) == str(etat.role), "Critères envoyés au moteur (poste, rôle, priorité)")
	check(app.find_child("RechercheCibleeFenetre", true, false) != null, "Recherche restée ouverte après l'envoi")
	check(app.find_child("RechercheEnCours_0", true, false) != null, "Recherche en cours affichée")
	load("res://ui/immersive08/fenetre_visuelle.gd").fermer(app, "RechercheCibleeFenetre")
	await settle(6)

## Approcher (accord de Léo via le directeur, 30/11) : l'offre au joueur libre est l'écran « Contrat avec l'agent » des
## affaires de transfert ; rien ne s'ouvre en fenêtre, ni Valider ni Annuler ; ← Retour ferme sans rien écrire.
func offer_page() -> void:
	var bouton := node("OfferRecruitment") as Button
	check(bouton != null, "Action principale présente")
	if bouton == null or bouton.disabled:
		check(bouton != null and bouton.tooltip_text != "", "Approcher grisé : la raison est écrite")
		return
	var pid := str(bouton.get_meta("player_id", ""))
	bouton.pressed.emit()
	await settle(12)
	for essai in 20:
		if node("Transfert_contrat_grille") != null: break
		await wait_engine()
	check(page_kind() == "contrat_agent", "Approcher ouvre l'écran « Contrat avec l'agent » (%s)" % page_kind())
	await offer_pieces(pid)
	check(windows().is_empty(), "L'offre n'ouvre aucune fenêtre %s" % str(windows().map(func(w): return "%s:%s" % [w.name, w.get_class()])))
	check(node("RecrutementPageValider") == null and node("RecrutementPageAnnuler") == null and node("Transfert_contrat_retour") != null, "Ni Valider ni Annuler : ← Retour")
	shot("recrutement-offre-1920x1080")
	var retour := node("Transfert_contrat_retour") as Button
	if retour != null:
		retour.pressed.emit()
		await settle(12)
	check(page_kind().is_empty(), "← Retour ferme l'écran d'offre sans rien envoyer")
	check(T.affaire_du_joueur(app, pid).is_empty(), "Aucune affaire écrite sans proposition")
	await conseil_clic(pid)

## Pièces de l'écran « Contrat avec l'agent » (accord de Léo via le directeur, 30/11 : mêmes contrôles que l'ancienne page
## « Offre au joueur », seule la page change) : identité, masse, transferts, contrat, agent, rôles, demande (salaire, durée),
## prime, réaction de l'agent ; chaque chiffre ou pièce ouvre une petite fenêtre visuelle, fermée tour à tour par ✕, Échap et
## un clic à côté.
func offer_pieces(pid: String) -> void:
	var PetiteFenetre: Variant = load("res://ui/petite_fenetre.gd")
	# Discussion sujet par sujet (07/12/2026) : le rôle promis est le premier sujet ; la demande (salaire, saisons) se lit
	# au sujet Salaire (contrôlée après la promesse) ; la prime est un sujet et une ligne du récapitulatif.
	for id in ["Transfert_commun_joueur", "Transfert_contrat_masse", "Transfert_commun_budget", "Transfert_contrat_grille", "Transfert_contrat_agent", "Transfert_contrat_role_titulaire", "Transfert_contrat_role_appoint", "Transfert_contrat_sujet_prime", "Transfert_contrat_recap_prime", "Transfert_contrat_reaction_satisfait", "Transfert_contrat_envoyer"]:
		check(node(id) != null, "Négociation : pièce %s affichée" % id)
	check(node("ContractTransferBudget") == null or not node("ContractTransferBudget").is_visible_in_tree(), "Offre au joueur : plus de phrase « Disponible pour les transferts »")
	# Rôle promis obligatoire : contrat fermé (« Envoyer l'offre » grisé), donc rien à signer.
	await create_timer(.3).timeout
	var cases := func() -> Array: return app.root_content.find_children("Transfert_contrat_envoyer", "Button", true, false).filter(func(b: Node): return not (b as Button).disabled)
	check(node("Transfert_contrat_grille") != null and node("Transfert_contrat_envoyer") != null and cases.call().is_empty(), "Sans rôle promis : contrat fermé")
	check(cases.call().is_empty() and node("RecrutementPageValider") == null, "Sans rôle promis : signature grisée (« Envoyer l'offre » grisé)")
	var promis := ""
	# Journal des commandes réellement envoyées au moteur (engine_bridge.sent_commands) à partir d'ici.
	var envoyees_avant := int(app.bridge._next_id)
	for role in ["rotation", "titulaire", "espoir", "appoint"]:
		var carte := node("Transfert_contrat_role_%sLien" % role) as Button
		if carte != null:
			carte.pressed.emit()
			promis = role
			break
	for essai in 20:
		await wait_engine()
		if not cases.call().is_empty(): break
	await create_timer(.3).timeout
	# Discussion sujet par sujet (07/12) : la promesse passe au sujet Salaire ; on revient au sujet Rôle pour voir la carte choisie.
	var sujet_role := node("Transfert_contrat_sujet_roleLien") as Button
	if sujet_role != null:
		sujet_role.pressed.emit()
		for essai in 10:
			await wait_engine()
			if node("Transfert_contrat_role_" + promis) != null: break
	check(not promis.is_empty() and node("Transfert_contrat_role_" + promis) != null and bool(node("Transfert_contrat_role_" + promis).get_meta("choisi", false)), "Un clic promet le rôle (%s)" % promis)
	if node("Transfert_contrat_sujet_salaireLien") != null:
		(node("Transfert_contrat_sujet_salaireLien") as Button).pressed.emit()
		for essai in 10:
			await wait_engine()
			if node("Transfert_contrat_salaire_valeur") != null: break
	var saisons_devis: Array = node("Transfert_contrat_grille").get_meta("saisons", []) if node("Transfert_contrat_grille") != null else []
	var durees := saisons_devis.filter(func(x): return node("Transfert_contrat_duree_%dLien" % int(x)) != null)
	check(node("Transfert_contrat_salaire_valeur") != null and not durees.is_empty() and durees.size() == saisons_devis.size(), "Rôle promis : champs salaire et durée visibles (un bouton par durée : %s)" % str(durees))
	check(node("Transfert_contrat_demande_salaire") != null and node("Transfert_contrat_demande_saisons") != null, "Négociation : sa demande (salaire, saisons) au sujet Salaire")
	var premiere: Button = cases.call()[0] if not cases.call().is_empty() else null
	check(premiere != null and not premiere.disabled and premiere.accessibility_name.contains("saison"), "Rôle promis : la proposition part en un clic (%s)" % (premiere.accessibility_name if premiere != null else "—"))
	var liens := ["Transfert_contrat_etapeLien", "Transfert_contrat_demande_salaireLien", "Transfert_contrat_demande_saisonsLien", "Transfert_contrat_primeLien", "Transfert_contrat_masseLien", "Transfert_contrat_transfertsLien", "Transfert_contrat_agentLien"]
	var manieres := ["croix", "echap", "a_cote"]
	var vus := 0
	for i in liens.size():
		var lien := node(liens[i]) as Button
		# Le détail de la prime est sur sa carte : le sujet Prime s'ouvre d'abord (un clic de navigation).
		if lien == null and liens[i] == "Transfert_contrat_primeLien" and await press("Transfert_contrat_sujet_primeLien"): lien = node(liens[i]) as Button
		if lien == null:
			check(false, "Négociation : %s cliquable" % liens[i])
			continue
		vus += 1
		lien.pressed.emit()
		await settle(3)
		var calque := node("OffrePetiteFenetre")
		check(calque != null and PetiteFenetre.ouverte(self) == calque, "%s ouvre une petite fenêtre" % liens[i])
		check(windows().is_empty(), "%s : petite fenêtre visuelle, pas de fenêtre système" % liens[i])
		if calque == null: continue
		var maniere: String = manieres[i % manieres.size()]
		match maniere:
			"croix":
				var croix: Button = null
				for b: Node in calque.find_children("*Fermer", "Button", true, false): croix = b
				check(croix != null, "%s : bouton ✕" % liens[i])
				if croix != null: croix.pressed.emit()
			"echap":
				check(PetiteFenetre.fermer_derniere(self), "%s : Échap ferme la petite fenêtre" % liens[i])
			"a_cote":
				var a_cote := calque.find_child("OffrePetiteFenetreACote", true, false) as Button
				check(a_cote != null, "%s : clic à côté possible" % liens[i])
				if a_cote != null: a_cote.pressed.emit()
		await settle(3)
		check(node("OffrePetiteFenetre") == null and PetiteFenetre.ouverte(self) == null, "%s : petite fenêtre fermée (%s)" % [liens[i], maniere])
	check(vus >= 7, "Négociation : au moins sept pièces cliquables (%d)" % vus)
	# Le rôle se règle par des consultations du moteur (devis, rien d'écrit) : aucune affaire ni proposition envoyée.
	# Accord de Léo via le directeur, 30/11 : seules les consultations « affaire_devis_contrat » (devis, rien d'écrit) sont
	# permises ; le nombre de commandes d'écriture envoyées est exactement 0 (journal complet des envois depuis la promesse).
	var nb_envoyees := int(app.bridge._next_id) - envoyees_avant
	var journal: Array = app.bridge.sent_commands
	var envoyees: Array = journal.slice(maxi(0, journal.size() - nb_envoyees)) if nb_envoyees > 0 else []
	var ecritures := envoyees.filter(func(c: Variant): return str(c) != "affaire_devis_contrat")
	check(T.affaire_du_joueur(app, pid).is_empty() and envoyees.size() == nb_envoyees and ecritures.size() == 0, "Promettre un rôle et régler l'offre n'envoie aucune commande (%d écriture(s) : %s)" % [ecritures.size(), str(ecritures)])
	await offre_guidee(pid)

## Offre guidée (idée 17) sur l'écran Contrat : crans de prime et niveaux de clause en pastilles, conseil du recruteur
## entouré, coûts immédiat et total (petite fenêtre de la prime) ; un clic sur un cran ou une clause l'applique.
func offre_guidee(pid: String) -> void:
	var commandes := int(app.bridge._next_id)
	# Discussion sujet par sujet (07/12/2026) : prime et clause se règlent sur leur carte (− / +, saisie), plus en crans.
	var envoi_prevu := func() -> Dictionary: return node("Transfert_contrat_envoyer").get_meta("envoi", {}) if node("Transfert_contrat_envoyer") != null else {}
	check(await press("Transfert_contrat_sujet_primeLien") and node("Transfert_contrat_prime") != null and node("Transfert_contrat_prime_plus") != null, "Offre guidée : réglage de la prime affiché")
	var prime_lien := node("Transfert_contrat_primeLien") as Button
	check(prime_lien != null, "Offre guidée : prime cliquable (coûts)")
	if prime_lien != null:
		prime_lien.pressed.emit()
		await settle(3)
		for i in [1, 2]: check(node("Transfert_contrat_primeFenetreTuile_%d" % i) != null, "Offre guidée : coût %s affiché" % ["immédiat", "total"][i - 1])
		load("res://ui/petite_fenetre.gd").fermer_derniere(self)
		await settle(3)
	check(node("OffreGuideeCarte") == null and node("OffreRegle") == null, "Ancienne présentation de l'offre retirée")
	var conseils := 0
	for n: Node in app.root_content.find_children("Transfert_contrat_conseil_*", "Panel", true, false):
		if n.get_meta("conseil", false) and not str(n.name).ends_with("salaire"): conseils += 1
	var avant: Variant = envoi_prevu.call().get("prime", -1)
	var cran := node("Transfert_contrat_prime_plus") as Button
	if cran != null:
		cran.pressed.emit()
		await wait_engine()
		var apres: Variant = envoi_prevu.call().get("prime", -1)
		check(str(apres) != str(avant) and int(node("Transfert_contrat_prime").get_meta("valeur", 0)) == int(apres), "Prime : un clic sur + change la prime (%s → %s)" % [str(avant), str(apres)])
	check(await press("Transfert_contrat_sujet_clauseLien") and node("Transfert_contrat_clause_sans") != null and node("Transfert_contrat_clause") != null, "Offre guidée : clause (« Sans » et réglage) affichée")
	for n: Node in app.root_content.find_children("Transfert_contrat_conseil_*", "Panel", true, false):
		if n.get_meta("conseil", false) and not str(n.name).ends_with("salaire"): conseils += 1
	check(conseils >= 1, "Offre guidée : conseil du recruteur sur la prime ou la clause (%d)" % conseils)
	var basse := node("Transfert_contrat_clause_plus") as Button
	check(basse != null, "Clause : premier montant cliquable")
	if basse != null:
		basse.pressed.emit()
		await wait_engine()
		var montant := int(envoi_prevu.call().get("clauseMontant", 0))
		check(montant > 0 and montant == int(node("Transfert_contrat_clause").get_meta("valeur", -1)) and montant == int((node("Transfert_contrat_clause").get_meta("bornes", {}) as Dictionary).get("min", -2)), "Clause : un clic choisit le premier montant (%d)" % montant)
	await press("Transfert_contrat_sujet_salaireLien")
	for essai in 10:
		if node("Transfert_contrat_conseil_salaire") != null: break
		await wait_engine()
	var conseil := node("Transfert_contrat_conseil_salaire")
	check(conseil != null, "Conseil du recruteur posé sur le salaire")
	# Accord de Léo via le directeur, 30/11 : comme l'origine (compte des commandes envoyées), mais les consultations
	# « affaire_devis_contrat » (devis, rien d'écrit) sont permises : exactement 0 écriture envoyée et aucune affaire créée.
	var nb_envoyees := int(app.bridge._next_id) - commandes
	var journal: Array = app.bridge.sent_commands
	var envoyees: Array = journal.slice(maxi(0, journal.size() - nb_envoyees)) if nb_envoyees > 0 else []
	var ecritures := envoyees.filter(func(c: Variant): return str(c) != "affaire_devis_contrat")
	check(T.affaire_du_joueur(app, pid).is_empty() and envoyees.size() == nb_envoyees and ecritures.size() == 0, "Offre guidée : aucun envoi avant la signature (%d écriture(s) : %s)" % [ecritures.size(), str(ecritures)])

## Conseil de salaire (offre guidée) : un clic sur la case conseillée envoie la proposition au salaire conseillé ; l'affaire
## créée est abandonnée ensuite (le joueur reste libre pour la suite du test).
func conseil_clic(pid: String) -> void:
	T.approcher(app, pid)
	for essai in 20:
		await wait_engine()
		if node("Transfert_contrat_sujet_salaireLien") != null: break
	await press("Transfert_contrat_sujet_salaireLien")
	for essai in 20:
		if node("Transfert_contrat_conseil_salaire") != null: break
		await wait_engine()
	var conseil := node("Transfert_contrat_conseil_salaire")
	check(conseil != null, "Conseil du recruteur posé sur le salaire (écran rouvert)")
	if conseil != null:
		# Discussion sujet par sujet : le conseil règle le salaire, « Envoyer l'offre » l'envoie (avant : case conseillée).
		var salaire_conseil := int(conseil.get_meta("salaire", -1))
		check(await press("Transfert_contrat_conseil_salaireLien"), "Conseil de salaire : raccourci cliquable")
		var case_conseil: Button = null
		for essai in 20:
			case_conseil = node("Transfert_contrat_envoyer") as Button
			if case_conseil != null and not case_conseil.disabled and int(case_conseil.get_meta("salaire", -1)) == salaire_conseil: break
			await wait_engine()
		check(case_conseil != null and not case_conseil.disabled and int(case_conseil.get_meta("salaire", -1)) == salaire_conseil, "Conseil de salaire : offre au salaire conseillé prête à partir (%d)" % salaire_conseil)
		if case_conseil != null:
			case_conseil.pressed.emit()
			var envoyee := {}
			for essai in 30:
				await wait_engine()
				envoyee = T.affaire_du_joueur(app, pid)
				if not envoyee.is_empty() and int(envoyee.get("propositions", {}).get("n", 0)) >= 1: break
			var echanges: Array = envoyee.get("echanges", []) if envoyee.get("echanges") is Array else []
			var nous := echanges.filter(func(e): return e is Dictionary and str(e.get("de", "")) == "nous")
			check(not nous.is_empty() and int(nous[0].get("montant", 0)) == salaire_conseil, "Conseil de salaire : un clic l'applique (%s, %s)" % [str(salaire_conseil), str(nous[0].get("montant", "—")) if not nous.is_empty() else "—"])
			if not envoyee.is_empty(): T.envoyer(app, "affaire_abandonner", {"id": str(envoyee.get("id", ""))})
			await wait_engine()

## Besoins du club : arrive filtré sur le poste du besoin n° 1 ; une carte sans piste propose une mission ; « ★ » trie.
func needs_and_sort() -> void:
	var besoins: Array = app.model.get("decisions", {}).get("recruitment", {}).get("needs", [])
	if not besoins.is_empty():
		var poste := str(besoins[0].get("pos", ""))
		var stock: int = app.model.get("market", []).filter(func(p: Dictionary): return p.get("pos") == poste).size()
		check(str(app.management_ui.market.get("position", "Tous")) == poste or int(app.management_ui.market.get("immersive_tab", 0)) != 0, "Onglet Besoins : filtré sur le poste du besoin n° 1 (%s)" % poste)
		var carte := node("MarketNeed_0")
		check(carte != null, "Carte du besoin n° 1")
		if stock == 0: check(node("MarketNeedMission_0") != null, "Carte sans piste : lien « Lancer une mission pour ce poste »")
	var etoile := node("MarketSort_Suivi") as Button
	check(etoile != null, "En-tête ★ : bouton de tri")
	if etoile != null:
		etoile.pressed.emit()
		await settle(6)
		check(str(app.management_ui.market.get("sort", "")) == "Suivi", "★ trie les pistes suivies d'abord")

## Rectangle occupé par ce qu'on voit : pour un texte, la largeur réelle du texte (pas celle, plus large, du cadre).
func _rect_vu(controle: Control) -> Rect2:
	var rect := controle.get_global_rect()
	if controle is Label:
		var texte := controle as Label
		var vrai := texte.get_theme_font("font").get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, texte.get_theme_font_size("font_size")).x
		rect.size.x = minf(rect.size.x, vrai)
	return rect

## Besoins du club (D9, chasse du 11/12/2026) : la pastille « relève contractuelle insuffisante » ne passe ni sur le nom du poste,
## ni sur une autre pastille, ni hors de la carte, et aucun texte n'est coupé (1280x720 à 3840x2160).
func besoins_sans_chevauchement() -> void:
	var postes: Array[String] = []
	for joueur: Dictionary in app.model.get("market", []):
		var poste := str(joueur.get("pos", ""))
		if not poste.is_empty() and not postes.has(poste): postes.append(poste)
		if postes.size() == 3: break
	check(postes.size() == 3, "Besoins : trois postes avec des pistes sur le marché (%d)" % postes.size())
	var recrutement: Dictionary = app.model.decisions.recruitment
	var avant: Variant = recrutement.get("needs")
	var besoins: Array = []
	for poste in postes: besoins.append({"pos": poste, "need": true, "reasons": ["relève contractuelle insuffisante"]})
	recrutement["needs"] = besoins
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
		root.size = taille
		await settle(10)
		# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
		app.management_ui.market.immersive_tab = 0
		app._navigate("Recrutement", false)
		await settle(10)
		for i in postes.size():
			var carte := node("MarketNeed_" + str(i))
			check(carte != null, "Besoin %d présent à %s" % [i, taille])
			if carte == null: continue
			var cadre := carte.get_global_rect()
			var blocs: Array = []
			for enfant in carte.get_children():
				if enfant is Label and ((enfant as Label).text == postes[i] or (enfant as Label).text.begins_with("PRIORITÉ") or (enfant as Label).text.begins_with("À SURVEILLER")):
					blocs.append(enfant)
				elif enfant is Panel and (str(enfant.name).begins_with("MarketNeedReason_") or str(enfant.name).begins_with("MarketNeedStock_") or str(enfant.name).begins_with("MarketNeedFollowed_") or str(enfant.name) == "MarketPriorityStock"):
					blocs.append(enfant)
					var texte := enfant.find_child(str(enfant.name) + "Texte", false, false) as Label
					if texte != null:
						var police := texte.get_theme_font("font")
						var vrai := police.get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, texte.get_theme_font_size("font_size")).x
						check(vrai <= texte.size.x + 1.0 and not str(texte.text).ends_with("…"), "Besoin %d à %s : « %s » entier (%d px dans %d)" % [i, taille, texte.text, roundi(vrai), roundi(texte.size.x)])
			check(blocs.size() >= 5, "Besoin %d à %s : titre, nom et 3 pastilles lus (%d)" % [i, taille, blocs.size()])
			for a in blocs.size():
				var ra := _rect_vu(blocs[a] as Control)
				check(cadre.grow(1.0).encloses(ra), "Besoin %d à %s : « %s » reste dans la carte (%s hors de %s)" % [i, taille, blocs[a].name, ra, cadre])
				for b in range(a + 1, blocs.size()):
					var rb := _rect_vu(blocs[b] as Control)
					check(not ra.grow(-1.0).intersects(rb.grow(-1.0)), "Besoin %d à %s : %s et %s ne se chevauchent pas (%s / %s)" % [i, taille, blocs[a].name, blocs[b].name, ra, rb])
	recrutement["needs"] = avant
	root.size = Vector2i(1920, 1080)
	await settle(10)
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(10)

## Listes (choix de Léo du 21/11/2026) : en-tête trié souligné ▲/▼, pastilles de poste, forme récente en cases.
func listes() -> void:
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(8)
	await press("MarketSort_Niveau")
	var tri := node("MarketSort_Niveau") as Button
	check(str(app.management_ui.market.get("sort", "")) == "Niveau", "Clic sur l'en-tête NIV. : tri par niveau")
	check(tri != null and (tri.text.ends_with(" ▲") or tri.text.ends_with(" ▼")), "En-tête trié : flèche ▲ ou ▼")
	check(tri != null and (tri.get_theme_stylebox("normal") as StyleBoxFlat).border_width_bottom > 0, "En-tête trié : souligné")
	# Bandeau des filtres (21/11/2026) : derrière la recherche, les menus et les pastilles de poste, à la largeur du
	# tableau ; la bande des en-têtes du tableau est de la même famille.
	var marche := node("CarnetMarket") as Control
	var bandeau := marche.find_child("BandeauFiltres", false, false) as Panel if marche != null else null
	var tableau := node("ImmersiveMarketTable") as Control
	check(bandeau != null and bandeau.get_index() == 0, "Bandeau des filtres derrière les commandes")
	if bandeau != null and tableau != null:
		check(absf(bandeau.position.x - tableau.position.x) < 1.0 and absf(bandeau.size.x - tableau.size.x) < 1.0, "Bandeau à la largeur du tableau")
		check(bandeau.get_rect().end.y < tableau.position.y, "Bandeau au-dessus du tableau, séparé de la 1re ligne")
		# Filtres en pastilles (accord de Léo via le directeur, 30/11) : « Poste » fusionné avec les pastilles de groupe ; le
		# poste précis n'existe en pastille (MarketPosition) que s'il est choisi ; plus aucune liste déroulante.
		var poste_choisi := str(app.management_ui.market.get("position", "Tous")) != "Tous"
		for nom in ["MarketSearch", "MarketAge_0", "MarketBudget_0", "MarketAvailability_0", "MarketObservation_0", "MarketReset", "PostePastille_tous"] + (["MarketPosition"] if poste_choisi else []):
			var c := node(nom) as Control
			check(c != null and bandeau.get_global_rect().encloses(c.get_global_rect()), "%s dans le bandeau" % nom)
		check(marche.find_children("*", "OptionButton", true, false).is_empty(), "Filtres : aucune liste déroulante")
		var entete := node("MarketHeader") as Panel
		check(entete != null and (entete.get_theme_stylebox("panel") as StyleBoxFlat).bg_color == Charte.BANDEAU_ENTETE, "En-têtes : bande de la famille du bandeau")
	# « Entre clubs » : forme compacte du moteur ([note × 10, semaine, adversaire, pour, contre]) → cases de forme.
	var forme: Dictionary = load("res://ui/interclub_market_view.gd").forme_recente({"forme": [[65], [72, 3, 7, 24, 10]]}, {7: "Rivaux"})
	check(forme.get("matchs", []).size() == 2 and is_equal_approx(float(forme.matchs[0].note), 6.5) and str(forme.matchs[1].adversaire) == "Rivaux" and int(forme.matchs[1].scorePour) == 24, "Entre clubs : forme compacte lue")
	check(load("res://ui/interclub_market_view.gd").forme_recente({}, {}).is_empty(), "Entre clubs : pas de forme sans match noté")
	check(node("PostePastille_tous") is Button, "Pastille Tous postes")
	await press("PostePastille_deuxieme")
	var lignes: Array = app.root_content.find_children("MarketPlayer_*", "Button", true, false)
	var hors: Array = lignes.filter(func(r: Node): return Listes.groupe_de(app.model.market.filter(func(p: Dictionary): return str(p.id) == str(r.get_meta("player_id")))[0]) != "deuxieme")
	check(hors.is_empty(), "Pastille 2e ligne : que des deuxième ligne (%d lignes)" % lignes.size())
	await press("PostePastille_tous")
	app.management_ui.market.position = "Tous"
	app.management_ui.market.search = ""
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(8)
	lignes = app.root_content.find_children("MarketPlayer_*", "Button", true, false)
	check(not lignes.is_empty(), "Liste du marché")
	if lignes.is_empty(): return
	var id := str(lignes[0].get_meta("player_id"))
	var matchs := []
	for k in 5: matchs.append({"note": 5.0 + k, "semaine": k, "adversaire": "Rivaux %d" % k, "adversaireId": 1, "scorePour": 10, "scoreContre": 15 + k})
	for p: Dictionary in app.model.market:
		if str(p.id) == id: p["formeRecente"] = {"forme": [5.0, 6.0, 7.0, 8.0, 9.0], "matchs": matchs}
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(10)
	var ligne := node("MarketPlayer_" + id.replace(":", "_"))
	var case_ := ligne.find_child("FormeMatch4", true, false) as Button if ligne != null else null
	check(case_ != null, "Recrutement : cinq cases de forme pour une piste qui a joué")
	if case_ == null: return
	check(case_.tooltip_text.contains("Rivaux 4"), "Survol d'une case : adversaire")
	case_.pressed.emit()
	await settle(8)
	var score := node("FormeMatchScore") as Label
	check(node("FormeMatchFenetre") != null and score != null and score.text == "10 – 19", "Clic sur une case : petite fenêtre du match avec le score")
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	for down in [true, false]:
		echap.pressed = down
		Input.parse_input_event(echap)
		await process_frame
	await settle(8)
	check(node("FormeMatchFenetre") == null and app.route == "Recrutement", "Échap ferme la petite fenêtre du match")
	for p: Dictionary in app.model.market: p.erase("formeRecente")
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await settle(8)

## Onglet Contrat d'un dossier ouvert en sous-page : chaque ligne d'argent se lit sur le fond de l'onglet (contraste WCAG ≥ 4,5:1 ;
## avant : encre du carnet 0b1517 sur panneau sombre, environ 1,1:1, les chiffres étaient là mais invisibles).
func contrat_lisible(debuts: Array, contexte: String) -> void:
	var onglets := node("ProspectProfileTabs") as TabContainer
	check(onglets != null, "Dossier (%s) : onglets présents" % contexte)
	if onglets == null: return
	for i in onglets.get_tab_count():
		if onglets.get_tab_title(i) == "Contrat": onglets.current_tab = i
	await settle(4)
	var fond := Charte.PANNEAU
	var style := onglets.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null and style.bg_color.a > .95: fond = style.bg_color
	for debut: String in debuts:
		var lignes: Array = onglets.find_children("*", "Label", true, false).filter(func(l: Node) -> bool: return (l as Label).text.begins_with(debut))
		check(lignes.size() == 1 and (lignes[0] as Label).is_visible_in_tree(), "Dossier (%s) : une ligne « %s » visible" % [contexte, debut])
		if lignes.size() != 1: continue
		var rapport := Charte.contraste((lignes[0] as Label).get_theme_color("font_color"), fond)
		check(rapport >= 4.5, "Dossier (%s) : « %s » lisible sur le fond de l'onglet (contraste %.2f:1, 4,5 attendu)" % [contexte, debut, rapport])

## Dossier : sous-page (retour au catalogue, Échap), jamais une fenêtre.
func dossier_page() -> void:
	# Joueur d'un autre club (marché entre clubs) : Indemnité au club / Salaire proposé lisibles.
	var vendeurs: Array = app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", [])
	check(not vendeurs.is_empty(), "Marché entre clubs : au moins un joueur d'un autre club")
	if not vendeurs.is_empty():
		var vendeur := str(vendeurs[0].get("playerId", vendeurs[0].get("id", "")))
		check(load("res://ui/immersive08/recruitment_pages.gd").ouvrir_dossier(app, "interclub", vendeur), "Dossier d'un joueur d'un autre club ouvert en sous-page")
		await settle(10)
		await contrat_lisible(["Indemnité au club", "Salaire proposé"], "joueur d'un autre club")
		load("res://ui/immersive08/recruitment_pages.gd").fermer(app)
		await settle(10)
	# Accord de Léo via le directeur, 30/11 (D7) : dans la relève (source du tableau), le nom d'une piste ouvre la fiche
	# complète (règle du 25/11), plus le dossier ; mêmes contrôles : aucune fenêtre, retour au catalogue d'origine.
	await press("OpenRegenScouting")
	var ouverture: Array = app.root_content.find_children("MarketEntity_*", "Button", true, false).filter(func(b: Node): return not (b as Button).disabled)
	check(not ouverture.is_empty(), "Nom d'une piste du catalogue cliquable")
	if ouverture.is_empty(): return
	(ouverture[0] as Button).pressed.emit()
	await settle(10)
	check(node("ImmersivePlayerFull") != null, "Nom d'une piste du catalogue : sous-page Dossier")
	check(windows().is_empty(), "Le dossier n'ouvre aucune fenêtre")
	# Accord de Léo via le directeur, 30/11 : le nom ouvre la fiche complète ; le dossier d'origine de la piste (sous-page,
	# mêmes quatre onglets Profil / Observation / Contrat / Ton effectif que sur origin/main) reste à un clic depuis la fiche.
	var vers_dossier := node("FicheDossierPiste") as Button
	check(vers_dossier != null and vers_dossier.is_visible_in_tree() and not vers_dossier.disabled, "Fiche d'une piste : lien vers son dossier")
	if vers_dossier != null: vers_dossier.pressed.emit()
	await settle(10)
	check(page_kind() == "dossier" and windows().is_empty(), "Dossier de la piste : sous-page Dossier, aucune fenêtre (%s)" % page_kind())
	var onglets := node("ProspectProfileTabs") as TabContainer
	var noms: Array = []
	if onglets != null:
		for i in onglets.get_tab_count(): noms.append(onglets.get_tab_title(i))
	var retour := node("RecrutementRetour") as Button
	check(onglets != null and noms == ["Profil", "Observation", "Qualités", "Contrat", "Ton effectif"] and retour != null, "Dossier : onglets et retour au catalogue (%s)" % str(noms))
	await contrat_lisible(["Prime à la signature", "Salaire demandé"], "piste de la relève")
	if retour != null: retour.pressed.emit()
	await settle(10)
	check(app.route == "Recrutement" and str(app.management_ui.market.get("source", "")) == "releve" and node("ImmersivePlayerFull") == null, "Retour du dossier : la relève")
	await press("MarketSourcePlayers")

## Observation payante en clic direct (règle du 23/11, accord de Léo via le directeur, 30/11) : l'enjeu (frais, délai)
## est sur la pastille AVANT le clic ; un clic envoie la mission, sans bloc « Confirmer / Annuler » ni fenêtre.
func observation_ligne() -> void:
	var lignes := node("ImmersiveMarketRows")
	var observer: Button = null
	if lignes != null:
		for b in lignes.find_children("MarketRowAction_*", "Button", true, false):
			if (b as Button).text.begins_with("Observer") and not (b as Button).disabled:
				observer = b
				break
	check(observer != null, "Ligne : un bouton Observer disponible")
	if observer == null: return
	check(observer.text.contains("€"), "Ligne : frais sur le bouton avant le clic (%s)" % observer.text)
	shot("observer-ligne-avant")
	var nom := str(observer.name)
	var commandes := int(app.bridge._next_id)
	observer.pressed.emit()
	await settle(6)
	check(int(app.bridge._next_id) == commandes + 1 and windows().is_empty(), "Ligne : un clic envoie le recruteur, sans fenêtre")
	await wait_engine()
	await settle(10)
	var apres := node(nom) as Button
	check(apres != null and apres.text == "En cours" and apres.disabled, "Ligne : « En cours » après le clic (%s)" % (apres.text if apres != null else "absente"))
	shot("observer-ligne-apres")

func observation_confirmation() -> void:
	var lien := node("ObserveRecruitment") as Button
	if lien == null or lien.disabled: return
	var commandes := int(app.bridge._next_id)
	check(lien.text.contains("€") and lien.tooltip_text.contains("€") and lien.tooltip_text.contains("semaine"), "Observer : frais et délai lisibles avant le clic (%s · %s)" % [lien.text, lien.tooltip_text])
	check(int(app.bridge._next_id) == commandes and windows().is_empty(), "Observer : aucune commande ni fenêtre avant le clic")
	lien.pressed.emit()
	await settle(6)
	check(node("ObservationConfirmation") == null and node("ObservationConfirmationOk") == null, "Observer : plus de confirmation en place")
	check(int(app.bridge._next_id) == commandes + 1 and windows().is_empty(), "Observer : un clic envoie la mission, sans fenêtre")
	await wait_engine()
	await settle(6)
	var apres := node("ObserveRecruitment") as Button
	check(apres == null or apres.text.begins_with("En cours") or apres.disabled, "Après le clic : pastille « En cours » (%s)" % (apres.text if apres != null else "absente"))
