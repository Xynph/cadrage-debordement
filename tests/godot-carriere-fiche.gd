extends SceneTree
## Carrière › Synthèse « Fiche du manager, façon fiche joueur » (choix 36 A) : visage et identité du manager, seulement des
## chiffres du moteur, liens vers Plan, Mobilité et Club, activation des candidatures, palmarès lu dans les saisons
## archivées, rien de coupé ni hors de la fenêtre à 1280, 1920 et 2560. Imprime CARRIERE_FICHE {checks, failures}.
## CD_CARRIERE_CAPTURES=<dossier> (fenêtre réelle) : carriere-1280.png, -1920.png, -2560.png.
const Flow = preload("helpers/contextual_flow.gd")
const Fiche = preload("res://ui/immersive08/career_synthese.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_CARRIERE_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func node(nom: String) -> Control:
	var n := app.root_content.find_child(nom, true, false) as Control
	return n if n != null and n.is_visible_in_tree() else null

func ouvrir() -> void:
	app.management_ui["immersive08_career_tab"] = "summary"
	app._navigate("Carrière")
	await settle(12)

func taille(dimensions: Vector2i) -> void:
	root.size = dimensions
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(dimensions)
	await settle(6)
	app._render()
	await settle(12)

## Aucun libellé coupé (points de suspension) et aucun bloc hors de la fenêtre.
func entier(dimensions: Vector2i) -> void:
	var page := node("ImmersiveManagerCareer")
	check(page != null, "Écran Carrière ouvert · %s" % dimensions)
	if page == null: return
	var cadre := Rect2(Vector2.ZERO, app.size).grow(2)
	for nom: String in ["CareerManagerFiche", "CareerMandate", "CareerPalmares", "CareerPlanSummary", "CareerInteret", "CareerRecruitmentSummary"]:
		var bloc := node(nom)
		check(bloc != null and cadre.encloses(bloc.get_global_rect()), "%s entier dans la fenêtre · %s" % [nom, dimensions])
	for label: Label in page.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.text.is_empty(): continue
		var font := label.get_theme_font("font")
		var large := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			check(large <= label.size.x + 1.5, "Texte entier « %s » (%d > %d) · %s" % [label.text, ceili(large), floori(label.size.x), dimensions])
		else:
			# Retour automatique : toutes les lignes visibles, aucun mot plus large que la place.
			var permises := label.max_lines_visible if label.max_lines_visible > 0 else label.get_line_count()
			check(label.get_line_count() <= permises and label.get_visible_line_count() >= label.get_line_count(), "Toutes les lignes de « %s » (%d / %d) · %s" % [label.text, label.get_visible_line_count(), label.get_line_count(), dimensions])
			for mot: String in label.text.split(" ", false):
				var w := font.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
				check(w <= label.size.x + 1.5, "Mot entier « %s » · %s" % [mot, dimensions])
		check(label.get_theme_font_size("font_size") >= 11, "Texte lisible « %s » · %s" % [label.text, dimensions])
	check(app.body_scroll == null or app.body_scroll.get_v_scroll_bar() == null or not app.body_scroll.get_v_scroll_bar().visible, "Sans défilement · %s" % dimensions)

func capture(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(10)
	DirAccess.make_dir_recursive_absolute(captures.path_join(nom).get_base_dir())
	root.get_texture().get_image().save_png(captures.path_join(nom + ".png"))

## Palmarès : saisons archivées lues pour le club dirigé à ce moment-là seulement.
func palmares_lu() -> void:
	var model := {"club": {"id": 7}, "meta": {"season": 3}, "leagues": [{"id": "elite", "rows": [{"id": 7}]}], "archives": {"seasons": [
		{"season": 1, "champions": [{"leagueId": "accession", "clubId": 3}], "standings": {"accession": [3, 7], "elite": [9]}, "finalists": {"accession": 7}, "europe": {}},
		{"season": 2, "champions": [{"leagueId": "elite", "clubId": 7}], "standings": {"elite": [7, 3]}, "finalists": {"elite": 9}, "europe": {"champions": {"champion": 7, "finalist": 9}}}]}}
	var data := {"history": [{"fromClub": 3, "toClub": 7, "departureSeason": 1, "arrivalSeason": 2}]}
	var bilan: Dictionary = Fiche.palmares(model, data)
	check(bilan.titres == [["accession", 1], ["elite", 2]], "Titres des clubs dirigés : %s" % str(bilan.titres))
	check(bilan.coupes == [["champions", 2]], "Coupe : %s" % str(bilan.coupes))
	check(bilan.montees == [["elite", 1]], "Montée : %s" % str(bilan.montees))
	check(bilan.finales.is_empty(), "La finale du club d'après n'est pas à lui : %s" % str(bilan.finales))
	check(int(bilan.meilleur) == 1, "Meilleur rang")
	var rester: Dictionary = Fiche.palmares(model, {"history": []})
	check(rester.titres == [["elite", 2]] and rester.finales == [["accession", 1]], "Sans changement de club : celui d'aujourd'hui")

## Noms les plus longs permis (24 + 24) et club de cœur au nom le plus long : tout entier aux trois tailles.
func noms_longs() -> void:
	var avant: Dictionary = app.model.meta.identiteManager.duplicate(true)
	var long_club := {"id": avant.clubCoeur, "name": ""}
	for ligue: Dictionary in app.model.get("leagues", []):
		for club: Dictionary in ligue.get("rows", []):
			if str(club.get("name", "")).length() > str(long_club.name).length(): long_club = club
	app.model.meta.identiteManager.prenom = "Marie-Antoinette-Maëlys"
	app.model.meta.identiteManager.nom = "Vandenbroucke-Montmirail"
	app.model.meta.identiteManager.clubCoeur = long_club.id
	# Réputation au plus haut et trois faits du parcours (reputation-manager.cjs) : mot et bandeau du Palmarès entiers.
	var reputation: Variant = app.model.clubLife.get("reputationManager")
	app.model.clubLife.reputationManager = {"valeur": 100, "mot": "Élite", "parcours": {"points": 12, "faits": [{"texte": "Objectif dépassé", "annee": 2029, "points": 8}, {"texte": "Challenge gagné", "annee": 2028, "points": 5}, {"texte": "Renvoi", "annee": 2030, "points": -3}]}}
	app.model.clubLife.managerCareer.outlook.reputation = 100
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(dimensions)
		await ouvrir()
		entier(dimensions)
		var nom := node("CareerManagerNom") as Label
		var portrait := node("CareerPortrait")
		check(nom != null and nom.text == "Marie-Antoinette-Maëlys VANDENBROUCKE-MONTMIRAIL" and nom.get_line_count() == 2, "Nom long sur deux lignes · %s" % dimensions)
		check(nom != null and portrait != null and portrait.get_global_rect().end.y <= nom.get_global_rect().position.y + 2, "Le portrait ne touche pas le nom · %s" % dimensions)
		var mot := node("CareerReputationMot") as Label
		check(mot != null and mot.text == "Élite", "Mot de la réputation · %s" % dimensions)
		var faits := node("CareerReputationParcours") as Label
		check(faits != null and faits.text.begins_with("Réputation : Objectif dépassé 2029 +8"), "Faits du parcours · %s" % dimensions)
		await capture("verif/noms-longs-%d" % dimensions.x)
	app.model.meta.identiteManager = avant
	app.model.clubLife.reputationManager = reputation

## Prise de poste en attente : « Prochaine saison », son « i » et le club visé.
func prise_de_poste() -> void:
	var data: Dictionary = app.model.clubLife.managerCareer
	var avant := data.duplicate(true)
	data.active = true
	data.pending = {"toClub": data.outlook.clubs[0].clubId}
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille(dimensions)
		await ouvrir()
		entier(dimensions)
		var etat := node("CareerCandidaturesEtat") as Label
		check(etat != null and etat.text == "Prochaine saison", "Pastille « Prochaine saison » · %s" % dimensions)
		var mandat := app.root_content.find_child("Info_Mandat", true, false) as Control
		check(mandat != null and not mandat.is_visible_in_tree() and not mandat.tooltip_text.is_empty() and node("CareerProchainClub") != null, "Club visé, sans « i » qui n'ouvre rien · %s" % dimensions)
		await capture("verif/prise-de-poste-%d" % dimensions.x)
	app.model.clubLife.managerCareer = avant
	await ouvrir()

## Diplôme (diplomes-manager.cjs) : la ligne s'ouvre ; à demander, trop tôt, refusé, en cours, plus rien à passer ; entier aux trois tailles.
func diplome() -> void:
	await ouvrir()
	var avant: Dictionary = (app.model.clubLife.get("diplomesManager", {}) as Dictionary).duplicate(true)
	check(str(avant.get("niveau", "")) == "avance" and avant.get("suivant") is Dictionary and str(avant.suivant.cible) == "elite", "Moteur : diplôme choisi, le suivant proposé (%s)" % JSON.stringify(avant))
	check(avant.get("bloque") != null, "Tout juste arrivé : le président veut d'abord voir")
	var formation := {"cible": "elite", "nom": "Diplôme haut niveau", "debut": "2026-10-20", "fin": "2027-04-06", "seances": ["2026-11-17", "2026-12-08", "2027-01-05", "2027-01-26", "2027-02-23", "2027-03-16"], "suivies": 2, "rattrapage": false}
	var cas := {"trop-tot": {}, "a-demander": {"bloque": null}, "refuse": {"bloque": "Le président a déjà répondu. Redemande à partir du 14 décembre 2026.", "refus": "la caisse du club est trop basse en ce moment"},
		"en-cours": {"formation": formation, "bloque": null}, "maximum": {"niveau": "elite", "suivant": null, "bloque": "Tu as le plus haut diplôme.", "obtenus": [{"niveau": "elite", "nom": "Diplôme haut niveau", "date": "2027-04-06", "saison": 1, "club": 102}]}}
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(dimensions)
		for nom: String in cas:
			var etat := avant.duplicate(true)
			etat.merge(cas[nom], true)
			app.model.clubLife.diplomesManager = etat
			await ouvrir()
			var ligne := node("CareerDiplome") as Button
			check(ligne != null and not ligne.disabled, "Diplôme cliquable · %s" % nom)
			if ligne == null: continue
			ligne.pressed.emit()
			await settle(10)
			var fenetre := node("DiplomeFenetrePanneau")
			check(fenetre != null and Rect2(Vector2.ZERO, app.size).encloses(fenetre.get_global_rect()), "Fenêtre dans l'écran · %s · %s" % [nom, dimensions])
			if fenetre == null: continue
			for l: Label in fenetre.find_children("*", "Label", true, false):
				if not l.is_visible_in_tree() or l.text.is_empty(): continue
				var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				check(l.autowrap_mode != TextServer.AUTOWRAP_OFF or large <= l.size.x + 1.5, "Entier « %s » (%d > %d) · %s · %s" % [l.text, ceili(large), floori(l.size.x), nom, dimensions])
				check(fenetre.get_global_rect().grow(1).encloses(l.get_global_rect()), "« %s » dans la fenêtre · %s · %s" % [l.text, nom, dimensions])
			var demander := node("DiplomeDemander") as Button
			check((demander != null) == (nom in ["trop-tot", "a-demander", "refuse"]), "Bouton de demande · %s" % nom)
			if demander != null: check(demander.disabled == (nom != "a-demander"), "Demande ouverte seulement quand elle est possible · %s" % nom)
			check((node("DiplomeMaximum") != null) == (nom == "maximum"), "Plus rien à passer · %s" % nom)
			if nom == "maximum": check(node("DiplomeObtenus") != null, "Diplôme passé en route écrit au parcours")
			await capture("diplome-%s-%d" % [nom, dimensions.x])
	app.model.clubLife.diplomesManager = avant
	await ouvrir()

## Fenêtre « Tes attributs » : les dix-neuf valeurs et effets du moteur, entiers aux trois tailles ; même calcul que la création.
func attributs() -> void:
	const Attributs = preload("res://ui/immersive08/attributs_manager.gd")
	var d: Dictionary = Attributs.donnees(app)
	check(d.get("valeurs", {}).size() == 19, "Moteur : la grille commune de dix-neuf attributs")
	if d.is_empty(): return
	var attendu: Dictionary = Attributs.profil({"passe": "pro", "poste": 5, "diplome": "avance", "rugby": "conquete", "caractere": "methodique"}, true)
	for k: String in attendu:
		check(int(d.valeurs[k]) == int(attendu[k]), "Création et moteur d'accord : " + k)
		check(Attributs.effet(k, int(d.valeurs[k])) == str(d.effets[k]), "Même effet écrit : %s (%s / %s)" % [k, Attributs.effet(k, int(d.valeurs[k])), d.effets[k]])
	d.valeurs.conquete = int(d.depart.conquete) + 1
	d.hausses = [{"attribut": "conquete", "nom": "Conquête", "raison": "ta mêlée et ta touche ont dominé", "valeur": 15}]
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(dimensions)
		await ouvrir()
		(node("CareerAttributs") as Button).pressed.emit()
		await settle(10)
		var fenetre := node("AttributsFenetrePanneau")
		check(fenetre != null and Rect2(Vector2.ZERO, app.size).encloses(fenetre.get_global_rect()), "Attributs dans l'écran · %s" % dimensions)
		if fenetre == null: continue
		for l: Label in fenetre.find_children("*", "Label", true, false):
			if l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
			var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			check(large <= l.size.x + 1.5, "Entier « %s » (%d > %d) · %s" % [l.text, ceili(large), floori(l.size.x), dimensions])
			check(fenetre.get_global_rect().grow(1).encloses(l.get_global_rect()), "« %s » dans la fenêtre · %s" % [l.text, dimensions])
		await capture("manager-attributs-%d" % dimensions.y)
	await ouvrir()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var manager := {"genre": "h", "prenom": "Hugo", "nom": "Marsal", "naissance": "1988-03-02", "nation": "FRA",
		"visage": {"type": "banque", "id": "manager-h03"}, "passe": "pro", "poste": 5, "diplome": "avance", "rugby": "conquete",
		"caractere": "methodique", "clubCoeur": 102}
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille", "manager": manager}), "Carrière créée")
	await wait_engine()
	await Flow.settle_club_meetings(app, self, check)
	palmares_lu()
	var data: Dictionary = app.model.get("clubLife", {}).get("managerCareer", {})
	await ouvrir()
	var portrait := node("VisageManager") as TextureRect
	check(portrait != null and portrait.texture != null, "Visage du manager affiché")
	var nom := node("CareerManagerNom") as Label
	check(nom != null and nom.text == "Hugo MARSAL", "Nom du manager")
	var nation := node("CareerManagerNation") as Label
	check(nation != null and nation.text == "France · 38 ans", "Nation et âge : %s" % (nation.text if nation != null else ""))
	var capacite := node("CareerMetricLien0")
	check(capacite != null and capacite.accessibility_name == "Places occupées %d / %d" % [int(data.occupied), int(data.capacity)], "Places du moteur")
	var compte := node("CareerInteretCompte") as Label
	var attendus: Array = (data.outlook.clubs as Array).filter(func(c): return c is Dictionary and c.reason == "offer")
	check(compte != null and compte.text == str(attendus.size()), "Clubs à l'écoute du moteur")
	var legende := node("CareerInteretLegende") as Label
	check(legende != null and legende.text.ends_with("à l’écoute"), "Légende « à l’écoute »")
	# Intersaison : plus d'outlook, les offres portent la réputation et restent triées.
	var tries: Array = Fiche.interesses({"window": true, "opportunities": [{"clubId": 1, "reason": "offer", "clubReputation": 40}, {"clubId": 2, "reason": "stable", "clubReputation": 99}, {"clubId": 3, "reason": "offer", "clubReputation": 80}]})
	check(tries.map(func(c): return c.clubId) == [3, 1], "Intersaison : les plus réputés d'abord")
	for nom_bloc: String in ["CareerOpenPlan", "CareerOpenHistoryLien", "CareerMobilityLien", "CareerOpenRecruitmentLien", "CareerMobility", "CareerCandidatures", "CareerReputation", "CareerMetricLien0", "CareerMetricLien4"]:
		await ouvrir()
		var bouton := node(nom_bloc) as Button
		check(bouton != null and not bouton.disabled, nom_bloc + " actif")
		if bouton == null: continue
		bouton.pressed.emit()
		await settle(10)
		check(str(app.management_ui.get("immersive08_career_tab")) == ("plan" if nom_bloc == "CareerOpenPlan" else "details"), nom_bloc + " mène à son onglet")
	await ouvrir()
	(node("CareerConfiance") as Button).pressed.emit()
	await settle(10)
	check(app.route == "Club", "Confiance du conseil : mène au Club")
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(dimensions)
		await ouvrir()
		entier(dimensions)
		await capture("carriere-%d" % dimensions.x)
	await diplome()
	await attributs()
	await noms_longs()
	await prise_de_poste()
	var activer := node("ManagerCareerActivate") as Button
	check(activer != null and not activer.disabled, "Activer les candidatures depuis la fiche")
	if activer != null:
		activer.pressed.emit()
		await wait_engine()
		await ouvrir()
		check(app.bridge.last_response_ok and node("ManagerCareerActivate") == null, "Candidatures activées")
		entier(Vector2i(1920, 1080))
	print("CARRIERE_FICHE ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
