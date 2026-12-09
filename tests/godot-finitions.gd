extends SceneTree
## Finitions critiques (carrière Monde, club de Champ Rugby), dans le vrai jeu et le vrai moteur :
##  1. fiche joueur, Performances : « MOYENNE SAISON · N matchs » tient sur une ligne ; la compétition est le nom
##     lisible du championnat (pas « Champ Rugby », nom interne du registre) ;
##  3. Gabi : le voile assombri n'est posé que pour un vrai moment clé et jamais sur un écran de décision ;
##  4. panneau « Continuer » : titre annonçant l'arrêt attendu, barre qui suit l'avance vers cet arrêt ;
##  5. alerte fatigue : version courte (« 9 titulaires sous 70 % — je propose 6 changements ») et détail dépliable ;
##  6. carte « État du groupe » du Bureau : même source que l'alerte (selection.fatigue) ;
##  7. calendrier : « Prochains rendez-vous publiés » entièrement atteignable au défilement.
## Captures (rendu graphique) : CD_FINITIONS_CAPTURE=<préfixe de chemin>. Sauvegarde : CD_FINITIONS_SAUVEGARDE.
const Avis = preload("res://guide/gabi_avis.gd")
const Continue = preload("res://ui/continue_progress.gd")
const Rooms = preload("res://qa_runner.gd")
const P = preload("res://ui/immersive08/projection.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_prefix := OS.get_environment("CD_FINITIONS_CAPTURE")

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames: int = 12) -> void:
	# Sous rendu logiciel, une requête du moteur tient la navigation en attente : on attend le moteur libre (30 s au plus).
	if is_instance_valid(app):
		var libre := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < libre: await process_frame
	if DisplayServer.get_name() != "headless": await create_timer(.4).timeout
	for i in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var deadline := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.waiting and app.bridge.last_response_ok, "Vraie réponse du moteur : " + str(app.last_error))
	await settle()

func capture(name: String) -> void:
	await settle(16)
	if DisplayServer.get_name() == "headless" or capture_prefix.is_empty(): return
	check(root.get_texture().get_image().save_png(capture_prefix + name + ".png") == OK, "Capture " + name)

func texts(node: Node) -> String:
	var parts: Array[String] = []
	for child: Node in node.find_children("*", "", true, false):
		if not (child is Control) or not child.is_visible_in_tree(): continue
		if child is Label and str(child.text).strip_edges() != "": parts.append(str(child.text))
		elif child is Button and str(child.text).strip_edges() != "": parts.append(str(child.text))
	return "\n".join(parts)

# ---- 1 : fiche joueur, Performances -------------------------------------------------------------------------------

