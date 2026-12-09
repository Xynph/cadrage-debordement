extends SceneTree
## Real career/navigation plus an explicitly controlled UI fixture for call-up states.
var app: Control
var checks := 0
var failures: Array[String] = []
var viewport_size := Vector2i(1920, 1080)
const Availability = preload("res://ui/international_availability.gd")

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

## Jauge de réputation et pastille Chances ne se contredisent jamais : mêmes seuils (±5) que le moteur
## (élevées si réputation − exigence ≥ 5, moyennes si ≥ −5, faibles sinon).
func verifier_couleur_jauge() -> void:
	var visuel = load("res://ui/selections_visuel.gd")
	var charte = load("res://ui/charte.gd")
	for ecart in range(-20, 21):
		var attendue = charte.CONDITION if ecart >= 5 else (charte.INTENSIF if ecart >= -5 else charte.PERTE)
		check(visuel.couleur_jauge(50.0 - ecart, 50.0) == attendue, "Jauge de réputation · couleur = chances pour un écart de %d" % ecart)

func settle() -> void:
	# Sous rendu logiciel, une requête du moteur tient la navigation en attente : on attend le moteur libre (30 s au plus).
	if is_instance_valid(app):
		var limite := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	for index in 8: await process_frame

func ready_for_input() -> bool:
	var until := Time.get_ticks_msec() + 45000
	while (app.waiting or app.model.is_empty()) and app.last_error.is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	await settle()
	return not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok

## Part de la hauteur visible laissée vide sous le dernier élément peint d'une page
## (conteneurs de mise en page exclus : ils s'étirent sans rien dessiner ; les panneaux comptent).
func void_ratio(page: Control) -> float:
	if page == null or not is_instance_valid(app.body_scroll): return 1.0
	var viewport: Rect2 = app.body_scroll.get_global_rect()
	var bottom: float = viewport.position.y
	for node: Node in page.find_children("*", "Control", true, false):
		var control := node as Control
		if (control is Container and not control is PanelContainer) or not control.is_visible_in_tree() or control.size.y <= 0: continue
		bottom = maxf(bottom, control.get_global_rect().end.y)
	return maxf(0.0, viewport.end.y - bottom) / maxf(1.0, viewport.size.y)

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var file := OS.get_environment("CD_INTERNATIONAL_AVAILABILITY_OUTPUT").path_join(name + ".png")
	var image := root.get_texture().get_image()
	check(image.get_size() == viewport_size, "Définition native de la capture " + name)
	check(image.save_png(file) == OK, "Capture " + name)

## Garde-fou « page fixe » (règle de Léo du 30/11/2026) : aucune page de Sélections ne défile ; seule la liste de lignes
## (SelectionsListeDefile) a le droit de défiler, dans son propre cadre. À 1280×720, 1920×1080 et 2560×1440.
func verifier_pages_fixes(contexte: String) -> void:
	var origine := root.size
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		await settle()
		for section: String in ["callups", "offers", "availability"]:
			app.management_ui.international_section = section
			app._navigate("Sélections")
			await settle()
			await settle()
			var etiquette := "%s · %s · %dx%d" % [contexte, section, taille.x, taille.y]
			var espace: ScrollContainer = app.body_scroll
			check(is_instance_valid(espace), etiquette + " · espace de travail présent")
			if not is_instance_valid(espace): continue
			var barre := espace.get_v_scroll_bar()
			check(barre.max_value <= espace.size.y + 1.0, etiquette + " · la page ne défile pas (contenu %d / visible %d)" % [barre.max_value, espace.size.y])
			var onglets := app.find_child("InternationalTabs", true, false) as Control
			if onglets != null: check(onglets.get_combined_minimum_size().y <= onglets.size.y + 1.0, etiquette + " · l'onglet tient dans sa hauteur (minimum %d / hauteur %d)" % [onglets.get_combined_minimum_size().y, onglets.size.y])
			var page := app.find_child("InternationalSelections", true, false) as Control
			if page == null: continue
			for defile: Node in page.find_children("*", "ScrollContainer", true, false):
				var sc := defile as ScrollContainer
				if not sc.is_visible_in_tree() or defile.name == "SelectionsListeDefile": continue
				check(sc.get_v_scroll_bar().max_value <= sc.size.y + 1.0, etiquette + " · seule la liste défile (%s : contenu %d / visible %d)" % [defile.name, sc.get_v_scroll_bar().max_value, sc.size.y])
			if section == "callups":
				var calendrier := app.find_child("InternationalUpcoming", true, false) as Control
				var lignes: int = app.find_children("InternationalUpcoming_*", "HBoxContainer", true, false).filter(func(n): return (n as Control).is_visible_in_tree()).size()
				var attendu := 3 if taille.x >= 1920 else 2
				check(calendrier != null and lignes >= mini(attendu, app.model.get("international", {}).get("editions", []).size()), etiquette + " · calendrier : %d rencontres visibles (au moins %d)" % [lignes, attendu])
				var colonne := app.find_child("InternationalColonneGauche", true, false) as Control
				if colonne != null and calendrier != null: check(calendrier.get_global_rect().end.y <= colonne.get_global_rect().end.y + 1.0, etiquette + " · calendrier jamais coupé")
	root.size = origine
	await settle()

