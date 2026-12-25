extends SceneTree
## Recette d'une carrière de club Monde (La Rochelle, Top 14, #1888) : chaque chiffre a UNE source dans le moteur et tous les
## écrans qui l'affichent disent la même chose, d'un écran à l'autre, sur la même carrière (préparée par le moteur,
## rouverte par le vrai Godot) : classement, salaires, jeunes, joueurs disponibles, numéro de semaine, confiance,
## fenêtre internationale, note des joueurs du XV.
## CD_COHERENCE_RECETTE_CAPTURES=<dossier> (hors --headless) : captures aux trois résolutions.
const P = preload("res://ui/immersive08/projection.gd")
const G = preload("res://ui/game_skin.gd")
const TAILLES := [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_COHERENCE_RECETTE_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(n: int = 14) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func lignes(node: Node) -> Array[String]:
	var parts: Array[String] = []
	if node == null: return parts
	for child: Node in [node] + node.find_children("*", "", true, false):
		if not (child is Control) or not child.is_visible_in_tree(): continue
		if child is Label and str(child.text).strip_edges() != "": parts.append(str(child.text))
		elif child is Button and str(child.text).strip_edges() != "": parts.append(str(child.text))
	return parts
func tout(node: Node) -> String: return "\n".join(lignes(node))
func access(id: String) -> String:
	var n := app.find_child(id, true, false) as Control
	return str(n.accessibility_name) if n != null else ""
func ouvrir(route: String) -> void:
	app._navigate(route)
	await settle(20)
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(8)
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(30)
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await RenderingServer.frame_post_draw
	var t := Vector2i(root.size)
	check(root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [nom, t.x, t.y])) == OK, "Capture " + nom)
## Première fenêtre internationale à venir, fenêtres contiguës réunies (calcul indépendant du code de l'interface).
func prochaine_fenetre(dispo: Dictionary, aujourd_hui: String) -> Dictionary:
	var brutes: Array = (dispo.windows as Array).duplicate()
	brutes.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.from) < str(b.from))
	var reunies: Array = []
	for w: Dictionary in brutes:
		var veille := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(str(w.from) + "T00:00:00")) - 86400)
		if not reunies.is_empty() and str(reunies[-1].fin) >= veille:
			if str(w.through) > str(reunies[-1].fin): reunies[-1].fin = str(w.through)
		else: reunies.append({"debut": str(w.from), "fin": str(w.through)})
	for f: Dictionary in reunies:
		if str(f.debut) > aujourd_hui: return f
	return {}

func jour_mois(texte: String) -> String:
	var m := RegEx.create_from_string("(\\d{1,2})[/ ]+(\\d{1,2}|[a-zéû\\.]+)").search(texte)
	return m.get_string(0) if m != null else ""