func fiche_joueur() -> void:
	var joueurs: Dictionary = app.model.get("clubLife", {}).get("matchNotes", {}).get("joueurs", {})
	var choisi := ""
	var plus := -1
	for id: String in joueurs:
		var historique: Array = joueurs[id].get("historique", [])
		if historique.size() > plus and not historique.is_empty(): choisi = id; plus = historique.size()
	check(choisi != "", "Un joueur avec au moins un match noté")
	if choisi == "": return
	app._navigate("Effectif")
	await settle(24)
	app.selected_player = choisi
	app.management_ui.immersive_player_tab = 2
	app.set_meta("immersive08_full_player", true)
	app._render()
	await settle(30)
	print("DIAG fiche : route=", app.route, " joueur=", choisi, " historique=", plus, " lignes=", app.find_children("PlayerMatchRow*", "", true, false).size())
	var legende := app.find_child("FullPlayerNoteMatches", true, false) as Label
	check(legende != null, "Légende de la moyenne de saison")
	if legende != null:
		var police := legende.get_theme_font("font")
		var taille := legende.get_theme_font_size("font_size")
		var largeur := police.get_string_size(legende.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		check(legende.get_line_count() == 1, "« %s » tient sur une seule ligne (%d lignes)" % [legende.text, legende.get_line_count()])
		check(largeur <= legende.size.x + 1.0, "Texte entier visible : %.0f px de texte pour %.0f px de largeur" % [largeur, legende.size.x])
		# En 1280×720 la police ne descend pas sous 12 px : la forme courte remplace le libellé entier.
		check(legende.text in ["MOYENNE SAISON", "MOY. SAISON"], "Libellé de la moyenne : " + legende.text)
		if app.get_window().size.x >= 1600: check(legende.text == "MOYENNE SAISON", "Libellé complet à grande taille : " + legende.text)
	var compte := app.find_child("FullPlayerNoteCount", true, false) as Label
	check(compte != null and compte.text.ends_with("match") or compte != null and compte.text.ends_with("matchs"), "Nombre de matchs sur sa ligne : " + (compte.text if compte != null else "absent"))
	if compte != null:
		var largeur_compte := compte.get_theme_font("font").get_string_size(compte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, compte.get_theme_font_size("font_size")).x
		check(largeur_compte <= compte.size.x + 1.0, "Nombre de matchs entier visible")
	var ligues := {}
	for ligue: Dictionary in app.model.get("leagues", []): ligues[str(ligue.id)] = str(ligue.name)
	var vus := 0
	for ligne in app.find_children("PlayerMatchRow*", "", true, false):
		for enfant in ligne.get_children():
			if enfant is Label and not (enfant.text.begins_with("S") and enfant.text.length() < 5):
				if enfant.text == "Champ Rugby": check(false, "Compétition « Champ Rugby » affichée (nom interne)")
		vus += 1
	check(vus > 0, "Lignes d'historique affichées (%d)" % vus)
	var nom := str(ligues.get("champ", ""))
	check(nom != "" and nom != "Champ Rugby", "Le championnat a un nom lisible : « %s »" % nom)
	var trouve := false
	for ligne in app.find_children("PlayerMatchRow*", "", true, false):
		if texts(ligne).contains(nom): trouve = true
	check(trouve, "La colonne compétition affiche « %s »" % nom)
	await capture("fiche-performances")
	# Vue d'ensemble en petite fenêtre : le bouton « Proposer une prolongation » du Contrat est entièrement visible.
	app.management_ui.immersive_player_tab = 0
	app._render()
	await settle(30)
	var offre := app.find_child("OfferRenewal", true, false) as Control
	var fiche := app.find_child("ImmersivePlayerFull", true, false) as Control
	check(offre != null and fiche != null, "Vue d'ensemble de la fiche avec son bouton de contrat")
	if offre != null and fiche != null and app.get_window().size.y <= 800:
		var defilement: Node = fiche.get_parent()
		while defilement != null and not defilement is ScrollContainer: defilement = defilement.get_parent()
		if defilement != null:
			var zone := (defilement as Control).get_global_rect()
			check(zone.grow(1).encloses(offre.get_global_rect()), "Bouton de contrat entièrement visible sans défiler (%s dans %s)" % [offre.get_global_rect(), zone])
	app.set_meta("immersive08_full_player", false)

# ---- 3 : Gabi, voile -----------------------------------------------------------------------------------------------

func gabi_voile() -> void:
	var coach = app.coach
	check(coach != null, "Gabi présent")
	if coach == null: return
	# Écran de composition, moment clé « arrivée au club » encore jamais vu : pas de voile, un simple indice.
	coach.profile.data.events.clear()
	coach.profile.data.seen.clear()
	coach.close()
	coach._attente.clear()
	coach._contexte_examine = ""
	app._navigate("Composition")
	await settle(24)
	coach.consider_context("Composition", app.model, "", true)
	await settle(12)
	var voile := app.find_child("GabiVoile", true, false) as Control
	check(not coach.expanded, "Composition : Gabi ne passe pas en grand")
	check(voile == null or not voile.visible, "Composition : aucun voile assombri")
	var prevu: bool = str(coach._attente.get("event", "")).begins_with("debut:") or (coach._bulle.visible and str(coach._contenu.get("event", "")).begins_with("debut:"))
	check(prevu, "Composition : le moment clé est dit dans le bandeau (indice ou bulle) : " + str(coach._attente.get("event", "")))
	check(not coach._bulle.visible, "Composition : pas de bulle ouverte d'office sur un écran de décision")
	await capture("gabi-composition-sans-voile")
	# Fiche joueur (Effectif) : pas de voile non plus, le moment clé reste en attente dans le bandeau.
	coach._attente.clear()
	coach.profile.data.events.clear()
	coach.close()
	coach._contexte_examine = ""
	app._navigate("Effectif")
	await settle(20)
	coach.consider_context("Effectif", app.model, "", true)
	await settle(10)
	var voile_effectif := app.find_child("GabiVoile", true, false) as Control
	check(not coach.expanded and (voile_effectif == null or not voile_effectif.visible), "Effectif : aucun voile assombri")
	# Bureau, même moment clé : le grand mode (voile) est permis.
	coach._attente.clear()
	coach.profile.data.events.clear()
	coach.close()
	coach._contexte_examine = ""
	app._navigate("Bureau")
	await settle(24)
	coach.consider_context("Bureau", app.model, "", true)
	await settle(14)
	var voile_bureau := app.find_child("GabiVoile", true, false) as Control
	check(coach.expanded and voile_bureau != null and voile_bureau.visible, "Bureau : l'arrivée au club garde son moment clé (voile)")
	await capture("gabi-bureau-moment-cle")
	coach.close()
	await settle(10)
	# Une fenêtre de décision ouverte interdit le grand mode même au Bureau.
	var dialogue := ConfirmationDialog.new()
	app.add_child(dialogue)
	dialogue.popup_centered()
	await settle(4)
	check(not coach._grand_permis(), "Fenêtre ouverte : pas de grand mode")
	dialogue.queue_free()
	await settle(4)
	check(coach._grand_permis(), "Fenêtre fermée au Bureau : grand mode permis")

# ---- 4 : panneau Continuer ------------------------------------------------------------------------------------------

func continuer() -> void:
	var panneau := Continue.new()
	root.add_child(panneau)
	panneau.size = Vector2(1920, 1080)
	panneau.begin({"date": "2026-09-01", "accent": Color("d43e47"), "next": {"date": "2026-09-11", "opponent": "Stade Test"}}, false)
	await settle(6)
	# Fenêtre TRAITEMENT (L3) : pas de titre pendant l'avance, plus de ligne « Arrêt prévu » pendant l'avance ; l'arrêt attendu se lit dans le rond.
	check(not panneau.title.visible, "Pas de titre pendant l'avance : " + panneau.title.text)
	check(not panneau.detail.visible, "Plus de ligne « Arrêt prévu » pendant l'avance : " + panneau.detail.text)
	check(panneau.kicker.text == "TRAITEMENT", "Surtitre : " + panneau.kicker.text)
	check(not panneau.title.text.contains("défilent"), "Plus de « Les jours défilent… »")
	check(is_equal_approx(panneau.bar.value, 0.0), "Barre au départ : %.2f" % panneau.bar.value)
	panneau.advance_to({"today": "2026-09-06", "days": 5, "next": {"date": "2026-09-11", "opponent": "Stade Test"}})
	check(absf(panneau.bar.value - 0.5) < 0.01, "Barre à mi-chemin (5 jours sur 10) : %.2f" % panneau.bar.value)
	await capture("continuer-match")
	# Le moteur annonce un arrêt plus proche (rendez-vous) : le titre et la barre le suivent.
	panneau.advance_to({"today": "2026-09-07", "days": 6, "next": {"date": "2026-09-11", "opponent": "Stade Test"}, "plan": {"kind": "rendez_vous", "date": "2026-09-09", "detail": "Point médical"}})
	check(not panneau.detail.visible, "Rendez-vous annoncé : toujours pas de ligne : " + panneau.detail.text)
	check(absf(panneau.bar.value - 0.75) < 0.01, "Barre vers le rendez-vous (6 jours sur 8) : %.2f" % panneau.bar.value)
	await capture("continuer-rendez-vous")
	panneau.dismiss()
	panneau.queue_free()

# ---- 5 et 6 : alerte fatigue et carte État du groupe --------------------------------------------------------------

func fatigue() -> void:
	var donnees := Avis.fatigue_donnees(app.model)
	check(not donnees.is_empty(), "Le moteur signale des titulaires sous 70 %")
	if donnees.is_empty(): return
	var nombre: int = (donnees.starters as Array).size()
	var avis := Avis.fatigue(app.model)
	var court := str(avis.get("texte", ""))
	check(court.begins_with("%d titulaire" % nombre) and court.contains("sous 70 %") and court.contains("— je propose"), "Alerte courte : " + court)
	check(court.length() <= 110, "Alerte courte (%d caractères)" % court.length())
	var plus := str(avis.get("plus", ""))
	check(plus.length() > court.length() and plus.contains("%"), "Détail complet séparé : " + plus)
	check(Avis.fatigue_resume(app.model).count == nombre, "Résumé : même nombre que l'alerte (%d)" % nombre)
	var coach = app.coach
	app._navigate("Bureau")
	await settle(20)
	var message: Dictionary = avis.merged({"genre": "avis", "titre": "GABI · FATIGUE", "route": "Bureau", "partout": true})
	coach._montrer(message)
	await settle(14)
	check(coach._bulle.visible and coach._bulle_texte.text == court, "Bulle : version courte seule")
	var detail := coach._bulle_detail as Label
	check(detail != null and not detail.visible, "Détail replié par défaut")
	check(coach._bulle_texte.tooltip_text == plus, "Détail au survol")
	var deplier := coach._bulle.find_child("GabiBulleDeplier", true, false) as Button
	check(deplier != null, "Bouton « Détail »")
	await capture("gabi-fatigue-courte")
	if deplier != null:
		deplier.pressed.emit()
		await settle(10)
		check(detail.visible and detail.text == plus, "Détail déplié")
		await capture("gabi-fatigue-detail")
		deplier.pressed.emit()
		await settle(6)
		check(not detail.visible, "Détail replié de nouveau")
	coach.fermer_bulle()
	# Carte « État du groupe » : jamais « Aucune alerte physique » avec des titulaires sous 70 %.
	await settle(10)
	# Bureau C2 (08/12/2026) : la carte « État du groupe » devient le bloc INFIRMERIE, qui liste un par un les joueurs
	# fatigués (sous le seuil de la Composition, 75 %) avec leur %, au lieu d'une pastille « N fatigués < 70 % ».
	var racine := app.find_child("OfficeGroup", true, false) as Control
	check(racine != null, "Bloc Infirmerie (état du groupe) au Bureau")
	var carte := texts(racine) if racine != null else texts(app)
	check(not carte.contains("Aucune alerte physique"), "Infirmerie : pas d'« Aucune alerte physique » (%d sous 70 %%)" % nombre)
	# Chaque titulaire sous 70 % y est, nommé avec son % (ou compté dans « +N » quand le bloc est plein) : même exigence
	# que l'ancienne pastille « N fatigués < 70 % », titulaire par titulaire.
	var lignes: Array = racine.find_children("OfficeInfirmerie*", "Button", true, false) if racine != null else []
	var aides: Array = lignes.filter(func(b: Node): return str(b.name) != "OfficeInfirmeriePlus").map(func(b: Node): return str((b as Button).accessibility_name))
	var bouton_plus := racine.find_child("OfficeInfirmeriePlus", true, false) as Button if racine != null else null
	var restants := int(str(bouton_plus.accessibility_name).get_slice(" ", 0)) if bouton_plus != null else 0
	var absents: Array[String] = []
	for starter: Variant in donnees.starters:
		if not starter is Dictionary: continue
		var joueur: Dictionary = {}
		for p: Dictionary in app.model.get("squad", []):
			if str(p.get("id", "")) == str(starter.get("playerId", "")): joueur = p
		var nom_joueur := str(joueur.get("name", starter.get("playerId", "")))
		var attendu := "%s · %d %%" % [nom_joueur, roundi(float(joueur.get("condition", starter.get("condition", 0))))]
		if not aides.has(attendu): absents.append(attendu)
	check(absents.size() <= restants, "Infirmerie : chaque titulaire sous 70 %% listé avec son %% (%d sur %d, « +%d ») ; manquent %s : %s" % [nombre - absents.size(), nombre, restants, str(absents), str(aides)])
	await capture("bureau-etat-groupe")
	# Sans alerte du moteur : l'ancien message revient seulement quand rien n'est à signaler.
	var sans: Dictionary = app.model.duplicate(true)
	sans.selection.erase("fatigue")
	check(Avis.fatigue_resume(sans).count == 0, "Sans selection.fatigue : zéro titulaire")

# ---- 7 : calendrier ------------------------------------------------------------------------------------------------

func calendrier() -> void:
	# Calendrier d'entraînement : deux semaines et la palette entières dans la fenêtre, sans défilement.
	load("res://ui/immersive08/training_mois.gd").ouvrir(app)
	await settle(30)
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size))
	for id in ["TrainingWeek_0", "TrainingWeek_1", "TrainingPalette"]:
		var bloc := app.find_child(id, true, false) as Control
		check(bloc != null and fenetre.grow(1).encloses(bloc.get_global_rect()), "Calendrier d'entraînement : %s entier dans la fenêtre" % id)
	await capture("calendrier-haut")