## Saison contrôlée pour les garde-fous de la frise et de la fenêtre en cours (dates fixes, indépendantes de la carrière).
func saison_controlee(equipe: String) -> Array:
	var f := func(id: String, nom: String, du: String, au: String) -> Dictionary:
		return {"competitionId": id, "competitionName": nom, "from": du, "through": au, "status": "a_venir", "nations": [{"id": equipe, "name": equipe}]}
	return [
		f.call("tests-automne", "Tests internationaux 2026", "2026-11-07", "2026-11-29"),
		f.call("pacific", "Pacific Nations Cup 2026", "2026-11-01", "2026-11-10"),
		f.call("europe", "Rugby Europe Championship 2026", "2026-11-05", "2026-11-15"),
		f.call("nations-b", "Nations Cup 2026", "2026-11-08", "2026-11-12"),
		f.call("six-nations-2027", "Tournoi des Six Nations 2027", "2027-02-05", "2027-03-20"),
		f.call("tournee-ete", "Tournée d'été 2027", "2027-06-26", "2027-07-10"),
		f.call("rugby-championship-2027", "Rugby Championship 2027", "2027-07-03", "2027-08-14")]

## Garde-fous de la frise « Fenêtres internationales » (30/11/2026, 2e vérification) : aux trois tailles et à quatre dates,
## (a) les noms de mois ne se chevauchent pas, restent chacun dans l'intervalle de SON mois et correspondent au bon mois ;
## (c) la PROCHAINE fenêtre reste visible à 1280 et le « +N » compte exactement les lignes masquées.
func verifier_frise() -> void:
	var intl: Dictionary = app.model.international
	var sauve_dispo: Variant = intl.get("availability")
	var sauve_date: String = str(app.model.meta.get("calendarToday", ""))
	var equipe := str((intl.get("teams", [{"id": "FRA"}]) as Array)[0].get("id", "FRA"))
	var vue := load("res://ui/selections_vue.gd")
	var origine := root.size
	for date: String in ["2026-09-26", "2026-11-21", "2026-12-26", "2027-01-31"]:
		app.model.meta.calendarToday = date
		if app.model.get("calendarPlanning") is Dictionary: app.model.calendarPlanning.today = date
		var saison := saison_controlee(equipe)
		intl.availability = {"date": date, "clubManaged": true, "absentCount": 0, "players": [], "returned": [], "windows": [], "seasonWindows": saison}
		var prochaine := ""
		var meilleur := "9999-99-99"
		for w: Dictionary in saison:
			if str(w.from) > date and str(w.from) < meilleur:
				meilleur = str(w.from)
				prochaine = str(vue._sans_annee(str(w.competitionName)))
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			root.size = taille
			app.management_ui.international_section = "callups"
			app._navigate("Sélections")
			await settle()
			await settle()
			await settle()
			var etiquette := "Frise · %s · %dx%d" % [date, taille.x, taille.y]
			var axe := app.find_child("InternationalFriseAxe", true, false) as Control
			check(axe != null and axe.is_visible_in_tree(), etiquette + " · axe des mois présent")
			if axe == null: continue
			var rects: Array = axe.get_meta("mois_rects", [])
			check(rects.size() >= 3, etiquette + " · au moins 3 noms de mois dessinés (%d)" % rects.size())
			var max_chevauche := 0
			for i in rects.size():
				var r: Rect2 = rects[i].rect
				check(r.position.x >= float(rects[i].debut) - 0.5 and r.end.x <= float(rects[i].fin) + 0.5, etiquette + " · « %s » reste dans l'intervalle de son mois (%.0f-%.0f dans %.0f-%.0f)" % [rects[i].mot, r.position.x, r.end.x, rects[i].debut, rects[i].fin])
				var attendu: String = str(vue.MOIS[int(rects[i].mois) - 1])
				check(str(rects[i].mot) == attendu or str(rects[i].mot) == attendu.left(1).to_upper(), etiquette + " · « %s » correspond au mois %d" % [rects[i].mot, rects[i].mois])
				if i > 0:
					var ecart: float = r.position.x - (rects[i - 1].rect as Rect2).end.x
					if ecart < 2.0: max_chevauche += 1
			check(max_chevauche == 0, etiquette + " · aucune étiquette ne touche la précédente (%d)" % max_chevauche)
			var frise := app.find_child("InternationalFrise", true, false) as Control
			check(frise != null and str(frise.get_meta("prochaine", "")) == prochaine, etiquette + " · prochaine fenêtre identifiée (« %s » attendue)" % prochaine)
			var rang := app.find_child("InternationalFriseRang_" + prochaine.validate_node_name(), true, false) as Control
			check(rang != null and rang.is_visible_in_tree(), etiquette + " · la prochaine fenêtre (« %s ») reste visible dans la frise" % prochaine)
			var plus := app.find_child("InternationalFrisePlus", true, false) as Button
			var cachees := 0
			for r: Node in app.find_children("InternationalFriseRang_*", "HBoxContainer", true, false):
				if not (r as Control).visible: cachees += 1
			check((plus != null and plus.visible and plus.text == "+%d" % cachees) if cachees > 0 else (plus == null or not plus.visible), etiquette + " · « +N » = lignes masquées (%d)" % cachees)
			if plus != null and (plus.visible or date == "2026-11-21"):
				plus.pressed.emit()
				await settle()
				if date == "2026-11-21": await capture("international-frise-plus-%d" % taille.x)
				check(app.find_children("InternationalFriseFenetreLigne_*", "VBoxContainer", true, false).size() >= app.find_children("InternationalFriseRang_*", "HBoxContainer", true, false).size(), etiquette + " · « +N » ouvre toutes les lignes")
				var sans_drapeau := 0
				for l: Node in app.find_children("InternationalFriseFenetreLigne_*", "VBoxContainer", true, false):
					var drapeaux := l.find_children("OpenNation_*", "Button", true, false)
					if drapeaux.is_empty(): sans_drapeau += 1
				check(sans_drapeau == 0, etiquette + " · chaque ligne de la petite fenêtre « +N » a au moins un drapeau de nation (%d sans)" % sans_drapeau)
				var cadre := app.find_child("SelectionsPetiteFenetreCadre", true, false) as Control
				check(cadre != null and cadre.get_global_rect().end.y <= root.size.y and cadre.get_global_rect().position.y >= 0, etiquette + " · la petite fenêtre « +N » tient dans l'écran")
				verifier_fenetre_plus(etiquette + " · « +N » de la vue", cadre)
				await fermer("echap", etiquette)
	intl.availability = sauve_dispo
	app.model.meta.calendarToday = sauve_date
	if app.model.get("calendarPlanning") is Dictionary: app.model.calendarPlanning.today = sauve_date
	root.size = origine
	await settle()

