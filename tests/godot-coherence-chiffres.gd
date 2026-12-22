extends SceneTree
## Cohérence des chiffres et du calendrier, carrière Monde (Lyon Confluences XV, avant-saison 2026-2027).
## Parcourt les vrais écrans et vérifie que chaque indicateur y est lu au même endroit, avec des libellés distincts
## quand deux chiffres mesurent des choses différentes. Contrôle aussi qu'aucun texte à retour automatique n'a une
## largeur nulle (une lettre par ligne) : le défaut de l'écran Calendrier.
const Rooms = preload("res://qa_runner.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var output := OS.get_environment("CD_COHERENCE_OUTPUT")
var capture_prefix := OS.get_environment("CD_COHERENCE_CAPTURE")
var viewport_size := Vector2i(1920, 1080)

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for frame in 10: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var deadline := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.waiting and app.bridge.last_response_ok, "Vraie réponse du moteur : " + app.last_error)
	await settle()

func capture(name: String) -> void:
	await settle()
	if DisplayServer.get_name() == "headless" or capture_prefix.is_empty(): return
	var image := root.get_texture().get_image()
	check(image.save_png(capture_prefix + name + ".png") == OK, "Capture " + name)

func texts(node: Node) -> String:
	var parts: Array[String] = []
	for child: Node in node.find_children("*", "", true, false):
		if not (child is Control) or not child.is_visible_in_tree(): continue
		if child is Label and str(child.text).strip_edges() != "": parts.append(str(child.text))
		elif child is Button and str(child.text).strip_edges() != "": parts.append(str(child.text))
		if str(child.tooltip_text).strip_edges() != "" and (child is Button or str(child.name).begins_with("Info_") or str(child.name).begins_with("Finance")): parts.append(str(child.tooltip_text))
	return "\n".join(parts)

## Texte à retour automatique réduit à une colonne étroite : largeur inférieure à quelques caractères, ou presque
## autant de lignes que de lettres. Retourne les libellés fautifs.
func narrow_texts(node: Node) -> Array[String]:
	var found: Array[String] = []
	for label: Label in node.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.autowrap_mode == TextServer.AUTOWRAP_OFF: continue
		var text := str(label.text).strip_edges()
		if text.length() < 12: continue
		var size := label.get_theme_font_size("font_size")
		if label.size.x < float(size) * 3.0 or label.get_line_count() > maxi(3, text.length() / 3):
			found.append("%s (%d px, %d lignes)" % [text.left(40), roundi(label.size.x), label.get_line_count()])
	return found

func other_club(fixture: Dictionary) -> String:
	var club_id: Variant = app.model.get("club", {}).get("id")
	var home: Dictionary = fixture.get("home", {})
	return G.club_name(fixture.get("away", {}) if home.get("id") == club_id else home)

func forbidden_none(text: String, route: String) -> void:
	for phrase in ["Aucun prochain match", "Aucune rencontre annoncée", "Aucune rencontre programmée", "contrat(s)", "expire(nt)", "profil(s)", "joueur(s) dans"]:
		check(not text.contains(phrase), route + " : pas de « " + phrase + " »")

func synthetic_detector() -> void:
	# Le détecteur voit bien le défaut d'origine : un texte à retour automatique dans un HFlowContainer sans largeur minimale.
	var flow := HFlowContainer.new()
	flow.custom_minimum_size = Vector2(900, 0)
	var lonely := Label.new()
	lonely.text = "Convocations confirmées · retour prévu à partir du 10/08/2026"
	lonely.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flow.add_child(lonely)
	var other := Label.new()
	other.text = "7 joueurs en sélection"
	flow.add_child(other)
	root.add_child(flow)
	await settle()
	check(not narrow_texts(flow).is_empty(), "Détecteur : un texte à retour automatique sans largeur minimale est signalé")
	root.remove_child(flow)
	flow.queue_free()