func run() -> void:
	root.size = TAILLES[0]
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(TAILLES[0])
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await attendre()
	var model: Dictionary = app.model
	check(str(model.club.get("name")) == "La Rochelle Océan XV" and int(model.meta.get("week", 0)) > 0, "Carrière préparée : La Rochelle, saison en cours")
	var semaine := int(model.meta.week) + 1
	var payroll := P.payroll(model)
	var suivi: Dictionary = model.clubLife.academyFollowUp
	var jeunes := int(suivi.total)
	var juniors := int(suivi.juniors.count)
	# Aptes : ni blessé, ni suspendu, ni parti en sélection (calcul indépendant du code de l'interface).
	var aptes := 0
	for joueur: Dictionary in model.squad:
		var faits: Variant = joueur.get("playerFacts")
		if float(joueur.get("injury", 0)) > 0 or float(joueur.get("suspension", 0)) > 0 or (faits is Dictionary and faits.get("onInternationalDuty", false)): continue
		aptes += 1
	var effectif := (model.squad as Array).size()

	# 1. Classement : le rang financier ne porte plus le mot « Classement » (le classement du championnat est celui du club).
	await ouvrir("Finances")
	var onglet_rang := access("FinanceTab_clubs")
	check(onglet_rang.begins_with("Rang financier"), "Finances : l'onglet du rang financier s'appelle « Rang financier » : " + onglet_rang)
	check(not tout(app).contains("Classement 6") and not onglet_rang.begins_with("Classement"), "Finances : aucun « Classement » qui contredise le championnat")

	# 2. Salaires : « Salaires joueurs » = masse des joueurs, « Masse totale » = charge ; jamais le même libellé pour deux chiffres.
	var masse := G.salary_amount(payroll.players_weekly)
	var charge := G.euros(payroll.charge_weekly)
	check(access("FinanceTab_wages").contains(masse), "Finances : Salaires = " + masse + " (" + access("FinanceTab_wages") + ")")
	var finances := tout(app)
	check(finances.contains("Masse totale") and finances.contains(charge.replace("€", "").strip_edges()), "Finances : « Masse totale » = " + charge)
	await ouvrir("Effectif")
	check(tout(app).contains(masse), "Effectif : masse salariale des joueurs = " + masse)
	await ouvrir("Club")
	var ligne_salaires := app.find_child("ClubWagesLink", true, false) as Control
	var texte_salaires := tout(ligne_salaires)
	check(texte_salaires.contains("Masse totale /sem.") and texte_salaires.contains(charge), "Club : « Masse totale /sem. » = " + charge + " (" + texte_salaires.replace("\n", " | ") + ")")
	check(not tout(app).contains("Salaires / semaine"), "Club : plus de « Salaires / semaine » (deux chiffres, un libellé)")
	# 4a. Joueurs disponibles : même compte que l'Effectif (blessés, suspendus et sélectionnés retirés).
	var dispo_club := app.find_child("ClubAvailable", true, false) as Control
	check(dispo_club != null and str(dispo_club.accessibility_name).contains("%d / %d" % [aptes, effectif]), "Club : Disponibles = %d / %d (%s)" % [aptes, effectif, str(dispo_club.accessibility_name) if dispo_club != null else "absent"])
	await capture("club")

	# Bureau : jeunes du centre, note du XV, semaine, salaires.
	await ouvrir("Bureau")
	var bureau := tout(app)
	check(bureau.contains("semaine %d" % semaine), "Bureau : semaine %d" % semaine)
	check(access("OfficeClubFormation").contains("%d jeune" % jeunes), "Bureau : %d jeunes (centre) = Formation : %s" % [jeunes, access("OfficeClubFormation")])
	var bureau_lignes := lignes(app)
	await capture("bureau")

	# 3. Jeunes : Formation (U18 / U21 du moteur) et Centre (tranches d'âge) comptent les mêmes jeunes.
	await ouvrir("Formation")
	var formation := tout(app)
	check(formation.contains("%d espoirs" % jeunes), "Formation : %d espoirs" % jeunes)
	check(access("AcademyTileEspoirs").contains("%d U18 · %d U21" % [juniors, jeunes - juniors]), "Formation : %d U18 · %d U21 comme le moteur (%s)" % [juniors, jeunes - juniors, access("AcademyTileEspoirs")])
	var puce_u18 := access("AcademyGroup_u18")
	check(puce_u18.contains(str(juniors)) or tout(app.find_child("AcademyGroup_u18", true, false)).contains(str(juniors)), "Formation : puce U18 = %d (%s)" % [juniors, puce_u18])
	await capture("formation")
	await ouvrir("Centre")
	var centre := tout(app)
	check(centre.contains("%d Espoirs" % jeunes) or centre.contains("%d\nEspoirs" % jeunes), "Centre : %d espoirs (tableau)" % jeunes)
	var tranche_17 := ""
	for b: Node in app.find_children("*", "Button", true, false):
		if str(b.accessibility_name).begins_with("17 ans et moins "): tranche_17 = str(b.accessibility_name)
	check(tranche_17 == "17 ans et moins %d" % juniors, "Centre : « 17 ans et moins » = %d juniors du moteur (%s)" % [juniors, tranche_17])
	await capture("centre")
	await ouvrir("Suivi des jeunes")
	check(tout(app).contains(str(juniors)), "Suivi des jeunes : Juniors %d" % juniors)

	app.management_ui.immersive08_finance_tab = "clubs"
	await ouvrir("Finances")
	await capture("finances-rang")
	app.management_ui.immersive08_finance_tab = "summary"
	# 4b. Club > Direction : mêmes disponibles que l'Effectif ; salle de la direction : même numéro de semaine.
	app.management_ui.immersive08_strategy_tab = 1
	await ouvrir("Stratégie")
	var direction := app.find_child("DirectionLien_Disponibles", true, false) as Control
	check(direction != null and tout(direction).begins_with(str(aptes)), "Direction : Joueurs disponibles = %d (%s)" % [aptes, tout(direction).replace("\n", " | ") if direction != null else "absent"])
	var plan := tout(app).to_upper()
	check(plan.contains("SAISON ACTUELLE · S%d / " % semaine), "Club > Direction (projet sportif) : « Saison actuelle · S%d / … » comme les autres écrans" % semaine)
	await capture("direction")
	var Salle: GDScript = load("res://ui/contextual/board_room_view.gd")
	var salle: Control = Salle.new()
	salle.director = app.contextual_director
	root.add_child(salle)
	salle.size = Vector2(root.size)
	salle.update_frame(app.model)
	await settle(10)
	var badge := salle.find_child("BoardRoomWeek", true, false) as Label
	check(badge != null and badge.text.begins_with("S%d / " % semaine), "Direction (salle) : « S%d / … » comme la semaine %d des autres écrans (%s)" % [semaine, semaine, badge.text if badge != null else "absent"])
	# Guichet et soutien attendus : dits à côté des recettes et des charges, sinon la fin de saison en hausse ne s'explique pas.
	var finance_salle: Dictionary = app.model.clubLife.clubStrategy.finance
	if finance_salle.has("budget"):
		var tuile_guichet := salle.find_child("BoardFinance_otherInflows", true, false) as Control
		check(tuile_guichet != null and tuile_guichet.is_visible_in_tree(), "Direction (salle) : guichet et soutien de la saison parmi les moyens")
		check(absf(float(finance_salle.cash) + float(finance_salle.projection.marginTotal) + float(finance_salle.projection.otherInflows) - float(finance_salle.finPrevue)) < 2.0, "Direction (salle) : caisse, marge courante et guichet mènent à la fin de saison annoncée")
	var tuile_salaires := salle.find_child("BoardFinance_weeklyWages", true, false) as Control
	check(tuile_salaires != null and tout(tuile_salaires).replace("\n", " ").to_upper().contains("MASSE TOTALE /SEM."), "Direction (salle) : tuile « Masse totale /sem. »")
	var anneau_conseil := salle.find_child("BoardRoomTrust", true, false) as Control
	check(anneau_conseil != null and str(anneau_conseil.tooltip_text).begins_with("Conseil :"), "Direction (salle) : l'anneau de la direction s'appelle « Conseil » (%s)" % (str(anneau_conseil.tooltip_text) if anneau_conseil != null else "absent"))
	await capture("direction-salle")
	salle.queue_free()
	await settle()

	# 5. Confiance : « Conseil » pour la direction, « Confiance en toi » pour le groupe.
	await ouvrir("Travail du club")
	var anneaux: Array[String] = []
	for n: Node in app.find_children("*", "Control", true, false):
		if n.get("mot") != null and n.get("valeur") != null: anneaux.append(str(n.get("mot")))
	check(anneaux.has("Conseil") and not anneaux.has("Confiance"), "Travail du club : l'anneau de la direction s'appelle « Conseil » : " + str(anneaux))
	await capture("travail")
	await ouvrir("Effectif")
	check(access("PanneauJauge_playerTrust").begins_with("Confiance en toi"), "Effectif : la confiance du groupe est « Confiance en toi » : " + access("PanneauJauge_playerTrust"))
	await ouvrir("Vestiaire")
	check(tout(app).to_upper().contains("CONFIANCE EN TOI"), "Vestiaire : « Confiance en toi »")

	# 6. Fenêtre internationale : même fin au Calendrier et aux Sélections.
	var suivante := prochaine_fenetre(model.international.availability, str(model.meta.get("calendarToday", "")))
	check(not suivante.is_empty(), "Une fenêtre internationale est annoncée")
	await ouvrir("Calendrier")
	var bande := app.find_child("CalendarWindow_" + str(suivante.get("debut", "")), true, false)
	var fin_attendue := "%s/%s" % [str(suivante.get("fin", "")).substr(8, 2), str(suivante.get("fin", "")).substr(5, 2)]
	check(bande != null and tout(bande).contains("→ " + fin_attendue), "Calendrier : la fenêtre finit le " + fin_attendue + " (" + (tout(bande).replace("\n", " ") if bande != null else "absente") + ")")
	await capture("calendrier")
	await ouvrir("Sélections")
	var mois := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
	var fin_lue := "%d %s" % [int(str(suivante.fin).substr(8, 2)), mois[int(str(suivante.fin).substr(5, 2)) - 1]]
	var ligne_fenetre := ""
	for l in lignes(app):
		if l.begins_with("Prochaine fenêtre"): ligne_fenetre = l
	check(ligne_fenetre.ends_with(fin_lue), "Sélections : « Prochaine fenêtre … → " + fin_lue + " » (" + ligne_fenetre + ")")
	await capture("selections")

	# 7. Une seule note par joueur : la forme de la Composition est celle du Bureau.
	await ouvrir("Composition")
	var composition := lignes(app)
	var titulaires := app.find_children("*", "Button", true, false).filter(func(b: Button): return str(b.accessibility_name).begins_with("Titulaire n° "))
	check(titulaires.size() >= 12, "Composition : titulaires lus (%d)" % titulaires.size())
	var comparees := 0
	for b: Button in titulaires:
		var m := RegEx.create_from_string("· ([^·]+) · .* forme ([0-9],[0-9])").search(str(b.accessibility_name))
		if m == null: continue
		var nom_complet := m.get_string(1).strip_edges()
		var forme := m.get_string(2)
		var famille: Array[String] = []
		for mot in nom_complet.split(" "):
			if mot == mot.to_upper() and mot.length() > 1: famille.append(mot)
		var cle := " ".join(famille)
		var i := bureau_lignes.find(cle)
		if i < 0 or i + 1 >= bureau_lignes.size(): continue
		comparees += 1
		check(bureau_lignes[i + 1].begins_with(forme), "Note de %s : Composition %s, Bureau « %s »" % [nom_complet, forme, bureau_lignes[i + 1]])
	check(comparees >= 10, "Notes du XV comparées au Bureau : %d joueurs" % comparees)
	await capture("composition")

	# Résolutions : les écrans modifiés aux trois tailles (captures regardées par le relecteur).
	if not sortie.is_empty() and DisplayServer.get_name() != "headless":
		for t in TAILLES.slice(1):
			await taille(t)
			for route in ["Bureau", "Club", "Travail du club", "Formation", "Centre", "Composition", "Calendrier", "Sélections", "Effectif"]:
				await ouvrir(route)
				await capture("r-" + route.replace(" ", "_"))
			app.management_ui.immersive08_finance_tab = "clubs"
			await ouvrir("Finances")
			await capture("r-Finances_rang")
			app.management_ui.immersive08_strategy_tab = 1
			await ouvrir("Stratégie")
			await capture("r-Direction")
	var rapport := FileAccess.open((sortie if not sortie.is_empty() else OS.get_user_data_dir()).path_join("rapport-coherence.json"), FileAccess.WRITE)
	rapport.store_string(JSON.stringify({"checks": checks, "failures": failures}, "  "))
	rapport.close()
	print("COHÉRENCE RECETTE : %d contrôles, %d échec%s" % [checks, failures.size(), "" if failures.size() < 2 else "s"])
	await app._close(0 if failures.is_empty() else 1)