## Garde-fou (b) : pendant une fenêtre, les nations qui jouent sont « En cours » et leur RETOUR est la fin de la fenêtre en
## cours + 1 jour (jamais celle de la fenêtre suivante) ; les Offres affichent la même fin de fenêtre.
func verifier_fenetre_en_cours() -> void:
	var intl: Dictionary = app.model.international
	var sauve_dispo: Variant = intl.get("availability")
	var sauve_date: String = str(app.model.meta.get("calendarToday", ""))
	var equipe := str((intl.get("teams", [{"id": "FRA"}]) as Array)[0].get("id", "FRA"))
	var date := "2026-11-21"
	app.model.meta.calendarToday = date
	if app.model.get("calendarPlanning") is Dictionary: app.model.calendarPlanning.today = date
	var en_cours := {"competitionId": "tests-automne", "competitionName": "Tests internationaux 2026", "from": "2026-11-14", "through": "2026-11-29", "status": "en_cours", "nations": [{"id": equipe, "name": equipe}]}
	var suivante := {"competitionId": "six-nations-2027", "competitionName": "Tournoi des Six Nations 2027", "from": "2027-02-05", "through": "2027-03-20", "status": "a_venir", "nations": [{"id": equipe, "name": equipe}]}
	intl.availability = {"date": date, "clubManaged": true, "absentCount": 0, "players": [], "returned": [], "windows": [en_cours, suivante], "seasonWindows": [en_cours, suivante],
		"nationWindows": {equipe: {"competitionId": "tests-automne", "competition": "Tests internationaux 2026", "from": "2026-11-14", "through": "2026-11-29"}}}
	var donnees: Dictionary = load("res://ui/selections_vue.gd").donnees(app, intl, {})
	var ligne := {}
	for l: Dictionary in donnees.lignes:
		if str(l.id) == equipe: ligne = l
	check(not ligne.is_empty() and str(ligne.etat) == "encours", "Fenêtre en cours · la nation qui joue est « En cours » (état : %s)" % [str(ligne.get("etat", "?"))])
	check(str(ligne.get("retour", "")) == "2026-11-30", "Fenêtre en cours · RETOUR = fin de la fenêtre en cours + 1 j (%s, attendu 2026-11-30)" % [str(ligne.get("retour", "?"))])
	check(str(ligne.get("fin", "")) == "2026-11-29", "Fenêtre en cours · fin de fenêtre = celle de la fenêtre en cours (%s)" % [str(ligne.get("fin", "?"))])
	var comp: Dictionary = load("res://ui/selections_visuel.gd")._competition_de(intl, equipe, date)
	check(str(comp.get("through", "")) == "2026-11-29", "Fenêtre en cours · les Offres montrent la même fin de fenêtre (%s)" % [str(comp.get("through", "?"))])
	intl.availability = sauve_dispo
	app.model.meta.calendarToday = sauve_date
	if app.model.get("calendarPlanning") is Dictionary: app.model.calendarPlanning.today = sauve_date

## Petite fenêtre « +N » : assez large, jamais rognée (une ligne complète au moins), drapeaux d'au moins 24 px dans leur ligne.
func verifier_fenetre_plus(etiquette: String, cadre: Control) -> void:
	check(cadre != null, etiquette + " · fenêtre présente")
	if cadre == null: return
	check(cadre.size.x >= root.size.x * .38, etiquette + " · fenêtre assez large (%d px sur %d)" % [cadre.size.x, root.size.x])
	var defile := cadre.find_child("SelectionsFenetreLignesDefilement", true, false) as ScrollContainer
	check(defile != null, etiquette + " · zone de défilement")
	if defile == null: return
	var premiere := cadre.find_child("SelectionsFenetreLigneCompetition", true, false) as Control
	check(premiere != null and defile.size.y >= premiere.size.y + 24, etiquette + " · au moins une ligne complète visible (%d px)" % defile.size.y)
	for b: Node in cadre.find_children("OpenNation_*", "Button", true, false):
		var c := b as Control
		check(c.size.x >= 24 and c.size.y >= 24, etiquette + " · drapeau %s ≥ 24 px (%d×%d)" % [b.name, c.size.x, c.size.y])
		var bloc := c.get_parent().get_parent() as Control
		check(c.get_global_rect().position.y >= bloc.get_global_rect().position.y - 1 and c.get_global_rect().end.y <= bloc.get_global_rect().end.y + 1, etiquette + " · drapeau dans sa ligne")

func fenetre() -> Control:
	var calque := app.get_node_or_null("SelectionsPetiteFenetre") as Control
	return calque if calque != null and not calque.is_queued_for_deletion() else null

## Ferme la petite fenêtre ouverte d'une des trois façons (✕, Échap, clic à côté) et vérifie qu'elle a disparu.
func fermer(facon: String, contexte: String) -> void:
	var calque := fenetre()
	check(calque != null, contexte + " · petite fenêtre ouverte")
	if calque == null: return
	match facon:
		"croix":
			var croix := calque.find_child("SelectionsPetiteFenetreFermer", true, false) as Button
			check(croix != null, contexte + " · ✕ présent")
			if croix != null: croix.pressed.emit()
		"echap":
			for down: bool in [true, false]:
				var event := InputEventKey.new()
				event.keycode = KEY_ESCAPE
				event.pressed = down
				Input.parse_input_event(event)
				await process_frame
		"a_cote":
			var voile := calque.find_child("SelectionsPetiteFenetreACote", true, false) as Control
			var clic := InputEventMouseButton.new()
			clic.button_index = MOUSE_BUTTON_LEFT
			clic.pressed = true
			clic.position = Vector2(4, 4)
			if voile != null: voile.gui_input.emit(clic)
	await settle()
	check(fenetre() == null, contexte + " · fermée par " + facon)
	check(app.route == "Sélections", contexte + " · reste sur Sélections après " + facon)