# ---- 8 : tour des écrans jamais capturés (28/11/2026) ---------------------------------------------------------------

## Effectif, Recrutement, Formation, Club, Staff, Plan de jeu, Préparation, Classements, Carrière, Rivalités :
## chaque page s'ouvre sans erreur, n'est pas vide, et est capturée en 1080p puis en 1280×720.
const TOUR := ["Effectif", "Recrutement", "Formation", "Club", "Staff", "Plan de jeu", "Préparation", "Classements", "Carrière", "Rivalités"]

func tour_ecrans() -> void:
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		for route: String in TOUR:
			app._navigate(route)
			await settle(20)
			check(app.route == route, "Tour des écrans : %s ouvert (%s)" % [route, app.route])
			check(texts(app.body).length() > 40, "Tour des écrans : %s n'est pas vide en %dx%d" % [route, taille.x, taille.y])
			await capture("tour-%s-%dx%d" % [route.to_lower().replace(" ", "-").replace("î", "i").replace("é", "e"), taille.x, taille.y])
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)

func run() -> void:
	create_timer(1200.0).timeout.connect(func():
		failures.append("délai dépassé (1200 s)")
		fin())
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_engine()
	app.timer.stop()
	var fichier := OS.get_environment("CD_FINITIONS_SAUVEGARDE")
	app._command("import", {"text": FileAccess.get_file_as_string(fichier)})
	await wait_engine()
	app.timer.stop()
	check(app.model.get("club") is Dictionary and str(app.model.get("meta", {}).get("mode")) == "world", "Carrière Monde importée")
	check(str(app.model.get("meta", {}).get("leagueId", "")) == "champ", "Club de Champ Rugby")
	for phase in ["fiche_joueur", "gabi_voile", "continuer", "fatigue", "calendrier", "tour_ecrans"]:
		print("PHASE ", phase)
		await call(phase)
	fin()

func fin() -> void:
	var out := OS.get_environment("CD_FINITIONS_OUTPUT")
	if not out.is_empty():
		var report := FileAccess.open(out.path_join("report.json"), FileAccess.WRITE)
		report.store_string(JSON.stringify({"checks": checks, "failures": failures}, "  "))
		report.close()
	print("FINITIONS %d controles, %d echec%s" % [checks, failures.size(), "s" if failures.size() > 1 else ""])
	app.closing = true
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)