func run() -> void:
	root.size = viewport_size
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(viewport_size)
	await synthetic_detector()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_engine()
	app.timer.stop()
	# Création : la marque est « Rugby Legacy 27 », jamais l'ancien nom du prototype (assemblé pour ne pas déclencher le renommage automatique).
	app._navigate("Création")
	await settle()
	var creation := texts(app)
	var ancien_nom: String = "O" + "VAL LEG" + "ACY"
	check(not creation.to_upper().contains(ancien_nom), "Création : aucune trace de l'ancien nom")
	var mark := app.find_child("EntryWordmark", true, false)
	# Lettrage en texte, ou logo officiel (écran 02, DA du 19/11/2026) dont le nom accessible porte la marque.
	var lettrage := mark != null and texts(mark).contains("RUGBY LEGACY") and texts(mark).contains("27")
	var logo := mark as TextureRect
	var nom_logo := (str(logo.accessibility_name) + "\n" + str(logo.tooltip_text)) if logo != null else ""
	var logo_officiel := logo != null and logo.texture != null and logo.texture.resource_path.ends_with("branding/rugby-legacy-27-logo.png") \
		and nom_logo.contains("Rugby Legacy 27") and not nom_logo.to_upper().contains(ancien_nom)
	check(lettrage or logo_officiel, "Création : lettrage RUGBY LEGACY 27")
	await capture("creation")
	# Carrière Monde : Lyon Confluences XV.
	app._command("new_career", {"mode": "world-champ", "club": 7})
	await wait_engine()
	app.timer.stop()
	if not await Rooms.settle_club_meetings(app, self, check):
		await app._close(1)
		return
	var model: Dictionary = app.model
	check(model.club.get("name") == "Lyon Confluences XV" and str(model.meta.get("mode")) == "world", "Carrière Monde, Lyon Confluences XV")
	check(model.get("figures") is Dictionary, "Le moteur publie les chiffres partagés (figures)")
	var fixture := P.next_fixture(model)
	check(not fixture.is_empty() and model.get("next") == null, "Avant-saison : pas de rencontre à préparer, mais une prochaine rencontre au calendrier")
	var opponent := other_club(fixture)
	var payroll := P.payroll(model)
	var counts := P.contract_counts(model)
	var finance: Dictionary = model.clubLife.clubStrategy.finance
	# Semaine affichée = total de la saison ÷ 52 (décision de Léo, 22/12/2026) : weeklyWages est débité à chaque semaine de jeu.
	var semaines := int(finance.weeksPerSeason)
	check(absf(float(payroll.charge_weekly) * 52.0 - float(finance.weeklyWages) * semaines) <= 100.0 * (semaines + 52), "Charge salariale × 52 = weeklyWages du moteur × %d semaines" % semaines)
	check(is_equal_approx(float(payroll.debit_weekly), float(finance.weeklyWages)), "Débit hebdomadaire lu = weeklyWages du moteur")
	check(float(payroll.charge_weekly) > float(payroll.players_weekly), "Deux mesures salariales distinctes (cotisations)")
	check(int(counts.end_of_season) == model.decisions.recruitment.expiring.size(), "Fin de saison : Recrutement et chiffres partagés d'accord")
	check(int(counts.by_horizon) > int(counts.end_of_season), "L'horizon est plus large que la fin de saison")
	# Bureau
	app._navigate("Bureau")
	await settle()
	var office := texts(app)
	await capture("bureau")
	check(office.contains(opponent), "Bureau : prochaine rencontre contre " + opponent)
	# Bureau C2 (08/12/2026) : ligne « Fins de contrat » du bloc Le club (libellé accessible « Fins de contrat · N »).
	var echeances := app.find_child("OfficeClubContrats", true, false) as Button
	check(echeances != null and echeances.is_visible_in_tree() and echeances.accessibility_name == "Fins de contrat · %d" % int(counts.end_of_season), "Bureau : échéances de la saison, même définition que le courrier et Recrutement (%s)" % (echeances.accessibility_name if echeances != null else "absentes"))
	forbidden_none(office, "Bureau")
	# Tactique, Entraînement, Compétitions : même rencontre que le Bureau
	app._navigate("Composition")
	await settle()
	var tactics := texts(app)
	check(tactics.contains(opponent.to_upper()) or tactics.contains(opponent), "Tactique : prochaine rencontre contre " + opponent)
	forbidden_none(tactics, "Tactique")
	app.Immersive.open_training(app)
	await settle()
	# Calendrier d'entraînement : le match s'affiche dans sa semaine, on s'y rend.
	app.management_ui.immersive_training["cal_date"] = str(fixture.date)
	app._render()
	await settle()
	var training := texts(app)
	check(training.to_upper().contains(opponent.to_upper()), "Entraînement : prochaine rencontre contre " + opponent)
	forbidden_none(training, "Entraînement")
	app._navigate("Classements")
	await settle()
	var competitions := texts(app)
	check(competitions.contains(opponent), "Compétitions : prochain rendez-vous contre " + opponent)
	forbidden_none(competitions, "Compétitions")
	check(app.find_child("StandingsPaginationNext", true, false) == null and app.find_child("StandingsPagination", true, false) == null, "Classement de 14 clubs : une seule page")
	check(app.find_children("StandingsRow_*", "Button", true, false).size() == 14, "Classement : les 14 clubs sont affichés")
	# Zones du règlement (moteur) : légende et note dès l'avant-saison ; aucune ligne en zone tant que le classement n'est pas ouvert.
	var zone_legend: Control = app.find_child("StandingsZoneLegend", true, false)
	check(zone_legend != null and zone_legend.accessibility_name.contains("◆ 13 Barrage d’accession") and zone_legend.accessibility_name.contains("▼ 14 Relégation"), "Classement : légende des zones du Top 14 (moteur)")
	var zone_note: Control = app.find_child("StandingsZoneNote", true, false)
	check(zone_note != null and zone_note.tooltip_text.contains("barrage d’accession"), "Classement : note du règlement derrière un « i » en bout de légende")
	check(app.find_children("StandingsZoneMark", "Control", true, false).filter(func(mark: Control): return mark.get_parent().name.begins_with("StandingsRow_")).is_empty(), "Classement : aucune ligne en zone avant la 1re journée")
	# Choix de la compétition : menu déroulant dans la page ; on l'ouvre pour mesurer chaque entrée.
	var menu_button := app.find_child("StandingsDivisionMenu", true, false) as Button
	check(menu_button != null, "Sélecteur de compétition présent")
	if menu_button != null: menu_button.pressed.emit()
	await settle()
	for tab: Button in app.find_children("StandingsDivision_*", "Button", true, false):
		var style := tab.get_theme_stylebox("normal")
		var room := tab.size.x - style.content_margin_left - style.content_margin_right
		var width := tab.get_theme_font("font").get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tab.get_theme_font_size("font_size")).x
		check(width <= room + 1.0, "Onglet de championnat non coupé : " + tab.text)
	await capture("competitions")
	# Club : charge salariale avec cotisations, libellé distinct (ligne « Salaires / semaine » du tableau de bord, 08/12/2026)
	app._navigate("Club")
	await settle()
	var ligne_salaires := app.find_child("ClubWagesLink", true, false) as Control
	var charge := ligne_salaires.find_child("Valeur", true, false) as Label if ligne_salaires != null else null
	check(charge != null and charge.text == G.euros(payroll.charge_weekly) and texts(ligne_salaires).contains("Masse totale /sem."), "Club : « Masse totale /sem. » = " + G.euros(payroll.charge_weekly))
	await capture("club")
	# Finances
	app.management_ui["immersive08_finance_tab"] = "summary"
	app._navigate("Finances")
	await settle()
	await settle()
	var money := texts(app)
	var dump := FileAccess.open(output.path_join("finances.txt"), FileAccess.WRITE)
	dump.store_string(money)
	dump.close()
	check(money.to_lower().contains("salaires des joueurs") and money.contains(G.salary_amount(payroll.players_weekly)), "Finances : masse salariale des joueurs = " + G.salary_amount(payroll.players_weekly))
	check(money.contains("hors cotisations"), "Finances : « hors cotisations » annoncé")
	check(money.contains("Masse totale") and money.contains(G.euros(payroll.charge_weekly)), "Finances : la répartition donne la même charge que le Club")
	check(money.to_lower().count("masse salariale") == money.to_lower().count("masse salariale · joueurs"), "Finances : « Masse salariale » toujours qualifiée")
	check(money.to_lower().contains("marge courante") and money.contains("hors guichet"), "Finances : la marge hebdomadaire est qualifiée")
	var projection: Dictionary = finance.projection
	check(money.contains("marge courante " + U.amount(projection.marginTotal)) and money.contains("guichet, primes et soutien +" + U.amount(projection.otherInflows)), "Finances : la projection relie marge courante et trésorerie prévue")
	# Synthèse « façon Effectif » (22/11/2026) : les deux compteurs de contrats sont des pastilles de la ligne Vigilances.
	var tuile_echeances_horizon := app.find_child("FinanceWatchContractsCountTexte", true, false) as Label
	var tuile_saison := app.find_child("FinanceWatchContractsSeasonTexte", true, false) as Label
	check(tuile_echeances_horizon != null and tuile_echeances_horizon.text.begins_with(str(int(counts.by_horizon)) + " ") and tuile_saison != null and tuile_saison.text.begins_with(str(int(counts.end_of_season)) + " "), "Finances : échéances à l'horizon et en fin de saison (deux pastilles)")
	forbidden_none(money, "Finances")
	await capture("finances")
	# Réception et Recrutement : pluriels accordés
	for route in ["Réception", "Recrutement"]:
		app._navigate(route)
		await settle()
		forbidden_none(texts(app), route)
	# Calendrier (liste des rencontres) puis calendrier d’entraînement : aucun texte à largeur nulle ; les convocations
	# internationales y sont annoncées (nombre, retour prévu).
	app._navigate("Calendrier")
	await settle()
	check(app.find_child("CarnetCalendar", true, false) != null, "Calendrier présent")
	var narrow := narrow_texts(app)
	check(narrow.is_empty(), "Calendrier : aucun texte à largeur nulle : " + str(narrow))
	app.Immersive.open_training(app)
	await settle()
	var absents := int(app.model.get("international", {}).get("availability", {}).get("absentCount", 0))
	var selections := app.find_child("TrainingCalendarSelectionsTexte", true, false) as Label
	check(absents == 0 or (selections != null and selections.text.begins_with(str(absents) + " en sélection") and selections.text.contains("retour")), "Entraînement : « N en sélection · retour » égal au nombre d'absents (%d)" % absents)
	narrow = narrow_texts(app)
	check(narrow.is_empty(), "Entraînement : aucun texte à largeur nulle : " + str(narrow))
	await capture("calendrier")
	var report := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks": checks, "failures": failures, "display": DisplayServer.get_name()}, "  "))
	report.close()
	print("COHÉRENCE DES CHIFFRES : %d contrôles ; %d échecs" % [checks, failures.size()])
	await app._close(0 if failures.is_empty() else 1)