## Choix B « Match par match » (07/12/2026) : la grille du club remplace la frise et les groupes. Colonnes = prochains
## matchs du club ; une ligne par joueur, la barre couvre les matchs manqués ; absents par match ; au-delà de ce que le jeu
## sait, état neutre ; doublure au même poste ; en-tête et colonnes tiennent quand la liste défile.
func verifier_grille(convoque: Dictionary, revenu: Dictionary, pressentis: Array) -> void:
	app.management_ui.international_section = "availability"
	app._navigate("Sélections")
	await settle()
	await settle()
	var etiquette := "Grille %dx%d" % [root.size.x, root.size.y]
	check(app.find_child("DispoFrise", true, false) == null, etiquette + " · plus de frise pour le club")
	var attendus: Array = []
	for f: Dictionary in load("res://ui/agenda_calendrier.gd").lignes_club(app):
		if not bool(f.joue) and str(f.iso) >= "2027-01-31" and attendus.size() < 11: attendus.append(f)
	check(attendus.size() >= 5, etiquette + " · des matchs du club à venir (%d)" % attendus.size())
	var tetes := app.find_children("DispoMatch_*", "Button", true, false)
	check(tetes.size() == attendus.size(), etiquette + " · une colonne par match à venir (%d / %d)" % [tetes.size(), attendus.size()])
	if tetes.size() != attendus.size(): return
	for i in attendus.size():
		var iso := str(attendus[i].iso)
		check(str(tetes[i].get_meta("fixture_id", "")) == str(attendus[i].id), etiquette + " · colonne %d = le bon match" % i)
		# Liste du Tournoi pas encore annoncée (20/02 → 01/03) : neutre, même avec des pressentis ; ailleurs le compte confirmé.
		var absents := -1 if iso >= "2027-02-20" and iso <= "2027-03-01" else (1 if iso < "2027-02-08" else 0)
		var jour := app.find_child("DispoJour_%d" % i, true, false) as Button
		check(jour != null and int(jour.get_meta("absents", -9)) == absents, etiquette + " · %s : %d absent(s) (%s)" % [iso, absents, str(jour.get_meta("absents", "?")) if jour != null else "pas de pastille"])
		if jour != null: check(jour.text == ("—" if absents < 0 else ("" if absents == 0 else "−%d" % absents)) and (jour.icon != null) == (absents == 0), etiquette + " · %s : coche, −N ou neutre" % iso)
	(tetes[0] as Button).pressed.emit()
	await settle()
	check(app.find_child("AgendaFenetreCadre", true, false) != null, etiquette + " · un match en colonne ouvre sa petite fenêtre")
	for down: bool in [true, false]:
		var echap := InputEventKey.new()
		echap.keycode = KEY_ESCAPE
		echap.pressed = down
		Input.parse_input_event(echap)
		await process_frame
	await settle()
	check(app.find_child("AgendaFenetreCadre", true, false) == null and app.route == "Sélections", etiquette + " · fenêtre du match fermée")
	var lignes := app.find_children("InternationalAbsence_*", "PanelContainer", true, false)
	check(lignes.size() == 2 + pressentis.size(), etiquette + " · une ligne par joueur (%d)" % lignes.size())
	for p: Dictionary in pressentis:
		var ligne := app.find_child("InternationalAbsence_" + str(p.playerId).replace(":", "_"), true, false) as Control
		var barre: Button = ligne.find_child("DispoSelection_FRA_*", true, false) as Button if ligne != null else null
		check(barre != null and str(barre.get_meta("genre", "")) == "pressenti", etiquette + " · barre du pressenti")
		if barre == null: continue
		var a := int(barre.get_meta("col_debut"))
		var b := int(barre.get_meta("col_fin"))
		var manques: Array = attendus.filter(func(f: Dictionary): return str(f.iso) >= "2027-02-20" and str(f.iso) <= "2027-03-01")
		check(b - a == manques.size(), etiquette + " · la barre couvre les matchs manqués (%d / %d)" % [b - a, manques.size()])
		if b > a and b <= tetes.size():
			var zone := barre.get_global_rect()
			check(zone.position.x >= (tetes[a] as Control).get_global_rect().position.x - 2 and zone.end.x <= (tetes[b - 1] as Control).get_global_rect().end.x + 2, etiquette + " · barre sous ses colonnes")
	var ligne_convoque := app.find_child("InternationalAbsence_" + str(convoque.id).replace(":", "_"), true, false) as Control
	check(ligne_convoque != null and ligne_convoque.find_child("Convocation", true, false) != null, etiquette + " · convocation du joueur parti")
	var ligne_revenu := app.find_child("InternationalAbsence_" + str(revenu.id).replace(":", "_"), true, false) as Control
	check(ligne_revenu != null and ligne_revenu.find_child("SansDoublure", true, false) != null, etiquette + " · revenu : pas de doublure à chercher")
	var memes: Array = app.model.squad.filter(func(p): return str(p.pos) == str(convoque.pos) and str(p.id) != str(convoque.id) and not float(p.get("injury", 0)) > 0 and not float(p.get("suspension", 0)) > 0 and not pressentis.any(func(x): return x.playerId == p.id and str(x.from) < "2027-02-08"))
	var doublure := ligne_convoque.find_child("DispoDoublure_*", true, false) as Button if ligne_convoque != null else null
	check((doublure != null) == (not memes.is_empty()), etiquette + " · doublure présente si le poste en a une")
	if doublure != null: check(memes.any(func(p): return str(p.id) == str(doublure.get_meta("entity_id", ""))), etiquette + " · doublure au même poste, ni absente ni blessée")
	await verifier_dimanche_prolongation_deux_barres(convoque, pressentis, attendus, etiquette)
	# Beaucoup d'absents : seule la liste défile, l'en-tête des journées reste en place.
	var anciens: Array = app.model.international.pressentis
	var foule: Array = []
	for index in mini(24, app.model.squad.size() - 2):
		var autre: Dictionary = app.model.squad[index + 2]
		var ligne: Dictionary = (anciens[0] as Dictionary).duplicate()
		ligne.merge({"playerId": autre.id, "name": autre.name, "pos": autre.pos}, true)
		foule.append(ligne)
	app.model.international.pressentis = foule
	app._render(false)
	await settle()
	await settle()
	var defile := app.find_child("SelectionsListeDefile", true, false) as ScrollContainer
	var entete := app.find_child("SelectionsEntetes", true, false) as Control
	check(defile != null and entete != null and not defile.is_ancestor_of(entete), etiquette + " · en-tête hors de la zone qui défile")
	if defile != null and entete != null:
		check(defile.get_v_scroll_bar().max_value > defile.size.y, etiquette + " · la liste chargée défile")
		var y := entete.get_global_rect().position.y
		defile.scroll_vertical = 100000
		await settle()
		check(is_equal_approx(entete.get_global_rect().position.y, y), etiquette + " · l'en-tête reste")
		var derniere: Control = app.find_children("InternationalAbsence_*", "PanelContainer", true, false).back()
		var zone := derniere.find_child("Matchs", true, false) as Control
		var colonnes := app.find_child("DispoMatchs", true, false) as Control
		check(zone != null and colonnes != null and absf(zone.get_global_rect().position.x - colonnes.get_global_rect().position.x) <= 2 and absf(zone.size.x - colonnes.size.x) <= 2, etiquette + " · colonnes alignées avec la barre de défilement")
		await capture("international-grille-chargee-" + str(root.size.x))
	app.model.international.pressentis = anciens
	app._render(false)
	await settle()

## Mise à disposition du lendemain (dimanche), rassemblement prolongé et deux périodes d'un même joueur.
func verifier_dimanche_prolongation_deux_barres(convoque: Dictionary, pressentis: Array, attendus: Array, etiquette: String) -> void:
	var anciens: Array = app.model.international.pressentis
	var dispo: Dictionary = app.model.international.availability
	var inconnus: Array = dispo.unknown
	var id_ligne := str(pressentis[0].playerId).replace(":", "_")
	var k := -1
	for i in attendus.size():
		if str(attendus[i].iso) > "2027-02-08":
			k = i
			break
	check(k >= 0 and k + 1 < attendus.size(), etiquette + " · deux matchs après le retour")
	if k < 0 or k + 1 >= attendus.size(): return
	# Rassemblement le jour du match, club libéré le lendemain : ce match-là n'est pas manqué.
	var jour_match := str(attendus[k].iso)
	var lendemain := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(jour_match + "T12:00:00")) + 86400)
	var parti: Dictionary = (pressentis[0] as Dictionary).duplicate()
	parti.merge({"from": jour_match, "releaseFrom": lendemain, "through": str(attendus[k + 1].iso)}, true)
	app.model.international.pressentis = [parti]
	dispo.unknown = [{"from": lendemain, "through": str(attendus[k + 1].iso)}]
	app._render(false)
	await settle()
	var barre := app.find_child("InternationalAbsence_" + id_ligne, true, false).find_child("DispoSelection_FRA_*", true, false) as Button
	check(int(barre.get_meta("col_debut")) == k + 1, etiquette + " · la barre part à la mise à disposition")
	var jour := app.find_child("DispoJour_%d" % k, true, false) as Button
	check(int(jour.get_meta("absents")) == 0, etiquette + " · le jour du rassemblement reste connu (%s)" % str(jour.get_meta("absents")))
	check(int(app.find_child("DispoJour_%d" % (k + 1), true, false).get_meta("absents")) == -1, etiquette + " · le match suivant est inconnu")
	# Prolongation possible (phase finale à désigner) : ni coche ni −N, même sans pressenti.
	app.model.international.pressentis = []
	dispo.unknown = [{"from": jour_match, "through": jour_match}]
	app._render(false)
	await settle()
	jour = app.find_child("DispoJour_%d" % k, true, false) as Button
	check(int(jour.get_meta("absents")) == -1 and jour.icon == null and jour.text == "—", etiquette + " · prolongation possible : neutre")
	# Convoqué et pressenti à la fois : deux barres entières, l'une sous l'autre.
	var aussi: Dictionary = (pressentis[0] as Dictionary).duplicate()
	aussi.merge({"playerId": convoque.id, "name": convoque.name, "pos": convoque.pos, "from": "2027-02-08", "through": "2027-02-08"}, true)
	app.model.international.pressentis = [aussi]
	dispo.unknown = inconnus
	app._render(false)
	await settle()
	await settle()
	var barres := app.find_child("InternationalAbsence_" + str(convoque.id).replace(":", "_"), true, false).find_children("DispoSelection_*", "Button", true, false)
	check(barres.size() == 2, etiquette + " · deux périodes, deux barres (%d)" % barres.size())
	if barres.size() == 2:
		var haut: Rect2 = (barres[0] as Control).get_global_rect()
		var bas: Rect2 = (barres[1] as Control).get_global_rect()
		check(str(barres[0].get_meta("genre")) == "convoque" and not haut.intersects(bas) and haut.position.y <= bas.position.y, etiquette + " · barres sans recouvrement (%s / %s)" % [haut, bas])
	await capture("international-grille-deux-barres-" + str(root.size.x))
	var Grille: GDScript = load("res://ui/selections_dispo_grille.gd")
	for paire: Array in [["La Rochelle Océan XV", "La Rochelle Océan"], ["Paris Deux-Rives XV", "Paris Deux-Rives"], ["Toulon Rade Rugby", "Toulon Rade"]]:
		check(Grille._adversaire(paire[0]) == paire[1], etiquette + " · adversaire sans suffixe : " + paire[1])
	app.model.international.pressentis = anciens
	app._render(false)
	await settle()

## Tout est cliquable (règle du 21/11/2026) : bandes et titres de la frise, drapeaux, offres par compétition.
## La frise est désormais celle du sélectionneur sans club (choix B du 07/12/2026 pour le club).
func verifier_clics() -> void:
	var dispo: Dictionary = app.model.international.availability
	dispo.clubManaged = false
	app.management_ui.international_section = "availability"
	app._navigate("Sélections")
	await settle()
	var frise := app.find_child("DispoFrise", true, false) as Control
	check(frise != null and frise.is_visible_in_tree(), "Frise des 90 jours visible")
	var Composants: GDScript = load("res://ui/immersive08/components.gd")
	var page := app.find_child("Disponibilités", true, false) as Control
	check(page != null and page.get_theme_constant("separation") == Composants.px(Composants.px(8)), "Sélectionneur sans club · espacements inchangés")
	var bandes := app.find_children("DispoBande_*Lien", "Button", true, false)
	var titres := app.find_children("DispoFriseTitre_*Lien", "Button", true, false)
	check(not bandes.is_empty() and bandes.size() == titres.size(), "Une bande et un titre cliquables par fenêtre")
	var facons := ["croix", "echap", "a_cote"]
	for index in bandes.size():
		(bandes[index] as Button).pressed.emit()
		await settle()
		if index == 0: await capture("international-fenetre-frise-" + str(root.size.x))
		var puces: Array = fenetre().find_children("OpenNation_*", "Button", true, false) if fenetre() != null else []
		check(not puces.is_empty(), "Fenêtre de la frise · drapeaux des nations")
		await fermer(facons[index % 3], "Bande %d" % index)
	if not titres.is_empty():
		(titres[0] as Button).pressed.emit()
		await settle()
		await fermer("a_cote", "Titre de fenêtre")
	var plus_dispo := app.find_child("DispoFrisePlus", true, false) as Button
	if plus_dispo != null and plus_dispo.is_visible_in_tree():
		plus_dispo.pressed.emit()
		await settle()
		await capture("international-fenetres-plus-" + str(root.size.x))
		verifier_fenetre_plus("« +N fenêtres » des disponibilités", app.find_child("SelectionsPetiteFenetreCadre", true, false) as Control)
		var lignes_plus := app.find_children("DispoFriseFenetreLigne_*", "VBoxContainer", true, false)
		check(not lignes_plus.is_empty(), "« +N fenêtres » des disponibilités · une ligne par fenêtre")
		var sans_drapeau_dispo := 0
		for l: Node in lignes_plus:
			if l.find_children("OpenNation_*", "Button", true, false).is_empty(): sans_drapeau_dispo += 1
		check(sans_drapeau_dispo == 0, "« +N fenêtres » des disponibilités · chaque ligne a au moins un drapeau de nation (%d sans)" % sans_drapeau_dispo)
		await fermer("echap", "Plus des disponibilités")
	var drapeaux := app.find_children("DispoDrapeau_*", "Button", true, false)
	check(not drapeaux.is_empty(), "Drapeaux de la frise cliquables")
	for tuile: String in ["DispoTuileConvoques", "DispoTuileRetour", "DispoTuileFenetre"]:
		check(app.find_child(tuile, true, false) is Button, "Chiffre cliquable " + tuile)
	check((app.find_child("Disponibilités", true, false) as Control).find_child("SelectionsListe", true, false) == null and app.find_children("DispoMatch_*", "Button", true, false).is_empty(), "Sélectionneur sans club : tuiles et frise, pas de liste de joueurs")
	dispo.clubManaged = true
	# Offres : une puce drapeau par poste, rangées par compétition ; la petite fenêtre porte les deux choix.
	# Candidatures (07/12/2026) : plus d'offre au départ ; trois postes libres sont montrés « offre reçue » à l'écran
	# seulement (aucune écriture) pour la petite fenêtre, les autres postes libres portent « Postuler ».
	var simulees := 0
	var rendus: Array = []
	for job: Dictionary in app.model.international.get("jobs", []):
		if simulees < 3 and str(job.get("status", "")) in ["vacant", "interim"]:
			rendus.append([job, job.status])
			job.status = "offre"
			simulees += 1
	app.management_ui.international_section = "offers"
	app._navigate("Sélections")
	await settle()
	var pays := app.find_children("OffrePays_*", "Button", true, false)
	await capture("international-offres-" + str(root.size.x))
	var postes_a_prendre: Array = app.model.international.get("jobs", []).filter(func(job): return str(job.get("status", "")) != "en_place")
	check(pays.size() == postes_a_prendre.size(), "Offres · une action par poste à prendre (%d)" % pays.size())
	check(not app.find_children("OffresGroupe_*", "PanelContainer", true, false).is_empty(), "Offres rangées par compétition")
	var offres_recues: Array = pays.filter(func(b): return not (b as Button).text.contains("Postuler"))
	check(offres_recues.size() == simulees, "Offres · « Ouvrir » sur chaque offre reçue (%d)" % offres_recues.size())
	check(pays.size() - offres_recues.size() == postes_a_prendre.size() - simulees, "Offres · « Postuler » sur chaque poste libre")
	pays = offres_recues
	for index in mini(3, pays.size()):
		(pays[index] as Button).pressed.emit()
		await settle()
		if index == 0: await capture("international-fenetre-offre-" + str(root.size.x))
		var calque := fenetre()
		check(calque != null and not calque.find_children("NationalJobOnly_*", "Button", true, false).is_empty(), "Offre %d · choix « Sélection seule »" % index)
		check(calque != null and not calque.find_children("NationalJobDual_*", "Button", true, false).is_empty(), "Offre %d · choix « Club + sélection »" % index)
		check(calque != null and calque.find_child("OffreFenetreFicheLien", true, false) is Button, "Offre %d · tuile fiche cliquable" % index)
		await fermer(facons[index % 3], "Offre %d" % index)
	if not pays.is_empty():
		(pays[0] as Button).pressed.emit()
		await settle()
		var fiche: Button = fenetre().find_child("OffreFenetreFicheLien", true, false) as Button if fenetre() != null else null
		if fiche != null: fiche.pressed.emit()
		await settle()
		check(fenetre() == null, "La tuile fiche ferme la petite fenêtre")
		check(not str(app.management_ui.get("international", {}).get("navigation_id", "")).is_empty(), "La tuile fiche ouvre la sélection")
		app.management_ui.international.navigation_id = ""
	app.management_ui.international_section = "availability"
	# Statuts rendus : « Postuler » porte ensuite sur les vrais postes libres de la carrière.
	for rendu: Array in rendus:
		rendu[0].status = rendu[1]

## Candidatures (07/12/2026) : un clic sur « Postuler » envoie la candidature ; la ligne affiche alors son état.
func verifier_postuler() -> void:
	app.management_ui.international_section = "offers"
	app._navigate("Sélections")
	await settle()
	var postuler: Array = app.find_children("OffrePays_*", "Button", true, false).filter(func(b): return (b as Button).text.contains("Postuler"))
	check(not postuler.is_empty(), "Postuler · bouton sur un poste libre")
	if postuler.is_empty(): return
	var nom := str((postuler[0] as Button).name).trim_prefix("OffrePays_")
	(postuler[0] as Button).pressed.emit()
	for _i in 40:
		await settle()
		if app.find_child("OffreCandidature_" + nom, true, false) != null: break
	check(app.find_child("OffreCandidature_" + nom, true, false) != null, "Postuler · un clic, la ligne affiche « Candidature envoyée »")
	check(app.find_child("OffrePays_" + nom, true, false) == null, "Postuler · plus de bouton sur la ligne")

func run() -> void:
	var dimension := OS.get_environment("QA_RESOLUTION").split("x")
	viewport_size = Vector2i(int(dimension[0]), int(dimension[1])) if dimension.size() == 2 else Vector2i(1920, 1080)
	root.size = viewport_size
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	check(await ready_for_input(), "Démarrage du vrai moteur")
	verifier_couleur_jauge()
	app.timer.stop()
	app._command("new_career", {"mode":"world-champ", "club":102})
	check(await ready_for_input(), "Création d’une carrière club")
	if app.model.is_empty() or not app.bridge.last_response_ok:
		await app._close(1)
		return
	if DisplayServer.get_name() != "headless":
		if root.size_changed.is_connected(app._keep_filled_display): root.size_changed.disconnect(app._keep_filled_display)
		if root.focus_entered.is_connected(app._keep_filled_display): root.focus_entered.disconnect(app._keep_filled_display)
		root.mode = Window.MODE_WINDOWED
		root.size = viewport_size
		await settle()
	check(app.model.get("international", {}).has("availability"), "Projection réelle des disponibilités exposée")
	# Presse façon FM (18/11/2026) : plus de conférence à la création ; le rendez-vous d'accueil de la direction
	# s'ouvre aussitôt. Il est réglé ici comme le ferait le manager avant d'aller au calendrier.
	for index in 6:
		var scene: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if not scene is Dictionary: break
		if not scene.get("completed", false) and scene.get("ackAllowed", false):
			app._command("club_meeting_ack", {"meetingId":scene.get("id")})
			check(await ready_for_input(), "Rendez-vous d'accueil lu")
			scene = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if scene is Dictionary and scene.get("completed", false):
			app._command("club_meeting_continue", {"meetingId":scene.get("id")})
			check(await ready_for_input(), "Rendez-vous d'accueil terminé")
		else: break
	# Entraînement du club (calendrier de deux semaines, 08/12/2026 ; programme du mois sans calendrier daté).
	load("res://ui/immersive08/training_mois.gd").ouvrir(app)
	await settle()
	var summary := app.find_child("InternationalAvailabilityOpen", true, false) as Button
	check(summary != null, "Calendrier club relié au suivi international")
	await capture("entrainement-selections-" + str(root.size.x))
	if summary != null: summary.pressed.emit()
	await settle()
	check(app.route == "Sélections" and app.management_ui.international_section == "availability", "Le calendrier ouvre le bon onglet")
	await capture("international-disponibilites-reelles-" + str(root.size.x))
	# Sélections vivantes : en-tête illustré, chiffres clés, calendrier international ; aucun grand vide, titre lisible.
	app.management_ui.international_section = "callups"
	app._navigate("Sélections")
	await settle()
	var onglet := app.find_child("InternationalTab_availability", true, false) as Button
	check(onglet != null and onglet.is_visible_in_tree() and not onglet.text.is_empty(), "Sélections · onglets en pastilles visibles")
	check(app.heading != null and app.heading.is_visible_in_tree(), "Sélections · titre de la page visible")
	for id: String in ["InternationalFigureCalled", "InternationalFigureReturn", "InternationalFigureEditions", "InternationalFigureJobs", "InternationalUpcoming", "InternationalSelectionsListe", "InternationalTabPastilles"]:
		var block := app.find_child(id, true, false) as Control
		check(block != null and block.is_visible_in_tree(), "Sélections · bloc visible " + id)
	var selections_void := void_ratio(app.find_child("InternationalSelections", true, false) as Control)
	check(selections_void <= .30, "Sélections sans vide > 30 %% de la hauteur (%d %%)" % roundi(selections_void * 100))
	await verifier_pages_fixes("Carrière réelle")
	app.management_ui.international_section = "availability"
	var profile: String = app.model.meta.dataDir.path_join("donnees.json")
	var before := FileAccess.get_sha256(profile)
	var own: Array = app.model.squad
	check(own.size() >= 2, "Effectif réel disponible pour les liens de fiche")
	if own.size() < 2:
		await app._close(1)
		return
	var first: Dictionary = own[0]
	var second: Dictionary = own[1]
	app.model.meta.calendarToday = "2027-01-31"
	if app.model.get("calendarPlanning") is Dictionary: app.model.calendarPlanning.today = "2027-01-31"
	app.model.international.availability = {
		"date":"2027-01-31", "clubManaged":true,"absentCount":1,"nextReturn":"2027-02-08","horizonDate":"2027-05-01",
		"positions":[{"position":first.pos,"total":1,"available":0,"called":1,"injured":0}],
		"players":[{"id":first.id,"name":first.name,"pos":first.pos,"nation":"FRA","nationName":"France","competitionId":"six-nations-2027","competitionName":"Tournoi des Six Nations 2027","from":"2027-01-31","through":"2027-02-07","returnDate":"2027-02-08"}],
		"returned":[{"id":second.id,"name":second.name,"pos":second.pos,"nation":"FRA","nationName":"France","competitionName":"Rassemblement de recette","from":"2027-01-20","through":"2027-01-29","returnDate":"2027-01-30"}],
		"windows":[{"competitionId":"six-nations-2027","competitionName":"Tournoi des Six Nations 2027","from":"2027-02-20","through":"2027-03-01","nations":[{"id":"FRA","name":"France"}]}],
		"unknown":[{"from":"2027-02-20","through":"2027-03-01"}]
	}
	# Pressentis cohérents avec la date forcée du 31/01/2027 (le moteur les a calculés à la date réelle de la carrière).
	var pressentis: Array = []
	for index in mini(3, own.size() - 2):
		var autre: Dictionary = own[index + 2]
		pressentis.append({"playerId":autre.id,"name":autre.name,"pos":autre.pos,"age":autre.get("age", 25),"nation":"FRA","nationName":"France",
			"competitionId":"six-nations-2027","competition":"Tournoi des Six Nations 2027","from":"2027-02-20","through":"2027-03-01",
			"chance":["probable", "possible", "peu_probable"][index],"absenceWeeks":[1,2],"returnFrom":"2027-02-27","returnThrough":"2027-03-08"})
	app.model.international.pressentis = pressentis
	app._navigate("Sélections")
	await settle()
	await verifier_pages_fixes("Projection contrôlée")
	await verifier_frise()
	await verifier_fenetre_en_cours()
	app.management_ui.international_section = "availability"
	app._navigate("Sélections")
	await settle()
	var coverage := app.find_child("InternationalPositionCoverage", true, false) as Control
	check(coverage != null and coverage.is_visible_in_tree(), "Poste exposé visible dans l’onglet")
	var player_button := app.find_child("InternationalAbsencePlayer_" + str(first.id).replace(":", "_"), true, false) as Button
	check(player_button != null, "Action vers la fiche du joueur convoqué")
	await capture("international-absences-controlees-" + str(root.size.x))
	await verifier_grille(first, second, pressentis)
	await verifier_clics()
	app._navigate("Sélections")
	await settle()
	player_button = app.find_child("InternationalAbsencePlayer_" + str(first.id).replace(":", "_"), true, false) as Button
	if player_button != null:
		player_button.grab_focus()
		check(player_button.has_focus(), "Lien de fiche accessible au clavier")
		for down: bool in [true, false]:
			var event := InputEventKey.new()
			event.keycode = KEY_ENTER
			event.pressed = down
			Input.parse_input_event(event)
			await process_frame
	await settle()
	# Sous rendu logiciel, la fiche peut attendre la fin d'une requête du moteur : on lui laisse jusqu'à 30 s.
	var jusque := Time.get_ticks_msec() + 30000
	while (app.route != "Effectif" or app.selected_player != first.id) and Time.get_ticks_msec() < jusque:
		await process_frame
	check(app.route == "Effectif" and app.selected_player == first.id, "Entrée ouvre la bonne fiche réelle")
	Availability.open(app)
	await settle()
	var lineup := app.find_child("InternationalAvailabilityLineup", true, false) as Button
	check(lineup != null, "Accès à la composition disponible")
	if lineup != null: lineup.pressed.emit()
	await settle()
	check(app.route == "Composition", "Le suivi conduit à la composition")
	check(before == FileAccess.get_sha256(profile), "Consultation et liens sans écriture sportive")
	await verifier_postuler()
	print("DISPONIBILITÉS INTERNATIONALES : %d contrôles ; %d échecs" % [checks, failures.size()])
	var output := OS.get_environment("CD_INTERNATIONAL_AVAILABILITY_OUTPUT")
	if not output.is_empty():
		var report := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
		report.store_string(JSON.stringify({"checks":checks,"failures":failures,"display":DisplayServer.get_name(),"fixture":"real career then explicitly controlled UI projection"}, "  "))
		report.close()
	await app._close(0 if failures.is_empty() else 1)
